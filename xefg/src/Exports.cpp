// The nvngx_dlssg exports. XeFG has no Vulkan API, on Vulkan it runs on D3D12OnVk, and so it does on vkd3d-proton
// where that gets it the network port's cooperative matrix or int8 dot product kernels
#include "D3D12OnVk.h"
#include "D3D12Vtables.h"
#include "FrameGenerator.h"
#include "Log.h"
#include "NetworkPort.h"
#include "Plugin.h"
#include "Util.h"
#include "Vkd3d.h"
#include "shaders/ShaderPack.h"

#include <dxgi.h>

#include <atomic>
#include <map>
#include <mutex>
#include <set>
#include <string_view>
#include <thread>
#include <vector>

#define NGX_EXPORT extern "C" __declspec(dllexport)

// The handle given out is ours, the caller hands it back untouched
struct FeatureHandle : NGXHandle
{
	std::shared_ptr<FrameGenerator> generator;

	// vkd3d-proton's device where the generator can run on a D3D12OnVk device over its Vulkan device (see
	// OnVkd3dVulkan), and whether it does
	ComPtr<ID3D12Device> device;
	ComPtr<ID3D12DXVKInteropDevice1> interop;
	bool onVulkan = false;
};

// The D3D12OnVk device the Vulkan exports' features run on, and the D3D12 ones' on vkd3d-proton: created by the
// first CreateFeature, over the game's Vulkan device or vkd3d-proton's
static D3D12OnVk::DeviceInfo vulkanInfo;
static ComPtr<ID3D12Device> vulkanDevice;
// vkd3d-proton's Vulkan device enabled what the port's dot product kernels need
static bool vkd3dDots = false;

// The D3D12OnVk device over vkd3d-proton's Vulkan device runs the port's dot products
static bool Vkd3dDotProducts()
{
	return vulkanDevice && vkd3dDots &&
		D3D12OnVk::IntegerDotProducts(vulkanDevice.Get()) == D3D12OnVk::DotProducts::Preferred;
}

static void ReleaseVulkanDevice()
{
	if (vulkanDevice)
	{
		NetworkPort::Release(vulkanDevice.Get());
		D3D12OnVk::ReleaseHeld(vulkanDevice.Get());
	}

	vulkanDevice.Reset();
}

// FrameGenerator's view of the parameters where it runs on a D3D12OnVk device: the caller's resources become that
// device's, alive until the evaluation returns
class WrappedParameters : public NGXParameter
{
public:
	explicit WrappedParameters(NGXParameter& params) : params(params) {}

	void Set(const char* name, unsigned long long value) override { params.Set(name, value); }
	void Set(const char* name, float value) override { params.Set(name, value); }
	void Set(const char* name, double value) override { params.Set(name, value); }
	void Set(const char* name, unsigned int value) override { params.Set(name, value); }
	void Set(const char* name, int value) override { params.Set(name, value); }
	void Set(const char* name, ID3D11Resource* value) override { params.Set(name, value); }
	void Set(const char* name, ID3D12Resource* value) override { params.Set(name, value); }
	void Set(const char* name, void* value) override { params.Set(name, value); }

	NGXResult Get(const char* name, unsigned long long* value) const override { return params.Get(name, value); }
	NGXResult Get(const char* name, float* value) const override { return params.Get(name, value); }
	NGXResult Get(const char* name, double* value) const override { return params.Get(name, value); }
	NGXResult Get(const char* name, unsigned int* value) const override { return params.Get(name, value); }
	NGXResult Get(const char* name, int* value) const override { return params.Get(name, value); }
	NGXResult Get(const char* name, ID3D11Resource** value) const override { return params.Get(name, value); }
	NGXResult Get(const char* name, void** value) const override { return params.Get(name, value); }

	void Reset() override { params.Reset(); }

protected:
	NGXParameter& params;
};

// vkd3d-proton's resources as the Vulkan images behind them. A resource asked for twice is the same wrapped image,
// which tracks the layout it is in
class Vkd3dParameters : public WrappedParameters
{
public:
	Vkd3dParameters(NGXParameter& params, ID3D12Device* device, ID3D12DXVKInteropDevice1* interop)
		: WrappedParameters(params), device(device), interop(interop) {}

	NGXResult Get(const char* name, ID3D12Resource** value) const override
	{
		ID3D12Resource* resource = nullptr;
		if (params.Get(name, &resource) != NGX_SUCCESS || !resource)
			return NGX_FAIL;

		auto& wrapped = resources[resource];
		if (!wrapped)
		{
			UINT64 image = 0, offset = 0;
			VkFormat format = VK_FORMAT_UNDEFINED;
			if (FAILED(interop->GetVulkanResourceInfo1(resource, &image, &offset, &format)) || !image)
				return NGX_FAIL;

			wrapped.Attach(D3D12OnVk::WrapImage(device, reinterpret_cast<VkImage>(image), format, resource->GetDesc(),
				[interop = interop, resource](D3D12_RESOURCE_STATES state)
				{
					VkImageLayout layout = VK_IMAGE_LAYOUT_GENERAL;
					interop->GetVulkanImageLayout(resource, state, &layout);
					return layout;
				}));
		}

		if (!wrapped)
			return NGX_FAIL;

		*value = wrapped.Get();
		return NGX_SUCCESS;
	}

private:
	ID3D12Device* device;
	ID3D12DXVKInteropDevice1* interop;
	mutable std::map<ID3D12Resource*, ComPtr<ID3D12Resource>> resources;
};

