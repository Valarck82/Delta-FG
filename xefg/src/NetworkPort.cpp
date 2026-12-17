#include "NetworkPort.h"
#include "D3D12OnVk.h"
#include "D3D12Vtables.h"
#include "Log.h"
#include "Plugin.h"
#include "Util.h"
#include "shaders/PortCoarse.h"
#include "shaders/PortCoop.h"
#include "shaders/PortCoopRdna3.h"
#include "shaders/PortConvAgs.h"
#include "shaders/PortConvLinAlg.h"
#include "shaders/PortConvLinAlgK32.h"
#include "shaders/PortConvLinAlgK32Rtx50.h"
#include "shaders/PortConvRdna3.h"
#include "shaders/PortDot.h"
#include "shaders/PortDotDxil.h"
#include "shaders/PortRefine.h"
#include "shaders/PortRefineDot.h"
#include "shaders/PortRefineLinAlg.h"
#include "shaders/PortRefineRdna3.h"
#include "shaders/PortUNetAgs.h"
#include "shaders/PortUNetLinAlg.h"
#include "shaders/PortUNetLinAlgK32.h"
#include "shaders/PortUNetLinAlgK32Rtx50.h"
#include "shaders/PortUNetRdna3.h"
#ifdef WMMA_EMULATION
#include "shaders/PortConvLinAlgK32Emu.h"
#include "shaders/PortConvLinAlgK32EmuRtx50.h"
#include "shaders/PortUNetLinAlgK32EmuRtx50.h"
#include "shaders/PortLinAlgK32Emu.h"
#include "shaders/PortUNetLinAlgK32Emu.h"
#include "shaders/PortCoopRdna3Emu.h"
#include "shaders/PortConvRdna3Emu.h"
#include "shaders/PortRefineRdna3Emu.h"
#include "shaders/PortUNetRdna3Emu.h"
#endif
#include "shaders/PortUNetUp.h"
#include "shaders/XeFGFlowUp.h"
#include "shaders/XeFGSplatPadded.h"
// Delta FG
#include "DeltaUNetScale.h"
#include "DeltaWatch.h"

#include <Windows.h>
#include <wrl/client.h>

#include <algorithm>
#include <array>
#include <atomic>
#include <chrono>
#include <condition_variable>
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <filesystem>
#include <fstream>
#include <format>
#include <initializer_list>
#include <map>
#include <mutex>
#include <ranges>
#include <set>
#include <string>
#include <string_view>
#include <thread>
#include <unordered_map>
#include <vector>

using Microsoft::WRL::ComPtr;
using Path = WaveMatrix::Path;

namespace
{
	// XeFG 1.3.4's shaders the port replaces, by size and FNV-1a 64 hash of the whole blob. The flow nets' shaders come
	// in two sets, XeFG creates one by the DXGI adapter's vendor (AMD, any other): same dispatches, bindings, constants
	// and weights, and the same outputs, only the shader code differs. The heads and the U-Net's are the same blobs in
	// both. The size comments are those of the AMD set
	enum class Layer : uint8_t
	{
		CoarseIn,    // 6468
		CoarseDown,  // 11764
		CoarseConv,  // 12068
		CoarseHead,  // 6972
		RefineIn,    // 16432
		RefineDown,  // 20336
		RefineConv,  // 20832
		RefineHead,  // 5860
		UNet0,       // 47728, the fusion U-Net's layers in XeFG's order (35852 is layers 9 and 11)
		UNet1,       // 53304
		UNet2,       // 54196
		UNet3,       // 54224
		UNet4,       // 56256
		UNet5,       // 57376
		UNet6,       // 56280
		UNet7,       // 57372
		UNet8,       // 35316
		UNet9,       // 35852
		UNet10,      // 28764
		FlowUp,      // 3892, not ported: replaced by XeFGFlowUp.hlsl, which scales the flows
		// Delta FG: not ported either, known for the Debug section's measurements around them (Watch)
		Compose,     // 6108, the final composition
		Luma,        // 7296, the real frames' luma
	};

	struct Known
	{
		size_t size;
		uint64_t hash;
		Layer layer;
		uint32_t clamp; // of the sums before requantizing
	};

	constexpr Known KnownShaders[] = {
		{ 6468, 0x021b07c6f988f1b3, Layer::CoarseIn, 65536 },
		{ 11764, 0xd4442f2667a7866c, Layer::CoarseDown, 131072 },
		{ 12068, 0x1f938761d8d596fb, Layer::CoarseConv, 65536 },
		{ 12068, 0xff2addc12427364c, Layer::CoarseConv, 131072 },
		{ 6972, 0x230a9c2c11eaaf3e, Layer::CoarseHead, 131072 },
		{ 16432, 0x060fddff6d47a1b9, Layer::RefineIn, 131072 },
		{ 20336, 0x84c9f8bc7a65a6e8, Layer::RefineDown, 131072 },
		{ 20832, 0x8fa295ed29c0e8fe, Layer::RefineConv, 65536 },
		{ 20832, 0x4716f16ed792e49f, Layer::RefineConv, 131072 },
		{ 5860, 0x70ecb216a19116ad, Layer::RefineHead, 131072 },
		{ 7004, 0xba22b3367bf2b905, Layer::CoarseIn, 65536 },
		{ 13592, 0x2c92381e99dfe77d, Layer::CoarseDown, 131072 },
		{ 13704, 0x11e9e499a6cc469e, Layer::CoarseConv, 65536 },
		{ 13704, 0xf751af3965a7e809, Layer::CoarseConv, 131072 },
		{ 18264, 0x39a241b9b28c52e6, Layer::RefineIn, 131072 },
		{ 23508, 0xce3d0c05362738f7, Layer::RefineDown, 131072 },
		{ 23912, 0xadd67a1f7bdd508a, Layer::RefineConv, 65536 },
		{ 23912, 0xacdcb7bf292678d8, Layer::RefineConv, 131072 },
		{ 47728, 0xe1baf9b34c7b55d1, Layer::UNet0, 0 },
		{ 53304, 0xc186d009be4ccbd1, Layer::UNet1, 0 },
		{ 54196, 0x10c80c9b41dc5a1f, Layer::UNet2, 0 },
		{ 54224, 0x4aad591e03412844, Layer::UNet3, 0 },
		{ 56256, 0x48ee9d2890e51bd3, Layer::UNet4, 0 },
		{ 57376, 0x7f5d33a6c12587b0, Layer::UNet5, 0 },
		{ 56280, 0xa363875501e17d22, Layer::UNet6, 0 },
		{ 57372, 0x82deeaebb53c1497, Layer::UNet7, 0 },
		{ 35316, 0xcab87d4c156b9173, Layer::UNet8, 0 },
		{ 35852, 0x1f9af5ebb3b64e33, Layer::UNet9, 0 },
		{ 28764, 0xb162cac2c4a02dad, Layer::UNet10, 0 },
		{ 3892, 0x0b7ec63a601e6fc4, Layer::FlowUp, 0 },
		{ 6108, 0x1213971ea7ad8726, Layer::Compose, 0 },
		{ 7296, 0x8b8d4e8a62c9a4c5, Layer::Luma, 0 },
	};

	// Where XeFG's root signature puts a register: root parameter and descriptor offset in its table
	struct Range
	{
		D3D12_DESCRIPTOR_RANGE_TYPE type;
		UINT base, count, space, offset;
	};

	struct Param
	{
		D3D12_ROOT_PARAMETER_TYPE type;
		UINT reg = 0, space = 0;
		std::vector<Range> ranges;
	};

	struct Shader
	{
		Layer layer;
		uint32_t clamp;
		std::vector<Param> params;
		// Held so that no other pipeline gets its address while it's known (XeFG recreates its pipelines with its
		// context)
		ComPtr<ID3D12PipelineState> pso;
	};

	// A root argument as XeFG set it
	struct Arg
	{
		D3D12_ROOT_PARAMETER_TYPE type = D3D12_ROOT_PARAMETER_TYPE_DESCRIPTOR_TABLE;
		uint64_t value = 0; // GPU descriptor handle or virtual address
		std::vector<uint32_t> constants;
	};

	// One of XeFG's dispatches that wasn't recorded
	struct Capture
	{
		const Shader* shader = nullptr;
		ID3D12RootSignature* rootSignature = nullptr;
		ID3D12PipelineState* pso = nullptr;
		std::map<UINT, Arg> args;
		UINT groups[3]{};
	};

	using NetworkPort::Parts;

	// The layers by part: coarse flow net, refinement flow net, fusion U-Net
	constexpr uint32_t PartOf(Layer layer)
	{
		return layer <= Layer::CoarseHead ? 0 : layer <= Layer::RefineHead ? 1 : 2;
	}
	constexpr const char* PathName(Path path)
	{
		return path == Path::LinAlg ? "LinAlg" : path == Path::CooperativeMatrix ? "cooperative matrices"
			: path == Path::DotProduct ? "int8 dot products" : "AMD intrinsics";
	}
	// The parts the port's kernels run on a path: every part on every path but None
	constexpr bool Ports(Path path, uint32_t)
	{
		return path != Path::None;
	}
	constexpr const char* PartNames[Parts] = { "coarse flow net", "refinement flow net", "fusion U-Net" };
	constexpr const char* LayerNames[] = { "CoarseIn", "CoarseDown", "CoarseConv", "CoarseHead", "RefineIn", "RefineDown",
		"RefineConv", "RefineHead", "UNet0", "UNet1", "UNet2", "UNet3", "UNet4", "UNet5", "UNet6", "UNet7", "UNet8", "UNet9",
		"UNet10", "FlowUp", "6108B 8726", "7296B a4c5" };

	// Every compute pipeline XeFG created, by blob size and hash: what a part that didn't match should have found
	struct Seen
	{
		size_t size;
		uint64_t hash;
		bool known;
	};

	std::mutex lock;
	// Never destroyed, as the port below
	auto& shaders = *new std::unordered_map<ID3D12PipelineState*, Shader>;
	auto& seen = *new std::vector<Seen>;
	constexpr size_t MaxSeen = 512;
	std::atomic_bool off = false;

	// XeFG's motion vector splat (4000 bytes) and the dll's padded one for the same root signature, which takes its
	// place on a list while padSplat is set (shaders/XeFGSplatPadded.hlsl). splatLock is its own lock: the hook that
	// reads the pairs also runs for pipelines the port sets while it holds lock
	constexpr size_t SplatSize = 4000;
	constexpr uint64_t SplatHash = 0xde5e3e4d72bb12dc;
	struct Splat
	{
		ComPtr<ID3D12PipelineState> xefg, padded;
	};
	auto& splats = *new std::vector<Splat>;
	std::mutex splatLock;
	thread_local bool padSplat = false;

	// A part that didn't match runs XeFG's shaders for good, its dispatches aren't captured any more
	std::atomic_bool partOff[Parts];
	// A part whose dispatches the port's kernels took when XeFG last recorded it
	std::atomic_bool partPorted[Parts];

	// Command list methods, hooked process wide; they only do something on the list and thread XeFG records into
	using SetPipelineStateFn = void(STDMETHODCALLTYPE*)(ID3D12GraphicsCommandList*, ID3D12PipelineState*);
	using SetRootSignatureFn = void(STDMETHODCALLTYPE*)(ID3D12GraphicsCommandList*, ID3D12RootSignature*);
	using SetTableFn = void(STDMETHODCALLTYPE*)(ID3D12GraphicsCommandList*, UINT, D3D12_GPU_DESCRIPTOR_HANDLE);
	using SetConstantFn = void(STDMETHODCALLTYPE*)(ID3D12GraphicsCommandList*, UINT, UINT, UINT);
	using SetConstantsFn = void(STDMETHODCALLTYPE*)(ID3D12GraphicsCommandList*, UINT, UINT, const void*, UINT);
	using SetViewFn = void(STDMETHODCALLTYPE*)(ID3D12GraphicsCommandList*, UINT, D3D12_GPU_VIRTUAL_ADDRESS);
	using DispatchFn = void(STDMETHODCALLTYPE*)(ID3D12GraphicsCommandList*, UINT, UINT, UINT);
	using BarrierFn = void(STDMETHODCALLTYPE*)(ID3D12GraphicsCommandList*, UINT, const D3D12_RESOURCE_BARRIER*);

	// The original methods of each command list class XeFG has recorded into, by vtable. Entries are filled before
	// classCount covers them and never change after
	enum Method { SetPipelineState, SetRootSignature, SetTable, SetConstant, SetConstants, SetCbv, SetSrv, SetUav,
		Dispatch, Barrier, Methods };
	struct ListClass
	{
		void** vtable;
		void* original[Methods];
	};
	constexpr size_t MaxListClasses = 8;
	ListClass listClasses[MaxListClasses];
	std::atomic_size_t classCount = 0;

	// Calls a list's original method, whichever class it is of
	template <class F, Method M> struct Original;
	template <class R, class... Args, Method M>
	struct Original<R(STDMETHODCALLTYPE*)(ID3D12GraphicsCommandList*, Args...), M>
	{
		using F = R(STDMETHODCALLTYPE*)(ID3D12GraphicsCommandList*, Args...);
		R operator()(ID3D12GraphicsCommandList* list, Args... args) const
		{
			auto vtable = *reinterpret_cast<void***>(list);
			const size_t count = classCount;
			size_t i = 0;
			while (i + 1 < count && listClasses[i].vtable != vtable)
				i++;
			return reinterpret_cast<F>(listClasses[i].original[M])(list, args...);
		}
	};

	constexpr Original<SetPipelineStateFn, SetPipelineState> setPipelineState;
	constexpr Original<SetRootSignatureFn, SetRootSignature> setRootSignature;
	constexpr Original<SetTableFn, SetTable> setTable;
	constexpr Original<SetConstantFn, SetConstant> setConstant;
	constexpr Original<SetConstantsFn, SetConstants> setConstants;
	constexpr Original<SetViewFn, SetCbv> setCbv;
	constexpr Original<SetViewFn, SetSrv> setSrv;
	constexpr Original<SetViewFn, SetUav> setUav;
	constexpr Original<DispatchFn, Dispatch> dispatchRaw;
	constexpr Original<BarrierFn, Barrier> barrier;

	// What XeFG set on the list it records into, from Begin to End
	struct Recording
	{
		ID3D12GraphicsCommandList* list = nullptr;
		Path path = Path::None;
		float time = 0.0f;         // the frame's interpolation time when the flows are scaled to it, 0: XeFG's nets get it
		uint32_t retimed = 0;      // flow nets given 0.5 instead of time so far
		ID3D12RootSignature* rootSignature = nullptr;
		ID3D12PipelineState* pso = nullptr;
		const Shader* shader = nullptr;
		std::map<UINT, Arg> args;
		std::vector<Capture> captured;

		// Sharing the flow nets between the generated frames of a pair, see PairFlows
		const void* pair = nullptr;    // the pair's key, null: not shared
		uint32_t slot = 0, slots = 1;  // the generated frame's position in its pair, 0 based, and the pair's frames
		bool reuse = false;            // the flow nets' dispatches are left out, XeFG's buffers hold the pair's flows
		bool between = false;          // inside the flow nets: after the coarse net's first dispatch, before the flow upsample
		bool left = false;             // the flow nets were left out in this evaluation
		bool scaled = false;           // the flow upsample got its scales
		uint32_t span = 0;             // dispatches of the flow nets: counted while they run, expected while left out
		std::vector<Capture> skipped;  // the dispatches left out so far, should XeFG record something else than expected
		uint32_t watch = 0;            // Delta FG: the Debug section's measurements recorded so far (Watch's bits)
	};

	thread_local Recording* recording = nullptr;

	Recording* On(ID3D12GraphicsCommandList* list)
	{
		return recording && recording->list == list ? recording : nullptr;
	}

	// Per dispatch GPU times of XeFG's evaluations (DLSSG_TO_XEFG_PROFILE=1): a timestamp after every dispatch recorded
	// between Begin and End, XeFG's own (by blob size and hash, or the network layer it is) and the port's (by part
	// and order), and one at Begin. A timestamp is written once all work before it is done, so each interval is that
	// dispatch with the barriers and copies just before it. Averages over the evaluations of about 10 s go to the log
	namespace Profile
	{
		constexpr uint32_t Slots = 8, PerSlot = 512;

		struct Stat
		{
			double sum = 0.0;
			uint32_t count = 0;
		};

		struct Slot
		{
			bool pending = false;
			std::vector<std::string> labels; // label of stamp i, i >= 1: the interval from stamp i - 1
		};

		bool read = false, on = false, failed = false;
		ID3D12Device* device = nullptr;
		ComPtr<ID3D12QueryHeap> heap;
		ComPtr<ID3D12Resource> readback;
		uint64_t frequency = 0;
		Slot slots[Slots];
		uint32_t next = 0;
		ID3D12GraphicsCommandList* list = nullptr; // the evaluation being stamped, null: none
		Slot* open = nullptr;
		// Stats by order and label: "07 XeFG 4000B 1a2b" keeps the evaluation's sequence
		std::map<std::string, Stat> stats;
		uint32_t evaluations = 0;
		double totalSum = 0.0;
		std::chrono::steady_clock::time_point since = std::chrono::steady_clock::now();
		// XeFG's pipelines by blob size and hash, for the labels
		std::unordered_map<ID3D12PipelineState*, std::pair<size_t, uint64_t>> blobs;
		std::mutex blobLock;
		thread_local const char* part = nullptr; // the port's part being recorded
		thread_local uint32_t partDispatch = 0;

		bool Enabled()
		{
			// The tab's switch (DLSSG_TO_XEFG_PROFILE=1 at start), changeable while the game runs
			const bool now = Plugin::options.profile;
			if (now != on || !read)
			{
				read = true;
				on = now;
				Log::Info("Profile: GPU time of every dispatch of XeFG's evaluations, averages every 10 s: {}",
					on ? "on" : "off");
			}
			return on && !failed;
		}

		void Pipeline(ID3D12PipelineState* pso, size_t size, uint64_t hash)
		{
			std::scoped_lock guard(blobLock);
			blobs[pso] = { size, hash };
		}

		std::string XeFGLabel(ID3D12PipelineState* pso, const Shader* shader)
		{
			if (shader)
				return std::format("XeFG {}", LayerNames[int(shader->layer)]);
			std::scoped_lock guard(blobLock);
			const auto it = blobs.find(pso);
			return it == blobs.end() ? std::string("XeFG ?") : std::format("XeFG {}B {:04x}", it->second.first,
				uint32_t(it->second.second & 0xffff));
		}

		bool Create(ID3D12Device* d)
		{
			ComPtr<ID3D12CommandQueue> queue;
			const D3D12_COMMAND_QUEUE_DESC queueDesc{ D3D12_COMMAND_LIST_TYPE_DIRECT };
			const D3D12_QUERY_HEAP_DESC heapDesc{ D3D12_QUERY_HEAP_TYPE_TIMESTAMP, Slots * PerSlot };
			const D3D12_HEAP_PROPERTIES heapProperties{ D3D12_HEAP_TYPE_READBACK };
			const D3D12_RESOURCE_DESC bufferDesc{ D3D12_RESOURCE_DIMENSION_BUFFER, 0, Slots * PerSlot * sizeof(uint64_t),
				1, 1, 1, DXGI_FORMAT_UNKNOWN, { 1, 0 }, D3D12_TEXTURE_LAYOUT_ROW_MAJOR, D3D12_RESOURCE_FLAG_NONE };
			if (FAILED(d->CreateCommandQueue(&queueDesc, IID_PPV_ARGS(&queue))) ||
				FAILED(queue->GetTimestampFrequency(&frequency)) || !frequency ||
				FAILED(d->CreateQueryHeap(&heapDesc, IID_PPV_ARGS(&heap))) ||
				FAILED(d->CreateCommittedResource(&heapProperties, D3D12_HEAP_FLAG_NONE, &bufferDesc,
					D3D12_RESOURCE_STATE_COPY_DEST, nullptr, IID_PPV_ARGS(&readback))))
			{
				Log::Warn("Profile: no timestamp queries on XeFG's device, nothing is measured");
				heap.Reset();
				readback.Reset();
				return false;
			}
			device = d;
			return true;
		}

