// The dlssg-to-xefg tab of OptiScaler's menu. Its settings are kept in [Plugin.<name>] of OptiScaler.ini when this dll
// is in OptiScaler's custom\<name>\dlssg, without OptiScaler the defaults are used
#pragma once

#include "WaveMatrix.h"

#include <atomic>
#include <cstdint>

namespace Plugin
{
	enum class WaveMatrices : int32_t
	{
		Off,
		Auto, // int8 dot products where the device prefers them (D3D12OnVk::IntegerDotProducts, WaveMatrix::Support::dots),
		      // else AMD intrinsics where there, else LinAlg; on Vulkan cooperative matrices
		AmdIntrinsics,
		LinAlg,
		CooperativeMatrix, // Vulkan
		DotProduct,        // int8 dot products, both APIs
	};

	// One setting for both APIs: a pick that is the other API's counts as Auto
	constexpr WaveMatrices ForApi(WaveMatrices picked, bool vulkan)
	{
		const bool vulkanPick = picked == WaveMatrices::CooperativeMatrix;
		const bool d3d12Pick = picked == WaveMatrices::AmdIntrinsics || picked == WaveMatrices::LinAlg;
		return (vulkan ? d3d12Pick : vulkanPick) ? WaveMatrices::Auto : picked;
	}

	struct Options
	{
		// Only matters where XeFG would pick the XMX network itself
		std::atomic_bool xmxNetwork = true;
		// Which int8 wave matrices, or on Vulkan dot products, run the default network's heaviest layers, where the GPU
		// has them
		std::atomic<WaveMatrices> waveMatrices = WaveMatrices::Auto;
		// The dll's own kernels for whole parts of the default network (NetworkPort), on those wave matrices
		std::atomic_bool networkPort = true;
		// XeFG interpolates the UI with the scene. Off lets it composite the UI from the game's HUDless color, where
		// the game gives one
		std::atomic_bool uiInterpolation = true;
		// 3X and 4X: XeFG's flow nets run at 0.5 like they do above 4X and at chosen times, so that the generated
		// frames of a pair share them (NetworkPort::Pair). Default network
		std::atomic_bool shareFlows = true;
		// Depth and motion vectors that come at the back buffer's size go to XeFG at half of it per axis
		// (FrameGenerator::CaptureHalf)
		std::atomic_bool halfInputs = false;
		// On vkd3d-proton, where its D3D12 has int8 wave matrices or the port's dot products and its Vulkan device the
		// network port's cooperative matrices, or where the Vulkan device runs the port's int8 dot products: XeFG runs
		// on a D3D12OnVk device over the Vulkan device (Exports.cpp). Off: on vkd3d-proton's D3D12. Otherwise XeFG runs
		// where the matrices are
		std::atomic_bool vkd3dVulkan = true;
		// Not saved
		std::atomic_bool debugLines = false;

		// Speed-ups of this build (the Delta FG patch). The parts of the default network that may be reused between
		// evaluations run in full on 1 of every N (1: every time, 2 to 6), see NetworkPort's Reuse. Saved in
		// OptiScaler.ini; the DLSSG_TO_XEFG_* variables give the values where nothing is saved
		std::atomic<int32_t> deepReuse = 1;   // the fusion U-Net's layers 2 through 6
		std::atomic<int32_t> coarseReuse = 1; // the coarse flow net but its head
		std::atomic<int32_t> refineReuse = 1; // the refinement flow net's deep convs
		// Each time the camera's turn per frame (averaged over 3 real frames) has changed by this much more against
		// the last full run, the reused parts come down a step toward running every time (0: off). Ini key
		// ReuseTurnStep since build 22 (ReuseMotion was all or nothing at 0.004)
		std::atomic<float> reuseMotion = 0.01f;
		// XeFG writes the generated frame straight into the game's output: 0 off, 1 at 2X, 2 at 2X and a pair's first
		// generated frame at 3X and up. Off by default like every speed-up: by default this build is the original
		std::atomic<int32_t> directOutput = 0;
		// Not saved: GPU time of every dispatch in the log (costs ~40 us per dispatch), XeFG's shaders to files
		std::atomic_bool profile = false;
		std::atomic_bool dumpShaders = false;
		// Delta FG: the fusion U-Net runs at 0 full, 1 three quarters or 2 half of XeFG's input size per axis, its
		// input resampled and its output interpolated back (NetworkPort's RecordUNet). Int8 dot products on Vulkan only
		std::atomic<int32_t> unetScale = 0;