// The D3D12OnVk device over vkd3d-proton's Vulkan device, for a D3D12 device that is vkd3d-proton's and whose Vulkan
// device runs the network port's cooperative matrix kernels, or its int8 dot product ones where the device prefers
// those (RDNA2): XeFG's shaders are as fast through vkd3d-proton itself, but its D3D12 has no int8 wave matrices, only
// the port's DXIL dot product kernels (WaveMatrix::Support::dots). Null for every other device.
// DLSSG_TO_XEFG_VKD3D_INTEROP=0 turns it off
static ID3D12Device* Vkd3dVulkanDevice(ID3D12Device* device, ComPtr<ID3D12DXVKInteropDevice1>& interop)
{
	char setting[8]{};
	if (GetEnvironmentVariableA("DLSSG_TO_XEFG_VKD3D_INTEROP", setting, sizeof(setting)) && setting[0] == '0')
		return nullptr;

	if (HRESULT hr = device->QueryInterface(IID_PPV_ARGS(&interop)); FAILED(hr))
	{
		Log::Debug("vkd3d-proton: no interop interface ({:X})", (uint32_t)hr);
		return nullptr;
	}

	D3D12OnVk::DeviceInfo info;
	info.getInstanceProcAddr = Vkd3dGetInstanceProcAddr();

	if (!info.getInstanceProcAddr || FAILED(interop->GetVulkanHandles(&info.instance, &info.physicalDevice, &info.device)) ||
		!info.device)
	{
		Log::Warn("vkd3d-proton: no Vulkan handles (vkGetInstanceProcAddr {})", (const void*)info.getInstanceProcAddr);
		interop.Reset();
		return nullptr;
	}

	// One game device at a time: a new one's features find the old one gone
	if (vulkanDevice && vulkanInfo.device != info.device)
		ReleaseVulkanDevice();

	if (!vulkanDevice)
	{
		// The device has to have enabled what the kernels use, which the GPU having it doesn't say
		const VkPhysicalDeviceFeatures2* features = nullptr;
		bool matrices = false, coordinates = false, subgroups = false, dots = false;
		interop->GetDeviceFeatures(&features);

		for (auto next = static_cast<const VkBaseInStructure*>(features ? features->pNext : nullptr); next; next = next->pNext)
		{
			if (next->sType == VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_COOPERATIVE_MATRIX_FEATURES_KHR)
				matrices = reinterpret_cast<const VkPhysicalDeviceCooperativeMatrixFeaturesKHR*>(next)->cooperativeMatrix;
			else if (next->sType == VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_3_FEATURES)
			{
				auto f = reinterpret_cast<const VkPhysicalDeviceVulkan13Features*>(next);
				subgroups = f->subgroupSizeControl && f->computeFullSubgroups;
				dots = f->shaderIntegerDotProduct;
			}
			else if (next->sType == VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_MAINTENANCE_8_FEATURES_KHR)
			{
				info.depthColorCopies = reinterpret_cast<const VkPhysicalDeviceMaintenance8FeaturesKHR*>(next)->maintenance8;
			}
			else if (next->sType == static_cast<VkStructureType>(1000659000))
			{
				// VkPhysicalDeviceCooperativeMatrixMaintenance1FeaturesEXT, its fifth feature
				coordinates = reinterpret_cast<const VkBool32*>(next + 1)[4];
			}
		}

		// RADV compiles SPIR-V by what the GPU can do, whatever the device enabled: vkd3d-proton only enables the
		// element coordinates from 3.2 on
		VkPhysicalDeviceDriverProperties driver{ VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_DRIVER_PROPERTIES };
		VkPhysicalDeviceProperties2 properties{ VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_PROPERTIES_2, &driver };
		if (auto get = reinterpret_cast<PFN_vkGetPhysicalDeviceProperties2>(
			info.getInstanceProcAddr(info.instance, "vkGetPhysicalDeviceProperties2")))
			get(info.physicalDevice, &properties);

		const bool enabled = matrices && coordinates && subgroups;
		if (!enabled && driver.driverID != VK_DRIVER_ID_MESA_RADV)
		{
			Log::Info("vkd3d-proton: its Vulkan device has no cooperative matrices for the network port (matrices: {}, "
				"coordinates: {}, subgroup size: {}), XeFG runs on its D3D12", matrices, coordinates, subgroups);
			interop.Reset();
			return nullptr;
		}

		if (!enabled)
			Log::Info("vkd3d-proton: cooperative matrix features not enabled on its device (matrices: {}, coordinates: {}, "
				"subgroup size: {}), RADV takes them anyway where the GPU has them; int8 dot products: {}", matrices,
				coordinates, subgroups, dots);

		// The dot product kernels (RADV): vkd3d-proton enables both wherever the GPU has them
		vkd3dDots = dots && subgroups;

		vulkanInfo = info;
		vulkanDevice.Attach(D3D12OnVk::CreateDevice(vulkanInfo));
	}

	const bool cooperative = vulkanDevice && D3D12OnVk::CooperativeMatrices(vulkanDevice.Get());
	const bool dotProducts = Vkd3dDotProducts();
	if (!cooperative && !dotProducts)
	{
		interop.Reset();
		return nullptr;
	}

	static const bool logged = (Log::Info("vkd3d-proton: XeFG can run on its Vulkan device, for {}",
		dotProducts ? "int8 dot products" : "cooperative matrices"), true);
	return vulkanDevice.Get();
}

static NGXResult Init()
{
	static const bool logged = []
		{
			Log::Info("dlssg-to-xefg, XeFG replacing DLSS Frame Generation. Free software under GPLv3, if you paid for "
				"it you've been scammed");
			return true;
		}();

	return XeFG::Load() ? NGX_SUCCESS : NGX_FAIL_FEATURE_NOT_SUPPORTED;
}

// Where a feature on vkd3d-proton runs: on its Vulkan device where that runs the network port's cooperative matrix or
// dot product kernels, unless the tab's switch, shown then, says its D3D12. That side runs XeFG's own shaders, or
// AMD's intrinsics, LinAlg or the port's dot products (its DXIL kernels) where it has them
static bool OnVkd3dVulkan(const FeatureHandle& feature)
{
	const bool dots = feature.interop && Vkd3dDotProducts();
	const bool vulkan = feature.interop && vulkanDevice && (dots || !NetworkPort::MatricesFailed());

	Plugin::vkd3dVulkanAvailable = vulkan;
	return vulkan && Plugin::options.vkd3dVulkan;
}

static NGXResult CreateFrameGenerator(ID3D12Device* device, NGXHandle** handle)
{
	// The dll's own shaders, before anything creates a pipeline of them
	if (!ShaderPack::Unpack())
	{
		Log::Error("The dll's shaders didn't unpack");
		return NGX_FAIL_FEATURE_NOT_SUPPORTED;
	}

	static std::atomic_uint32_t nextId = 1;

	// The XeFG context is created on the first evaluation, once the resources are known
	auto feature = new FeatureHandle{ { nextId++ } };
	feature->device = device;

	if (!D3D12OnVk::IsDevice(device) && Vkd3dVulkanDevice(device, feature->interop))
		feature->onVulkan = OnVkd3dVulkan(*feature);

	feature->generator = std::make_shared<FrameGenerator>(feature->onVulkan ? vulkanDevice.Get() : device);
	*handle = feature;

	return NGX_SUCCESS;
}

NGX_EXPORT NGXResult NVSDK_NGX_D3D12_Init(unsigned long long, const wchar_t*, ID3D12Device*, const void*, uint32_t)
{
	return Init();
}

NGX_EXPORT NGXResult NVSDK_NGX_D3D12_Init_Ext(unsigned long long, const wchar_t*, ID3D12Device*, uint32_t,
	const void*)
{
	return Init();
}

NGX_EXPORT NGXResult NVSDK_NGX_D3D12_Shutdown()
{
	DeferredDestroy::Collect(true);
	ReleaseVulkanDevice();
	return NGX_SUCCESS;
}

NGX_EXPORT NGXResult NVSDK_NGX_D3D12_Shutdown1(ID3D12Device*) { return NVSDK_NGX_D3D12_Shutdown(); }

NGX_EXPORT NGXResult NVSDK_NGX_D3D12_GetScratchBufferSize(uint32_t, const NGXParameter*, size_t* size)
{
	if (!size)
		return NGX_FAIL_INVALID_PARAMETER;

	*size = 0;
	return NGX_SUCCESS;
}

NGX_EXPORT NGXResult NVSDK_NGX_D3D12_GetFeatureRequirements(IDXGIAdapter*, const void*,
	NGXFeatureRequirement* requirement)
{
	if (!requirement)
		return NGX_FAIL_INVALID_PARAMETER;

	requirement->FeatureSupported = 0;
	requirement->MinHWArchitecture = 0;
	strcpy_s(requirement->MinOSVersion, "10.0.0");

	return NGX_SUCCESS;
}

NGX_EXPORT NGXResult NVSDK_NGX_D3D12_CreateFeature(ID3D12GraphicsCommandList* cmdList, uint32_t feature,
	NGXParameter* params, NGXHandle** handle)
{
	if (!cmdList || !params || !handle)
		return NGX_FAIL_INVALID_PARAMETER;

	if (feature != NGX_FEATURE_FRAME_GENERATION || Init() != NGX_SUCCESS)
		return NGX_FAIL_FEATURE_NOT_SUPPORTED;

	ComPtr<ID3D12Device> device;
	if (FAILED(cmdList->GetDevice(IID_PPV_ARGS(&device))))
		return NGX_FAIL_PLATFORM_ERROR;

	return CreateFrameGenerator(device.Get(), handle);
}

NGX_EXPORT NGXResult NVSDK_NGX_D3D12_ReleaseFeature(NGXHandle* handle)
{
	if (!handle)
		return NGX_FAIL_INVALID_PARAMETER;

	auto feature = static_cast<FeatureHandle*>(handle);
	DeferredDestroy::Add(std::move(feature->generator));
	delete feature;

	return NGX_SUCCESS;
}


