#pragma once

#include "NGX.h"
#include "Timing.h"
#include "WaveMatrix.h"
#include "XeFG.h"

#include <wrl/client.h>

#include <memory>

using Microsoft::WRL::ComPtr;

// One DLSSG feature instance, driving one XeFG context
class FrameGenerator
{
public:
	// 6x
	static constexpr uint32_t MaxFrames = 5;

	explicit FrameGenerator(ID3D12Device* device) : device(device) {}

	// Called once per generated frame, DLSSG.MultiFrameIndex 1 starts a new real frame
	// Build 38: with captureList (a command list of the dll's that runs right before cmdList) a pair's first evaluation
	// records the capture of the real frame there, and everything after it reads only the dll's copies
	NGXResult Evaluate(ID3D12GraphicsCommandList* cmdList, const NGXParameter& params,
		ID3D12GraphicsCommandList* captureList = nullptr);

	// Builds 37 and 38 (Plugin::Options::overlap): from where on the pair's evaluations read no resource of the game,
	// only the dll's copies, so that the game's next frame may start (Exports.cpp's QueueHooks): after the first
	// evaluation's command list, or after the capture list. Valid after the first evaluation of a pair until the next
	enum class Release
	{
		None,
		AfterFirst, // build 39: after the generated frame releaseAt (the 1st up to 4X)
		AfterCapture,
	};
	// Build 39: the release the command list of generated frame frameIndex's evaluation carries (one per pair)
	Release Releases(uint32_t frameIndex) const
	{
		frameIndex = frameIndex < 1 ? 1 : frameIndex;
		if (release == Release::AfterCapture)
			return frameIndex == 1 ? release : Release::None;
		return release == Release::AfterFirst && frameIndex == releaseAt ? release : Release::None;
	}
	// Build 39: the game's next frame runs beside at most the last 3 generated frames of a pair. With 4 or more
	// (5X after the capture, 6X both ways) the person lost fps (18 dic), with 3 or fewer it gained (4X both, 5X after
	// the 1st)
	static constexpr uint32_t OverlapFrames = 3;

private:
	// What the context was created for, it's recreated when any of it changes
	struct Settings
	{
		uint32_t width = 0;
		uint32_t height = 0;
		DXGI_FORMAT format = DXGI_FORMAT_UNKNOWN;
		uint32_t initFlags = 0;
		uint32_t uiMode = XEFGD_UI_MODE_AUTO;
		int32_t model = 0;
		WaveMatrix::Path waveMatrix = WaveMatrix::Path::None; // int8 wave matrices for the default network

		bool operator==(const Settings&) const = default;
	};

	// Copies of a real frame's inputs, XeFG reads them after the game moved on
	struct Frame
	{
		ComPtr<ID3D12Resource> backbuffer;
		ComPtr<ID3D12Resource> hudless;
		ComPtr<ID3D12Resource> depth;
		ComPtr<ID3D12Resource> mvecs;
		xefgd_frame_t data{};
		bool valid = false;
		bool halved = false;    // depth and mvecs are reduced ones CaptureHalf wrote (half, or 80 % of an upscaler's)
		bool padSplat = false;  // XeFG's motion vector splat is recorded as the dll's padded one
	};

	struct Context
	{
		xefgd_handle_t handle = nullptr;
		ComPtr<ID3D12Resource> outputs[MaxFrames];
		xefgd_2d_t outputBases[MaxFrames]{};
		// The array XeFG gets: outputs, with the game's output in place of the frame being generated when XeFG can write
		// it directly (DLSSG_TO_XEFG_DIRECT_OUTPUT), the same array for every frame of a pair
		ID3D12Resource* outputPtrs[MaxFrames]{};
		// A wrapped first output normally belongs to its evaluation. Keep the same object
		// alive as long as it is present in the pair's immutable ppOutputs.
		ComPtr<ID3D12Resource> firstOutput;
		uint32_t publishedCount = 0;
		uint32_t nextIndex = 0;
		bool mfgCopies = false; // fixed at index 1

		// Ping-ponged between the previous and the current real frame
		Frame frames[2];
		uint32_t current = 0;

		// The previous and the current real frame can be interpolated
		bool pairValid = false;

		~Context();
	};

	enum class InterpolateResult
	{
		Interpolated,
		Skipped, // no usable pair, the real frame is shown instead
		Failed,
	};

	// The pass that halves depth and motion vectors (shaders/HalfInputs.hlsl), created at its first use
	struct HalfPass
	{
		// Descriptor sets handed out in turn: command lists recorded a few frames back still use theirs
		static constexpr uint32_t Sets = 16;

		ComPtr<ID3D12RootSignature> rootSignature;
		ComPtr<ID3D12PipelineState> pipeline;
		ComPtr<ID3D12DescriptorHeap> heap;
		uint32_t next = 0;
		bool failed = false;
	};

	// Progress of the network port's kernels in the real and generated frames, see DrawProgressBar
	struct Bar
	{
		ComPtr<ID3D12Resource> strip; // the filled half on top of the empty one, in the outputs' format
		DXGI_FORMAT format = DXGI_FORMAT_UNKNOWN;
		uint32_t width = 0;
		uint32_t thickness = 0;
	};

	bool CreateContext();
	void DrawProgressBar(ID3D12GraphicsCommandList* cmdList, ID3D12Resource* target, uint32_t done, uint32_t total);
	bool CopyRealPair(ID3D12GraphicsCommandList* list, ID3D12Resource* src, Frame& frame, ID3D12Resource* real);
	bool CaptureRealFrame(ID3D12GraphicsCommandList* cmdList, const NGXParameter& params, bool batch,
		ID3D12Resource* real);
	// Delta FG: how CaptureHalf can reduce depth and motion vectors: not at all, to half (back buffer sized, upstream's
	// HalfInputs) or to 80 % per axis (an upscaler's, at its render size: DeltaScaledInputs)
	enum class Reduce { None, Half, Scaled };
	Reduce HalfUsable(ID3D12Resource* depth, ID3D12Resource* mvecs, const xefgd_frame_t& data) const;
	bool CaptureHalf(ID3D12GraphicsCommandList* cmdList, ID3D12Resource* depth, ID3D12Resource* mvecs, bool depthInverted,
		Frame& frame, bool scaled);
	InterpolateResult Interpolate(ID3D12GraphicsCommandList* cmdList, ID3D12Resource* output,
		uint32_t frameIndex, uint32_t frameCount, float time, bool& direct);
	bool CompatibleOutput(const D3D12_RESOURCE_DESC& desc) const;
	bool DirectOutputUsable(ID3D12Resource* output, uint32_t frameCount) const;

	ComPtr<ID3D12Device> device;
	Settings settings;
	std::shared_ptr<Context> context;
	Bar bar;
	HalfPass halfPass;
	HalfPass copyPass;
	HalfPass scaledPass; // Delta FG: the 80 % one
	GpuTimer timer;
	bool createFailed = false; // retried when the settings change
	Release release = Release::None; // builds 37 and 38, fixed at a pair's first evaluation
	uint32_t releaseAt = 1; // build 39: the generated frame AfterFirst releases after
};
