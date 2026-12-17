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


// Delta FG build 36 (Claude): the async compute probe, the Debug tab's "Log queues" button (Plugin::Options::queueProbe).
// For the next real frames it logs which D3D12 queue runs the command lists OptiScaler hands to XeFG and of what type,
// every queue's submissions, signals and waits around them (with the Vulkan queue and family vkd3d-proton gives each),
// the Vulkan device's queue families, and the Vulkan queue a compute queue of our own would get. It changes nothing:
// the hooks only log and call the originals. Whether XeFG could run on a compute queue beside the game's next frame
// depends on what this shows
namespace QueueProbe
{
	using Execute = void(STDMETHODCALLTYPE*)(ID3D12CommandQueue*, UINT, ID3D12CommandList* const*);
	using Fence = HRESULT(STDMETHODCALLTYPE*)(ID3D12CommandQueue*, ID3D12Fence*, UINT64);
	Execute originalExecute = nullptr;
	Fence originalSignal = nullptr, originalWait = nullptr;

	std::mutex lock;
	std::atomic_bool active = false;
	int32_t framesLeft = 0;
	uint32_t lines = 0;
	constexpr uint32_t MaxLines = 400;
	LARGE_INTEGER start{}, frequency{};
	ComPtr<ID3D12DXVKInteropDevice> interop;
	std::map<const void*, uint32_t> evaluations; // OptiScaler's lists of the logged evaluations -> the frame index
	std::set<ID3D12CommandQueue*> described;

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

	// Under the lock, while active: a queue's type, priority and Vulkan queue, once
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

	void STDMETHODCALLTYPE HookExecute(ID3D12CommandQueue* queue, UINT count, ID3D12CommandList* const* lists)
	{
		if (active.load(std::memory_order_relaxed))
		{
			std::scoped_lock guard(lock);
			if (active && lines < MaxLines)
			{
				Describe(queue);
				std::string marks;
				for (UINT i = 0; i < count; i++)
					if (const auto it = evaluations.find(lists[i]); it != evaluations.end())
						marks += std::format(" [list {} holds evaluation {}]", i, it->second);
				lines++;
				Log::Info("Queue probe: {:.3f} ms, thread {}, queue {} executes {} lists{}", Ms(), GetCurrentThreadId(),
					static_cast<const void*>(queue), count, marks);
			}
		}
		originalExecute(queue, count, lists);
	}

	void LogFence(const char* what, ID3D12CommandQueue* queue, ID3D12Fence* fence, UINT64 value)
	{
		if (!active.load(std::memory_order_relaxed))
			return;
		std::scoped_lock guard(lock);
		if (!active || lines >= MaxLines)
			return;
		Describe(queue);
		lines++;
		Log::Info("Queue probe: {:.3f} ms, thread {}, queue {} {} fence {} at {}", Ms(), GetCurrentThreadId(),
			static_cast<const void*>(queue), what, static_cast<const void*>(fence), value);
	}

	HRESULT STDMETHODCALLTYPE HookSignal(ID3D12CommandQueue* queue, ID3D12Fence* fence, UINT64 value)
	{
		LogFence("signals", queue, fence, value);
		return originalSignal(queue, fence, value);
	}

	HRESULT STDMETHODCALLTYPE HookWait(ID3D12CommandQueue* queue, ID3D12Fence* fence, UINT64 value)
	{
		LogFence("waits for", queue, fence, value);
		return originalWait(queue, fence, value);
	}

	// Once: the hooks on the device's command queue class (for good: the dll stays loaded), the Vulkan queue families,
	// and a direct and a compute queue of our own with their Vulkan queues
	void Install(ID3D12Device* device)
	{
		static bool installed = false;
		if (std::exchange(installed, true))
			return;
		if (D3D12OnVk::IsDevice(device))
		{
			Log::Info("Queue probe: XeFG's device is the dll's own over Vulkan here, its queues aren't the game's");
			return;
		}

		device->QueryInterface(IID_PPV_ARGS(&interop));
		D3D12_COMMAND_QUEUE_DESC desc{ D3D12_COMMAND_LIST_TYPE_DIRECT };
		ComPtr<ID3D12CommandQueue> direct, compute;
		if (FAILED(device->CreateCommandQueue(&desc, IID_PPV_ARGS(&direct))))
		{
			Log::Warn("Queue probe: no command queue of our own, nothing hooked");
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
				Log::Info("Queue probe: Vulkan queue family {}: {} queues,{}{}{}", i, properties[i].queueCount,
					(f & VK_QUEUE_GRAPHICS_BIT) ? " graphics" : "", (f & VK_QUEUE_COMPUTE_BIT) ? " compute" : "",
					(f & VK_QUEUE_TRANSFER_BIT) ? " transfer" : "");
			}
			for (auto [queue, name] : { std::pair{ direct.Get(), "direct" }, std::pair{ compute.Get(), "compute" } })
			{
				VkQueue vkQueue = VK_NULL_HANDLE;
				UINT32 family = UINT32_MAX;
				if (queue)
					interop->GetVulkanQueueInfo(queue, &vkQueue, &family);
				Log::Info("Queue probe: a {} queue of our own gets Vulkan queue {} of family {}", name,
					static_cast<const void*>(vkQueue), family);
			}
		}
		else
			Log::Info("Queue probe: not vkd3d-proton (no interop interface), no Vulkan queues");