// Delta FG builds 36 and 37 (Claude): hooks on the command queues' ExecuteCommandLists, Signal and Wait, and on the
// Signal of the fences learned below, installed once and for good (the dll stays loaded) by the Debug tab's
// "Log queues" or by the Speed-ups' "Overlap XeFG with the next frame". The originals always run, the hooks only add.
//
// Build 36, the async compute probe (Plugin::Options::queueProbe): for the next real frames it logs which D3D12 queue
// runs the command lists OptiScaler hands to XeFG and of what type, every queue's submissions, signals and waits around
// them (with the Vulkan queue and family vkd3d-proton gives each), the Vulkan device's queue families, and the Vulkan
// queue a compute queue of our own would get.
//
// Builds 37 and 38, the overlap (Plugin::Options::overlap). The probe showed (NTE, 3X) that OptiScaler runs the evaluations
// on a compute queue of its own. At the end of each real frame the game's queue signals OptiScaler's fence A at N and
// right after waits for its fence B at N; OptiScaler's queue waits for A at N, runs the pair's evaluations, signals B
// at N and right after waits for A at N + 1. So the game's next frame starts only once every generated frame of the
// pair is done. With the option the game's queue waits at that point for a fence of ours instead, which OptiScaler's
// queue signals at N right after the pair's first evaluation, where the FrameGenerator says the later ones read only
// the dll's copies (FrameGenerator::Releases): the game's next frame runs on the graphics queue beside the later
// generated frames on the compute queue. Ours is also signaled wherever B is, on a queue or on the CPU: the game never
// waits longer than it did, nor for a value nobody signals.
//
// Build 38 (overlap 2): a pair's first evaluation records the capture of the real frame (the copies of the back buffer,
// depth, motion vectors and HUDless, and the real output) into a command list of the dll's (BeginCapture), which
// ExecuteCommandLists runs right before OptiScaler's list, followed by our fence at N: the game's next frame waits
// only for the capture, all of XeFG runs beside it, at 2X too
namespace QueueHooks
{
	using Execute = void(STDMETHODCALLTYPE*)(ID3D12CommandQueue*, UINT, ID3D12CommandList* const*);
	using Fence = HRESULT(STDMETHODCALLTYPE*)(ID3D12CommandQueue*, ID3D12Fence*, UINT64);
	using FenceSignal = HRESULT(STDMETHODCALLTYPE*)(ID3D12Fence*, UINT64);
	Execute originalExecute = nullptr;
	Fence originalSignal = nullptr, originalWait = nullptr;

	std::mutex lock;
	std::atomic_bool installed = false;
	// Set while a hook calls an original for itself (a signal of ours), should that come back through a vtable
	thread_local bool inside = false;

	// The probe
	std::atomic_bool active = false;
	int32_t framesLeft = 0;
	std::atomic<uint32_t> lines = 0;
	constexpr uint32_t MaxLines = 5000;
	LARGE_INTEGER start{}, frequency{};
	ComPtr<ID3D12DXVKInteropDevice> interop;
	std::set<ID3D12CommandQueue*> described;

	// Build 43: when the GPU finishes, while the probe is active, each submission (but the game's, too many) and each
	// signal of every queue, and our release and capture. A fence of the dll's for each queue, signaled right after its
	// submissions; a thread of the dll's polls them all and logs each as it completes
	struct Pending
	{
		ComPtr<ID3D12Fence> fence;
		UINT64 value = 0;
		std::string what;
		double at = 0.0; // when it was sent
	};
	std::vector<Pending> incoming; // under the lock, the watcher takes them
	std::map<ID3D12CommandQueue*, std::pair<ComPtr<ID3D12Fence>, UINT64>> probeFences;
	bool watching = false;                  // under the lock: the watcher runs
	ID3D12CommandQueue* gameQueue = nullptr; // the queue that signals A and waits for B at each frame's end

	// OptiScaler's command lists XeFG recorded into (and ReShade's proxies of them): the last evaluation in each, from
	// where on it released the pair, and (build 38, under the list vkd3d-proton's queue gets) the dll's capture list
	// that runs right before it
	struct Recorded
	{
		uint32_t index = 0;
		FrameGenerator::Release release = FrameGenerator::Release::None;
		ComPtr<ID3D12GraphicsCommandList> capture;
		uint32_t slot = 0;
	};
	std::map<const void*, Recorded> recorded;

	// Build 38: the dll's capture lists, in turn. A slot is recorded again once the capture fence says its last run
	// is done (4 real frames later)
	struct CaptureSlot
	{
		ComPtr<ID3D12CommandAllocator> allocator;
		ComPtr<ID3D12GraphicsCommandList> list;
		UINT64 done = 0; // the capture fence's value after its last run, 0 for none
	};
	constexpr uint32_t CaptureSlots = 4;
	CaptureSlot captureSlots[CaptureSlots];
	uint32_t nextCapture = 0;
	ComPtr<ID3D12Fence> captureFence;
	UINT64 captureCount = 0;
	ID3D12Device* captureDevice = nullptr;
	D3D12_COMMAND_LIST_TYPE captureType = D3D12_COMMAND_LIST_TYPE_DIRECT;
	HANDLE captureEvent = nullptr;
	bool captureFailed = false;

	// The overlap
	struct Op // a queue's last Signal or Wait, none after an Execute
	{
		ID3D12Fence* fence = nullptr;
		UINT64 value = 0;
		bool signal = false;
	};
	std::map<ID3D12CommandQueue*, Op> lastOps;
	ID3D12CommandQueue* fgQueue = nullptr; // the queue that runs OptiScaler's evaluation lists
	ComPtr<ID3D12Fence> fenceA, fenceB;    // OptiScaler's, held so that their addresses can't come back as others
	UINT64 pairValue = 0;                  // what OptiScaler's queue waited A for last: the pair it evaluates
	struct Release
	{
		ComPtr<ID3D12Fence> b; // the B it stands in for
		ComPtr<ID3D12Fence> ours;
		UINT64 value = 0;      // the highest value it was signaled at
	};
	std::vector<Release> releases; // one for each B seen
	uint32_t substituted = 0, releasedAt = ~0u, pairsUnmatched = 0;

	// Build 40, the pacing (always with the overlap since build 41, no option): the game's queue that waits for ours,
	// and the value of A
	// its next submission waits for on the CPU. Build 41: that of the frame before the one it just ended (build 40
	// waited for the one it ended: ~21 ms each frame with LatencyFleX 2 and ~10 ms more latency, the person 18 dic).
	// Waits in ms, logged every 600 frames
	ID3D12CommandQueue* paceQueue = nullptr;
	ComPtr<ID3D12Fence> paceFence;
	UINT64 paceValue = 0;
	UINT64 releasedPair = 0; // the last pair that released the game's next frame (only those frames are paced)
	struct PaceStats
	{
		uint32_t frames = 0, waits = 0, timeouts = 0;
		double total = 0.0, most = 0.0;
	} paceStats;

	// The fences' Signal, hooked in the class of each B
	struct FenceClass
	{
		std::atomic<void**> vtable = nullptr;
		std::atomic<FenceSignal> original = nullptr;
	};
	FenceClass fenceClasses[4];

	template <size_t N>
	size_t Slot(const char* const (&methods)[N], std::string_view name)
	{
		size_t i = 0;
		while (methods[i] != name)
			i++;
		return i;
	}

	void Patch(void** vtable, size_t slot, void* hook)
	{
		DWORD protection;
		VirtualProtect(&vtable[slot], sizeof(void*), PAGE_READWRITE, &protection);
		vtable[slot] = hook;
		VirtualProtect(&vtable[slot], sizeof(void*), protection, &protection);
	}

	double Ms()
	{
		LARGE_INTEGER now;
		QueryPerformanceCounter(&now);
		return double(now.QuadPart - start.QuadPart) * 1000.0 / double(frequency.QuadPart);
	}

	const char* TypeName(D3D12_COMMAND_LIST_TYPE type)
	{
		switch (type)
		{
		case D3D12_COMMAND_LIST_TYPE_DIRECT: return "direct";
		case D3D12_COMMAND_LIST_TYPE_COMPUTE: return "compute";
		case D3D12_COMMAND_LIST_TYPE_COPY: return "copy";
		default: return "other";
		}
	}