		void Report()
		{
			Log::Info("Profile: {} evaluations, {:.3f} ms per evaluation in all (dispatches and what is between them)",
				evaluations, totalSum / evaluations);
			for (const auto& [label, stat] : stats)
				if (stat.count * 2 >= evaluations)
					Log::Info("Profile: {:>8.1f} us  {}{}", stat.sum * 1000.0 / stat.count, label,
						stat.count != evaluations ? std::format("  (in {} of them)", stat.count) : std::string());
			stats.clear();
			evaluations = 0;
			totalSum = 0.0;
			since = std::chrono::steady_clock::now();
		}

		// The slot about to be reused was recorded Slots evaluations ago
		void Collect(uint32_t index)
		{
			auto& slot = slots[index];
			if (!slot.pending)
				return;
			slot.pending = false;
			const uint32_t count = uint32_t(slot.labels.size());
			const D3D12_RANGE range{ index * PerSlot * sizeof(uint64_t), (index * PerSlot + count) * sizeof(uint64_t) };
			uint64_t* ticks = nullptr;
			if (count < 2 || FAILED(readback->Map(0, &range, reinterpret_cast<void**>(&ticks))))
				return;
			std::vector<uint64_t> t(ticks + index * PerSlot, ticks + index * PerSlot + count);
			const D3D12_RANGE nothing{};
			readback->Unmap(0, &nothing);

			if (!t.front() || t.back() <= t.front())
				return;
			const double toMs = 1000.0 / double(frequency);
			if (double(t.back() - t.front()) * toMs > 1000.0)
				return;
			for (uint32_t i = 1; i < count; i++)
			{
				const double ms = t[i] >= t[i - 1] ? double(t[i] - t[i - 1]) * toMs : 0.0;
				auto& stat = stats[std::format("{:03} {}", i, slot.labels[i])];
				stat.sum += ms, stat.count++;
			}
			totalSum += double(t.back() - t.front()) * toMs;
			evaluations++;
			if (std::chrono::steady_clock::now() - since > std::chrono::seconds(10) && evaluations)
				Report();
		}

		void Stamp(ID3D12GraphicsCommandList* l, std::string label)
		{
			if (!open || l != list || open->labels.size() >= PerSlot)
				return;
			const uint32_t index = uint32_t(open - slots) * PerSlot + uint32_t(open->labels.size());
			l->EndQuery(heap.Get(), D3D12_QUERY_TYPE_TIMESTAMP, index);
			open->labels.push_back(std::move(label));
		}

		void Begin(ID3D12GraphicsCommandList* l)
		{
			if (!Enabled() || !l)
				return;
			ComPtr<ID3D12Device> d;
			if (FAILED(l->GetDevice(IID_PPV_ARGS(&d))))
				return;
			if (!heap || device != d.Get())
			{
				heap.Reset(), readback.Reset();
				for (auto& slot : slots)
					slot = {};
				stats.clear(), evaluations = 0, totalSum = 0.0;
				if (!Create(d.Get()))
				{
					failed = true;
					return;
				}
			}
			Collect(next);
			open = &slots[next];
			open->labels.clear();
			list = l;
			Stamp(l, "begin");
		}

		void End()
		{
			if (!open)
				return;
			Stamp(list, "end (after XeFG's last dispatch)");
			const uint32_t index = uint32_t(open - slots);
			list->ResolveQueryData(heap.Get(), D3D12_QUERY_TYPE_TIMESTAMP, index * PerSlot, UINT(open->labels.size()),
				readback.Get(), index * PerSlot * sizeof(uint64_t));
			open->pending = true;
			open = nullptr;
			list = nullptr;
			next = (next + 1) % Slots;
		}

		// Names the port's dispatches of a part while it lives (Delta FG: and the part around it goes on counting where
		// it was, so a measurement inside the U-Net's doesn't renumber its dispatches)
		struct Part
		{
			const char* previous;
			uint32_t previousDispatch;
			Part(const char* name) : previous(part), previousDispatch(partDispatch) { part = name, partDispatch = 0; }
			~Part() { part = previous, partDispatch = previousDispatch; }
		};
	} // namespace Profile

	// Every dispatch the dll records goes through here: XeFG's own and the port's, stamped while profiled
	thread_local std::string xefgLabel;
	void dispatch(ID3D12GraphicsCommandList* list, UINT x, UINT y, UINT z)
	{
		dispatchRaw(list, x, y, z);
		if (!Profile::open || list != Profile::list)
			return;
		if (Profile::part)
			Profile::Stamp(list, std::format("port {} #{:02} ({}x{}x{})", Profile::part, Profile::partDispatch++, x, y, z));
		else
			Profile::Stamp(list, std::format("{} ({}x{}x{})", xefgLabel.empty() ? std::string("XeFG ?") : xefgLabel, x, y,
				z));
	}

	// The port's kernels, buffers and repacked weights on one device
	constexpr uint32_t Layers = 9;      // XeFG's dispatches per ported flow net
	constexpr uint32_t UNetLayers = 12; // and of the U-Net

	struct Kernel
	{
		ComPtr<ID3D12RootSignature> rootSignature;
		ComPtr<ID3D12PipelineState> pso;
	};

	struct Tensor
	{
		ComPtr<ID3D12Resource> buffer;
		uint32_t width = 0, height = 0, channels = 0, padded = 0, rows = 0; // padded: WP, pixels per buffer row; rows
		                                                                // per channel block, halo included
	};

	// Generated frame positions of a pair with their own deep U-Net output (the most generated frames)
	constexpr uint32_t DeepSlots = 5;

	// A ported part's repacked weights and params per layer and its tensors between the layers (ups: the U-Net's up
	// layers' inputs)
	struct Part
	{
		ComPtr<ID3D12Resource> weights[UNetLayers], params[UNetLayers];
		Tensor tensors[UNetLayers], ups[UNetLayers];
		Tensor deepSlots[DeepSlots]; // the U-Net's deep output per generated frame position, 3X and up
		// Delta FG: the U-Net at a reduced resolution (RecordUNet): layer 0's input, the last up layer's skip and the
		// last layer's output, XeFG's textures' resampled
		Tensor reduced[3];
		bool repacked = false, logged = false;
		bool k32 = false; // the 3x3 convs' weights are repacked for 16x32x8 matrices (K32)
	};

	// The 3x3 convs (PortConv*.h)
	enum class ConvKind
	{
		In224,        // 12068
		Stride2In112, // 11764
		In64,         // 20832
		Stride2In32,  // 20336
	};

	struct Blob
	{
		const uint8_t* data;
		size_t size;
	};

	template <size_t N> constexpr Blob B(const uint8_t (&blob)[N]) { return { blob, N }; }

	// Whether the GPU's cooperative matrices have the layout the Vulkan kernels are written for, AMD's of RDNA4
	// (PortMatrixSelfTest.comp): asked once per device, in the game's command buffer, answered some frames later
	enum class MatrixTest { NotRun, Recorded, Passed, Failed };

	// Which of the two layouts the Vulkan kernels are built for the self-test found: an invocation's accumulator
	// elements in consecutive rows (RDNA4) or in every other row (RDNA3), see shaders/PortMatrix.glsl. Rdna3Emulated:
	// the RDNA3 kernels on a GPU with the other layout, which shuffles them the elements (dev builds,
	// DLSSG_TO_XEFG_COOP_RDNA3_EMU=1)
	enum class MatrixLayout { Rdna4, Rdna3, Rdna3Emulated };

	// Delta FG: the Debug section's measurements (DeltaWatch.comp, see Watch below) on one device. The kernels add into
	// counters, which are never cleared: after each evaluation that ran one they're copied into a slot of the readback
	// ring, read Slots evaluations later, and the differences between two reads go into the 10 s averages
	struct WatchState
	{
		static constexpr uint32_t Counters = 64, Slots = 8;
		ComPtr<ID3D12Resource> counters, readback;
		ComPtr<ID3D12Resource> luma;             // the B luma 7296B's outputs held before its dispatch
		uint64_t lumaBytes = 0;
		ComPtr<ID3D12Resource> unet[DeepSlots];  // the U-Net's last input per generated frame position
		ComPtr<ID3D12Resource> flags;            // per 8x8 tile of it: differs
		uint64_t unetBytes = 0, flagBytes = 0;
		bool primed[DeepSlots]{};                // that position's snapshot holds an input
		uint32_t unetSlots = 0;
		// Build 25: the U-Net evaluations measured, and per position the one that last wrote its snapshot (the
		// previous frame of a pair is the previous evaluation at the previous position); layer 0's output likewise
		uint64_t unetEval = 0, unetAt[DeepSlots]{};
		ComPtr<ID3D12Resource> layer0[DeepSlots];
		uint64_t layer0Bytes = 0, layer0Eval = 0, layer0At[DeepSlots]{};
		uint32_t layer0Slots = 0;
		bool failed = false;                     // a buffer couldn't be made
		struct Slot
		{
			bool pending = false;
			uint32_t what = 0; // Watch's bits of the measurements that ran in that evaluation
		};
		Slot slots[Slots];
		uint32_t next = 0;
		uint32_t last[Counters]{}; // at the last read, from 0 (they're created zeroed)
	};

	struct Port
	{
		ID3D12Device* device = nullptr;
		UINT increment = 0;
		std::map<const uint8_t*, Kernel> kernels; // the created ones, by blob
		ComPtr<ID3D12Resource> magic;             // the AMD intrinsics' UAV
		ComPtr<ID3D12Resource> matrixTestOut;     // the self-test's answer, mapped
		MatrixTest matrixTest = MatrixTest::NotRun;
		MatrixLayout matrixLayout = MatrixLayout::Rdna4;
		uint32_t matrixTestFrames = 0;            // recordings since the test's
		uint32_t dotTable = 0;                    // PortDotConvs' for the device's subgroup size: 0 for 32, 1 for 64
		bool dxilDots = false;                    // the dot product kernels are DXIL (PortDotDxil.h), not SPIR-V
		Part coarse, refine, unet;
		std::vector<ComPtr<ID3D12Resource>> retired; // tensors of other sizes, maybe still in flight
		bool failed = false;
		WatchState watch; // Delta FG
	};

	// Never destroyed: at process exit the device may be gone before static destructors run
	Port& port = *new Port;

	uint64_t Fnv(const void* data, size_t size)
	{
		uint64_t hash = 0xCBF29CE484222325;
		for (size_t i = 0; i < size; i++)
			hash = (hash ^ static_cast<const uint8_t*>(data)[i]) * 0x100000001B3;
		return hash;
	}

	ComPtr<ID3D12Resource> CreateBuffer(uint64_t size)
	{
		D3D12_HEAP_PROPERTIES heap{ D3D12_HEAP_TYPE_DEFAULT };
		D3D12_RESOURCE_DESC desc{ D3D12_RESOURCE_DIMENSION_BUFFER, 0, size, 1, 1, 1, DXGI_FORMAT_UNKNOWN, { 1, 0 },
			D3D12_TEXTURE_LAYOUT_ROW_MAJOR, D3D12_RESOURCE_FLAG_ALLOW_UNORDERED_ACCESS };
		ComPtr<ID3D12Resource> buffer;
		// Committed resources start zeroed: the tensors' halos stay zero, the kernels never write them
		if (FAILED(port.device->CreateCommittedResource(&heap, D3D12_HEAP_FLAG_NONE, &desc, D3D12_RESOURCE_STATE_COMMON,
			nullptr, IID_PPV_ARGS(&buffer))))
			return nullptr;
		buffer->SetName(L"dlssg-to-xefg network port");
		return buffer;
	}

	// The kernels a part needs are created on a worker thread; until they're all there the part runs XeFG's own shaders
	struct Job
	{
		uint64_t generation;
		ComPtr<ID3D12Device> device;
		Blob blob;
	};

	struct Queue
	{
		std::mutex mutex; // never held together with lock the other way round: lock, then this
		std::condition_variable wake, idle;
		std::deque<Job> jobs;
		std::set<std::pair<uint64_t, const uint8_t*>> pending; // queued or being created, by generation and blob
		std::atomic_uint32_t total = 0, done = 0;              // of the work since the queue was last empty
		bool started = false;
		bool busy = false; // the worker holds a job
	};

	// Never destroyed, the worker waits on it for the life of the process
	Queue& queue = *new Queue;
	// Counts the port's devices: a job of an older one is dropped instead of written into the port
	std::atomic_uint64_t generation = 0;

	// Set while this thread creates one of the port's own pipelines, which OnPipeline then leaves alone
	thread_local bool creatingKernel = false;

	// Delta FG: the measurement kernels (DeltaWatch.h) and their root signatures, which the dll makes: binding N is root
	// parameter N, 0 the root constants, then per letter of kinds u a root UAV, s a table of one SRV, w one of one UAV
	struct WatchKernel
	{
		const uint8_t* blob;
		UINT constants;
		const char* kinds;
		uint32_t bit; // of watchFailed
	};
	constexpr WatchKernel WatchKernels[] = {
		{ DeltaWatchAgree, 18, "ussssss", 1 },
		{ DeltaWatchLuma, 7, "uuww", 2 },
		{ DeltaWatchUNet, 4, "uuus", 4 },
		{ DeltaWatchUNetNear, 4, "uuus", 8 },
		{ DeltaWatchUNetPair, 4, "uus", 16 },
		{ DeltaWatchLayer0, 3, "uuu", 32 },
	};
	// The measurement kernels that couldn't be created on the port's device, by bit: their measurement stays off there
	std::atomic_uint32_t watchFailed = 0;

	const WatchKernel* FindWatch(const uint8_t* blob)
	{
		for (const auto& w : WatchKernels)
			if (w.blob == blob)
				return &w;
		return nullptr;
	}

	bool CreateWatchKernel(const Job& job, Kernel& kernel, const WatchKernel& w)
	{
		const std::string_view kinds = w.kinds;
		D3D12_DESCRIPTOR_RANGE1 ranges[8]{};
		D3D12_ROOT_PARAMETER1 params[1 + 8]{};
		params[0].ParameterType = D3D12_ROOT_PARAMETER_TYPE_32BIT_CONSTANTS;
		params[0].Constants = { 0, 0, w.constants };
		for (UINT i = 0; i < kinds.size(); i++)
		{
			auto& p = params[1 + i];
			if (kinds[i] == 'u')
			{
				p.ParameterType = D3D12_ROOT_PARAMETER_TYPE_UAV;
				p.Descriptor = { 1 + i, 0, D3D12_ROOT_DESCRIPTOR_FLAG_DATA_VOLATILE };
				continue;
			}
			ranges[i] = { kinds[i] == 'w' ? D3D12_DESCRIPTOR_RANGE_TYPE_UAV : D3D12_DESCRIPTOR_RANGE_TYPE_SRV, 1, 1 + i, 0,
				D3D12_DESCRIPTOR_RANGE_FLAG_DESCRIPTORS_VOLATILE | D3D12_DESCRIPTOR_RANGE_FLAG_DATA_VOLATILE, 0 };
			p.ParameterType = D3D12_ROOT_PARAMETER_TYPE_DESCRIPTOR_TABLE;
			p.DescriptorTable = { 1, &ranges[i] };
		}

		D3D12_VERSIONED_ROOT_SIGNATURE_DESC desc{ D3D_ROOT_SIGNATURE_VERSION_1_1 };
		desc.Desc_1_1 = { UINT(1 + kinds.size()), params, 0, nullptr, D3D12_ROOT_SIGNATURE_FLAG_NONE };
		ComPtr<ID3DBlob> blob, error;
		if (FAILED(D3D12SerializeVersionedRootSignature(&desc, &blob, &error)))
		{
			Log::Error("Watch: a measurement's root signature can't be made: {}",
				error ? static_cast<const char*>(error->GetBufferPointer()) : "?");
			return false;
		}
		if (FAILED(job.device->CreateRootSignature(0, blob->GetBufferPointer(), blob->GetBufferSize(),
			IID_PPV_ARGS(&kernel.rootSignature))))
			return false;

		D3D12_COMPUTE_PIPELINE_STATE_DESC pso{ kernel.rootSignature.Get(), { job.blob.data, job.blob.size } };
		creatingKernel = true;
		const HRESULT result = job.device->CreateComputePipelineState(&pso, IID_PPV_ARGS(&kernel.pso));
		creatingKernel = false;
		return SUCCEEDED(result);
	}

	bool CreateKernel(const Job& job, Kernel& kernel)
	{
		const auto [data, size] = job.blob;
		if (const auto* w = FindWatch(data))
			return CreateWatchKernel(job, kernel, *w);
		// DXIL carries its root signature, the SPIR-V kernels' are apart
		Blob rootSignature = job.blob;
		const auto find = [&](std::span<const PortCoopKernel> kernels)
			{
				for (const auto& k : kernels)
					if (k.blob == data)
						rootSignature = { k.rootSignature, k.size };
			};
		find(PortCoopKernels);
		find(PortCoopRdna3Kernels);
		find(PortDotKernels);
		find(DeltaUNetScaleKernels);
#ifdef WMMA_EMULATION
		find(PortCoopRdna3EmuKernels);
#endif

		if (FAILED(job.device->CreateRootSignature(0, rootSignature.data, rootSignature.size,
			IID_PPV_ARGS(&kernel.rootSignature))))
			return false;

		D3D12_COMPUTE_PIPELINE_STATE_DESC desc{ kernel.rootSignature.Get(), { data, size } };
		creatingKernel = true;
		const HRESULT result = job.device->CreateComputePipelineState(&desc, IID_PPV_ARGS(&kernel.pso));
		creatingKernel = false;
		return SUCCEEDED(result);
	}