		// The class's vtable, shared by all of the device's queues
		auto vtable = *reinterpret_cast<void***>(direct.Get());
		const auto slot = [](std::string_view name)
			{
				size_t i = 0;
				while (D3D12Vtables::CommandQueueMethods[i] != name)
					i++;
				return i;
			};
		const size_t execute = slot("ExecuteCommandLists"), signal = slot("Signal"), wait = slot("Wait");
		originalExecute = reinterpret_cast<Execute>(vtable[execute]);
		originalSignal = reinterpret_cast<Fence>(vtable[signal]);
		originalWait = reinterpret_cast<Fence>(vtable[wait]);
		HMODULE self = nullptr;
		GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_PIN,
			reinterpret_cast<LPCWSTR>(&HookExecute), &self);
		for (auto [i, hook] : { std::pair{ execute, reinterpret_cast<void*>(&HookExecute) },
			std::pair{ signal, reinterpret_cast<void*>(&HookSignal) }, std::pair{ wait, reinterpret_cast<void*>(&HookWait) } })
		{
			DWORD protection;
			VirtualProtect(&vtable[i], sizeof(void*), PAGE_READWRITE, &protection);
			vtable[i] = hook;
			VirtualProtect(&vtable[i], sizeof(void*), protection, &protection);
		}
		Log::Info("Queue probe: hooked the command queues' ExecuteCommandLists, Signal and Wait (log only)");
	}

	// Each evaluation, before anything else: starts a probe the button asked for at a pair's first frame, logs this
	// evaluation's list, ends after the frames asked for
	void OnEvaluate(ID3D12GraphicsCommandList* list, ID3D12Device* device, NGXParameter& params)
	{
		const uint32_t index = params.GetOr<uint32_t>("DLSSG.MultiFrameIndex", 1);
		const uint32_t count = params.GetOr<uint32_t>("DLSSG.MultiFrameCount", 1);
		if (index <= 1)
		{
			if (const int32_t asked = Plugin::options.queueProbe.exchange(0); asked > 0 && !active)
			{
				Install(device);
				std::scoped_lock guard(lock);
				QueryPerformanceFrequency(&frequency);
				QueryPerformanceCounter(&start);
				framesLeft = asked;
				lines = 0;
				evaluations.clear();
				described.clear();
				active = originalExecute != nullptr;
				Log::Info("Queue probe: start, {} real frames", asked);
			}
			else if (active)
			{
				std::scoped_lock guard(lock);
				if (--framesLeft <= 0)
				{
					active = false;
					Log::Info("Queue probe: end ({} lines)", lines);
				}
			}
		}
		if (!active)
			return;

		std::scoped_lock guard(lock);
		const auto unwrapped = WithoutReShade(list);
		evaluations[list] = index;
		evaluations[unwrapped.Get()] = index;
		lines++;
		Log::Info("Queue probe: {:.3f} ms, thread {}, evaluation {} of {} records into list {} ({}){}", Ms(),
			GetCurrentThreadId(), index, count, static_cast<const void*>(list), TypeName(list->GetType()),
			unwrapped.Get() != list ? std::format(", behind ReShade's {}", static_cast<const void*>(unwrapped.Get())) : "");
	}
} // namespace QueueProbe

NGX_EXPORT NGXResult NVSDK_NGX_D3D12_EvaluateFeature(ID3D12GraphicsCommandList* cmdList, const NGXHandle* handle,
	NGXParameter* params, void*)
{
	if (!cmdList || !handle || !params)
		return NGX_FAIL_INVALID_PARAMETER;

	DeferredDestroy::Collect();

	// The handle is ours, const only in NGX's signature
	auto feature = const_cast<FeatureHandle*>(static_cast<const FeatureHandle*>(handle));
	QueueProbe::OnEvaluate(cmdList, feature->device.Get(), *params); // build 36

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
		return feature->generator->Evaluate(cmdList, *params);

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
		return feature->generator->Evaluate(cmdList, *params);
	}

	ComPtr<ID3D12GraphicsCommandList> wrapped;
	wrapped.Attach(D3D12OnVk::WrapCommandBuffer(vulkanDevice.Get(), commandBuffer));

	Vkd3dParameters vkd3dParams(*params, vulkanDevice.Get(), feature->interop.Get());
	const NGXResult result = feature->generator->Evaluate(wrapped.Get(), vkd3dParams);
	D3D12OnVk::RestoreLayouts(wrapped.Get());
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