	// Under the lock, while the probe is active: a queue's type, priority and Vulkan queue, once
	void Describe(ID3D12CommandQueue* queue)
	{
		if (!described.insert(queue).second || lines >= MaxLines)
			return;
		const auto desc = queue->GetDesc();
		VkQueue vkQueue = VK_NULL_HANDLE;
		UINT32 family = UINT32_MAX;
		if (interop)
			interop->GetVulkanQueueInfo(queue, &vkQueue, &family);
		lines++;
		Log::Info("Queue probe: queue {} is {} (priority {}, flags {}), Vulkan queue {} of family {}",
			static_cast<const void*>(queue), TypeName(desc.Type), desc.Priority, (uint32_t)desc.Flags,
			static_cast<const void*>(vkQueue), family);
	}

	// Under the lock
	void LogFence(const char* what, ID3D12CommandQueue* queue, ID3D12Fence* fence, UINT64 value)
	{
		if (!active || lines >= MaxLines)
			return;
		Describe(queue);
		lines++;
		Log::Info("Queue probe: {:.3f} ms, thread {}, queue {} {} fence {} at {}", Ms(), GetCurrentThreadId(),
			static_cast<const void*>(queue), what, static_cast<const void*>(fence), value);
	}

	// Build 43, the watcher's thread: polls the fences of what was sent and logs each as the GPU finishes it, until the
	// probe ended and nothing is left (or 2 s after it was sent: nobody will signal it)
	void WatchLoop()
	{
		SetThreadPriority(GetCurrentThread(), THREAD_PRIORITY_HIGHEST);
		std::vector<Pending> pending;
		for (uint32_t spins = 0;; spins++)
		{
			{
				std::scoped_lock guard(lock);
				for (auto& p : incoming)
					pending.push_back(std::move(p));
				incoming.clear();
				if (!active && pending.empty())
				{
					watching = false;
					return;
				}
			}
			for (auto it = pending.begin(); it != pending.end();)
			{
				const double now = Ms();
				const bool done = it->fence->GetCompletedValue() >= it->value;
				if (!done && now - it->at < 2000.0)
				{
					++it;
					continue;
				}
				if (lines++ < MaxLines)
					Log::Info("Queue probe: {:.3f} ms, GPU {} {} (sent at {:.3f})", now, done ? "finished" :
						"never finished", it->what, it->at);
				it = pending.erase(it);
			}
			// About every 20 us, without holding a core the whole time
			if (spins % 8 == 7)
				SwitchToThread();
			else
				for (int i = 0; i < 64; i++)
					YieldProcessor();
		}
	}

	// Under the lock, while the probe is active: logs when the GPU reaches value of fence
	void Watch(ID3D12Fence* fence, UINT64 value, std::string what)
	{
		if (!active || !fence)
			return;
		incoming.push_back({ fence, value, std::move(what), Ms() });
		if (!std::exchange(watching, true))
			std::thread(WatchLoop).detach();
	}

	// Under the lock, while the probe is active, right after a queue's submission: signals the queue's probe fence and
	// watches it
	void Track(ID3D12CommandQueue* queue, std::string what)
	{
		if (!active)
			return;
		auto& [fence, value] = probeFences[queue];
		if (!fence)
		{
			ComPtr<ID3D12Device> device;
			if (FAILED(queue->GetDevice(IID_PPV_ARGS(&device))) ||
				FAILED(device->CreateFence(0, D3D12_FENCE_FLAG_NONE, IID_PPV_ARGS(&fence))))
				return;
		}
		inside = true;
		originalSignal(queue, fence.Get(), ++value);
		inside = false;
		Watch(fence.Get(), value, std::move(what));
	}

	// Under the lock
	Release* Find(ID3D12Fence* fence)
	{
		for (auto& release : releases)
			if (release.b.Get() == fence)
				return &release;
		return nullptr;
	}

	HRESULT STDMETHODCALLTYPE HookFenceSignal(ID3D12Fence* fence, UINT64 value)
	{
		// Each class's entry is written before its slot is patched
		FenceSignal original = nullptr;
		void** const vtable = *reinterpret_cast<void***>(fence);
		for (const auto& c : fenceClasses)
			if (c.vtable.load() == vtable)
				original = c.original.load();
		if (!original)
			return E_FAIL;

		const HRESULT hr = original(fence, value);
		if (inside)
			return hr;

		ComPtr<ID3D12Fence> mirror;
		{
			std::scoped_lock guard(lock);
			if (auto release = Find(fence); release && value > release->value)
			{
				release->value = value;
				mirror = release->ours;
			}
		}
		if (mirror)
		{
			inside = true;
			mirror->Signal(value);
			inside = false;
		}
		return hr;
	}

	// Under the lock: the CPU's Signal of B's class
	void HookFenceClass(ID3D12Fence* fence)
	{
		void** const vtable = *reinterpret_cast<void***>(fence);
		const size_t slot = Slot(D3D12Vtables::FenceMethods, "Signal");
		for (auto& c : fenceClasses)
		{
			if (c.vtable.load() == vtable)
				return;
			if (!c.vtable.load())
			{
				c.original = reinterpret_cast<FenceSignal>(vtable[slot]);
				c.vtable = vtable;
				Patch(vtable, slot, reinterpret_cast<void*>(&HookFenceSignal));
				return;
			}
		}
		Log::Warn("Overlap: too many fence classes, the CPU's signals of fence {} aren't followed",
			static_cast<const void*>(fence));
	}

	// Under the lock: OptiScaler's queue signaled b and right after waited for a at the next value
	void Learn(ID3D12CommandQueue* queue, ID3D12Fence* b, ID3D12Fence* a)
	{
		if (fenceB.Get() == b && fenceA.Get() == a)
			return;
		if (!Find(b))
		{
			ComPtr<ID3D12Device> device;
			ComPtr<ID3D12Fence> ours;
			if (FAILED(queue->GetDevice(IID_PPV_ARGS(&device))) ||
				FAILED(device->CreateFence(0, D3D12_FENCE_FLAG_NONE, IID_PPV_ARGS(&ours))))
			{
				static bool warned = false;
				if (!std::exchange(warned, true))
					Log::Warn("Overlap: no fence of our own, the game waits for every generated frame as before");
				return;
			}
			releases.push_back({ b, ours, 0 });
			HookFenceClass(b);
		}
		fenceA = a;
		fenceB = b;
		Log::Info("Overlap: OptiScaler's queue {} signals fence {} after each pair and then waits for fence {}",
			static_cast<const void*>(queue), static_cast<const void*>(b), static_cast<const void*>(a));
	}

	// Build 40: outside the lock, on the game's thread, before its first submission after a frame's end: waits until
	// A reached value, at most 100 ms. Build 41: value is the frame before, so the game can't have more than the frame
	// it ended queued on the graphics queue ahead of OptiScaler's presents of the generated frames, which share that
	// queue (RADV has one). Where the game doesn't run ahead it never waits: OptiScaler's LatencyFleX 2 (its
	// low_latency/lfx2) times the game's direct queues with timestamp lists around their submissions and sleeps at the
	// game's Reflex sleep, before the frame starts, so that its GPU work begins as the GPU frees up (the person's build
	// 40 log with it: never a whole frame ahead). So the pacing needs no option (the person, 18 dic)
	void Pace(ID3D12Fence* fence, UINT64 value)
	{
		static thread_local HANDLE event = CreateEventW(nullptr, FALSE, FALSE, nullptr);
		LARGE_INTEGER frequencyNow, begin, now;
		QueryPerformanceFrequency(&frequencyNow);
		QueryPerformanceCounter(&begin);
		const auto elapsed = [&]()
			{
				QueryPerformanceCounter(&now);
				return double(now.QuadPart - begin.QuadPart) * 1000.0 / double(frequencyNow.QuadPart);
			};

		const UINT64 completed = fence->GetCompletedValue();
		bool timedOut = false;
		// A wake from an earlier frame's late signal (the event resets by itself) only goes round once more
		while (event && fence->GetCompletedValue() < value)
		{
			const double left = 100.0 - elapsed();
			if (left <= 0.0 || FAILED(fence->SetEventOnCompletion(value, event)))
			{
				timedOut = left <= 0.0;
				break;
			}
			WaitForSingleObject(event, DWORD(left) + 1);
		}
		const double waited = elapsed();

		std::scoped_lock guard(lock);
		auto& stats = paceStats;
		stats.frames++;
		stats.waits += completed < value;
		stats.timeouts += timedOut;
		stats.total += waited;
		stats.most = std::max(stats.most, waited);
		if (active && lines++ < MaxLines)
			Log::Info("Queue probe: {:.3f} ms, the game's queue waited {:.3f} ms on the CPU for fence {} at {}", Ms(),
				waited, static_cast<const void*>(fence), value);
		if (stats.frames >= 600)
		{
			Log::Info("Overlap pacing: over {} frames the game was a whole frame ahead of the GPU in {}, it waited {:.2f} "
				"ms on average (at most {:.2f}){}", stats.frames, stats.waits, stats.total / stats.frames, stats.most,
				stats.timeouts ? std::format(", {} waits cut at 100 ms", stats.timeouts) : "");
			stats = {};
		}
	}