		// Latched once per real frame. Independent of Direct output for the first generated frame.
		std::atomic_bool mfgCopies = false;

		// Build 33 (Michau's suggestion): the reuses' full runs on different real frames (NetworkPort's Reuse), so that
		// no frame pays for all of them. Ini key ReuseStagger
		std::atomic_bool reuseStagger = false;

		// Build 35: at 4X and up the generated frames away from a pair's middle run the U-Net at 1/2, the middle one at
		// unetScale (NetworkPort's RecordUNet). Ini key UNetSideHalf. Off by default and left out of the presets
		std::atomic_bool unetSideHalf = false;

		// Build 36: real frames the async compute probe still has to start logging (Exports.cpp's QueueHooks), set by
		// the Debug tab's "Log queues" button. Not saved
		std::atomic<int32_t> queueProbe = 0;

		// Builds 37 and 38: the game's next frame starts before XeFG is done with the pair, so it runs on the graphics
		// queue beside XeFG on OptiScaler's compute queue (Exports.cpp's QueueHooks, FrameGenerator::Releases).
		// 0 off, 1 once the pair's first generated frame is done (build 37, 3X and up), 2 once the capture of the real
		// frame is done (build 38, 2X too). Ini key Overlap (build 37's OverlapNext=true reads as 1). Off by default,
		// Apply maximum savings sets 2 (build 39), Apply recommended too (build 40)
		std::atomic<int32_t> overlap = 0;

		// Build 45, Debug (not saved): XeFG's warp (42068B) run once more in each evaluation, to measure whether it
		// hides beside the fusion U-Net (the idea of running the pair's later warps early, tablero 22). 0 off, 1 right
		// after XeFG's own, between barriers, 2 in 8 slices, each beside a U-Net dispatch. It writes the same bytes again,
		// the image doesn't change
		std::atomic<int32_t> warpProbe = 0;

		// Build 46, Debug (not saved): XeFG's composition (6108B) in 16 horizontal bands, 1 top down, 2 bottom up (the
		// rows written last first, from the Infinity Cache). The same work, the same image
		std::atomic<int32_t> composeBands = 0;
	};

	inline Options options;

	enum class Xmx : int32_t
	{
		Unknown, // XeFG hasn't looked at a GPU yet
		Supported,
		Unsupported,
	};

	inline std::atomic<Xmx> xmx = Xmx::Unknown;

	// The same for the two ways to int8 wave matrices (WaveMatrix)
	inline std::atomic<Xmx> amdIntrinsics = Xmx::Unknown;
	inline std::atomic<Xmx> linAlg = Xmx::Unknown;
	// and for Vulkan's int8 cooperative matrices and either API's dot products, which the network port's kernels use
	inline std::atomic<Xmx> cooperativeMatrices = Xmx::Unknown;
	inline std::atomic<Xmx> dotProducts = Xmx::Unknown;
	// Depth and motion vectors of the last real frame are ones Options::halfInputs applies to
	inline std::atomic_bool halfInputsUsable = false;
	// The game gave a HUDless color with its last real frame
	inline std::atomic_bool hudlessProvided = false;
	// The game's device is vkd3d-proton's and Options::vkd3dVulkan decides where XeFG runs
	inline std::atomic_bool vkd3dVulkanAvailable = false;
	// The frame generator that ran last is on Vulkan: the tab offers that API's wave matrices
	inline std::atomic_bool vulkan = false;

	// One real frame of the frame generator that ran last
	struct Status
	{
		uint32_t width = 0;
		uint32_t height = 0;
		uint32_t generatedFrames = 0; // between two real frames
		bool hudless = false;
		bool xmxNetwork = false;
		WaveMatrix::Path waveMatrix = WaveMatrix::Path::None;
		bool failed = false; // no XeFG context
		bool fp16 = false;   // 16-bit float (scRGB) back buffer, XeFG only takes 8-bit and HDR10
	};

	void Report(const Status& status);

	// The overlap in effect. Build 39 required LatencyFleX 2 here; build 40 drops that (OptiScaler's own LatencyFleX
	// can't be seen from the dll, the person, 18 dic) and paces the game itself instead (Exports.cpp's Pace, always
	// with the overlap since build 41)
	inline int32_t Overlap()
	{
		const int32_t mode = options.overlap;
		return mode > 0 ? (mode > 2 ? 2 : mode) : 0;
	}
} // namespace Plugin