	void Work()
	{
		std::chrono::steady_clock::time_point started;
		uint32_t created = 0;

		for (;;)
		{
			Job job;
			{
				std::unique_lock guard(queue.mutex);
				queue.wake.wait(guard, [] { return !queue.jobs.empty(); });
				job = std::move(queue.jobs.front());
				queue.jobs.pop_front();
				queue.busy = true;
			}

			const bool stale = job.generation != generation;
			Kernel kernel;
			bool ok = true;
			if (!stale)
			{
				if (!created)
					started = std::chrono::steady_clock::now();
				ok = CreateKernel(job, kernel);
				created++;
			}

			{
				std::scoped_lock guard(lock);
				if (job.generation == generation)
				{
					if (ok)
						port.kernels[job.blob.data] = std::move(kernel);
					else if (const auto* w = FindWatch(job.blob.data))
						watchFailed |= w->bit; // Delta FG: only that measurement is off
					else
						port.failed = true;
				}
			}

			if (!ok && !stale && FindWatch(job.blob.data))
				Log::Error("Watch: creating a measurement's kernel failed, that measurement stays off");
			else if (!ok && !stale)
				Log::Error("Network port: creating a kernel failed, XeFG's shaders run");

			// Nothing of the job's device is held once the worker is idle (Release waits for that)
			job.device.Reset();
			kernel = {};

			bool drained;
			{
				std::scoped_lock guard(queue.mutex);
				queue.pending.erase({ job.generation, job.blob.data });
				queue.done++;
				if (drained = queue.jobs.empty())
					queue.total = queue.done = 0;
				queue.busy = false;
			}
			queue.idle.notify_all();

			if (drained && created)
			{
				const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - started).count();
				Log::Info("Network port: {} kernels created in {:.0f} ms", created, ms);
				created = 0;
			}
		}
	}

	// Queues the kernels that aren't queued yet, with lock held. False: no worker
	bool Enqueue(ID3D12Device* device, const std::vector<Blob>& blobs)
	{
		std::scoped_lock guard(queue.mutex);
		if (!queue.started)
		{
			try
			{
				std::thread(Work).detach();
			}
			catch (const std::exception&)
			{
				return false;
			}
			queue.started = true;
			// The worker runs dll code, which must stay mapped for as long as it does
			PinThisModule();
		}

		for (const auto& blob : blobs)
			if (queue.pending.insert({ generation, blob.data }).second)
			{
				queue.jobs.push_back({ generation, device, blob });
				queue.total++;
			}
		queue.wake.notify_one();
		return true;
	}

	// The kernels are all created. The ones that aren't are queued, with lock held
	bool Ready(ID3D12Device* device, const std::vector<Blob>& blobs)
	{
		std::vector<Blob> missing;
		for (const auto& blob : blobs)
			if (!port.kernels.contains(blob.data))
				missing.push_back(blob);

		if (missing.empty())
			return true;

		if (!Enqueue(device, missing))
		{
			Log::Error("Network port: starting its worker thread failed, XeFG's shaders run");
			port.failed = true;
		}
		return false;
	}

	const Kernel& K(const uint8_t* blob) { return port.kernels.at(blob); }

	// Size classes of the 3x3 convs by tensor width: 1/64 (coarse net) and 1/16 (refinement net) of about 1080p,
	// 1440p, 4K
	int CoarseSizeClass(uint32_t width) { return width <= 32 ? 0 : width <= 48 ? 1 : 2; }
	int RefineSizeClass(uint32_t width) { return width <= 128 ? 0 : width <= 192 ? 1 : 2; }
	// and of the U-Net by the pixels of its half-resolution input (1080p: 518400, 1440p: 921600, 4K: 2073600)
	int UNetSizeClass(uint32_t width, uint32_t height)
	{
		const uint64_t pixels = uint64_t(width) * height;
		return pixels <= 700000 ? 0 : pixels <= 1500000 ? 1 : 2;
	}

	// The dot product kernels have no MT and NT but OC, PX and LANES (PortConvDot.comp)
	struct ConvConfig
	{
		uint32_t MT, NT, WAVES, KSPLIT;
		uint32_t OC = 0, PX = 0, LANES = 0;
	};

	// The cooperative matrix kernels of the layout the self-test found
	const PortCoopConv& CoopConv(ConvKind kind, int sizeClass)
	{
		switch (port.matrixLayout)
		{
		case MatrixLayout::Rdna3:
			return PortCoopRdna3Convs[int(kind)][sizeClass];
#ifdef WMMA_EMULATION
		case MatrixLayout::Rdna3Emulated:
			return PortCoopRdna3EmuConvs[int(kind)][sizeClass];
#endif
		default:
			return PortCoopConvs[int(kind)][sizeClass];
		}
	}

	Blob CoopRefineIn()
	{
		switch (port.matrixLayout)
		{
		case MatrixLayout::Rdna3:
			return B(PortRefineInCoopRdna3);
#ifdef WMMA_EMULATION
		case MatrixLayout::Rdna3Emulated:
			return B(PortRefineInCoopRdna3Emu);
#endif
		default:
			return B(PortRefineInCoop);
		}
	}

	const PortDotConv& DotConv(ConvKind kind, int sizeClass)
	{
		return (port.dxilDots ? PortDotDxilConvs : PortDotConvs)[port.dotTable][int(kind)][sizeClass];
	}

	// Whether path's kernels are LinAlg's for 16x32x8 matrices, which take the 3x3 convs' weights in 16x32 tiles
	// (shaders/PortLinAlg.hlsli)
	bool K32(Path path)
	{
		return path == Path::LinAlg && WaveMatrix::LinAlg() != WaveMatrix::LinAlgShape::M16K16N16;
	}

	// As build.py compiles them
	ConvConfig Config(Path path, ConvKind kind, int sizeClass)
	{
		if (path == Path::CooperativeMatrix)
		{
			const auto& conv = CoopConv(kind, sizeClass);
			return { conv.MT, conv.NT, conv.WAVES, conv.KSPLIT };
		}
		if (path == Path::DotProduct)
		{
			const auto& conv = DotConv(kind, sizeClass);
			return { 0, 0, conv.WAVES, conv.KSPLIT, conv.OC, conv.PX, conv.LANES };
		}

		if (K32(path))
		{
			// [tuning][In224, Stride2In112, In64, Stride2In32][size class], build.py's k32_convs
			constexpr ConvConfig k32[2][4][3] = { {
				{ { 2, 2, 6, 3 }, { 1, 2, 8, 1 }, { 4, 2, 2, 1 } }, { { 2, 2, 6, 3 }, { 1, 2, 4, 1 }, { 4, 2, 2, 1 } },
				{ { 4, 2, 2, 1 }, { 2, 2, 4, 1 }, { 2, 4, 1, 1 } }, { { 2, 2, 1, 1 }, { 2, 2, 1, 1 }, { 2, 2, 1, 1 } }
				}, {
				{ { 2, 2, 3, 3 }, { 2, 2, 6, 3 }, { 2, 2, 3, 3 } }, { { 2, 2, 3, 3 }, { 1, 2, 6, 3 }, { 2, 2, 3, 3 } },
				{ { 2, 1, 8, 1 }, { 2, 2, 1, 1 }, { 4, 2, 1, 1 } }, { { 1, 2, 4, 1 }, { 1, 2, 1, 1 }, { 2, 4, 1, 1 } }
				} };
			return k32[int(WaveMatrix::Tuning())][int(kind)][sizeClass];
		}

		const bool linAlg = path == Path::LinAlg;
		if (kind == ConvKind::In224 || kind == ConvKind::Stride2In112)
		{
			constexpr ConvConfig configs[3] = { { 2, 2, 6, 3 }, { 1, 2, 4, 1 }, { 2, 2, 8, 1 } };
			return sizeClass == 2 && linAlg ? ConvConfig{ 2, 2, 2, 1 } : configs[sizeClass];
		}
		constexpr ConvConfig stride2In32[2][3] = { { { 2, 1, 2, 1 }, { 2, 2, 2, 1 }, { 1, 4, 2, 1 } },
			{ { 1, 2, 2, 1 }, { 2, 2, 2, 1 }, { 1, 2, 2, 1 } } };
		constexpr ConvConfig in64[2][3] = { { { 2, 1, 2, 1 }, { 2, 2, 2, 1 }, { 2, 2, 2, 1 } },
			{ { 2, 1, 2, 1 }, { 1, 2, 4, 1 }, { 1, 2, 2, 1 } } };
		return (kind == ConvKind::In64 ? in64 : stride2In32)[linAlg][sizeClass];
	}

	Blob ConvBlob(Path path, ConvKind kind, int sizeClass)
	{
#define PORT_CONV(prefix, layer) \
	{ { prefix##layer##Small, sizeof(prefix##layer##Small) }, { prefix##layer##Medium, sizeof(prefix##layer##Medium) }, \
	  { prefix##layer##Large, sizeof(prefix##layer##Large) } }
		static constexpr Blob ags[4][3] = { PORT_CONV(PortConvAgs, In224), PORT_CONV(PortConvAgs, Stride2In112),
			PORT_CONV(PortConvAgs, In64), PORT_CONV(PortConvAgs, Stride2In32) };
		static constexpr Blob linAlg[4][3] = { PORT_CONV(PortConvLinAlg, In224), PORT_CONV(PortConvLinAlg, Stride2In112),
			PORT_CONV(PortConvLinAlg, In64), PORT_CONV(PortConvLinAlg, Stride2In32) };
		static constexpr Blob linAlgK32[2][4][3] = { { PORT_CONV(PortConvLinAlgK32, In224),
			PORT_CONV(PortConvLinAlgK32, Stride2In112), PORT_CONV(PortConvLinAlgK32, In64),
			PORT_CONV(PortConvLinAlgK32, Stride2In32) }, { PORT_CONV(PortConvLinAlgK32Rtx50, In224),
			PORT_CONV(PortConvLinAlgK32Rtx50, Stride2In112), PORT_CONV(PortConvLinAlgK32Rtx50, In64),
			PORT_CONV(PortConvLinAlgK32Rtx50, Stride2In32) } };
		static constexpr Blob rdna3[4][3] = { PORT_CONV(PortConvRdna3, In224), PORT_CONV(PortConvRdna3, Stride2In112),
			PORT_CONV(PortConvRdna3, In64), PORT_CONV(PortConvRdna3, Stride2In32) };
#ifdef WMMA_EMULATION
		static constexpr Blob rdna3Emu[4][3] = { PORT_CONV(PortConvRdna3Emu, In224),
			PORT_CONV(PortConvRdna3Emu, Stride2In112), PORT_CONV(PortConvRdna3Emu, In64),
			PORT_CONV(PortConvRdna3Emu, Stride2In32) };
		static constexpr Blob linAlgK32Emu[2][4][3] = { { PORT_CONV(PortConvLinAlgK32Emu, In224),
			PORT_CONV(PortConvLinAlgK32Emu, Stride2In112), PORT_CONV(PortConvLinAlgK32Emu, In64),
			PORT_CONV(PortConvLinAlgK32Emu, Stride2In32) }, { PORT_CONV(PortConvLinAlgK32EmuRtx50, In224),
			PORT_CONV(PortConvLinAlgK32EmuRtx50, Stride2In112), PORT_CONV(PortConvLinAlgK32EmuRtx50, In64),
			PORT_CONV(PortConvLinAlgK32EmuRtx50, Stride2In32) } };
#endif
#undef PORT_CONV
		if (path == Path::LinAlg)
		{
			switch (WaveMatrix::LinAlg())
			{
			case WaveMatrix::LinAlgShape::M16K32N8:
				return linAlgK32[int(WaveMatrix::Tuning())][int(kind)][sizeClass];
#ifdef WMMA_EMULATION
			case WaveMatrix::LinAlgShape::M16K32N8Emulated:
				return linAlgK32Emu[int(WaveMatrix::Tuning())][int(kind)][sizeClass];
#endif
			default:
				return linAlg[int(kind)][sizeClass];
			}
		}
		if (path == Path::CooperativeMatrix)
			return { CoopConv(kind, sizeClass).blob, CoopConv(kind, sizeClass).size };
		if (path == Path::DotProduct)
			return { DotConv(kind, sizeClass).blob, DotConv(kind, sizeClass).size };
		switch (WaveMatrix::Layout())
		{
		case WaveMatrix::AmdLayout::Rdna3:
			return rdna3[int(kind)][sizeClass];
#ifdef WMMA_EMULATION
		case WaveMatrix::AmdLayout::Rdna3Emulated:
			return rdna3Emu[int(kind)][sizeClass];
#endif
		default:
			return ags[int(kind)][sizeClass];
		}
	}

	// LinAlg's refinement input kernel for the matrices found
	Blob LinAlgRefineIn()
	{
		switch (WaveMatrix::LinAlg())
		{
		case WaveMatrix::LinAlgShape::M16K32N8:
			return B(PortRefineInLinAlgK32);
#ifdef WMMA_EMULATION
		case WaveMatrix::LinAlgShape::M16K32N8Emulated:
			return B(PortRefineInLinAlgK32Emu);
#endif
		default:
			return B(PortRefineInLinAlg);
		}
	}

	// The AMD intrinsics' refinement input kernel for the register layout found
	Blob RefineInBlob()
	{
		switch (WaveMatrix::Layout())
		{
		case WaveMatrix::AmdLayout::Rdna3:
			return B(PortRefineInRdna3);
#ifdef WMMA_EMULATION
		case WaveMatrix::AmdLayout::Rdna3Emulated:
			return B(PortRefineInRdna3Emu);
#endif
		default:
			return B(PortRefineInAgs);
		}
	}

	// The U-Net's kernels per size class and layer
	const PortUNetVariant (*UNetVariants(Path path))[12]
	{
		if (path == Path::LinAlg)
		{
			switch (WaveMatrix::LinAlg())
			{
			case WaveMatrix::LinAlgShape::M16K32N8:
				return WaveMatrix::Tuning() == WaveMatrix::LinAlgTuning::Rtx50 ? PortUNetLinAlgK32Rtx50Layers :
					PortUNetLinAlgK32Layers;
#ifdef WMMA_EMULATION
			case WaveMatrix::LinAlgShape::M16K32N8Emulated:
				return WaveMatrix::Tuning() == WaveMatrix::LinAlgTuning::Rtx50 ? PortUNetLinAlgK32EmuRtx50Layers :
					PortUNetLinAlgK32EmuLayers;
#endif
			default:
				return PortUNetLinAlgLayers;
			}
		}
		if (path == Path::CooperativeMatrix)
		{
			switch (port.matrixLayout)
			{
			case MatrixLayout::Rdna3:
				return PortUNetCoopRdna3Layers;
#ifdef WMMA_EMULATION
			case MatrixLayout::Rdna3Emulated:
				return PortUNetCoopRdna3EmuLayers;
#endif
			default:
				return PortUNetCoopLayers;
			}
		}

		switch (WaveMatrix::Layout())
		{
		case WaveMatrix::AmdLayout::Rdna3:
			return PortUNetRdna3Layers;
#ifdef WMMA_EMULATION
		case WaveMatrix::AmdLayout::Rdna3Emulated:
			return PortUNetRdna3EmuLayers;
#endif
		default:
			return PortUNetAgsLayers;
		}
	}

	// PortUNetConvDot.comp's (and .hlsl's) groups along x for outW x outH output pixels (its header comment)
	uint32_t UNetDotGroups(const PortUNetDotVariant& v, uint32_t outW, uint32_t outH)
	{
		const auto up = [](uint32_t a, uint32_t b) { return (a + b - 1) / b; };
		const uint32_t threads = v.LANES * v.WAVES / (v.OSPLIT * v.BSPLIT);
		if (v.TW)
		{
			const uint32_t tileW = v.patch ? v.TW * v.PX : v.TW, tileH = v.patch ? threads / v.TW : threads * v.PX / v.TW;
			return up(outW, tileW) * up(outH, tileH);
		}
		return v.patch ? up(up(outW, v.PX) * outH, threads) : up(outW * outH, threads * v.PX);
	}

	// Moves the port to a device. Its kernels come from the worker as they're needed (Ready)
	bool Prepare(ID3D12Device* device)
	{
		if (port.device == device)
			return !port.failed;

		port = Port{};
		port.device = device;
		generation++;
		watchFailed = 0;
		port.increment = device->GetDescriptorHandleIncrementSize(D3D12_DESCRIPTOR_HEAP_TYPE_CBV_SRV_UAV);
		// The dot product kernels: SPIR-V on D3D12OnVk, DXIL on the others, of the device's subgroup or wave size
		port.dxilDots = !D3D12OnVk::IsDevice(device);
		port.dotTable = (port.dxilDots ? WaveMatrix::DotWaveSize() : D3D12OnVk::DotSubgroupSize(device)) == 64;
		if (!(port.magic = CreateBuffer(4096)))
		{
			port.failed = true;
			Log::Error("Network port: creating its buffers failed, XeFG's shaders run");
		}

		return !port.failed;
	}

	// XeFG's descriptor for register reg of type type in the captured dispatch
	D3D12_GPU_DESCRIPTOR_HANDLE Descriptor(const Capture& c, D3D12_DESCRIPTOR_RANGE_TYPE type, UINT reg)
	{
		for (UINT i = 0; i < c.shader->params.size(); i++)
		{
			const auto& p = c.shader->params[i];
			auto arg = c.args.find(i);
			if (p.type != D3D12_ROOT_PARAMETER_TYPE_DESCRIPTOR_TABLE || arg == c.args.end())
				continue;
			for (const auto& r : p.ranges)
				if (r.type == type && r.space == 0 && reg >= r.base && reg - r.base < r.count)
					return { arg->second.value + uint64_t(r.offset + reg - r.base) * port.increment };
		}
		return { 0 };
	}

	constexpr auto Srv = D3D12_DESCRIPTOR_RANGE_TYPE_SRV;
	constexpr auto Uav = D3D12_DESCRIPTOR_RANGE_TYPE_UAV;

	// XeFG's root constants (b0) of the captured dispatch
	const std::vector<uint32_t>* Constants(const Capture& c)
	{
		for (UINT i = 0; i < c.shader->params.size(); i++)
		{
			const auto& p = c.shader->params[i];
			auto arg = c.args.find(i);
			if (p.type == D3D12_ROOT_PARAMETER_TYPE_32BIT_CONSTANTS && p.reg == 0 && p.space == 0 && arg != c.args.end())
				return &arg->second.constants;
		}
		return nullptr;
	}

	// XeFG's root constants of every captured dispatch, at least count words each
	bool AllConstants(const std::vector<Capture>& c, const std::vector<uint32_t>* (&k)[Layers], const uint32_t (&count)[Layers])
	{
		for (uint32_t i = 0; i < Layers; i++)
			if (k[i] = Constants(c[i]); !k[i] || k[i]->size() < count[i])
				return false;
		return true;
	}

	void UavBarrier(ID3D12GraphicsCommandList* list)
	{
		D3D12_RESOURCE_BARRIER b{ D3D12_RESOURCE_BARRIER_TYPE_UAV };
		barrier(list, 1, &b);
	}

	void Use(ID3D12GraphicsCommandList* list, const Kernel& kernel)
	{
		setRootSignature(list, kernel.rootSignature.Get());
		setPipelineState(list, kernel.pso.Get());
	}

	// The cooperative matrices of list's device have the kernels' layout. Until the self-test has answered they don't:
	// it's recorded into list once its kernel is there, and read on a later recording, when the GPU has run it
	bool MatricesTested(ID3D12GraphicsCommandList* list)
	{
		std::scoped_lock guard(lock);
		ComPtr<ID3D12Device> device;
		if (FAILED(list->GetDevice(IID_PPV_ARGS(&device))) || !Prepare(device.Get()))
			return false;

		constexpr uint32_t Words = 33, Sentinel = 0xD0E5 | 32 << 16, WaitFrames = 240;
		if (port.matrixTest == MatrixTest::NotRun && Ready(device.Get(), { B(PortMatrixSelfTest) }))
		{
			D3D12_HEAP_PROPERTIES heap{ D3D12_HEAP_TYPE_READBACK };
			D3D12_RESOURCE_DESC desc{ D3D12_RESOURCE_DIMENSION_BUFFER, 0, 4096, 1, 1, 1, DXGI_FORMAT_UNKNOWN, { 1, 0 },
				D3D12_TEXTURE_LAYOUT_ROW_MAJOR, D3D12_RESOURCE_FLAG_ALLOW_UNORDERED_ACCESS };
			// Only D3D12OnVk takes a shader's writes into mapped memory, and only it has cooperative matrices
			if (FAILED(device->CreateCommittedResource(&heap, D3D12_HEAP_FLAG_NONE, &desc, D3D12_RESOURCE_STATE_COMMON,
				nullptr, IID_PPV_ARGS(&port.matrixTestOut))))
			{
				port.matrixTest = MatrixTest::Failed;
				Log::Error("Network port: creating the matrix self-test's buffer failed, XeFG's shaders run");
				return false;
			}

			Use(list, K(PortMatrixSelfTest));
			setUav(list, 0, port.matrixTestOut->GetGPUVirtualAddress());
			dispatch(list, 1, 1, 1);
			UavBarrier(list);
			port.matrixTest = MatrixTest::Recorded;
		}
		else if (port.matrixTest == MatrixTest::Recorded)
		{
			const uint32_t* words = nullptr;
			if (FAILED(port.matrixTestOut->Map(0, nullptr, reinterpret_cast<void**>(const_cast<uint32_t**>(&words)))))
				words = nullptr;

			if (words && words[Words - 1] == Sentinel)
			{
				const auto all = [words](uint32_t code)
					{ return std::all_of(words, words + Words - 1, [code](uint32_t w) { return w >> 16 == code; }); };
				const bool rdna4 = all(0x600D), rdna3 = all(0x600E), ok = rdna4 || rdna3;
				port.matrixTest = ok ? MatrixTest::Passed : MatrixTest::Failed;
				port.matrixLayout = rdna3 ? MatrixLayout::Rdna3 : MatrixLayout::Rdna4;
#ifdef WMMA_EMULATION
				char setting[8]{};
				if (rdna4 && GetEnvironmentVariableA("DLSSG_TO_XEFG_COOP_RDNA3_EMU", setting, sizeof(setting)) &&
					setting[0] == '1')
					port.matrixLayout = MatrixLayout::Rdna3Emulated;
#endif
				if (ok)
					Log::Info("Network port: cooperative matrices have the kernels' {} layout",
						port.matrixLayout == MatrixLayout::Rdna4 ? "RDNA4" :
						port.matrixLayout == MatrixLayout::Rdna3 ? "RDNA3" : "RDNA3 (emulated by shuffles)");
				else
					Log::Warn("Network port: cooperative matrices have another layout ({:08X} {:08X} .. {:08X}), XeFG's "
						"shaders run", words[0], words[1], words[31]);
			}
			else if (!words || ++port.matrixTestFrames > WaitFrames)
			{
				port.matrixTest = MatrixTest::Failed;
				Log::Warn("Network port: the cooperative matrix self-test never answered, XeFG's shaders run");
			}
		}

		return port.matrixTest == MatrixTest::Passed;
	}

	// halo: rows of zeros around the image (the U-Net's pooling convs read 2 past it)
	bool EnsureTensor(Tensor& t, uint32_t width, uint32_t height, uint32_t channels, uint32_t halo = 2)
	{
		if (t.buffer && t.width == width && t.height == height && t.channels == channels && t.rows == height + halo)
			return true;
		if (t.buffer)
			port.retired.push_back(std::move(t.buffer));
		t = { nullptr, width, height, channels, (width + 15) / 16 * 16 + 18, height + halo };
		// The tail takes the reads of pixels past the image and the convs' stores of lanes outside it
		t.buffer = CreateBuffer(uint64_t(channels / 16) * t.rows * t.padded * 16 + 65536);
		return t.buffer != nullptr;
	}

	// One repacking dispatch (PortCoarse.hlsl KIND 10..15): count threads, XeFG's buffers t0 / t1 -> out
	void Repack(ID3D12GraphicsCommandList* list, const Kernel& kernel, ID3D12Resource* out, uint32_t count,
		uint32_t cout, uint32_t chunks, uint32_t group, D3D12_GPU_DESCRIPTOR_HANDLE t0, D3D12_GPU_DESCRIPTOR_HANDLE t1 = {})
	{
		Use(list, kernel);
		const uint32_t constants[4] = { count, cout, chunks, group };
		setConstants(list, 0, 4, constants, 0);
		setTable(list, 1, t0);
		setTable(list, 2, t1.ptr ? t1 : t0);
		setUav(list, 3, out->GetGPUVirtualAddress());
		dispatch(list, (count + 63) / 64, 1, 1);
	}

	// A layer's buffers; the ones it had (another weight layout's) may still be in flight
	bool CreateLayer(Part& part, uint32_t i, uint64_t weightBytes, uint64_t paramBytes)
	{
		if (part.weights[i])
			port.retired.push_back(std::move(part.weights[i]));
		if (part.params[i])
			port.retired.push_back(std::move(part.params[i]));
		part.weights[i] = CreateBuffer(weightBytes);
		part.params[i] = CreateBuffer(paramBytes);
		return part.weights[i] && part.params[i];
	}

	// Whether part's weights are repacked for path's kernels: the LinAlg 16x32x8 ones take other tiles than the rest
	bool Repacked(const Part& part, Path path)
	{
		return part.repacked && part.k32 == K32(path);
	}

	// The repacked buffers are read-only from here on: after each ExecuteCommandLists they decay to common and get
	// promoted on reads
	void ToRead(ID3D12GraphicsCommandList* list, Part& part, bool k32)
	{
		part.k32 = k32;
		std::vector<D3D12_RESOURCE_BARRIER> barriers;
		for (uint32_t i = 0; i < UNetLayers; i++)
			for (ID3D12Resource* r : { part.weights[i].Get(), part.params[i].Get() })
				if (r)
				{
					D3D12_RESOURCE_BARRIER b{ D3D12_RESOURCE_BARRIER_TYPE_TRANSITION };
					b.Transition = { r, D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES, D3D12_RESOURCE_STATE_UNORDERED_ACCESS,
						D3D12_RESOURCE_STATE_NON_PIXEL_SHADER_RESOURCE };
					barriers.push_back(b);
				}
		barrier(list, UINT(barriers.size()), barriers.data());
		part.repacked = true;
	}

	// One of the port's 3x3 convs (PortConv.hlsl, PortConvDot.comp / .hlsl) from tensor src to dst, UAV barrier after it
	void RecordConv(ID3D12GraphicsCommandList* list, Path path, const Kernel& kernel, const ConvConfig& cfg,
		const Tensor& src, const Tensor& dst, ID3D12Resource* weights, ID3D12Resource* params, uint32_t posScale,
		uint32_t shifts, uint32_t clamp)
	{
		Use(list, kernel);
		const bool dot = path == Path::DotProduct;
		const uint32_t unitsX = dot ? 0 : ((dst.width + 15) / 16 + cfg.MT - 1) / cfg.MT;
		const uint32_t k[12] = { dst.width, dst.height, dst.padded, posScale, shifts, unitsX, src.height, src.padded,
			clamp, 0, 0, 0 };
		setConstants(list, 0, 12, k, 0);
		setUav(list, 1, src.buffer->GetGPUVirtualAddress());
		setSrv(list, 2, weights->GetGPUVirtualAddress());
		setSrv(list, 3, params->GetGPUVirtualAddress());
		setUav(list, 4, dst.buffer->GetGPUVirtualAddress());
		if (path == Path::AmdIntrinsics)
			setUav(list, 5, port.magic->GetGPUVirtualAddress());
		if (dot)
		{
			// Pixels of the row-major image and OC output channels per group
			const uint32_t pixels = cfg.LANES * cfg.WAVES / cfg.KSPLIT * cfg.PX;
			dispatch(list, (dst.width * dst.height + pixels - 1) / pixels, dst.channels / cfg.OC, 1);
		}
		else
		{
			const uint32_t perGroup = cfg.WAVES / cfg.KSPLIT;
			dispatch(list, (unitsX * dst.height + perGroup - 1) / perGroup, dst.channels / 16 / cfg.NT, 1);
		}
		UavBarrier(list);
	}

	// XeFG's weights of the coarse net -> the port's layouts, on the GPU, once, in the game's list ahead of the chain
	bool RepackCoarse(ID3D12GraphicsCommandList* list, const std::vector<Capture>& c, bool k32)
	{
		Profile::Part profilePart("repack");
		auto& part = port.coarse;
		for (uint32_t i = 0; i < Layers; i++)
		{
			const auto& l = c[i];
			const auto w = Descriptor(l, Srv, i == 8 ? 2 : 1);
			const auto bias = Descriptor(l, Srv, i == 8 ? 3 : 2);
			const auto neg = Descriptor(l, Srv, 3);
			if (!w.ptr || !bias.ptr || (i < 8 && !neg.ptr))
				return false;

			const uint32_t cout = i == 0 ? 128 : i == 8 ? 20 : 224, chunks = i == 1 ? 7 : 14;
			// The 3x3 convs' tiles: 9 taps of 16 bytes per chunk and output channel, or (k32) 6 steps of 32
			const uint64_t weightBytes = i == 0 ? 128 * 9 * 4 : i == 8 ? 20 * 56 * 4 :
				uint64_t(cout) * chunks * (k32 ? 6 * 32 : 9 * 16);
			if (!CreateLayer(part, i, weightBytes, i == 8 ? 20 * 4 : cout * 8))
				return false;

			const uint32_t dwords = uint32_t(weightBytes / 4);
			if (i == 0)
				Repack(list, K(PortRepack6468), part.weights[i].Get(), dwords, cout, 0, 0, w);
			else if (i == 8)
				Repack(list, K(PortRepackHead), part.weights[i].Get(), dwords, cout, 0, 0, w);
			else
				Repack(list, k32 ? K(PortRepackConvK32) : K(PortRepackConv), part.weights[i].Get(), dwords, cout, chunks,
					8, w);

			if (i == 8)
				Repack(list, K(PortRepackHeadBias), part.params[i].Get(), 20, 20, 0, 0, bias);
			else
				Repack(list, K(PortRepackParams), part.params[i].Get(), cout, cout, 0, 0, bias, neg);
		}
		ToRead(list, part, k32);
		return true;
	}

	// NotReady: kernels are still being created, nothing recorded
	enum class Result { Failed, NotReady, Done };

	// Controlled-loss reuse between evaluations (DeepReuse): a part, or the U-Net's deep layers, runs on one call of
	// every 2 to 6 and the others keep what it wrote last. The key is what has to stay the same for that output to be
	// there and fit: sizes, and for a part XeFG's output descriptor (the U-Net's deep tensors are the port's own). A new key runs it in full again, so a resize, or XeFG writing
	// a part's output to another texture each frame, never reads a stale or foreign buffer
	// The camera's rotation per real frame (change of its forward and right axes), from NetworkPort::Camera. Valid once
	// two frames with axes were seen
	struct CameraMotion
	{
		float forward[3]{}, right[3]{};
		float turn[6]{};
		bool axes = false, valid = false;
		uint64_t frame = 0;
		// Delta FG: the last 3 turns and their average, what reuse compares (Reuse::TurnSteps)
		float history[3][6]{};
		uint32_t turns = 0;
		float smooth[6]{};
	} cameraMotion;
	std::mutex cameraLock;

	// How far the rotation per frame (averaged over 3 real frames) may move from the one of the last full run for each
	// step reuse comes down (Reuse::TurnSteps): DLSSG_TO_XEFG_REUSE_MOTION, in units of the axes' change per frame
	// (about radians, 0.01 is ~16 px a frame at 2560 wide and 90 degrees), 0.01 by default, 0 never
	float ReuseMotionLimit()
	{
		return Plugin::options.reuseMotion;
	}

	struct Reuse
	{
		const char* name;
		const std::atomic<int32_t>* setting; // Plugin::options' N, changeable while the game runs
		bool read = false;
		uint32_t every = 1, calls = 0, changes = 0;
		uint64_t key = 0;
		bool full = false;
		float turn[6]{};    // the camera's turn per frame at the last full run
		uint32_t forced = 0, skipped = 0, evaluated = 0;

		// Delta FG: how many steps the reuse comes down because the camera turns differently than at the last full run
		// (the reused outputs would place things wrong): one per ReuseMotionLimit() of change, on the turn averaged
		// over the last 3 real frames so that uneven mouse movement doesn't count. The person (17 dic): gradual, and
		// only where the ghosting would be noticeable
		uint32_t TurnSteps()
		{
			std::scoped_lock guard(cameraLock);
			const float step = ReuseMotionLimit();
			if (!cameraMotion.valid || step <= 0.0f)
				return 0;
			float d = 0.0f;
			for (int i = 0; i < 6; i++)
				d = (std::max)(d, std::abs(cameraMotion.smooth[i] - turn[i]));
			return uint32_t((std::min)(d / step, 8.0f));
		}

		void FullRun()
		{
			std::scoped_lock guard(cameraLock);
			std::copy(std::begin(cameraMotion.smooth), std::end(cameraMotion.smooth), turn);
		}

		// Nothing kept may be reused: the next evaluation runs in full
		void Reset() { full = false; }

		bool Due(uint64_t now)
		{
			const bool reused = DueInner(now);
			if (every > 1 && ++evaluated == 1000)
			{
				Log::Info("Reuse: {}: {} of 1000 evaluations reused, {} run in full sooner for the camera's turns", name,
					skipped, forced);
				evaluated = skipped = forced = 0;
			}
			if (reused)
				skipped++;
			return reused;
		}

		bool DueInner(uint64_t now)
		{
			const int32_t n = setting->load();
			const uint32_t wanted = n >= 2 && n <= 6 ? uint32_t(n) : 1;
			if (!read || wanted != every)
			{
				// A new N starts with a full run
				read = true;
				every = wanted, full = false;
				Log::Info("Reuse: {} runs on 1 of every {} evaluations", name, every);
			}
			if (every <= 1)
			{
				full = false;
				return false;
			}

			if (!full || key != now)
			{
				if (full && ++changes == 64)
					Log::Info("Reuse: {} keeps changing its buffers, it runs every time", name);
				full = true, key = now, calls = 0;
				FullRun();
				return false;
			}
			// Every N evaluations a full run; sooner, down to every one, the more the camera's turn changed
			const uint32_t steps = ++calls < every ? TurnSteps() : 0;
			const uint32_t allowed = every > steps ? every - steps : 1;
			if (calls >= allowed)
			{
				if (calls < every)
					forced++;
				calls = 0;
				FullRun();
			}
			return calls != 0;
		}
	};

	// DLSSG_TO_XEFG_DEEP_REUSE: keep the output of layer 6 between full runs.
	// One per generated frame position of a pair (DeepSlots)
	Reuse deepReuse[] = { { "the fusion U-Net's deep layers", &Plugin::options.deepReuse },
		{ "the fusion U-Net's deep layers (2nd frame of a pair)", &Plugin::options.deepReuse },
		{ "the fusion U-Net's deep layers (3rd frame of a pair)", &Plugin::options.deepReuse },
		{ "the fusion U-Net's deep layers (4th frame of a pair)", &Plugin::options.deepReuse },
		{ "the fusion U-Net's deep layers (5th frame of a pair)", &Plugin::options.deepReuse } };
	static_assert(std::size(deepReuse) == DeepSlots);

	// What a reused output depends on besides the sizes: the interpolation time the nets get (a chosen one, or with
	// unshared flow nets at 3X and up each frame position's own) must be the same
	uint64_t TimeKey(const Recording& r, bool position)
	{
		uint32_t bits = 0;
		std::memcpy(&bits, &r.time, sizeof(bits));
		return (uint64_t(bits) << 8) | (position ? r.slot + 1 : 0);
	}
	// DLSSG_TO_XEFG_COARSE_REUSE: the coarse flow net but its head (its 1/64 flows, which the refinement net corrects)
	Reuse coarseReuse{ "the coarse flow net", &Plugin::options.coarseReuse };
	// DLSSG_TO_XEFG_REFINE_REUSE: the refinement flow net's 3x3 convs at 1/8 but the first (stride 2) one; its input
	// layer, that conv and its head (on the reused last output + the fresh first one) run every time
	Reuse refineReuse{ "the refinement flow net's deep convs", &Plugin::options.refineReuse };

	// Set by NetworkPort::ResetReuse (a reset, a skipped pair, a new XeFG context, another multiplier): every reused
	// part runs in full next, so nothing from before it is shown
	std::atomic_bool reuseReset = false;

	void ApplyReuseReset()
	{
		if (!reuseReset.exchange(false))
			return;
		for (auto& deep : deepReuse)
			deep.Reset();
		coarseReuse.Reset();
		refineReuse.Reset();
	}

	// On reuse, layer 7 reads the cached output of 6 and the current output of 1.
	// Layers 2-5 only feed the cached branch, so none of their work reaches the output.
	constexpr uint32_t DeepFirst = 2, DeepLast = 6;

	uint64_t Mix(uint64_t a, uint64_t b) { return (a ^ b) * 0x100000001b3ull + (a >> 29); }

	// The captured coarse net, the port's way. Failed: nothing recorded
	Result RecordCoarse(Recording& r)
	{
		Profile::Part profilePart("coarse");
		// Before any descriptor offset: it sets the descriptor size
		ComPtr<ID3D12Device> device;
		if (FAILED(r.list->GetDevice(IID_PPV_ARGS(&device))) || !Prepare(device.Get()))
			return Result::Failed;

		const auto& c = r.captured;
		const std::vector<uint32_t>* k[Layers];
		const auto features = Descriptor(c[0], Srv, 0);
		const auto flow = Descriptor(c[8], Uav, 0);
		if (!AllConstants(c, k, { 12, 11, 11, 11, 11, 11, 11, 11, 9 }) || !features.ptr || !flow.ptr)
			return Result::Failed;

		const auto& k0 = *k[0];
		const uint32_t w0 = k0[4], h0 = k0[5], w1 = (*k[1])[4], h1 = (*k[1])[5];
		// Reused: the stem and the 3x3 convs are left out, the head runs on their last outputs t[7] and t[1] (the
		// port's own buffers) into this evaluation's flow buffer, which XeFG alternates between frames
		const bool reuse = Repacked(port.coarse, r.path) && port.coarse.tensors[7].width == w1 &&
			port.coarse.tensors[7].height == h1 &&
			(ApplyReuseReset(), coarseReuse.Due(Mix(Mix(Mix(w0, h0), Mix(w1, h1)), TimeKey(r, !r.pair && r.slots > 1))));
		const int sizeClass = CoarseSizeClass(w1);
		const Blob convDown = ConvBlob(r.path, ConvKind::Stride2In112, sizeClass);
		const Blob conv = ConvBlob(r.path, ConvKind::In224, sizeClass);
		const bool k32 = K32(r.path);
		if (!Ready(device.Get(), { B(PortCoarseIn), B(PortCoarseHead), B(PortRepack6468),
			k32 ? B(PortRepackConvK32) : B(PortRepackConv), B(PortRepackParams), B(PortRepackHead),
			B(PortRepackHeadBias), convDown, conv }))
			return Result::NotReady;

		auto& part = port.coarse;
		auto& t = part.tensors;
		if (!EnsureTensor(t[0], w0, h0, 128))
			return Result::Failed;
		for (uint32_t i = 1; i < 8; i++)
			if (!EnsureTensor(t[i], w1, h1, 224))
				return Result::Failed;

		auto list = r.list;
		if (!Repacked(part, r.path) && !RepackCoarse(list, c, k32))
			return Result::Failed;

		if (!part.logged)
		{
			part.logged = true;
			Log::Info("Network port ({}): coarse flow net {}x{} -> {}x{} -> {}x{} on the port's kernels",
				PathName(r.path), k0[2], k0[3], w0, h0, w1, h1);
		}

		UavBarrier(list);

		if (!reuse)
		{
		// 6468: features + t -> 128 channels
		Use(list, K(PortCoarseIn));
		const uint32_t c0[12] = { w0, h0, t[0].padded, k0[9], k0[10], k0[2], k0[3], k0[6], k0[7], k0[11],
			c[0].shader->clamp, 0 };
		setConstants(list, 0, 12, c0, 0);
		setTable(list, 1, features);
		setSrv(list, 2, part.weights[0]->GetGPUVirtualAddress());
		setSrv(list, 3, part.params[0]->GetGPUVirtualAddress());
		setUav(list, 4, t[0].buffer->GetGPUVirtualAddress());
		dispatch(list, (w0 * h0 + 63) / 64, 128 / 16, 1);
		UavBarrier(list);

		// 11764 and 12068 x6: 3x3 convs on wave matrices or dot products
		for (uint32_t i = 1; i < 8; i++)
			RecordConv(list, r.path, K(i == 1 ? convDown.data : conv.data),
				Config(r.path, i == 1 ? ConvKind::Stride2In112 : ConvKind::In224, sizeClass), t[i - 1], t[i],
				part.weights[i].Get(), part.params[i].Get(), (*k[i])[9], (*k[i])[10], c[i].shader->clamp);
		}

		// 6972: head on (last + first 224-channel tensor) -> XeFG's flow buffer
		const auto& kh = *k[8];
		Use(list, K(PortCoarseHead));
		const uint32_t ch[12] = { t[7].width, t[7].height, kh[2], kh[7], kh[8], t[7].padded, t[1].padded,
			c[8].shader->clamp, 0, 0, 0, 0 };
		setConstants(list, 0, 12, ch, 0);
		setUav(list, 1, t[7].buffer->GetGPUVirtualAddress());
		setUav(list, 2, t[1].buffer->GetGPUVirtualAddress());
		setSrv(list, 3, part.weights[8]->GetGPUVirtualAddress());
		setSrv(list, 4, part.params[8]->GetGPUVirtualAddress());
		setTable(list, 5, flow);
		dispatch(list, kh[2] / 2 * t[7].height, 1, 1);
		UavBarrier(list);
		return Result::Done;
	}

	// XeFG's weights of the refinement net's layers 0..7 -> the port's layouts (5860 reads XeFG's own)
	bool RepackRefine(ID3D12GraphicsCommandList* list, const std::vector<Capture>& c, bool k32)
	{
		Profile::Part profilePart("repack");
		auto& part = port.refine;
		for (uint32_t i = 0; i < 8; i++)
		{
			const auto w = Descriptor(c[i], Srv, 1), bias = Descriptor(c[i], Srv, 2), neg = Descriptor(c[i], Srv, 3);
			if (!w.ptr || !bias.ptr || !neg.ptr)
				return false;

			const uint32_t cout = i == 0 ? 32 : 64, chunks = i == 1 ? 2 : 4;
			const uint64_t weightBytes = i == 0 ? cout * 10 * 8 : uint64_t(cout) * chunks * (k32 ? 6 * 32 : 9 * 16);
			// The 16x32x8 input kernel's last A row reads 16 bytes past 16432's weights
			if (!CreateLayer(part, i, weightBytes + (i == 0 ? 16 : 0), cout * 8))
				return false;

			if (i == 0)
				Repack(list, K(PortRepack16432), part.weights[i].Get(), uint32_t(weightBytes / 4), cout, 0, 0, w);
			else
				Repack(list, k32 ? K(PortRepackConvK32) : K(PortRepackConv), part.weights[i].Get(),
					uint32_t(weightBytes / 4), cout, chunks, 16, w);
			Repack(list, K(PortRepackParams), part.params[i].Get(), cout, cout, 0, 0, bias, neg);
		}
		ToRead(list, part, k32);
		return true;
	}

	// The captured refinement net, the port's way. Failed: nothing recorded
	Result RecordRefine(Recording& r)
	{
		Profile::Part profilePart("refine");
		ComPtr<ID3D12Device> device;
		if (FAILED(r.list->GetDevice(IID_PPV_ARGS(&device))) || !Prepare(device.Get()))
			return Result::Failed;

		const auto& c = r.captured;
		const std::vector<uint32_t>* k[Layers];
		const auto flow = Descriptor(c[0], Srv, 0), features = Descriptor(c[0], Srv, 4);
		const auto headWeights = Descriptor(c[8], Srv, 2), headBias = Descriptor(c[8], Srv, 3);
		const auto out = Descriptor(c[8], Uav, 0);
		if (!AllConstants(c, k, { 12, 11, 11, 11, 11, 11, 11, 11, 9 }) || !flow.ptr || !features.ptr ||
			!headWeights.ptr || !headBias.ptr || !out.ptr)
			return Result::Failed;

		const auto& k0 = *k[0];
		const uint32_t w0 = k0[4], h0 = k0[5], w1 = (*k[1])[4], h1 = (*k[1])[5];
		for (uint32_t i = 2; i < 8; i++)
			if ((*k[i])[4] != w1 || (*k[i])[5] != h1)
				return Result::Failed;

		const int sizeClass = RefineSizeClass(w1);
		const bool k32 = K32(r.path);
		const Blob in = r.path == Path::LinAlg ? LinAlgRefineIn() : r.path == Path::CooperativeMatrix ? CoopRefineIn()
			: r.path == Path::DotProduct ? B(PortRefineInDot) : RefineInBlob();
		const Blob convDown = ConvBlob(r.path, ConvKind::Stride2In32, sizeClass);
		const Blob conv = ConvBlob(r.path, ConvKind::In64, sizeClass);
		if (!Ready(device.Get(), { B(PortRefineHead), B(PortRepack16432), k32 ? B(PortRepackConvK32) : B(PortRepackConv),
			B(PortRepackParams), in, convDown, conv }))
			return Result::NotReady;

		auto& part = port.refine;
		auto& t = part.tensors;
		if (!EnsureTensor(t[0], w0, h0, 32))
			return Result::Failed;
		for (uint32_t i = 1; i < 8; i++)
			if (!EnsureTensor(t[i], w1, h1, 64))
				return Result::Failed;

		auto list = r.list;
		const bool wasRepacked = Repacked(part, r.path);
		if (!wasRepacked && !RepackRefine(list, c, k32))
			return Result::Failed;

		// Reused: convs 2 to 7 are left out, the head takes their last output t[7] (the port's own buffer, written by
		// nothing else) and this evaluation's t[1]. Same key and protections as the coarse net's
		ApplyReuseReset();
		const bool reuse = wasRepacked &&
			refineReuse.Due(Mix(Mix(Mix(w0, h0), Mix(w1, h1)), TimeKey(r, !r.pair && r.slots > 1)));

		if (!part.logged)
		{
			part.logged = true;
			Log::Info("Network port ({}): refinement flow net {}x{} -> {}x{} on the port's kernels",
				PathName(r.path), w0, h0, w1, h1);
		}

		UavBarrier(list);

		// 16432: warped features + 1/4 flow + t -> 32 channels, on wave matrices or (one thread per pixel and 16
		// channels) dot products
		Use(list, K(in.data));
		uint32_t c0[16] = {};
		std::copy_n(k0.begin(), 12, c0);
		c0[12] = t[0].padded, c0[13] = (w0 + 15) / 16;
		setConstants(list, 0, 16, c0, 0);
		setTable(list, 1, flow);
		setTable(list, 2, features);
		setSrv(list, 3, part.weights[0]->GetGPUVirtualAddress());
		setSrv(list, 4, part.params[0]->GetGPUVirtualAddress());
		setUav(list, 5, t[0].buffer->GetGPUVirtualAddress());
		if (r.path == Path::AmdIntrinsics)
			setUav(list, 6, port.magic->GetGPUVirtualAddress());
		if (r.path == Path::DotProduct)
			dispatch(list, (w0 * h0 + 63) / 64, 32 / 16, 1);
		else
			dispatch(list, (c0[13] * h0 + 3) / 4, 1, 1);
		UavBarrier(list);

		// 20336 and 20832 x6
		for (uint32_t i = 1; i < (reuse ? 2u : 8u); i++)
			RecordConv(list, r.path, K(i == 1 ? convDown.data : conv.data),
				Config(r.path, i == 1 ? ConvKind::Stride2In32 : ConvKind::In64, sizeClass), t[i - 1], t[i],
				part.weights[i].Get(), part.params[i].Get(), (*k[i])[9], (*k[i])[10], c[i].shader->clamp);

		// 5860: head on (last + first 64-channel tensor) -> XeFG's flow buffer
		const auto& kh = *k[8];
		Use(list, K(PortRefineHead));
		uint32_t ch[16] = {};
		std::copy_n(kh.begin(), (std::min)(kh.size(), size_t(12)), ch);
		// XeFG's threads: 8 x 8 per group of its dispatch
		const uint32_t gx = c[8].groups[0] * 8, gy = c[8].groups[1] * 8;
		ch[12] = t[7].padded, ch[13] = t[1].padded, ch[14] = h1, ch[15] = gx | gy << 16;
		setConstants(list, 0, 16, ch, 0);
		setUav(list, 1, t[7].buffer->GetGPUVirtualAddress());
		setUav(list, 2, t[1].buffer->GetGPUVirtualAddress());
		setTable(list, 3, headWeights);
		setTable(list, 4, headBias);
		setTable(list, 5, out);
		dispatch(list, (gx * (std::min)(kh[5] / 2, gy) * 4 + 63) / 64, 1, 1);
		UavBarrier(list);
		return Result::Done;
	}

	// The U-Net's layers: channels, kind, the layer whose output an up layer adds (-1: XeFG's input texture)
	// XeFG's state on the list as it set it (defined below)
	void Apply(ID3D12GraphicsCommandList* list, ID3D12RootSignature* rootSignature, ID3D12PipelineState* pso,
		const std::map<UINT, Arg>& args);

	// Delta FG: the Debug section's measurements for the ideas of xefg/XEFG_A_FONDO.md (DeltaWatch.comp), one option
	// each, changeable while the game runs. They only read what XeFG and the port write and add into the port's
	// counters: the frames don't change. SPIR-V kernels, so only on the D3D12OnVk device. Averages of about 10 s go to
	// the log
	namespace Watch
	{
		// What an evaluation measured; Ran: some kernel added into the counters
		enum : uint32_t { Agree = 1, Luma = 2, UNet = 4, UNetReused = 8, Ran = 16, UNetPair = 32, Layer0 = 64,
			Layer0Pair = 128 };

		struct Sums
		{
			uint64_t agree[18]{}; // DeltaWatch.comp's N[0 .. 17]
			uint32_t agreeFrames = 0;
			uint64_t lumaTexels = 0, lumaDiffer = 0;
			uint32_t lumaPairs = 0, lumaSame = 0, framesSame = 0;
			uint32_t rectMoved = 0, swapped = 0, kept = 0; // 7296B's rects and descriptors against the pair before
			uint64_t tiles[2]{}, same[2]{}, nearby[2]{};     // every generated frame, those that reused the deep layers
			uint32_t unetFrames[2]{};
			uint64_t pairTiles = 0, pairSame = 0;            // U-Net input against the pair's previous frame
			uint32_t pairFrames = 0;
			uint64_t layer0Blocks[2]{}, layer0Same[2]{};     // layer 0's output: same position, the pair's previous frame
			uint32_t layer0Frames[2]{};
			std::chrono::steady_clock::time_point since = std::chrono::steady_clock::now();
		};
		Sums sums; // lock

		// 7296B's last dispatch while measured: B's rect and the descriptors of A and B
		struct LumaSeen
		{
			bool valid = false;
			uint32_t rectB[4]{};
			uint64_t a = 0, b = 0;
		};
		LumaSeen lumaSeen; // lock

		double Percent(uint64_t part, uint64_t whole) { return whole ? 100.0 * double(part) / double(whole) : 0.0; }

		void Report()
		{
			auto& s = sums;
			if (s.agreeFrames)
			{
				const auto* a = s.agree;
				const auto line = [&](const char* what, uint32_t total, uint32_t first)
					{
						Log::Info("Watch: 6108B's 6 sources (4 warps, A and B) agree, {} generated frames, {}: {:.1f} % equal, "
							"{:.1f} % within 1 step of 10 bits, {:.1f} % within 2, {:.1f} % within 4, {:.1f} % within 8",
							s.agreeFrames, what, Percent(a[first], a[total]), Percent(a[first + 1], a[total]),
							Percent(a[first + 2], a[total]), Percent(a[first + 3], a[total]), Percent(a[first + 4], a[total]));
					};
				line("pixels", 0, 1);
				line("8x8 tiles (every pixel)", 6, 7);
				line("16x16 tiles (every pixel)", 12, 13);
			}
			if (s.lumaPairs)
				Log::Info("Watch: 7296B, {} pairs: A's luma = the previous pair's B luma, bit for bit, in {} ({:.4f} % of "
					"their texels differ); A = B (identical real frames) in {}. Against the pair before: B's rect isn't A's "
					"in {}, A's descriptor is the previous B's in {}, both descriptors the same in {}", s.lumaPairs,
					s.lumaSame, Percent(s.lumaDiffer, s.lumaTexels), s.framesSame, s.rectMoved, s.swapped, s.kept);
			for (int k = 0; k < 2; k++)
				if (s.unetFrames[k])
					Log::Info("Watch: U-Net input{}, {} generated frames: {:.1f} % of its 8x8 tiles identical to the last "
						"frame at the same position, {:.1f} % with their 8 neighbours too", k ? " (frames that reused the "
						"deep layers)" : "", s.unetFrames[k], Percent(s.same[k], s.tiles[k]), Percent(s.nearby[k], s.tiles[k]));
			if (s.pairFrames)
				Log::Info("Watch: U-Net input against the previous generated frame of the same pair, {} generated frames: "
					"{:.1f} % of its 8x8 tiles identical", s.pairFrames, Percent(s.pairSame, s.pairTiles));
			for (int k = 0; k < 2; k++)
				if (s.layer0Frames[k])
					Log::Info("Watch: U-Net layer 0 output (after its int8 rounding), {} generated frames: {:.1f} % of its "
						"1 KB blocks (64 pixels, borders included) identical to {}", s.layer0Frames[k],
						Percent(s.layer0Same[k], s.layer0Blocks[k]), k ? "the previous generated frame of the same pair" :
						"the last generated frame at the same position");
			s = Sums{};
		}

		// The counters' growth over one evaluation, for what it measured
		void Add(const uint32_t (&d)[WatchState::Counters], uint32_t what)
		{
			auto& s = sums;
			if (what & Agree)
			{
				for (uint32_t i = 0; i < 18; i++)
					s.agree[i] += d[i];
				s.agreeFrames++;
			}
			if (what & Luma)
			{
				s.lumaPairs++;
				s.lumaTexels += uint64_t(d[20]) + d[22];
				s.lumaDiffer += uint64_t(d[21]) + d[23];
				s.lumaSame += d[20] && !d[21] && !d[23];
				s.framesSame += d[20] && !d[24] && !d[25];
			}
			if (what & UNetPair)
			{
				s.pairTiles += d[33], s.pairSame += d[34];
				s.pairFrames++;
			}
			for (int k = 0; k < 2; k++)
				if (what & (k ? Layer0Pair : Layer0))
				{
					s.layer0Blocks[k] += d[35 + 2 * k], s.layer0Same[k] += d[36 + 2 * k];
					s.layer0Frames[k]++;
				}
			if (what & UNet)
				for (int k = 0; k < ((what & UNetReused) ? 2 : 1); k++)
				{
					s.tiles[k] += d[30], s.same[k] += d[31], s.nearby[k] += d[32];
					s.unetFrames[k]++;
				}
		}

		// The slot about to be reused was recorded Slots evaluations ago
		void Collect(WatchState& w, uint32_t index)
		{
			auto& slot = w.slots[index];
			if (!slot.pending)
				return;
			slot.pending = false;
			constexpr uint32_t Bytes = WatchState::Counters * sizeof(uint32_t);
			const D3D12_RANGE range{ index * Bytes, (index + 1) * Bytes };
			uint8_t* mapped = nullptr;
			if (FAILED(w.readback->Map(0, &range, reinterpret_cast<void**>(&mapped))))
				return;
			uint32_t now[WatchState::Counters];
			memcpy(now, mapped + index * Bytes, Bytes);
			const D3D12_RANGE nothing{};
			w.readback->Unmap(0, &nothing);

			// Counters only grow: a read below the last one is of a copy the GPU hadn't made yet, left out
			uint32_t d[WatchState::Counters];
			for (uint32_t i = 0; i < WatchState::Counters; i++)
				if (int32_t(d[i] = now[i] - w.last[i]) < 0)
					return;
			std::copy_n(now, WatchState::Counters, w.last);
			Add(d, slot.what);
			if (std::chrono::steady_clock::now() - sums.since > std::chrono::seconds(10))
				Report();
		}

		// The counters and the readback ring of the port's device
		bool Counters(WatchState& w)
		{
			if (w.failed)
				return false;
			if (w.counters)
				return true;
			const D3D12_HEAP_PROPERTIES heap{ D3D12_HEAP_TYPE_READBACK };
			const D3D12_RESOURCE_DESC desc{ D3D12_RESOURCE_DIMENSION_BUFFER, 0,
				WatchState::Slots * WatchState::Counters * sizeof(uint32_t), 1, 1, 1, DXGI_FORMAT_UNKNOWN, { 1, 0 },
				D3D12_TEXTURE_LAYOUT_ROW_MAJOR, D3D12_RESOURCE_FLAG_NONE };
			w.counters = CreateBuffer(WatchState::Counters * sizeof(uint32_t));
			if (!w.counters || FAILED(port.device->CreateCommittedResource(&heap, D3D12_HEAP_FLAG_NONE, &desc,
				D3D12_RESOURCE_STATE_COPY_DEST, nullptr, IID_PPV_ARGS(&w.readback))))
			{
				w.failed = true;
				w.counters.Reset();
				Log::Error("Watch: its buffers couldn't be made, the measurements stay off");
				return false;
			}
			return true;
		}

		// A buffer of at least bytes; the one it replaces may still be in flight
		bool Ensure(ComPtr<ID3D12Resource>& buffer, uint64_t& size, uint64_t bytes)
		{
			if (buffer && size >= bytes)
				return true;
			if (buffer)
				port.retired.push_back(std::move(buffer));
			buffer = CreateBuffer(bytes);
			size = buffer ? bytes : 0;
			return buffer != nullptr;
		}

		// A measurement can run in this evaluation: on the D3D12OnVk device, its kernels created, the counters there
		bool Usable(ID3D12GraphicsCommandList* list, const std::vector<Blob>& blobs, uint32_t bits)
		{
			ComPtr<ID3D12Device> device;
			if ((watchFailed & bits) || FAILED(list->GetDevice(IID_PPV_ARGS(&device))) || !Prepare(device.Get()))
				return false;
			if (port.dxilDots)
			{
				static bool logged = false;
				if (!std::exchange(logged, true))
					Log::Info("Watch: the measurements only run with XeFG on vkd3d-proton's Vulkan device");
				return false;
			}
			return Counters(port.watch) && Ready(device.Get(), blobs);
		}

		// Before 6108B (XeFG's dispatch of x x y x z groups of 8x8 pixels), with what XeFG set for it: how far apart the
		// 6 sources it blends are, per pixel (DeltaWatch.comp, WATCH 0). True: recorded, XeFG's state is to be restored
		bool Sources(ID3D12GraphicsCommandList* list, Recording& r, UINT x, UINT y, UINT z)
		{
			const Capture c{ r.shader, r.rootSignature, r.pso, r.args, { x, y, z } };
			const auto* k = Constants(c);
			if (!k || k->size() < 18)
				return false;
			// The 4 warps (t1 .. t4) and A and B unwarped (t11, t12)
			constexpr UINT registers[6] = { 1, 2, 3, 4, 11, 12 };
			D3D12_GPU_DESCRIPTOR_HANDLE t[6];
			for (UINT i = 0; i < 6; i++)
				if (!(t[i] = Descriptor(c, Srv, registers[i])).ptr)
					return false;
			if (!Usable(list, { B(DeltaWatchAgree) }, 1))
				return false;

			Profile::Part profilePart("watch");
			Use(list, K(DeltaWatchAgree));
			setConstants(list, 0, 18, k->data(), 0);
			setUav(list, 1, port.watch.counters->GetGPUVirtualAddress());
			for (UINT i = 0; i < 6; i++)
				setTable(list, 2 + i, t[i]);
			dispatch(list, (x + 1) / 2, (y + 1) / 2, z);
			r.watch |= Agree | Ran;
			return true;
		}

		// 7296B (x x y groups) with the luma measurement around it (DeltaWatch.comp, WATCH 1): before it, the B luma its
		// outputs still hold from the pair before goes into the snapshot; after it, the A luma it wrote is compared with
		// that
		void LumaAround(ID3D12GraphicsCommandList* list, Recording& r, UINT x, UINT y, UINT z)
		{
			const Capture c{ r.shader, r.rootSignature, r.pso, r.args, { x, y, z } };
			const auto* k = Constants(c);
			const auto u0 = Descriptor(c, Uav, 0), u1 = Descriptor(c, Uav, 1);
			const uint32_t w1 = x * 8, h1 = y * 8, w0 = x * 2, h0 = y * 2;
			auto& w = port.watch;
			const bool on = k && k->size() >= 10 && u0.ptr && u1.ptr && z == 1 && Usable(list, { B(DeltaWatchLuma) }, 2) &&
				Ensure(w.luma, w.lumaBytes, (uint64_t(w1) * h1 + uint64_t(w0) * h0) * sizeof(uint32_t));
			const auto measure = [&](uint32_t mode)
				{
					Profile::Part profilePart("watch");
					const uint32_t kl[7] = { mode, (*k)[2], (*k)[3], w1, h1, w0, h0 };
					Use(list, K(DeltaWatchLuma));
					setConstants(list, 0, 7, kl, 0);
					setUav(list, 1, w.counters->GetGPUVirtualAddress());
					setUav(list, 2, w.luma->GetGPUVirtualAddress());
					setTable(list, 3, u0);
					setTable(list, 4, u1);
					dispatch(list, x, y, 1);
					UavBarrier(list);
				};

			if (on)
			{
				measure(0);
				Apply(list, r.rootSignature, r.pso, r.args);
			}
			dispatch(list, x, y, z);
			if (!on)
				return;
			UavBarrier(list);
			measure(1);
			Apply(list, r.rootSignature, r.pso, r.args);
			r.watch |= Luma | Ran;

			// A's rect (root constants 0 .. 3) and descriptor (t0) against B's (4 .. 7, t1) of the pair before
			const uint64_t a = Descriptor(c, Srv, 0).ptr, b = Descriptor(c, Srv, 1).ptr;
			if (lumaSeen.valid)
			{
				sums.rectMoved += !std::equal(k->begin(), k->begin() + 4, lumaSeen.rectB);
				sums.swapped += a == lumaSeen.b;
				sums.kept += a == lumaSeen.a && b == lumaSeen.b;
			}
			lumaSeen.valid = true;
			std::copy_n(k->begin() + 4, 4, lumaSeen.rectB);
			lumaSeen.a = a, lumaSeen.b = b;
		}

		// Before the U-Net (from RecordUNet, lock held): its input texture (W x H, 16 bytes a texel) against the last
		// one of the same generated frame position (of slots), per 8x8 tile, and that tile's neighbours (WATCH 2, 3)
		void UNetInput(ID3D12GraphicsCommandList* list, Recording& r, D3D12_GPU_DESCRIPTOR_HANDLE input, uint32_t W,
			uint32_t H, uint32_t slot, uint32_t slots, bool reused)
		{
			if (!Usable(list, { B(DeltaWatchUNet), B(DeltaWatchUNetNear) }, 4 | 8))
				return;
			auto& w = port.watch;
			const uint32_t tilesX = (W + 7) / 8, tilesY = (H + 7) / 8;
			const uint64_t bytes = uint64_t(W) * H * 16;
			const uint64_t eval = ++w.unetEval;
			// Another size or multiplier: the positions' snapshots are of other frames
			if (w.unetBytes != bytes || w.unetSlots != slots)
			{
				for (auto& b : w.unet)
					if (b)
						port.retired.push_back(std::move(b));
				std::fill(std::begin(w.primed), std::end(w.primed), false);
				std::fill(std::begin(w.unetAt), std::end(w.unetAt), 0);
				w.unetBytes = bytes, w.unetSlots = slots;
			}
			if ((!w.unet[slot] && !(w.unet[slot] = CreateBuffer(bytes))) ||
				!Ensure(w.flags, w.flagBytes, uint64_t(tilesX) * tilesY * sizeof(uint32_t)))
				return;

			Profile::Part profilePart("watch");
			const uint32_t kw[4] = { W, H, tilesX, tilesY };
			// Build 25: against the previous generated frame of the same pair (the previous evaluation, at the previous
			// position), before this position's snapshot is overwritten (WATCH 4)
			if (slot > 0 && w.unet[slot - 1] && w.unetAt[slot - 1] == eval - 1 && !(watchFailed & 16) &&
				Ready(port.device, { B(DeltaWatchUNetPair) }))
			{
				Use(list, K(DeltaWatchUNetPair));
				setConstants(list, 0, 4, kw, 0);
				setUav(list, 1, w.counters->GetGPUVirtualAddress());
				setUav(list, 2, w.unet[slot - 1]->GetGPUVirtualAddress());
				setTable(list, 3, input);
				dispatch(list, tilesX, tilesY, 1);
				UavBarrier(list);
				r.watch |= Ran | UNetPair;
			}
			for (const uint8_t* kernel : { DeltaWatchUNet, DeltaWatchUNetNear })
			{
				Use(list, K(kernel));
				setConstants(list, 0, 4, kw, 0);
				setUav(list, 1, w.counters->GetGPUVirtualAddress());
				setUav(list, 2, w.unet[slot]->GetGPUVirtualAddress());
				setUav(list, 3, w.flags->GetGPUVirtualAddress());
				setTable(list, 4, input);
				if (kernel == DeltaWatchUNet)
					dispatch(list, tilesX, tilesY, 1);
				else
					dispatch(list, (tilesX * tilesY + 63) / 64, 1, 1);
				UavBarrier(list);
			}
			// A position's first measurement only fills its snapshot
			r.watch |= Ran | (w.primed[slot] ? UNet | (reused ? UNetReused : 0) : 0);
			w.primed[slot] = true;
			w.unetAt[slot] = eval;
		}

		// Build 25: after the U-Net's layer 0 (from RecordUNet, lock held), its output tensor t (after the int8
		// requantization) per 1 KB block against this position's snapshot (the last frame there), which it then
		// overwrites, and first, at 3X and up, against the previous frame of the same pair (WATCH 5)
		void FirstLayer(ID3D12GraphicsCommandList* list, Recording& r, const Tensor& t, uint32_t slot, uint32_t slots)
		{
			if (!t.buffer || !Usable(list, { B(DeltaWatchLayer0) }, 32))
				return;
			auto& w = port.watch;
			const uint64_t bytes = t.buffer->GetDesc().Width & ~15ull;
			const uint32_t count = uint32_t(bytes / 16);
			const uint64_t eval = ++w.layer0Eval;
			if (w.layer0Bytes != bytes || w.layer0Slots != slots)
			{
				for (auto& b : w.layer0)
					if (b)
						port.retired.push_back(std::move(b));
				std::fill(std::begin(w.layer0At), std::end(w.layer0At), 0);
				w.layer0Bytes = bytes, w.layer0Slots = slots;
			}
			if (!count || (!w.layer0[slot] && !(w.layer0[slot] = CreateBuffer(bytes))))
				return;

			Profile::Part profilePart("watch");
			Use(list, K(DeltaWatchLayer0));
			const auto run = [&](ID3D12Resource* snapshot, uint32_t update, uint32_t base)
				{
					const uint32_t k[3] = { count, update, base };
					setConstants(list, 0, 3, k, 0);
					setUav(list, 1, w.counters->GetGPUVirtualAddress());
					setUav(list, 2, snapshot->GetGPUVirtualAddress());
					setUav(list, 3, t.buffer->GetGPUVirtualAddress());
					dispatch(list, (count + 63) / 64, 1, 1);
					UavBarrier(list);
				};
			if (slot > 0 && w.layer0[slot - 1] && w.layer0At[slot - 1] == eval - 1)
			{
				run(w.layer0[slot - 1].Get(), 0, 37);
				r.watch |= Ran | Layer0Pair;
			}
			// A position's first measurement only fills its snapshot
			const bool primed = w.layer0At[slot] != 0;
			run(w.layer0[slot].Get(), 1, 35);
			r.watch |= Ran | (primed ? Layer0 : 0);
			w.layer0At[slot] = eval;
		}

		// XeFG's dispatch of 6108B or 7296B, with the measurement of it that is on
		void Around(ID3D12GraphicsCommandList* list, Recording& r, UINT x, UINT y, UINT z)
		{
			const bool compose = r.shader->layer == Layer::Compose;
			if (!(compose ? Plugin::options.watchAgree : Plugin::options.watchLuma))
				return dispatch(list, x, y, z);

			std::scoped_lock guard(lock);
			if (!compose)
				return LumaAround(list, r, x, y, z);
			if (Sources(list, r, x, y, z))
				Apply(list, r.rootSignature, r.pso, r.args);
			dispatch(list, x, y, z);
		}

		// After an evaluation that measured: the counters into the next slot of the readback ring
		void End(Recording& r)
		{
			auto& w = port.watch;
			if (!(r.watch & Ran) || !w.counters)
				return;
			Collect(w, w.next);
			D3D12_RESOURCE_BARRIER b{ D3D12_RESOURCE_BARRIER_TYPE_TRANSITION };
			b.Transition = { w.counters.Get(), D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES,
				D3D12_RESOURCE_STATE_UNORDERED_ACCESS, D3D12_RESOURCE_STATE_COPY_SOURCE };
			barrier(r.list, 1, &b);
			constexpr uint32_t Bytes = WatchState::Counters * sizeof(uint32_t);
			r.list->CopyBufferRegion(w.readback.Get(), w.next * Bytes, w.counters.Get(), 0, Bytes);
			std::swap(b.Transition.StateBefore, b.Transition.StateAfter);
			barrier(r.list, 1, &b);
			w.slots[w.next] = { true, r.watch };
			w.next = (w.next + 1) % WatchState::Slots;
		}
	} // namespace Watch

	enum class UNetKind : uint8_t { Pool, Conv, Up };

	struct UNetLayer
	{
		uint32_t cin, cout;
		UNetKind kind;
		int skip;
	};

	constexpr UNetLayer UNetDefs[UNetLayers] = {
		{ 16, 16, UNetKind::Pool, 0 }, { 16, 32, UNetKind::Pool, 0 }, { 32, 64, UNetKind::Pool, 0 },
		{ 64, 128, UNetKind::Pool, 0 }, { 128, 64, UNetKind::Conv, 0 }, { 64, 64, UNetKind::Up, 2 },
		{ 64, 32, UNetKind::Conv, 0 }, { 32, 32, UNetKind::Up, 1 }, { 32, 16, UNetKind::Conv, 0 },
		{ 16, 16, UNetKind::Up, 0 }, { 16, 16, UNetKind::Conv, 0 }, { 16, 16, UNetKind::Up, -1 },
	};

	// Guard against a future skip connection reading a stale intermediate on reuse.
	static_assert([] {
		for (uint32_t i = DeepLast + 1; i < UNetLayers; ++i)
		{
			const auto& d = UNetDefs[i];
			if (d.kind == UNetKind::Up && d.skip >= int(DeepFirst) && d.skip < int(DeepLast))
				return false;
		}
		return true;
	}(), "U-Net reuse would skip a required input");

	// XeFG's U-Net weights -> the port's tiles, its scales and biases -> one buffer per layer (scale, then bias)
	bool RepackUNet(ID3D12GraphicsCommandList* list, const std::vector<Capture>& c, bool k32)
	{
		Profile::Part profilePart("repack");
		auto& part = port.unet;
		for (uint32_t i = 0; i < UNetLayers; i++)
		{
			const auto w = Descriptor(c[i], Srv, 1), scale = Descriptor(c[i], Srv, 2), bias = Descriptor(c[i], Srv, 3);
			if (!w.ptr || !scale.ptr || !bias.ptr)
				return false;

			const auto& d = UNetDefs[i];
			const uint32_t dwords = d.cout * d.cin * (k32 ? 6 * 2 : 9) / 4;
			if (!CreateLayer(part, i, uint64_t(dwords) * 4, d.cout * 8))
				return false;

			Repack(list, k32 ? K(PortRepackUNetK32) : K(PortRepackUNet), part.weights[i].Get(), dwords, d.cout, d.cin, 0,
				w);
			Repack(list, K(PortRepackUNetParams), part.params[i].Get(), 2 * d.cout, d.cout, 0, 0, scale, bias);
		}
		ToRead(list, part, k32);
		return true;
	}

	// The captured U-Net, the port's way: XeFG's input texture (R81, half resolution, 16 channels) -> its output
	// texture, the 11 textures between them (read by nothing else) stay unwritten. Failed: nothing recorded
	Result RecordUNet(Recording& r)
	{
		Profile::Part profilePart("unet");
		ComPtr<ID3D12Device> device;
		if (FAILED(r.list->GetDevice(IID_PPV_ARGS(&device))) || !Prepare(device.Get()))
			return Result::Failed;

		const auto& c = r.captured;
		const auto input = Descriptor(c[0], Srv, 0), output = Descriptor(c[11], Uav, 0);
		const std::vector<uint32_t>* k[UNetLayers];
		for (uint32_t i = 0; i < UNetLayers; i++)
			if (k[i] = Constants(c[i]); !k[i] || k[i]->size() < 2)
				return Result::Failed;
		if (!input.ptr || !output.ptr)
			return Result::Failed;

		// Sizes from the input's: pooling halves (rounding up), up layers take their skip's; XeFG's constants hold each
		// layer's input size for the pooling ones and the output size for the others
		uint32_t widths[UNetLayers], heights[UNetLayers];
		const auto layerSizes = [&](uint32_t inW, uint32_t inH, bool check)
			{
				uint32_t w = inW, h = inH;
				for (uint32_t i = 0; i < UNetLayers; i++)
				{
					const auto& d = UNetDefs[i];
					if (check && d.kind == UNetKind::Pool && ((*k[i])[0] != w || (*k[i])[1] != h))
						return false;
					if (d.kind == UNetKind::Pool)
						w = (w + 1) / 2, h = (h + 1) / 2;
					else if (d.kind == UNetKind::Up)
						w = d.skip < 0 ? inW : widths[d.skip], h = d.skip < 0 ? inH : heights[d.skip];
					if (check && d.kind != UNetKind::Pool && ((*k[i])[0] != w || (*k[i])[1] != h))
						return false;
					widths[i] = w, heights[i] = h;
				}
				return true;
			};
		const uint32_t XW = (*k[0])[0], XH = (*k[0])[1];
		if (!layerSizes(XW, XH, true))
			return Result::Failed;

		// Delta FG: the network at 3/4 or 1/2 of XeFG's input size (Plugin::Options::unetScale), on the SPIR-V dot
		// product kernels (DeltaUNetScale.h): XeFG's input texture resampled into the port's tensors, the last layer's
		// output interpolated into XeFG's output texture. Every layer at the smaller size, the size class of that size
		const bool dot = r.path == Path::DotProduct;
		const int32_t scale = std::clamp(Plugin::options.unetScale.load(), 0, 2);
		const bool scalable = dot && !port.dxilDots;
		// Even sizes, so that layer 0's pooling reads no further than the halo it's given
		const auto scaledSize = [&](uint32_t n) { return (std::max)(2u, (n * (scale == 1 ? 3 : 2) / 4 + 1) / 2 * 2); };
		const uint32_t W = scalable && scale ? scaledSize(XW) : XW, H = scalable && scale ? scaledSize(XH) : XH;
		const bool scaled = W != XW || H != XH;
		static int32_t loggedScale = 0;
		if (std::exchange(loggedScale, scale) != scale)
		{
			if (scale && !scalable)
				Log::Info("Network port: the U-Net only runs at a reduced resolution on the int8 dot product kernels "
					"on Vulkan, it stays at {}x{}", XW, XH);
			else
				Log::Info("Network port: fusion U-Net at {}x{} of XeFG's {}x{}", W, H, XW, XH);
		}
		if (scaled)
			layerSizes(W, H, false);

		const int sizeClass = UNetSizeClass(W, H);
		const auto& variants = UNetVariants(r.path)[sizeClass];
		const auto& dots = (port.dxilDots ? PortUNetDotDxilLayers : PortUNetDotLayers)[port.dotTable][sizeClass];
		const auto& scaledLayers = DeltaUNetScaleLayers[port.dotTable][sizeClass];
		const auto dotOf = [&](uint32_t i) -> const PortUNetDotVariant&
			{ return scaled && i == 0 ? scaledLayers.first : scaled && i == UNetLayers - 1 ? scaledLayers.last : dots[i]; };
		// A layer's kernel, and whether it computes the up layer's input itself
		const auto blobOf = [&](uint32_t i)
			{ return dot ? Blob{ dotOf(i).blob, dotOf(i).size } : Blob{ variants[i].blob, variants[i].size }; };
		const auto fused = [&](uint32_t i) { return dot ? dotOf(i).fused : variants[i].fused; };
		auto& part = port.unet;
		auto& t = part.tensors;

		// The SPIR-V paths' up pass is PortUNetUp.comp
		const bool vulkan = r.path == Path::CooperativeMatrix || (dot && !port.dxilDots);
		const Blob upKernel = vulkan ? B(PortUNetUpCoop) : B(PortUNetUp);
		const Blob upTexKernel = vulkan ? B(PortUNetUpTexCoop) : B(PortUNetUpTex);
		const bool k32 = K32(r.path);
		std::vector<Blob> wanted = { k32 ? B(PortRepackUNetK32) : B(PortRepackUNet), B(PortRepackUNetParams), upKernel,
			upTexKernel };
		for (uint32_t i = 0; i < UNetLayers; i++)
			wanted.push_back(blobOf(i));
		if (scaled)
			wanted.insert(wanted.end(), { B(DeltaUNetDown), B(DeltaUNetUpscale) });
		if (!Ready(device.Get(), wanted))
			return Result::NotReady;

		for (uint32_t i = 0; i < UNetLayers; i++)
		{
			const auto& d = UNetDefs[i];
			if (d.kind == UNetKind::Up && !fused(i) && !EnsureTensor(part.ups[i], widths[i], heights[i], d.cin, 4))
				return Result::Failed;
			if (i < UNetLayers - 1 && !EnsureTensor(t[i], widths[i], heights[i], d.cout, 4))
				return Result::Failed;
		}
		if (scaled)
			for (auto& s : part.reduced)
				if (!EnsureTensor(s, W, H, 16, 4))
					return Result::Failed;

		auto list = r.list;
		if (!Repacked(part, r.path) && !RepackUNet(list, c, k32))
			return Result::Failed;

		if (!part.logged)
		{
			part.logged = true;
			Log::Info("Network port ({}): fusion U-Net {}x{} on the port's kernels",
				PathName(r.path), W, H);
		}

		UavBarrier(list);

		// With several generated frames per pair (3X and up) each frame position has its own deep output, reused by
		// the same position of later pairs: the same interpolation time (a pair's frames differ in their time, and
		// the deep layers' output depends on it: sharing it within a pair flickered)
		const uint32_t slots = (std::min)(r.slots, DeepSlots), slot = (std::min)(r.slot, slots - 1);
		// Another multiplier: the positions' outputs kept are of an older run
		static uint32_t lastSlots = 0;
		if (std::exchange(lastSlots, slots) != slots)
			for (auto& d : deepReuse)
				d.Reset();
		Tensor& deep = slots > 1 ? part.deepSlots[slot] : t[DeepLast];
		if (slots > 1 && !EnsureTensor(deep, widths[DeepLast], heights[DeepLast], UNetDefs[DeepLast].cout, 4))
			return Result::Failed;
		ApplyReuseReset();
		const bool reuse = deepReuse[slot].Due(Mix(Mix(Mix(Mix(W, H), uint64_t(dot)), slots), TimeKey(r, false)));
		// Delta FG: the Debug section's measurement of how much of the input repeats (XeFG's own texture, at its size)
		if (Plugin::options.watchUNet)
			Watch::UNetInput(list, r, input, XW, XH, slot, slots, reuse);
		const auto tensorAt = [&](uint32_t i) -> const Tensor* { return i == DeepLast ? &deep : &t[i]; };
		const uint32_t position = slot; // Delta FG: the loop below has a slot of its own

		// Delta FG: XeFG's input -> layer 0's input (as layer 0 reads the texture) and the last up layer's skip (as it
		// reads it), both at the reduced size (DeltaUNetDown.comp)
		if (scaled)
		{
			const Tensor& in = part.reduced[0];
			Use(list, K(DeltaUNetDown));
			const uint32_t kd[12] = { XW, XH, W, H, in.padded, in.rows };
			setConstants(list, 0, 12, kd, 0);
			setUav(list, 1, in.buffer->GetGPUVirtualAddress());
			setUav(list, 2, part.reduced[1].buffer->GetGPUVirtualAddress());
			setUav(list, 3, in.buffer->GetGPUVirtualAddress()); // not read
			setTable(list, 4, input);
			dispatch(list, (in.padded * in.rows + 63) / 64, 1, 1);
			UavBarrier(list);
		}

		for (uint32_t i = 0; i < UNetLayers; i++)
		{
			if (reuse && i >= DeepFirst && i <= DeepLast)
				continue;
			const auto& d = UNetDefs[i];
			const auto& v = variants[i];
			// Reduced: the first layer's input, the last up layer's skip and the last layer's output are the port's
			const Tensor* in = i > 0 ? tensorAt(i - 1) : scaled ? &part.reduced[0] : nullptr;
			const Tensor* skip = d.kind != UNetKind::Up ? nullptr : d.skip >= 0 ? tensorAt(d.skip) :
				scaled ? &part.reduced[1] : nullptr;

			if (d.kind == UNetKind::Up && !fused(i))
			{
				// skip + upsampled previous output -> the conv's input
				const Tensor& up = part.ups[i];
				Use(list, K((skip ? upKernel : upTexKernel).data));
				const uint32_t ku[12] = { up.width, up.height, up.padded, up.rows, in->padded, in->rows,
					skip ? skip->padded : 0, skip ? skip->rows : 0, 0, 0, 0, 0 };
				setConstants(list, 0, 12, ku, 0);
				setUav(list, 1, in->buffer->GetGPUVirtualAddress());
				setUav(list, 2, (skip ? skip : in)->buffer->GetGPUVirtualAddress());
				setUav(list, 3, up.buffer->GetGPUVirtualAddress());
				if (!skip)
					setTable(list, 4, input);
				dispatch(list, (up.width * up.height + 63) / 64, d.cin / 16, 1);
				UavBarrier(list);
				in = &up;
			}

			// Conv positions in units of MT x 16 pixels of a row, or (pooling, fused up) 16 pixels x MT rows; the dot
			// product kernels have no units
			const bool pool = d.kind == UNetKind::Pool, vertical = pool || fused(i);
			const uint32_t outW = widths[i], outH = heights[i];
			const uint32_t convW = pool ? 2 * outW : outW, convH = pool ? 2 * outH : outH;
			const uint32_t tilesX = (convW + 15) / 16;
			const uint32_t unitsX = dot ? 0 : vertical ? tilesX : (tilesX + v.MT - 1) / v.MT;
			const uint32_t unitsY = dot ? 0 : pool ? outH : vertical ? (convH + v.MT - 1) / v.MT : convH;
			const Tensor* out = i < UNetLayers - 1 ? tensorAt(i) : scaled ? &part.reduced[2] : nullptr;
			const uint32_t kc[12] = { convW, convH, out ? out->padded : 0, unitsX, in ? in->rows : 0, in ? in->padded : 0,
				outW, outH, out ? out->rows : 0, unitsY, skip ? skip->padded : 0, skip ? skip->rows : 0 };
			const auto params = part.params[i]->GetGPUVirtualAddress();
			Use(list, K(blobOf(i).data));
			setConstants(list, 0, 12, kc, 0);
			setUav(list, 1, (in ? in->buffer : port.magic)->GetGPUVirtualAddress());
			setSrv(list, 2, part.weights[i]->GetGPUVirtualAddress());
			setSrv(list, 3, params);
			setSrv(list, 4, params + d.cout * 4);
			setUav(list, 5, (out ? out->buffer : port.magic)->GetGPUVirtualAddress());
			UINT slot = 6;
			if ((i == 0 && !scaled) || (fused(i) && !skip))
				setTable(list, slot++, input);
			else if (fused(i))
				setUav(list, slot++, skip->buffer->GetGPUVirtualAddress());
			if (!out)
				setTable(list, slot++, output);
			if (r.path == Path::AmdIntrinsics)
				setUav(list, slot++, port.magic->GetGPUVirtualAddress());
			if (dot)
				dispatch(list, UNetDotGroups(dotOf(i), outW, outH), d.cout / (dotOf(i).OC * dotOf(i).OSPLIT), 1);
			else
				dispatch(list, (unitsX * unitsY + v.WAVES - 1) / v.WAVES, d.cout / 16 / v.NT, 1);
			UavBarrier(list);
			// Delta FG: the Debug section's measurement of how much of layer 0's output repeats
			if (i == 0 && out && Plugin::options.watchLayer0)
				Watch::FirstLayer(list, r, *out, position, slots);
		}

		// Delta FG: the last layer's output -> XeFG's output texture at its size (DeltaUNetUpscale.comp). Its root
		// signature is the last layer's with the texture, the parameters it doesn't read get what that layer's do
		if (scaled)
		{
			const Tensor& out = part.reduced[2];
			const auto params = part.params[UNetLayers - 1]->GetGPUVirtualAddress();
			Use(list, K(DeltaUNetUpscale));
			const uint32_t ku[12] = { XW, XH, W, H, out.padded, out.rows };
			setConstants(list, 0, 12, ku, 0);
			setUav(list, 1, out.buffer->GetGPUVirtualAddress());
			setSrv(list, 2, part.weights[UNetLayers - 1]->GetGPUVirtualAddress());
			setSrv(list, 3, params);
			setSrv(list, 4, params + UNetDefs[UNetLayers - 1].cout * 4);
			setUav(list, 5, port.magic->GetGPUVirtualAddress());
			setTable(list, 6, output);
			dispatch(list, (XW + 7) / 8, (XH + 7) / 8, 1);
			UavBarrier(list);
		}
		return Result::Done;
	}

	void Apply(ID3D12GraphicsCommandList* list, ID3D12RootSignature* rootSignature, ID3D12PipelineState* pso,
		const std::map<UINT, Arg>& args)
	{
		if (rootSignature)
			setRootSignature(list, rootSignature);
		for (const auto& [i, a] : args)
		{
			switch (a.type)
			{
			case D3D12_ROOT_PARAMETER_TYPE_DESCRIPTOR_TABLE: setTable(list, i, { a.value }); break;
			case D3D12_ROOT_PARAMETER_TYPE_32BIT_CONSTANTS:
				setConstants(list, i, UINT(a.constants.size()), a.constants.data(), 0);
				break;
			case D3D12_ROOT_PARAMETER_TYPE_CBV: setCbv(list, i, a.value); break;
			case D3D12_ROOT_PARAMETER_TYPE_SRV: setSrv(list, i, a.value); break;
			case D3D12_ROOT_PARAMETER_TYPE_UAV: setUav(list, i, a.value); break;
			}
		}
		if (pso)
			setPipelineState(list, pso);
	}

	// XeFG's own dispatches as captured, when the port can't take them
	void Replay(Recording& r)
	{
		for (const auto& c : r.captured)
		{
			Apply(r.list, c.rootSignature, c.pso, c.args);
			if (Profile::open)
				xefgLabel = Profile::XeFGLabel(c.pso, c.shader) + " (XeFG's, replayed)";
			dispatch(r.list, c.groups[0], c.groups[1], c.groups[2]);
			UavBarrier(r.list);
		}
	}

	// The captured dispatches are a whole part: first, down, 6 convs, head (the head is the last one captured)
	bool IsPart(const std::vector<Capture>& c, Layer first)
	{
		if (c.size() != Layers || c[0].shader->layer != first || c[1].shader->layer != Layer(int(first) + 1))
			return false;
		for (uint32_t i = 2; i < 8; i++)
			if (c[i].shader->layer != Layer(int(first) + 2))
				return false;
		return true;
	}

	// The captured dispatches are the whole U-Net (the last one is its second 35852)
	bool IsUNet(const std::vector<Capture>& c)
	{
		if (c.size() != UNetLayers)
			return false;
		for (uint32_t i = 0; i < UNetLayers; i++)
			if (c[i].shader->layer != (i < 11 ? Layer(int(Layer::UNet0) + i) : Layer::UNet9))
				return false;
		return true;
	}

	// What XeFG recorded of a part that didn't match and every pipeline it created: no entry of the part's first shader's
	// size means the pipelines never reached OnPipeline or are other blobs
	void LogSeen(uint32_t part, const std::vector<Capture>& c)
	{
		// The sizes of the part's first layer, in every set
		std::set<size_t> firsts;
		const Layer first = Layer(part == 0 ? int(Layer::CoarseIn) : part == 1 ? int(Layer::RefineIn) : int(Layer::UNet0));
		for (const auto& k : KnownShaders)
			if (k.layer == first)
				firsts.insert(k.size);

		std::string layers;
		for (const auto& cap : c)
			layers += std::format("{}{}", layers.empty() ? "" : ", ", LayerNames[int(cap.shader->layer)]);

		std::vector<Seen> list;
		{
			std::scoped_lock guard(lock);
			list = seen;
		}

		const auto sameSize = std::ranges::count_if(list, [&](const Seen& s) { return firsts.contains(s.size); });
		Log::Info("Network port: {} captured [{}], XeFG created {} distinct compute pipelines, {} of the first shader's sizes "
			"(size:hash, ? unknown)", PartNames[part], layers, list.size(), sameSize);

		std::string line;
		uint32_t n = 0;
		for (const auto& s : list)
		{
			line += std::format("{}{}:{:016x}{}", line.empty() ? "" : " ", s.size, s.hash, s.known ? "" : "?");
			if (++n % 6 == 0 || n == list.size())
			{
				Log::Info("Network port: pipelines {}", line);
				line.clear();
			}
		}
	}

	// A part that didn't match: its captured dispatches run as XeFG recorded them, from now on its shaders are left alone
	void Fail(Recording& r, uint32_t part)
	{
		Log::Error("Network port: XeFG's {} wasn't as expected ({} dispatches), XeFG's shaders run from now on",
			PartNames[part], r.captured.size());
		LogSeen(part, r.captured);
		partOff[part] = true;
		Replay(r);
		r.captured.clear();
		// XeFG's state as it left it
		Apply(r.list, r.rootSignature, r.pso, r.args);
	}

	// Set when the flow upsample runs XeFG's own shader, which can't scale
	std::atomic<bool> flowUnscaled = false;

	// With both flow nets at 0.5 their outputs don't depend on the generated frame: the coarse flow at 1/4 and the
	// refinement's residual at 1/16 are the same for every frame of a pair, and nothing but the nets writes XeFG's two
	// buffers that hold them. So only a pair's first evaluation runs the nets (with what feeds them: the coarse flow's
	// upsamples and the feature warp), the others leave everything from the coarse net's first dispatch up to the flow
	// upsample out and only scale the flows again. This is the pair whose flows the buffers hold
	struct PairFlows
	{
		const void* key = nullptr;
		uint32_t dispatches = 0; // of the flow nets in the first evaluation
	};
	PairFlows pairFlows;
	// XeFG didn't record the flow nets the same way in a later evaluation: every evaluation runs them from then on
	std::atomic<bool> shareOff = false;

	// XeFG recorded something else than the first evaluation's flow nets: the dispatches left out run after all, as
	// XeFG set them up (with the frame's own time, so its flows aren't scaled either)
	void Unshare(Recording& r)
	{
		Log::Error("Network port: XeFG recorded {} dispatches where the pair's first evaluation had {} for its flow nets, "
			"every generated frame runs them from now on", r.skipped.size(), r.span);
		shareOff = true;
		for (const auto& c : r.skipped)
		{
			Apply(r.list, c.rootSignature, c.pso, c.args);
			if (Profile::open)
				xefgLabel = Profile::XeFGLabel(c.pso, c.shader) + " (XeFG's, unshared)";
			dispatch(r.list, c.groups[0], c.groups[1], c.groups[2]);
			UavBarrier(r.list);
		}
		r.skipped.clear();
		r.reuse = r.between = false;
		r.time = 0.0f;
		// XeFG's state as it left it
		Apply(r.list, r.rootSignature, r.pso, r.args);
	}

	// True for a dispatch of the flow nets that is left out. In the evaluation that runs them it only counts them
	bool Shared(Recording& r, UINT x, UINT y, UINT z)
	{
		if (!r.pair)
			return false;

		const bool first = r.shader && r.shader->layer == Layer::CoarseIn;
		const bool up = r.shader && r.shader->layer == Layer::FlowUp;

		if (!r.reuse)
		{
			if (r.between && up)
				r.between = false;
			else if (r.between)
				r.span++;
			else if (first && r.span == 0)
				r.between = true, r.span = 1;
			return false;
		}

		if (r.between)
		{
			if (up)
			{
				r.between = false;
				if (r.skipped.size() != r.span)
					Unshare(r);
				r.skipped.clear();
				return false;
			}

			r.skipped.push_back({ r.shader, r.rootSignature, r.pso, r.args, { x, y, z } });
			if (r.skipped.size() > r.span)
				Unshare(r);
			return true;
		}

		if (!first || r.left)
			return false;

		r.between = r.left = true;
		r.skipped.push_back({ r.shader, r.rootSignature, r.pso, r.args, { x, y, z } });
		return true;
	}

	// The time XeFG's flow nets take, as their first layers get it in word 11 of their root constants
	constexpr uint32_t NetTime(float time) { return uint32_t(std::clamp(int(time * 127.0f), 0, 127)); }

	// A time to scale the flows to: the first layer of both flow nets gets 0.5 instead, and the flow upsample the scales
	// from the middle frame's flows to the time's. Just before the dispatch, when the shader and its constants are known
	void Retime(Recording& r)
	{
		if (r.time <= 0.0f || !r.shader || flowUnscaled)
			return;

		const Layer layer = r.shader->layer;
		const bool net = layer == Layer::CoarseIn || layer == Layer::RefineIn;
		if (!net && layer != Layer::FlowUp)
			return;

		if (net)
		{
			// Without the upsample that scales, the nets keep the time
			std::scoped_lock guard(lock);
			if (std::ranges::none_of(shaders, [](const auto& s) { return s.second.layer == Layer::FlowUp; }))
				return;
		}

		for (auto& [index, arg] : r.args)
		{
			if (arg.type != D3D12_ROOT_PARAMETER_TYPE_32BIT_CONSTANTS)
				continue;

			if (net)
			{
				if (arg.constants.size() != 12 || arg.constants[11] != NetTime(r.time))
					continue;
				arg.constants[11] = NetTime(0.5f);
				r.retimed++;
			}
			else
			{
				// Only flows of nets that ran at 0.5 are the middle frame's
				if (arg.constants.size() != 13 || r.retimed != 2)
					continue;
				const float scales[2] = { 2.0f * r.time, 2.0f * (1.0f - r.time) };
				memcpy(&arg.constants[1], &scales[0], sizeof(float));
				memcpy(&arg.constants[5], &scales[1], sizeof(float));
				r.scaled = true;

				static bool logged = false;
				if (!std::exchange(logged, true))
					Log::Info("Interpolation time: XeFG's flow nets run at 0.5, their flows are scaled to the frame's time");
			}

			setConstants(r.list, index, UINT(arg.constants.size()), arg.constants.data(), 0);
		}
	}

	// The hooks below run for every list of the class, the game's and other mods' too. Unless XeFG records into it
	// they only tail call the original, so hooks behind them see their caller's return address and no frame of the
	// dll's. The recording's work is in functions of its own, which keep the hooks free of anything needing a frame

	__declspec(noinline) ID3D12PipelineState* SetPipelineStateSeen(ID3D12GraphicsCommandList* list,
		ID3D12PipelineState* pso)
	{
		if (auto r = On(list))
		{
			r->pso = pso;
			std::scoped_lock guard(lock);
			auto it = shaders.find(pso);
			r->shader = it == shaders.end() ? nullptr : &it->second;
		}
		if (padSplat)
		{
			std::scoped_lock guard(splatLock);
			for (const auto& splat : splats)
				if (splat.xefg.Get() == pso)
					pso = splat.padded.Get();
		}
		return pso;
	}

	void STDMETHODCALLTYPE HookSetPipelineState(ID3D12GraphicsCommandList* list, ID3D12PipelineState* pso)
	{
		if (On(list) || padSplat)
			pso = SetPipelineStateSeen(list, pso);
		return setPipelineState(list, pso);
	}

	__declspec(noinline) void RootSignatureSeen(Recording& r, ID3D12RootSignature* rootSignature)
	{
		r.rootSignature = rootSignature;
		r.args.clear();
	}

	void STDMETHODCALLTYPE HookSetRootSignature(ID3D12GraphicsCommandList* list, ID3D12RootSignature* rootSignature)
	{
		if (auto r = On(list))
			RootSignatureSeen(*r, rootSignature);
		return setRootSignature(list, rootSignature);
	}

	__declspec(noinline) void ArgSeen(Recording& r, UINT i, D3D12_ROOT_PARAMETER_TYPE type, uint64_t value)
	{
		r.args[i] = { type, value };
	}

	void STDMETHODCALLTYPE HookSetTable(ID3D12GraphicsCommandList* list, UINT i, D3D12_GPU_DESCRIPTOR_HANDLE handle)
	{
		if (auto r = On(list))
			ArgSeen(*r, i, D3D12_ROOT_PARAMETER_TYPE_DESCRIPTOR_TABLE, handle.ptr);
		return setTable(list, i, handle);
	}

	__declspec(noinline) void ConstantsSeen(Recording& r, UINT i, UINT count, const void* values, UINT offset)
	{
		auto& a = r.args[i];
		a.type = D3D12_ROOT_PARAMETER_TYPE_32BIT_CONSTANTS;
		if (a.constants.size() < offset + count)
			a.constants.resize(offset + count);
		memcpy(a.constants.data() + offset, values, count * 4);
	}

	__declspec(noinline) void ConstantSeen(Recording& r, UINT i, UINT value, UINT offset)
	{
		auto& a = r.args[i];
		a.type = D3D12_ROOT_PARAMETER_TYPE_32BIT_CONSTANTS;
		if (a.constants.size() <= offset)
			a.constants.resize(offset + 1);
		a.constants[offset] = value;
	}

	void STDMETHODCALLTYPE HookSetConstant(ID3D12GraphicsCommandList* list, UINT i, UINT value, UINT offset)
	{
		if (auto r = On(list))
			ConstantSeen(*r, i, value, offset);
		return setConstant(list, i, value, offset);
	}

	void STDMETHODCALLTYPE HookSetConstants(ID3D12GraphicsCommandList* list, UINT i, UINT count, const void* values,
		UINT offset)
	{
		if (auto r = On(list))
			ConstantsSeen(*r, i, count, values, offset);
		return setConstants(list, i, count, values, offset);
	}

	void STDMETHODCALLTYPE HookSetCbv(ID3D12GraphicsCommandList* list, UINT i, D3D12_GPU_VIRTUAL_ADDRESS address)
	{
		if (auto r = On(list))
			ArgSeen(*r, i, D3D12_ROOT_PARAMETER_TYPE_CBV, address);
		return setCbv(list, i, address);
	}

	void STDMETHODCALLTYPE HookSetSrv(ID3D12GraphicsCommandList* list, UINT i, D3D12_GPU_VIRTUAL_ADDRESS address)
	{
		if (auto r = On(list))
			ArgSeen(*r, i, D3D12_ROOT_PARAMETER_TYPE_SRV, address);
		return setSrv(list, i, address);
	}

	void STDMETHODCALLTYPE HookSetUav(ID3D12GraphicsCommandList* list, UINT i, D3D12_GPU_VIRTUAL_ADDRESS address)
	{
		if (auto r = On(list))
			ArgSeen(*r, i, D3D12_ROOT_PARAMETER_TYPE_UAV, address);
		return setUav(list, i, address);
	}

	__declspec(noinline) void DispatchSeen(ID3D12GraphicsCommandList* list, Recording* r, UINT x, UINT y, UINT z)
	{
		if (Profile::open)
			xefgLabel = Profile::XeFGLabel(r->pso, r->shader);
		if (Shared(*r, x, y, z))
			return;
		Retime(*r);

		// Delta FG: XeFG's composition and luma, with the Debug section's measurements around them on any path
		const bool watched = r->shader && (r->shader->layer == Layer::Compose || r->shader->layer == Layer::Luma);
		if (r->path == Path::None && !watched)
			return dispatch(list, x, y, z);

		// A dispatch that isn't of the part being captured: the part is incomplete and must run before it
		if (!r->captured.empty() &&
			(!r->shader || watched || PartOf(r->shader->layer) != PartOf(r->captured.front().shader->layer)))
			Fail(*r, PartOf(r->captured.front().shader->layer));

		if (watched)
			return Watch::Around(list, *r, x, y, z);

		if (!r->shader || r->shader->layer == Layer::FlowUp || partOff[PartOf(r->shader->layer)] ||
			!Ports(r->path, PartOf(r->shader->layer)))
			return dispatch(list, x, y, z);

		r->captured.push_back({ r->shader, r->rootSignature, r->pso, r->args, { x, y, z } });
		// The last dispatch of a part: a head, or the U-Net's second 35852
		const Layer layer = r->shader->layer;
		const bool unet = layer == Layer::UNet9 && r->captured.size() == UNetLayers;
		if (layer != Layer::CoarseHead && layer != Layer::RefineHead && !unet)
			return;

		auto result = Result::Failed;
		{
			std::scoped_lock guard(lock);
			if (!port.failed)
				result = layer == Layer::CoarseHead ? IsPart(r->captured, Layer::CoarseIn) ? RecordCoarse(*r) : Result::Failed :
					layer == Layer::RefineHead ? IsPart(r->captured, Layer::RefineIn) ? RecordRefine(*r) : Result::Failed :
					IsUNet(r->captured) ? RecordUNet(*r) : Result::Failed;
		}

		partPorted[PartOf(layer)] = result == Result::Done;
		if (result == Result::NotReady)
		{
			// The kernels are being created, XeFG's own shaders run meanwhile
			Replay(*r);
		}
		else if (result == Result::Failed)
		{
			Fail(*r, PartOf(layer));
			return;
		}

		r->captured.clear();
		// XeFG's state as it left it
		Apply(list, r->rootSignature, r->pso, r->args);
	}

	void STDMETHODCALLTYPE HookDispatch(ID3D12GraphicsCommandList* list, UINT x, UINT y, UINT z)
	{
		if (auto r = On(list))
			return DispatchSeen(list, r, x, y, z);
		return dispatch(list, x, y, z);
	}

	void Hook(ID3D12GraphicsCommandList* list)
	{
		// ponytail: patches the shared vtable of each command list class XeFG records into for good, other lists pass
		// through
		static std::mutex hookLock;
		std::scoped_lock guard(hookLock);
		auto vtable = *reinterpret_cast<void***>(list);
		const size_t count = classCount;
		for (size_t i = 0; i < count; i++)
			if (listClasses[i].vtable == vtable)
				return;
		if (count == MaxListClasses)
		{
			Log::Warn("Network port: XeFG records into more than {} command list classes, not ported", MaxListClasses);
			off = true;
			return;
		}

		static constexpr std::pair<std::string_view, void*> hooks[Methods]{
			{ "SetPipelineState", &HookSetPipelineState }, { "SetComputeRootSignature", &HookSetRootSignature },
			{ "SetComputeRootDescriptorTable", &HookSetTable }, { "SetComputeRoot32BitConstant", &HookSetConstant },
			{ "SetComputeRoot32BitConstants", &HookSetConstants }, { "SetComputeRootConstantBufferView", &HookSetCbv },
			{ "SetComputeRootShaderResourceView", &HookSetSrv }, { "SetComputeRootUnorderedAccessView", &HookSetUav },
			{ "Dispatch", &HookDispatch }, { "ResourceBarrier", nullptr },
		};
		size_t slots[Methods];
		ListClass& entry = listClasses[count];
		entry.vtable = vtable;
		for (size_t m = 0; m < Methods; m++)
		{
			slots[m] = 0;
			while (D3D12Vtables::GraphicsCommandListMethods[slots[m]] != hooks[m].first)
				slots[m]++;
			entry.original[m] = vtable[slots[m]];
		}
		// The originals are in place before any hook of this class can run
		classCount = count + 1;
		PinThisModule();
		for (size_t m = 0; m < Methods; m++)
		{
			if (!hooks[m].second)
				continue;
			DWORD protection;
			VirtualProtect(&vtable[slots[m]], sizeof(void*), PAGE_READWRITE, &protection);
			vtable[slots[m]] = hooks[m].second;
			VirtualProtect(&vtable[slots[m]], sizeof(void*), protection, &protection);
		}
		if (count > 0)
			Log::Info("Network port: XeFG records into another command list class ({} so far)", count + 1);
	}
} // namespace

void NetworkPort::OnPipeline(ID3D12PipelineState* pso, const void* blob, size_t size)
{
	if (!pso || !blob || creatingKernel)
		return;

	const uint64_t hash = Fnv(blob, size);
	Profile::Pipeline(pso, size, hash);

	// DLSSG_TO_XEFG_DUMP=1: every pipeline's blob (DXIL with its root signature) to xefg_shaders next to the dll, named
	// as the profile names them
	if (Plugin::options.dumpShaders)
	{
		const auto folder = ThisModulePath().parent_path() / L"xefg_shaders";
		std::error_code error;
		std::filesystem::create_directories(folder, error);
		const auto file = folder / std::format(L"{}B_{:04x}_{:016x}.dxil", size, uint32_t(hash & 0xffff), hash);
		if (!std::filesystem::exists(file, error))
		{
			std::ofstream out(file, std::ios::binary);
			out.write(static_cast<const char*>(blob), std::streamsize(size));
			Log::Info("Dump: {}B {:04x} -> xefg_shaders", size, uint32_t(hash & 0xffff));
		}
	}

	if (size == SplatSize && hash == SplatHash)
	{
		// XeFG's shaders carry their root signature
		ComPtr<ID3D12Device> device;
		ComPtr<ID3D12RootSignature> rootSignature;
		Splat splat{ pso };
		D3D12_COMPUTE_PIPELINE_STATE_DESC desc{};
		desc.CS = { XeFGSplatPadded, sizeof(XeFGSplatPadded) };
		creatingKernel = true;
		const bool created = SUCCEEDED(pso->GetDevice(IID_PPV_ARGS(&device))) &&
			SUCCEEDED(device->CreateRootSignature(0, blob, size, IID_PPV_ARGS(&rootSignature))) &&
			(desc.pRootSignature = rootSignature.Get(), true) &&
			SUCCEEDED(device->CreateComputePipelineState(&desc, IID_PPV_ARGS(&splat.padded)));
		creatingKernel = false;

		if (!created)
			Log::Warn("Padded motion vector splat: the pipeline couldn't be created, XeFG's own is used");
		else
		{
			std::scoped_lock guard(splatLock);
			splats.push_back(std::move(splat));
		}

		return;
	}

	if (off)
		return;
	const Known* known = nullptr;
	for (const auto& k : KnownShaders)
		if (k.size == size && !known && hash == k.hash)
			known = &k;

	{
		std::scoped_lock guard(lock);
		if (seen.size() < MaxSeen && !std::ranges::any_of(seen, [&](const Seen& s) { return s.size == size && s.hash == hash; }))
			seen.push_back({ size, hash, known != nullptr });
	}

	if (!known)
		return;

	Shader shader{ known->layer, known->clamp, {}, pso };
	ComPtr<ID3D12VersionedRootSignatureDeserializer> deserializer;
	const D3D12_VERSIONED_ROOT_SIGNATURE_DESC* desc = nullptr;
	if (FAILED(D3D12CreateVersionedRootSignatureDeserializer(blob, size, IID_PPV_ARGS(&deserializer))) ||
		FAILED(deserializer->GetRootSignatureDescAtVersion(D3D_ROOT_SIGNATURE_VERSION_1_1, &desc)))
		return;

	for (UINT i = 0; i < desc->Desc_1_1.NumParameters; i++)
	{
		const auto& rp = desc->Desc_1_1.pParameters[i];
		Param param{ rp.ParameterType };
		if (rp.ParameterType == D3D12_ROOT_PARAMETER_TYPE_DESCRIPTOR_TABLE)
		{
			UINT offset = 0;
			for (UINT k = 0; k < rp.DescriptorTable.NumDescriptorRanges; k++)
			{
				const auto& range = rp.DescriptorTable.pDescriptorRanges[k];
				if (range.OffsetInDescriptorsFromTableStart != D3D12_DESCRIPTOR_RANGE_OFFSET_APPEND)
					offset = range.OffsetInDescriptorsFromTableStart;
				param.ranges.push_back({ range.RangeType, range.BaseShaderRegister, range.NumDescriptors,
					range.RegisterSpace, offset });
				offset += range.NumDescriptors;
			}
		}
		else if (rp.ParameterType == D3D12_ROOT_PARAMETER_TYPE_32BIT_CONSTANTS)
			param.reg = rp.Constants.ShaderRegister, param.space = rp.Constants.RegisterSpace;
		else
			param.reg = rp.Descriptor.ShaderRegister, param.space = rp.Descriptor.RegisterSpace;
		shader.params.push_back(std::move(param));
	}

	std::scoped_lock guard(lock);
	shaders[pso] = std::move(shader);
}

void NetworkPort::Release(ID3D12Device* device)
{
	{
		// Their Vulkan objects can't outlive the device, whatever else keeps the pipelines alive. Not only when the port
		// ran on it: the splats are kept without it too
		std::scoped_lock guard(splatLock);
		std::erase_if(splats, [device](const Splat& s)
			{
				ComPtr<ID3D12Device> owner;
				return SUCCEEDED(s.xefg->GetDevice(IID_PPV_ARGS(&owner))) && owner.Get() == device;
			});
	}

	{
		std::scoped_lock guard(lock);
		if (port.device != device)
			return;

		port = Port{};
		generation++;
		shaders.clear();
	}

	// The kernels still queued are that device's, and so is the one the worker may be creating
	std::unique_lock guard(queue.mutex);
	queue.jobs.clear();
	queue.pending.clear();
	queue.total = queue.done = 0;
	queue.idle.wait(guard, [] { return !queue.busy; });
}

uint32_t NetworkPort::SubgroupSize(const void* blob)
{
	for (const auto& table : PortDotConvs)
		for (const auto& kind : table)
			for (const auto& conv : kind)
				if (conv.blob == blob)
					return conv.LANES;
	for (const auto& table : PortUNetDotLayers)
		for (const auto& sizeClass : table)
			for (const auto& layer : sizeClass)
				if (layer.blob == blob)
					return layer.LANES;
	// Delta FG: the reduced resolution U-Net's first and last layers
	for (const auto& table : DeltaUNetScaleLayers)
		for (const auto& layers : table)
			for (const auto* layer : { &layers.first, &layers.last })
				if (layer->blob == blob)
					return layer->LANES;
	return 32;
}

bool NetworkPort::MatricesFailed()
{
	std::scoped_lock guard(lock);
	return port.matrixTest == MatrixTest::Failed;
}

uint32_t NetworkPort::PortedParts()
{
	uint32_t count = 0;
	for (const auto& ported : partPorted)
		count += ported;
	return count;
}

NetworkPort::KernelProgress NetworkPort::Progress()
{
	const uint32_t total = queue.total, done = (std::min)(uint32_t(queue.done), total);
	return { done, total };
}

std::span<const uint8_t> NetworkPort::Replacement(const void* blob, size_t size)
{
	if (!blob || flowUnscaled)
		return {};

	for (const auto& k : KnownShaders)
		if (k.layer == Layer::FlowUp && k.size == size && Fnv(blob, size) == k.hash)
			return XeFGFlowUp;

	return {};
}

void NetworkPort::ReplacementFailed()
{
	flowUnscaled = true;
}

void NetworkPort::ResetReuse()
{
	reuseReset = true;
}

void NetworkPort::Begin(ID3D12GraphicsCommandList* list, Path path, float time, Pair pair, bool paddedSplat)
{
	static const bool ownSplat = []
		{
			char setting[8]{};
			const bool zero = GetEnvironmentVariableA("DLSSG_TO_XEFG_PADDED_SPLAT", setting, sizeof(setting)) && setting[0] == '0';
			if (zero)
				Log::Info("Half-res motion vectors: XeFG's own splat (DLSSG_TO_XEFG_PADDED_SPLAT=0)");
			return zero;
		}();

	for (uint32_t part = 0; part < Parts; part++)
		if (!Ports(path, part))
			partPorted[part] = false;

	if (paddedSplat && !ownSplat && list)
	{
		Hook(list);
		padSplat = true;

		// Pairs XeFG released its pipeline of (only this list holds it): XeFG's previous contexts'
		std::scoped_lock guard(splatLock);
		std::erase_if(splats, [](const Splat& s) { s.xefg->AddRef(); return s.xefg->Release() == 1; });
	}

	{
		// Whatever this evaluation turns out to record, a pair's first one ends the flows of the pair before
		std::scoped_lock guard(lock);
		if (pair.first || !pair.key)
			pairFlows = {};
	}

	static const bool disabled = []
		{
			char setting[8]{};
			const bool zero = GetEnvironmentVariableA("DLSSG_TO_XEFG_PORT", setting, sizeof(setting)) && setting[0] == '0';
			if (zero)
				Log::Info("Network port: off (DLSSG_TO_XEFG_PORT=0)");
			return zero;
		}();

	static const bool ownTime = []
		{
			char setting[8]{};
			const bool zero = GetEnvironmentVariableA("DLSSG_TO_XEFG_FLOW_TIME", setting, sizeof(setting)) && setting[0] == '0';
			if (zero)
				Log::Info("Interpolation time: XeFG's flow nets get the frame's time (DLSSG_TO_XEFG_FLOW_TIME=0)");
			return zero;
		}();

	if (disabled)
		path = Path::None;
	if (ownTime)
		time = 0.0f;

	if (off || (path == Path::None && time <= 0.0f) || !list)
		return;

	Hook(list);
	if (off)
		return;

	// Before XeFG sets anything on the list: the self-test leaves its own pipeline and root signature there
	if (path == Path::CooperativeMatrix && !MatricesTested(list))
		path = Path::None;
	if (path == Path::None && time <= 0.0f)
		return;

	static thread_local Recording r;
	r = Recording{ list, path, time };
	r.slot = pair.index, r.slots = (std::max)(pair.count, 1u);
	recording = &r;
	Profile::Begin(list);

	std::scoped_lock guard(lock);
	if (time > 0.0f && !shareOff)
	{
		r.pair = pair.key;
		// The buffers hold flows of nets that ran at 0.5, which is what the flow upsample scales
		if (!pair.first && pair.key && pairFlows.key == pair.key && pairFlows.dispatches)
			r.reuse = true, r.retimed = 2, r.span = pairFlows.dispatches;
	}
	// Pipelines XeFG released (only the map holds them): XeFG's previous contexts'
	for (auto it = shaders.begin(); it != shaders.end();)
	{
		it->second.pso->AddRef();
		it = it->second.pso->Release() == 1 ? shaders.erase(it) : std::next(it);
	}
	// Tensors of other sizes are surely done after a while
	if (port.retired.size() > 64)
		port.retired.erase(port.retired.begin(), port.retired.begin() + 32);
}

void NetworkPort::End()
{
	padSplat = false;

	if (recording && recording->pair)
	{
		auto& r = *recording;
		// XeFG never got to the flow upsample
		if (r.reuse && r.between)
			Unshare(r);

		std::scoped_lock guard(lock);
		if (!r.reuse && !r.between && r.span && r.retimed == 2 && r.scaled && !shareOff)
			pairFlows = { r.pair, r.span };
		else if (!r.left)
			pairFlows = {};
	}

	if (recording && recording->watch)
	{
		// Delta FG: the Debug section's measurements of this evaluation, read back later
		std::scoped_lock guard(lock);
		Watch::End(*recording);
	}

	if (recording && !recording->captured.empty())
	{
		// XeFG stopped in the middle of a ported part: that part is XeFG's from here on, the others stay
		Log::Error("Network port: {} of XeFG's dispatches left over, recording them", recording->captured.size());
		partOff[PartOf(recording->captured.front().shader->layer)] = true;
		Replay(*recording);
		Apply(recording->list, recording->rootSignature, recording->pso, recording->args);
	}
	Profile::End();
	recording = nullptr;
}

void NetworkPort::Camera(const float forward[3], const float right[3])
{
	std::scoped_lock guard(cameraLock);
	auto& c = cameraMotion;
	const bool axes = forward[0] != 0.0f || forward[1] != 0.0f || forward[2] != 0.0f;
	if (axes && c.axes)
	{
		for (int i = 0; i < 3; i++)
		{
			c.turn[i] = forward[i] - c.forward[i];
			c.turn[3 + i] = right[i] - c.right[i];
		}
		// Delta FG: the average of the last 3 turns, of as many as there are since the axes came
		std::copy(c.turn, c.turn + 6, c.history[c.turns++ % 3]);
		const uint32_t n = (std::min)(c.turns, 3u);
		for (int i = 0; i < 6; i++)
		{
			float sum = 0.0f;
			for (uint32_t k = 0; k < n; k++)
				sum += c.history[k][i];
			c.smooth[i] = sum / float(n);
		}
		if (!c.valid)
			Log::Info("Reuse: the game gives the camera's axes, reuse follows its turns");
		c.valid = true;
	}
	else
		c.valid = false, c.turns = 0;
	c.axes = axes;
	std::copy(forward, forward + 3, c.forward);
	std::copy(right, right + 3, c.right);
}