	void STDMETHODCALLTYPE HookExecute(ID3D12CommandQueue* queue, UINT count, ID3D12CommandList* const* lists)
	{
		if (inside)
			return originalExecute(queue, count, lists);

		// Build 40: the game's first submission after the end of its frame
		{
			ComPtr<ID3D12Fence> pace;
			UINT64 paceTo = 0;
			{
				std::scoped_lock guard(lock);
				if (queue == paceQueue && paceFence)
				{
					pace = std::move(paceFence);
					paceTo = paceValue;
				}
			}
			if (pace && Plugin::Overlap() > 0)
				Pace(pace.Get(), paceTo);
		}

		ComPtr<ID3D12Fence> release, doneFence;
		UINT64 value = 0, done = 0;
		bool afterCapture = false;
		uint32_t releasingIndex = 0;
		ComPtr<ID3D12GraphicsCommandList> capture;
		UINT at = 0; // the evaluation list's position in lists, the capture runs right before it
		std::string probed; // build 43: what the probe watches the GPU finish, none for the game's own submissions
		{
			std::scoped_lock guard(lock);
			bool evaluation = false;
			auto releasing = FrameGenerator::Release::None;
			std::string marks;
			for (UINT i = 0; i < count; i++)
				if (const auto it = recorded.find(lists[i]); it != recorded.end())
				{
					evaluation = true;
					// Build 39: the release comes with the list of the generated frame it follows (the 2nd at 6X)
					if (it->second.release != FrameGenerator::Release::None)
					{
						releasing = it->second.release;
						releasingIndex = it->second.index;
					}
					if (it->second.index == 1)
					{
						if (it->second.capture && !capture && captureFence)
						{
							capture = std::move(it->second.capture);
							at = i;
							done = ++captureCount;
							captureSlots[it->second.slot % CaptureSlots].done = done;
							doneFence = captureFence;
						}
					}
					if (active)
						marks += std::format(" [list {} holds evaluation {}]", i, it->second.index);
				}
			if (active && lines < MaxLines)
			{
				Describe(queue);
				lines++;
				Log::Info("Queue probe: {:.3f} ms, thread {}, queue {} executes {} lists{}", Ms(), GetCurrentThreadId(),
					static_cast<const void*>(queue), count, marks);
			}
			if (active && queue != gameQueue)
				probed = std::format("queue {}'s {} lists{}", static_cast<const void*>(queue), count, marks);

			if (evaluation)
				fgQueue = queue;
			lastOps[queue] = {};

			// Build 38 releases right after the capture where the evaluation list runs alone (other lists in the same
			// call might read the game's resources), else after the lists like build 37: what comes after the capture
			// reads only the dll's copies
			if (releasing == FrameGenerator::Release::AfterCapture && !(capture && count == 1))
				releasing = FrameGenerator::Release::AfterFirst;
			if (releasing != FrameGenerator::Release::None && fenceB && pairValue)
				if (auto r = Find(fenceB.Get()); r && pairValue > r->value)
				{
					r->value = pairValue;
					release = r->ours;
					value = pairValue;
					releasedPair = pairValue;
					afterCapture = releasing == FrameGenerator::Release::AfterCapture;
					// Again whenever it moves (the multiplier changed)
					const uint32_t at = afterCapture ? 0 : releasingIndex;
					if (std::exchange(releasedAt, at) != at)
						Log::Info("Overlap: the game's next frame may start after {} (pair {})", at == 0 ?
							std::string("the capture of the real frame") : std::format("XeFG's generated frame {}", at),
							value);
				}
		}

		if (capture)
		{
			ID3D12CommandList* const captureList[] = { capture.Get() };
			inside = true;
			if (at > 0)
				originalExecute(queue, at, lists);
			originalExecute(queue, 1, captureList);
			originalSignal(queue, doneFence.Get(), done);
			if (release && afterCapture)
				originalSignal(queue, release.Get(), value);
			inside = false;
			originalExecute(queue, count - at, lists + at);
		}
		else
			originalExecute(queue, count, lists);

		if (release && !afterCapture)
		{
			inside = true;
			originalSignal(queue, release.Get(), value);
			inside = false;
		}

		// Build 43
		if (active)
		{
			std::scoped_lock guard(lock);
			if (doneFence)
				Watch(doneFence.Get(), done, std::format("the capture of the real frame (our list {})", done));
			if (release)
				Watch(release.Get(), value, std::format("our release of the game's next frame (pair {})", value));
			if (!probed.empty())
				Track(queue, std::move(probed));
		}
	}

	HRESULT STDMETHODCALLTYPE HookSignal(ID3D12CommandQueue* queue, ID3D12Fence* fence, UINT64 value)
	{
		if (inside)
			return originalSignal(queue, fence, value);

		ComPtr<ID3D12Fence> mirror;
		{
			std::scoped_lock guard(lock);
			LogFence("signals", queue, fence, value);
			if (active)
				Watch(fence, value, std::format("queue {}'s signal of fence {} at {}", static_cast<const void*>(queue),
					static_cast<const void*>(fence), value));
			if (auto release = Find(fence); release && value > release->value)
			{
				release->value = value;
				mirror = release->ours;
			}
			lastOps[queue] = { fence, value, true };
		}

		const HRESULT hr = originalSignal(queue, fence, value);
		if (mirror)
		{
			inside = true;
			originalSignal(queue, mirror.Get(), value);
			inside = false;
		}
		return hr;
	}

	HRESULT STDMETHODCALLTYPE HookWait(ID3D12CommandQueue* queue, ID3D12Fence* fence, UINT64 value)
	{
		if (inside)
			return originalWait(queue, fence, value);

		ComPtr<ID3D12Fence> instead;
		{
			std::scoped_lock guard(lock);
			LogFence("waits for", queue, fence, value);
			Op& last = lastOps[queue];
			if (queue == fgQueue)
			{
				if (last.signal && last.fence && last.fence != fence && value == last.value + 1)
					Learn(queue, last.fence, fence);
				if (fenceA && fence == fenceA.Get())
					pairValue = value;
			}
			else if (fenceB && fence == fenceB.Get() && last.signal && last.fence == fenceA.Get() && last.value == value)
			{
				gameQueue = queue;
				if (auto release = Plugin::Overlap() > 0 ? Find(fence) : nullptr)
				{
					instead = release->ours;
					// Build 40: the game's next submission waits on the CPU for the frame before this (HookExecute)
					// Only while pairs release it (not at 2X after the 1st generated frame, nothing to overlap there).
					// The last release may be a few frames back where the game runs ahead
					paceQueue = queue;
					paceFence = releasedPair && releasedPair + 4 >= value && value > 1 ? fenceA : nullptr;
					paceValue = value - 1;
					if (substituted++ == 0)
						Log::Info("Overlap: the game's queue {} waits for the generated frame (or the capture) that "
							"releases it instead of the pair's last", static_cast<const void*>(queue));
				}
			}
			last = { fence, value, false };
		}
		return originalWait(queue, instead ? instead.Get() : fence, value);
	}

	// Once: the hooks on the device's command queue class (for good: the dll stays loaded), the Vulkan queue families,
	// and a direct and a compute queue of our own with their Vulkan queues
	void Install(ID3D12Device* device)
	{
		static bool tried = false;
		if (std::exchange(tried, true))
			return;
		if (D3D12OnVk::IsDevice(device))
		{
			Log::Info("Queue hooks: XeFG's device is the dll's own over Vulkan here, its queues aren't the game's");
			return;
		}

		device->QueryInterface(IID_PPV_ARGS(&interop));
		D3D12_COMMAND_QUEUE_DESC desc{ D3D12_COMMAND_LIST_TYPE_DIRECT };
		ComPtr<ID3D12CommandQueue> direct, compute;
		if (FAILED(device->CreateCommandQueue(&desc, IID_PPV_ARGS(&direct))))
		{
			Log::Warn("Queue hooks: no command queue of our own, nothing hooked");
			return;
		}
		desc.Type = D3D12_COMMAND_LIST_TYPE_COMPUTE;
		device->CreateCommandQueue(&desc, IID_PPV_ARGS(&compute));

		if (interop)
		{
			VkInstance instance = VK_NULL_HANDLE;
			VkPhysicalDevice physical = VK_NULL_HANDLE;
			VkDevice vkDevice = VK_NULL_HANDLE;
			const auto getInstanceProcAddr = Vkd3dGetInstanceProcAddr();
			const auto families = getInstanceProcAddr && SUCCEEDED(interop->GetVulkanHandles(&instance, &physical, &vkDevice)) ?
				reinterpret_cast<PFN_vkGetPhysicalDeviceQueueFamilyProperties>(
					getInstanceProcAddr(instance, "vkGetPhysicalDeviceQueueFamilyProperties")) : nullptr;
			uint32_t count = 0;
			if (families)
				families(physical, &count, nullptr);
			std::vector<VkQueueFamilyProperties> properties(count);
			if (count)
				families(physical, &count, properties.data());
			for (uint32_t i = 0; i < count; i++)
			{
				const auto f = properties[i].queueFlags;
				Log::Info("Queue hooks: Vulkan queue family {}: {} queues,{}{}{}", i, properties[i].queueCount,
					(f & VK_QUEUE_GRAPHICS_BIT) ? " graphics" : "", (f & VK_QUEUE_COMPUTE_BIT) ? " compute" : "",
					(f & VK_QUEUE_TRANSFER_BIT) ? " transfer" : "");
			}
			for (auto [queue, name] : { std::pair{ direct.Get(), "direct" }, std::pair{ compute.Get(), "compute" } })
			{
				VkQueue vkQueue = VK_NULL_HANDLE;
				UINT32 family = UINT32_MAX;
				if (queue)
					interop->GetVulkanQueueInfo(queue, &vkQueue, &family);
				Log::Info("Queue hooks: a {} queue of our own gets Vulkan queue {} of family {}", name,
					static_cast<const void*>(vkQueue), family);
			}
		}

		// The class's vtable, shared by all of the device's queues
		auto vtable = *reinterpret_cast<void***>(direct.Get());
		const size_t execute = Slot(D3D12Vtables::CommandQueueMethods, "ExecuteCommandLists"),
			signal = Slot(D3D12Vtables::CommandQueueMethods, "Signal"),
			wait = Slot(D3D12Vtables::CommandQueueMethods, "Wait");
		originalExecute = reinterpret_cast<Execute>(vtable[execute]);
		originalSignal = reinterpret_cast<Fence>(vtable[signal]);
		originalWait = reinterpret_cast<Fence>(vtable[wait]);
		HMODULE self = nullptr;
		GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_PIN,
			reinterpret_cast<LPCWSTR>(&HookExecute), &self);
		Patch(vtable, execute, reinterpret_cast<void*>(&HookExecute));
		Patch(vtable, signal, reinterpret_cast<void*>(&HookSignal));
		Patch(vtable, wait, reinterpret_cast<void*>(&HookWait));
		installed = true;
		Log::Info("Queue hooks: hooked the command queues' ExecuteCommandLists, Signal and Wait");
	}

	// Each evaluation, before anything else: installs the hooks the first time the probe or the overlap wants them,
	// starts a probe the button asked for at a pair's first frame and ends it after the frames asked for, and notes
	// the list the evaluation records into
	void OnEvaluate(ID3D12GraphicsCommandList* list, ID3D12Device* device, NGXParameter& params)
	{
		const uint32_t index = params.GetOr<uint32_t>("DLSSG.MultiFrameIndex", 1);
		const uint32_t count = params.GetOr<uint32_t>("DLSSG.MultiFrameCount", 1);
		if (index <= 1)
		{
			const int32_t asked = Plugin::options.queueProbe.exchange(0);
			if (asked > 0 || Plugin::Overlap() > 0)
				Install(device);

			std::scoped_lock guard(lock);
			if (asked > 0 && !active)
			{
				QueryPerformanceFrequency(&frequency);
				QueryPerformanceCounter(&start);
				framesLeft = asked;
				lines = 0;
				described.clear();
				active = installed.load();
				Log::Info("Queue probe: start, {} real frames", asked);
			}
			else if (active && --framesLeft <= 0)
			{
				active = false;
				Log::Info("Queue probe: end ({} lines)", lines.load());
			}

			// Once, where OptiScaler doesn't evaluate on a queue of its own behind the fences above
			if (Plugin::Overlap() > 0 && installed && !fenceB && pairsUnmatched++ == 60)
				Log::Warn("Overlap: OptiScaler's frame generation fences weren't found, the option does nothing here");
		}
		if (!installed)
			return;

		const auto unwrapped = WithoutReShade(list);
		std::scoped_lock guard(lock);
		if (recorded.size() > 64)
			recorded.clear();
		recorded[list] = Recorded{ index };
		recorded[unwrapped.Get()] = Recorded{ index };
		if (active && lines < MaxLines)
		{
			lines++;
			Log::Info("Queue probe: {:.3f} ms, thread {}, evaluation {} of {} records into list {} ({}){}", Ms(),
				GetCurrentThreadId(), index, count, static_cast<const void*>(list), TypeName(list->GetType()),
				unwrapped.Get() != list ? std::format(", behind ReShade's {}", static_cast<const void*>(unwrapped.Get())) : "");
		}
	}

	// Build 38, before a pair's first evaluation: one of the dll's capture lists, reset, of the type of OptiScaler's
	// list, once the hooks know OptiScaler's queue and fences. None where it can't be had (the evaluation then
	// records its capture into OptiScaler's list as before)
	ID3D12GraphicsCommandList* BeginCapture(ID3D12Device* device, D3D12_COMMAND_LIST_TYPE type, uint32_t& slot)
	{
		if (Plugin::Overlap() != 2 || !installed || captureFailed)
			return nullptr;
		UINT64 wait = 0;
		ComPtr<ID3D12Fence> fence;
		{
			// Under the lock: the hooks read the fence and the slots
			std::scoped_lock guard(lock);
			if (!fgQueue || !fenceB)
				return nullptr;
			if (captureDevice != device || captureType != type)
			{
				// Captures still waiting in recorded are dropped, their lists go with the old slots
				for (auto& [key, entry] : recorded)
					entry.capture.Reset();
				for (auto& captureSlot : captureSlots)
					captureSlot = {};
				captureFence.Reset();
				captureDevice = nullptr;

				bool created = SUCCEEDED(device->CreateFence(0, D3D12_FENCE_FLAG_NONE, IID_PPV_ARGS(&captureFence)));
				if (created && !captureEvent)
					captureEvent = CreateEventW(nullptr, FALSE, FALSE, nullptr);
				for (auto& captureSlot : captureSlots)
					created = created && captureEvent &&
						SUCCEEDED(device->CreateCommandAllocator(type, IID_PPV_ARGS(&captureSlot.allocator))) &&
						SUCCEEDED(device->CreateCommandList(0, type, captureSlot.allocator.Get(), nullptr,
							IID_PPV_ARGS(&captureSlot.list))) &&
						SUCCEEDED(captureSlot.list->Close());
				if (!created)
				{
					captureFailed = true;
					captureFence.Reset();
					Log::Warn("Overlap: no command lists of our own for the capture, the game waits for the first "
						"generated frame instead");
					return nullptr;
				}
				captureDevice = device;
				captureType = type;
				Log::Info("Overlap: the capture of each real frame runs in a command list of its own");
			}
			wait = captureSlots[nextCapture].done;
			fence = captureFence;
		}

		auto& captureSlot = captureSlots[nextCapture];
		if (wait && fence->GetCompletedValue() < wait)
		{
			fence->SetEventOnCompletion(wait, captureEvent);
			WaitForSingleObject(captureEvent, 100);
			if (fence->GetCompletedValue() < wait)
			{
				static bool warned = false;
				if (!std::exchange(warned, true))
					Log::Warn("Overlap: a capture list of 4 real frames ago is still running, this frame captures as "
						"before");
				return nullptr;
			}
		}
		if (FAILED(captureSlot.allocator->Reset()) || FAILED(captureSlot.list->Reset(captureSlot.allocator.Get(), nullptr)))
			return nullptr;
		slot = nextCapture;
		nextCapture = (nextCapture + 1) % CaptureSlots;
		return captureSlot.list.Get();
	}

	// After each evaluation, whichever way it ended: from where on a pair's first one released the game's next frame,
	// and the capture list it recorded into (closed), which then runs right before OptiScaler's list
	void OnEvaluated(ID3D12GraphicsCommandList* list, uint32_t index, FrameGenerator::Release release,
		ID3D12GraphicsCommandList* capture, uint32_t slot)
	{
		if (!installed)
			return;
		const auto unwrapped = WithoutReShade(list);
		std::scoped_lock guard(lock);
		for (const void* key : { static_cast<const void*>(list), static_cast<const void*>(unwrapped.Get()) })
			if (const auto it = recorded.find(key); it != recorded.end())
				it->second.release = release;
		if (capture && index <= 1)
		{
			auto& entry = recorded[unwrapped.Get()];
			entry.index = index;
			entry.capture = capture;
			entry.slot = slot;
		}
	}
} // namespace QueueHooks

NGX_EXPORT NGXResult NVSDK_NGX_D3D12_EvaluateFeature(ID3D12GraphicsCommandList* cmdList, const NGXHandle* handle,
	NGXParameter* params, void*)
{
	if (!cmdList || !handle || !params)
		return NGX_FAIL_INVALID_PARAMETER;

	DeferredDestroy::Collect();

	// The handle is ours, const only in NGX's signature
	auto feature = const_cast<FeatureHandle*>(static_cast<const FeatureHandle*>(handle));
	QueueHooks::OnEvaluate(cmdList, feature->device.Get(), *params); // builds 36 to 38
	const uint32_t index = params->GetOr<uint32_t>("DLSSG.MultiFrameIndex", 1);

	// Build 38: a pair's first evaluation records the capture of the real frame into a command list of the dll's,
	// which the hooks run right before OptiScaler's, so that the game's next frame can start after it
	uint32_t captureSlot = 0;
	// Build 39: up to 4X, beyond it the game's next frame would run beside more than FrameGenerator::OverlapFrames
	// generated frames, the release moves to a later generated frame instead
	ID3D12GraphicsCommandList* const capture =
		index <= 1 && params->GetOr<uint32_t>("DLSSG.MultiFrameCount", 1) <= FrameGenerator::OverlapFrames ?
		QueueHooks::BeginCapture(feature->device.Get(), cmdList->GetType(), captureSlot) : nullptr;

	// Builds 37 and 38: from where on the evaluation released the game's next frame, read once it is recorded, and the
	// capture list closed, whichever way out
	struct Evaluated
	{
		ID3D12GraphicsCommandList* list;
		const FeatureHandle* feature;
		uint32_t index;
		ID3D12GraphicsCommandList* capture;
		uint32_t slot;
		bool captureUsed = false;
		~Evaluated()
		{
			const bool closed = capture && SUCCEEDED(capture->Close());
			auto release = feature->generator ? feature->generator->Releases(index) : FrameGenerator::Release::None;
			if (release == FrameGenerator::Release::AfterCapture && !(closed && captureUsed))
				release = FrameGenerator::Release::None;
			QueueHooks::OnEvaluated(list, index, release, closed && captureUsed ? capture : nullptr, slot);
		}
	} evaluated{ cmdList, feature, index, capture, captureSlot };

	// A feature moves between vkd3d-proton's D3D12 and its Vulkan device with a new generator at the next pair's
	// first frame: for the tab's switch, and when the Vulkan device's matrices turn out not to be the kernels'
	if (const bool wanted = feature->interop && OnVkd3dVulkan(*feature);
		wanted != feature->onVulkan && params->GetOr<uint32_t>("DLSSG.MultiFrameIndex", 1) <= 1)
	{
		Log::Info("vkd3d-proton: XeFG moves to its {}", wanted ? "Vulkan device" : "D3D12");
		DeferredDestroy::Add(std::move(feature->generator));
		feature->generator = std::make_shared<FrameGenerator>(wanted ? vulkanDevice.Get() : feature->device.Get());
		feature->onVulkan = wanted;
	}

	if (!feature->onVulkan)
	{
		evaluated.captureUsed = capture != nullptr;
		return feature->generator->Evaluate(cmdList, *params, capture);
	}

	// vkd3d-proton hands out the Vulkan command buffer its list records into, and takes its own state for lost
	if (!vulkanDevice)
		return NGX_FAIL_INVALID_PARAMETER;

	const auto vkd3dList = WithoutReShade(cmdList);
	VkCommandBuffer commandBuffer = VK_NULL_HANDLE;
	if (HRESULT hr = feature->interop->BeginVkCommandBufferInterop(vkd3dList.Get(), &commandBuffer);
		FAILED(hr) || !commandBuffer)
	{
		// Another mod's proxy of the command list: D3D12 takes those, so the feature stays there
		Log::Warn("vkd3d-proton: no Vulkan command buffer for the command list ({:X}), XeFG runs on its D3D12",
			(uint32_t)hr);
		Plugin::vkd3dVulkanAvailable = false;
		DeferredDestroy::Add(std::move(feature->generator));
		feature->generator = std::make_shared<FrameGenerator>(feature->device.Get());
		feature->interop.Reset();
		feature->onVulkan = false;
		evaluated.captureUsed = capture != nullptr;
		return feature->generator->Evaluate(cmdList, *params, capture);
	}

	// Build 38: the capture list's command buffer is wrapped first, so that OptiScaler's is the one XeFG's own lists
	// record into (D3D12OnVk's current). The FrameGenerator gives the capture's borrowed images back at its end
	VkCommandBuffer captureBuffer = VK_NULL_HANDLE;
	ComPtr<ID3D12GraphicsCommandList> wrappedCapture;
	if (capture && SUCCEEDED(feature->interop->BeginVkCommandBufferInterop(capture, &captureBuffer)) && captureBuffer)
		wrappedCapture.Attach(D3D12OnVk::WrapCommandBuffer(vulkanDevice.Get(), captureBuffer));

	ComPtr<ID3D12GraphicsCommandList> wrapped;
	wrapped.Attach(D3D12OnVk::WrapCommandBuffer(vulkanDevice.Get(), commandBuffer));

	Vkd3dParameters vkd3dParams(*params, vulkanDevice.Get(), feature->interop.Get());
	evaluated.captureUsed = wrappedCapture != nullptr;
	const NGXResult result = feature->generator->Evaluate(wrapped.Get(), vkd3dParams, wrappedCapture.Get());
	D3D12OnVk::RestoreLayouts(wrapped.Get());
	if (captureBuffer)
		feature->interop->EndVkCommandBufferInterop(capture);
	feature->interop->EndVkCommandBufferInterop(vkd3dList.Get());
	return result;
}

static NGXResult GetCurrentSettingsCallback(NGXHandle* handle, NGXParameter* params)
{
	if (!handle || !params)
		return NGX_FAIL_INVALID_PARAMETER;

	params->Set("DLSSG.MustCallEval", 1);
	params->Set("DLSSG.BurstCaptureRunning", 0);

	return NGX_SUCCESS;
}

static NGXResult EstimateVRAMCallback(uint32_t, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t,
	uint32_t, size_t* estimatedSize)
{
	// A guess, same as dlssg-to-fsr3
	if (estimatedSize)
		*estimatedSize = 300 * 1024 * 1024;

	return NGX_SUCCESS;
}

NGX_EXPORT NGXResult NVSDK_NGX_D3D12_PopulateParameters_Impl(NGXParameter* params)
{
	if (!params)
		return NGX_FAIL_INVALID_PARAMETER;

	params->Set("DLSSG.GetCurrentSettingsCallback", reinterpret_cast<void*>(&GetCurrentSettingsCallback));
	params->Set("DLSSG.EstimateVRAMCallback", reinterpret_cast<void*>(&EstimateVRAMCallback));
	params->Set("DLSSG.MultiFrameCountMax", (int)FrameGenerator::MaxFrames);
	// Asked before Init too (OptiScaler does when it loads this dll), XeFG is searched for once
	params->Set("FrameInterpolation.SupportsInterpolationTime", XeFG::Load() && XeFG::SupportsTime() ? 1 : 0);

	return NGX_SUCCESS;
}

// Vulkan, the same exports as OptiScaler calls them. Images become D3D12OnVk resources
class VulkanParameters : public WrappedParameters
{
public:
	VulkanParameters(NGXParameter& params, ID3D12Device* device) : WrappedParameters(params), device(device) {}

	NGXResult Get(const char* name, ID3D12Resource** value) const override
	{
		void* pointer = nullptr;
		if (params.Get(name, &pointer) != NGX_SUCCESS || !pointer)
			return NGX_FAIL;

		auto resource = static_cast<const NGXResourceVK*>(pointer);
		if (resource->Type != NGX_RESOURCE_VK_TYPE_IMAGE_VIEW)
			return NGX_FAIL;

		auto& info = resource->Resource.ImageViewInfo;
		ComPtr<ID3D12Resource> wrapped;
		wrapped.Attach(D3D12OnVk::WrapImage(device, info.Image, info.Format, info.Width, info.Height, resource->ReadWrite));
		if (!wrapped)
			return NGX_FAIL;

		*value = wrapped.Get();
		resources.push_back(std::move(wrapped));
		return NGX_SUCCESS;
	}

private:
	ID3D12Device* device;
	mutable std::vector<ComPtr<ID3D12Resource>> resources;
};

static NGXResult VulkanInit(VkInstance instance, VkPhysicalDevice physicalDevice, VkDevice device,
	PFN_vkGetInstanceProcAddr getInstanceProcAddr, PFN_vkGetDeviceProcAddr getDeviceProcAddr)
{
	if (!getInstanceProcAddr)
	{
		getInstanceProcAddr = reinterpret_cast<PFN_vkGetInstanceProcAddr>(
			GetProcAddress(LoadLibraryW(L"vulkan-1.dll"), "vkGetInstanceProcAddr"));
	}

	vulkanInfo = { getInstanceProcAddr, getDeviceProcAddr, instance, physicalDevice, device };
	return Init();
}

NGX_EXPORT NGXResult NVSDK_NGX_VULKAN_Init(unsigned long long, const wchar_t*, VkInstance instance,
	VkPhysicalDevice physicalDevice, VkDevice device, PFN_vkGetInstanceProcAddr getInstanceProcAddr,
	PFN_vkGetDeviceProcAddr getDeviceProcAddr, const void*, uint32_t)
{
	return VulkanInit(instance, physicalDevice, device, getInstanceProcAddr, getDeviceProcAddr);
}

NGX_EXPORT NGXResult NVSDK_NGX_VULKAN_Init_Ext(unsigned long long, const wchar_t*, VkInstance instance,
	VkPhysicalDevice physicalDevice, VkDevice device, uint32_t, const void*)
{
	return VulkanInit(instance, physicalDevice, device, nullptr, nullptr);
}

NGX_EXPORT NGXResult NVSDK_NGX_VULKAN_Init_Ext2(unsigned long long, const wchar_t*, VkInstance instance,
	VkPhysicalDevice physicalDevice, VkDevice device, PFN_vkGetInstanceProcAddr getInstanceProcAddr,
	PFN_vkGetDeviceProcAddr getDeviceProcAddr, uint32_t, const void*)
{
	return VulkanInit(instance, physicalDevice, device, getInstanceProcAddr, getDeviceProcAddr);
}

NGX_EXPORT NGXResult NVSDK_NGX_VULKAN_Shutdown()
{
	DeferredDestroy::Collect(true);
	ReleaseVulkanDevice();
	return NGX_SUCCESS;
}

NGX_EXPORT NGXResult NVSDK_NGX_VULKAN_Shutdown1(VkDevice) { return NVSDK_NGX_VULKAN_Shutdown(); }

NGX_EXPORT NGXResult NVSDK_NGX_VULKAN_GetScratchBufferSize(uint32_t feature, const NGXParameter* params, size_t* size)
{
	return NVSDK_NGX_D3D12_GetScratchBufferSize(feature, params, size);
}

NGX_EXPORT NGXResult NVSDK_NGX_VULKAN_GetFeatureRequirements(VkInstance, VkPhysicalDevice, const void* info,
	NGXFeatureRequirement* requirement)
{
	return NVSDK_NGX_D3D12_GetFeatureRequirements(nullptr, info, requirement);
}

NGX_EXPORT NGXResult NVSDK_NGX_VULKAN_CreateFeature1(VkDevice, VkCommandBuffer cmdBuffer, uint32_t feature,
	NGXParameter* params, NGXHandle** handle)
{
	if (!cmdBuffer || !params || !handle)
		return NGX_FAIL_INVALID_PARAMETER;

	if (feature != NGX_FEATURE_FRAME_GENERATION || Init() != NGX_SUCCESS || !vulkanInfo.device)
		return NGX_FAIL_FEATURE_NOT_SUPPORTED;

	if (!vulkanDevice)
		vulkanDevice.Attach(D3D12OnVk::CreateDevice(vulkanInfo));

	if (!vulkanDevice)
		return NGX_FAIL_PLATFORM_ERROR;

	return CreateFrameGenerator(vulkanDevice.Get(), handle);
}

NGX_EXPORT NGXResult NVSDK_NGX_VULKAN_CreateFeature(VkCommandBuffer cmdBuffer, uint32_t feature, NGXParameter* params,
	NGXHandle** handle)
{
	return NVSDK_NGX_VULKAN_CreateFeature1(vulkanInfo.device, cmdBuffer, feature, params, handle);
}

NGX_EXPORT NGXResult NVSDK_NGX_VULKAN_ReleaseFeature(NGXHandle* handle) { return NVSDK_NGX_D3D12_ReleaseFeature(handle); }

NGX_EXPORT NGXResult NVSDK_NGX_VULKAN_EvaluateFeature(VkCommandBuffer cmdBuffer, const NGXHandle* handle,
	NGXParameter* params, void*)
{
	if (!cmdBuffer || !handle || !params || !vulkanDevice)
		return NGX_FAIL_INVALID_PARAMETER;

	DeferredDestroy::Collect();

	ComPtr<ID3D12GraphicsCommandList> cmdList;
	cmdList.Attach(D3D12OnVk::WrapCommandBuffer(vulkanDevice.Get(), cmdBuffer));

	VulkanParameters vulkanParams(*params, vulkanDevice.Get());
	return static_cast<const FeatureHandle*>(handle)->generator->Evaluate(cmdList.Get(), vulkanParams);
}

NGX_EXPORT NGXResult NVSDK_NGX_VULKAN_PopulateParameters_Impl(NGXParameter* params)
{
	return NVSDK_NGX_D3D12_PopulateParameters_Impl(params);
}
