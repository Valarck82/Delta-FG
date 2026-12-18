#include "Plugin.h"
#include "Log.h"
#include "NetworkPort.h"
#include "Timing.h"
#include "Util.h"
#include "XeFG.h"
#include "optiscaler_plugin.h"

#include <algorithm>
#include <cstdlib>
#include <format>
#include <string_view>
#include <mutex>
#include <string>

namespace
{
	const OptiPluginApi* api = nullptr;
	OptiPlugin* self = nullptr;

	std::mutex mutex;
	Plugin::Status status;
	ULONGLONG reportedAt = 0;

	// No real frame for this long and frame generation is off
	constexpr ULONGLONG IdleAfterMs = 1000;

	// DLSSG_TO_XEFG_SHARE_FLOWS and DLSSG_TO_XEFG_HALF_INPUTS, 0 or 1, set the tab's switches before OptiScaler's
	// settings are read, for runs without the menu
	const bool environmentRead = []
		{
			char setting[8]{};
			if (GetEnvironmentVariableA("DLSSG_TO_XEFG_SHARE_FLOWS", setting, sizeof(setting)))
				Plugin::options.shareFlows = setting[0] != '0';
			if (GetEnvironmentVariableA("DLSSG_TO_XEFG_HALF_INPUTS", setting, sizeof(setting)))
				Plugin::options.halfInputs = setting[0] != '0';

			// The speed-ups' variables, the same way
			const auto every = [&](const char* name, std::atomic<int32_t>& option)
				{
					if (GetEnvironmentVariableA(name, setting, sizeof(setting)))
						option = std::clamp(atoi(setting), 1, 6);
				};
			every("DLSSG_TO_XEFG_DEEP_REUSE", Plugin::options.deepReuse);
			every("DLSSG_TO_XEFG_COARSE_REUSE", Plugin::options.coarseReuse);
			every("DLSSG_TO_XEFG_REFINE_REUSE", Plugin::options.refineReuse);
			if (GetEnvironmentVariableA("DLSSG_TO_XEFG_REUSE_MOTION", setting, sizeof(setting)))
				Plugin::options.reuseMotion = std::clamp(float(atof(setting)), 0.0f, 0.05f);
			if (GetEnvironmentVariableA("DLSSG_TO_XEFG_DIRECT_OUTPUT", setting, sizeof(setting)))
				Plugin::options.directOutput = setting[0] == '0' ? 0 : setting[0] == '1' ? 1 : 2;
			if (GetEnvironmentVariableA("DLSSG_TO_XEFG_PROFILE", setting, sizeof(setting)))
				Plugin::options.profile = setting[0] == '1';
			if (GetEnvironmentVariableA("DLSSG_TO_XEFG_DUMP", setting, sizeof(setting)))
				Plugin::options.dumpShaders = setting[0] == '1';
			// 75 or 3/4, 50 or 1/2; anything else full
			if (GetEnvironmentVariableA("DLSSG_TO_XEFG_UNET_SCALE", setting, sizeof(setting)))
			{
				const std::string_view value = setting;
				Plugin::options.unetScale = value == "75" || value == "3/4" ? 1 : value == "50" || value == "1/2" ? 2 : 0;
			}
			// Build 33: 0 or 1
			if (GetEnvironmentVariableA("DLSSG_TO_XEFG_REUSE_STAGGER", setting, sizeof(setting)))
				Plugin::options.reuseStagger = setting[0] == '1';
			// Build 35: 0 or 1
			if (GetEnvironmentVariableA("DLSSG_TO_XEFG_UNET_SIDE_HALF", setting, sizeof(setting)))
				Plugin::options.unetSideHalf = setting[0] == '1';
			// Build 37: 0 or 1 (after the first generated frame). Build 38: DLSSG_TO_XEFG_OVERLAP 0, 1 or 2
			if (GetEnvironmentVariableA("DLSSG_TO_XEFG_OVERLAP_NEXT", setting, sizeof(setting)))
				Plugin::options.overlap = setting[0] == '1' ? 1 : 0;
			if (GetEnvironmentVariableA("DLSSG_TO_XEFG_OVERLAP", setting, sizeof(setting)))
				Plugin::options.overlap = std::clamp(atoi(setting), 0, 2);
			return true;
		}();

	void Green(const char* text) { api->TextColored(0.45f, 0.85f, 0.45f, 1.0f, text); }
	void Red(const char* text) { api->TextColored(1.0f, 0.45f, 0.4f, 1.0f, text); }

	void DrawStatus()
	{
		// The evaluations are timed while someone looks at the result
		Timing::TabDrawn();

		Plugin::Status current;
		bool active;
		{
			std::scoped_lock lock(mutex);
			current = status;
			active = reportedAt != 0 && GetTickCount64() - reportedAt < IdleAfterMs;
		}

		const auto state = XeFG::State();
		auto logTooltip = [] { api->ItemTooltip(ThisModulePath().replace_extension(L".log").string().c_str()); };

		api->Section("Status");

		if (state == XeFG::LoadState::Failed)
		{
			Red("No compatible libxess_fg.dll");
			logTooltip();
		}
		else if (active && current.failed && current.fp16)
		{
			Red("16-bit HDR isn't supported");
			api->Text("XeFG only supports SDR and HDR10, switch the game to one of them");
		}
		else if (active && current.failed)
		{
			Red("XeFG couldn't start");
			logTooltip();
		}
		else if (active)
		{
			Green(std::format("Generating {}x", current.generatedFrames + 1).c_str());
			api->Text(std::format("{}x{} \xC2\xB7 {}", current.width, current.height,
				current.hudless ? "HUDless UI" : "UI interpolated").c_str());
		}
		else
		{
			api->TextDisabled("Idle");
		}

		if (state != XeFG::LoadState::Loaded)
			return;

		const auto& library = XeFG::Library();
		auto line = std::format("XeFG {}.{}.{}", library.major, library.minor, library.patch);

		if (active && !current.failed)
		{
			// The default network, as far as the port's kernels don't run it instead of XeFG's shaders
			const uint32_t ported = current.xmxNetwork ? 0 : NetworkPort::PortedParts();
			line += current.xmxNetwork ? " \xC2\xB7 XMX network" : ported == NetworkPort::Parts ? " \xC2\xB7 network port"
				: ported ? std::format(" \xC2\xB7 network port ({} of {} parts)", ported, NetworkPort::Parts)
				: " \xC2\xB7 default network";
			if (current.waveMatrix == WaveMatrix::Path::AmdIntrinsics)
				line += " \xC2\xB7 WMMA (AMD)";
			else if (current.waveMatrix == WaveMatrix::Path::LinAlg)
				line += " \xC2\xB7 WMMA (LinAlg)";
			else if (current.waveMatrix == WaveMatrix::Path::CooperativeMatrix)
				line += " \xC2\xB7 cooperative matrices";
			else if (current.waveMatrix == WaveMatrix::Path::DotProduct)
				line += " \xC2\xB7 int8 dot products";
		}

		api->Text(line.c_str());
		api->ItemTooltip(std::format("{}\n{}", library.path.string(),
			library.knownBuild ? "Known build" : "Functions found by scanning").c_str());

		if (const auto time = Timing::Get(); active && !current.failed && time.generated)
		{
			api->Text(std::format("GPU time: {:.2f} ms per fake frame, {:.2f} ms per real frame", time.perGenerated,
				time.perReal).c_str());
			api->ItemTooltip("What frame generation takes on the GPU, the average of the last 60 real frames.\n"
							 "Measured while this menu is open. Compare settings with this, not with the frame rate.");
		}

		if (const auto progress = NetworkPort::Progress(); progress.total)
		{
			api->Text(std::format("Network port: preparing kernels {}/{}", progress.done, progress.total).c_str());
			api->ItemTooltip("Generated frames use XeFG's own shaders until the port's kernels are compiled");
		}
	}

	void DrawSettings()
	{
		api->Section("Settings");

		const bool noXmx = Plugin::xmx == Plugin::Xmx::Unsupported;
		bool xmxNetwork = Plugin::options.xmxNetwork && !noXmx;

		api->Disabled(noXmx);

		if (api->Checkbox("XMX network", &xmxNetwork))
		{
			Plugin::options.xmxNetwork = xmxNetwork;
			api->SetBool(self, "XmxNetwork", xmxNetwork);
		}

		api->ItemTooltip(noXmx ? "Only for Intel GPUs with XMX, on DX12"
							   : "XeFG's network for Intel GPUs with XMX.\nOff uses the one every other GPU gets.");
		api->Disabled(false);

		const bool noAmd = Plugin::amdIntrinsics == Plugin::Xmx::Unsupported;
		const bool noLinAlg = Plugin::linAlg == Plugin::Xmx::Unsupported;
		const bool noCooperative = Plugin::cooperativeMatrices != Plugin::Xmx::Supported;
		const bool noDot = Plugin::dotProducts != Plugin::Xmx::Supported;
		const bool none = noAmd && noLinAlg && noCooperative && noDot;
		bool networkPort = Plugin::options.networkPort;

		api->SameLine();
		api->Disabled(none);

		if (api->Checkbox("Network port", &networkPort))
		{
			Plugin::options.networkPort = networkPort;
			api->SetBool(self, "NetworkPort", networkPort);
		}

		api->ItemTooltip(none
			? "Needs int8 wave matrices or dot products, see Wave matrices"
			: "Runs whole parts of the default network with dlssg-to-xefg's own kernels on the wave matrices\n"
			  "picked below (the flow nets and the fusion U-Net), same output. Off: XeFG's shaders for them.");

		// The API's own ways only: Off and Auto, then AMD intrinsics and LinAlg on D3D12, cooperative matrices on Vulkan,
		// and int8 dot products on both
		using Plugin::WaveMatrices;
		const bool vulkan = Plugin::vulkan;
		const char* const d3d12Items[] = { "Off", "Auto", "AMD intrinsics", "LinAlg (SM 6.10)", "Int8 dot products" };
		const bool d3d12Disabled[] = { false, none, noAmd, noLinAlg, noDot };
		const char* const vulkanItems[] = { "Off", "Auto", "Cooperative matrices", "Int8 dot products" };
		const bool vulkanDisabled[] = { false, noCooperative && noDot, noCooperative, noDot };
		const int32_t dotItem = vulkan ? 3 : 4;
		const auto picked = Plugin::ForApi(Plugin::options.waveMatrices, vulkan);
		auto item = picked == WaveMatrices::CooperativeMatrix ? 2 : picked == WaveMatrices::DotProduct ? dotItem
			: static_cast<int32_t>(picked);

		if (api->Combo("Wave matrices", &item, vulkan ? vulkanItems : d3d12Items, vulkan ? 4 : 5,
			vulkan ? vulkanDisabled : d3d12Disabled))
		{
			const auto value = vulkan && item == 2 ? WaveMatrices::CooperativeMatrix
				: item == dotItem ? WaveMatrices::DotProduct : static_cast<WaveMatrices>(item);
			Plugin::options.waveMatrices = value;
			api->SetInt(self, "WaveMatrices", static_cast<int32_t>(value));
		}

		api->ItemTooltip(none
			? "Only for GPUs with int8 wave matrices, default network. DX12: AMD's driver extension (RDNA3, RDNA4)\n"
			  "or Shader Model 6.10 LinAlg (needs the 1.621 Agility SDK, OptiScaler's FsrAgilitySDKUpgrade).\n"
			  "Vulkan: VK_KHR_cooperative_matrix with VK_EXT_cooperative_matrix_maintenance1.\n"
			  "Both: int8 dot products (DX12: Shader Model 6.6)"
			: vulkan
			? "Runs the default network's flow nets and fusion U-Net on int8 cooperative matrices\n"
			  "or int8 dot products (the network port's kernels), same output.\n"
			  "Auto: cooperative matrices where they're there, else dot products on RDNA2 (RADV).\n"
			  "Off uses XeFG's own shaders. Recreates XeFG's context."
			: "Runs the default network's heaviest convolutions on int8 wave matrices, or its flow nets and\n"
			  "fusion U-Net on int8 dot products (the network port's kernels), same output.\n"
			  "Auto: dot products on RDNA2, else AMD's driver extension where it's there, else LinAlg.\n"
			  "Off uses XeFG's own shaders. Recreates XeFG's context.");
		api->Disabled(false);

		// Only there on vkd3d-proton whose Vulkan device runs the network port's kernels
		if (Plugin::vkd3dVulkanAvailable)
		{
			bool vkd3dVulkan = Plugin::options.vkd3dVulkan;

			if (api->Checkbox("Run on vkd3d-proton's Vulkan device", &vkd3dVulkan))
			{
				Plugin::options.vkd3dVulkan = vkd3dVulkan;
				api->SetBool(self, "Vkd3dVulkan", vkd3dVulkan);
			}

			api->ItemTooltip("XeFG runs on the Vulkan device behind vkd3d-proton's D3D12, on int8 cooperative\n"
							 "matrices or dot products. Off runs it on vkd3d-proton's D3D12, on that API's wave\n"
							 "matrices or dot products where it has them. Same output, Wave matrices below offers\n"
							 "the picked one's. Recreates XeFG's context.");
		}

		bool shareFlows = Plugin::options.shareFlows;

		if (api->Checkbox("Share flow nets between fake frames", &shareFlows))
		{
			Plugin::options.shareFlows = shareFlows;
			api->SetBool(self, "ShareFlows", shareFlows);
		}

		api->ItemTooltip("Improves performance at 3x and 4x but may introduce artifacting with objects that left\n"
						 "the screen between the two frames. Always active in 5x, 6x and constant fps mode.");

		// Delta FG: "Half-res MVs and depth" is in the Speed-ups section (the person, 17 dic)

		// Without a HUDless image the UI is interpolated whatever the setting says
		const bool hudlessProvided = Plugin::hudlessProvided;
		bool uiInterpolation = !hudlessProvided || Plugin::options.uiInterpolation;
		api->Disabled(!hudlessProvided);

		if (api->Checkbox("UI interpolation", &uiInterpolation))
		{
			Plugin::options.uiInterpolation = uiInterpolation;
			api->SetBool(self, "UiInterpolation", uiInterpolation);
		}

		api->ItemTooltip(hudlessProvided
			? "The UI is interpolated together with the scene. Turn off to take it from the game's\n"
			  "HUDless image instead, so it isn't warped, if that image is correct."
			: "The UI is interpolated together with the scene.\n"
			  "The game gives no HUDless image to take it from instead.");
		api->Disabled(false);
		// Delta FG: "Debug lines" moved to the Debug section (DrawDebug)
	}

	// The Delta FG patch's speed-ups, all of them changeable while the game runs
	void DrawSpeedups()
	{
		api->Section("Speed-ups");
		api->TextColored(1.0f, 0.85f, 0.2f, 1.0f, "Possible image quality loss, use at your own risk");

		// Defaults: every speed-up off, what the original dlssg-to-xefg does. Recommended: a balance of speed and image
		// quality the person picked (17 dic): reuses 1 of every 3, and Direct output (same image). Build 33: the U-Net
		// stays at full resolution there (the person, 17 dic: a reduced one makes UI text flicker without HUDless),
		// 3/4 is left to the menu, and the reuses' full runs are staggered (Michau's suggestion). Build 40 (the person,
		// 18 dic, NTE): U-Net deep and refinement 1 of every 2 (refinement at 3 made some artifacts), coarse off (it made
		// the map feel choppy when moved), and the overlap after the capture, paced
		static constexpr int32_t RecommendedDeep = 2, RecommendedCoarse = 1, RecommendedRefine = 2, RecommendedScale = 0;
		const auto setStagger = [](bool enabled)
			{
				Plugin::options.reuseStagger = enabled;
				api->SetBool(self, "ReuseStagger", enabled);
			};
		const auto setInt = [](const char* key, std::atomic<int32_t>& option, int32_t value)
			{
				option = value;
				api->SetInt(self, key, value);
			};
		const auto setMfgCopies = [](bool enabled)
			{
				Plugin::options.mfgCopies = enabled;
				api->SetBool(self, "MfgCopies", enabled);
			};
		// Build 35: left out of the presets at first. Build 38: Recommended turns it on (the person, 17 dic: the side
		// frames at 1/2 there instead of the whole U-Net at 1/2); Maximum savings has the whole U-Net at 1/2 already
		const auto setSideHalf = [](bool enabled)
			{
				Plugin::options.unetSideHalf = enabled;
				api->SetBool(self, "UNetSideHalf", enabled);
			};
		// Builds 37 and 38: left out of the presets, only Defaults turns it off. Build 39: Maximum savings sets 2, build
		// 40 Recommended too (the person, 18 dic)
		const auto setOverlap = [](int32_t mode)
			{
				Plugin::options.overlap = mode;
				api->SetInt(self, "Overlap", mode);
				api->SetBool(self, "OverlapNext", false); // build 37's key, now read only where Overlap isn't saved
			};

		if (api->Button("Apply recommended"))
		{
			setInt("DeepReuse", Plugin::options.deepReuse, RecommendedDeep);
			setInt("CoarseReuse", Plugin::options.coarseReuse, RecommendedCoarse);
			setInt("RefineReuse", Plugin::options.refineReuse, RecommendedRefine);
			setInt("UNetScale", Plugin::options.unetScale, RecommendedScale);
			setMfgCopies(true);
			setInt("DirectOutput", Plugin::options.directOutput, 2);
			// Build 42: the camera turn guard at its default, as in the person's settings (18 dic: without it U-Net deep
			// layers' reuse doubles things in turns; build 41 had removed it)
			Plugin::options.reuseMotion = 0.01f;
			api->SetFloat(self, "ReuseTurnStep", 0.01f);
			// Build 32: the person, 17 dic ("tambien los motion vectors dejalo activo")
			Plugin::options.halfInputs = true;
			api->SetBool(self, "HalfInputs", true);
			setStagger(true);
			setSideHalf(true);
			// Build 44 (the person, 18 dic): after the 1st generated frame, too much stuttering after the capture
			setOverlap(1);
		}
		api->ItemTooltip("U-Net deep and refinement reuses 1 of every 2 (staggered), coarse off, U-Net Full with the\n"
						 "side frames at 1/2, Direct output, Optimize MFG copies, reduced MVs and depth, Overlap after\n"
						 "the 1st generated frame, paced. Balances speed and image quality.");
		api->SameLine();
		// The most saving of each option (the person, 17 dic). The camera turn guard stays at its default: without it
		// reuses of 1 of every 6 doubled characters in fast turns
		if (api->Button("Apply maximum savings"))
		{
			setInt("DeepReuse", Plugin::options.deepReuse, 6);
			setInt("CoarseReuse", Plugin::options.coarseReuse, 6);
			setInt("RefineReuse", Plugin::options.refineReuse, 6);
			setInt("UNetScale", Plugin::options.unetScale, 2);
			setMfgCopies(true);
			setInt("DirectOutput", Plugin::options.directOutput, 2);
			Plugin::options.reuseMotion = 0.01f;
			api->SetFloat(self, "ReuseTurnStep", 0.01f);
			Plugin::options.halfInputs = true;
			api->SetBool(self, "HalfInputs", true);
			setStagger(true);
			// Build 39 (the person, 18 dic): the overlap after the capture
			setOverlap(2);
		}
		api->ItemTooltip("Reuses 1 of every 6 (staggered), U-Net 1/2, Direct output, Optimize MFG copies, reduced MVs\n"
						 "and depth, Overlap after the capture, paced. The most speed, and the most risk\n"
						 "of soft edges and ghosting on moving things.");
		api->SameLine();
		if (api->Button("Defaults (original)"))
		{
			setInt("DeepReuse", Plugin::options.deepReuse, 1);
			setInt("CoarseReuse", Plugin::options.coarseReuse, 1);
			setInt("RefineReuse", Plugin::options.refineReuse, 1);
			setInt("UNetScale", Plugin::options.unetScale, 0);
			setMfgCopies(false);
			setInt("DirectOutput", Plugin::options.directOutput, 0);
			Plugin::options.reuseMotion = 0.01f;
			api->SetFloat(self, "ReuseTurnStep", 0.01f);
			Plugin::options.halfInputs = false;
			api->SetBool(self, "HalfInputs", false);
			setStagger(false);
			setSideHalf(false);
			setOverlap(0);
		}
		api->ItemTooltip("Everything as the original dlssg-to-xefg: every speed-up off.");

		const auto every = [](const char* label, const char* key, std::atomic<int32_t>& option, int32_t recommended,
			const char* tooltip)
			{
				int32_t value = option;
				if (api->SliderInt(label, &value, 1, 6, value <= 1 ? "off" : value == recommended ?
					"1 of every %d (recommended)" : "1 of every %d"))
				{
					option = std::clamp(value, 1, 6);
					api->SetInt(self, key, option);
				}
				api->ItemTooltip(tooltip);
			};

		every("Reuse U-Net deep layers", "DeepReuse", Plugin::options.deepReuse, RecommendedDeep,
			"Runs U-Net layers 2-6 once every N evaluations per frame position, the saved output in between.");

		every("Reuse coarse flow net", "CoarseReuse", Plugin::options.coarseReuse, RecommendedCoarse,
			"The coarse flow net runs in full on 1 of every N real frames (its head every time).");
		every("Reuse refinement flow net", "RefineReuse", Plugin::options.refineReuse, RecommendedRefine,
			"The refinement flow net's deep layers run on 1 of every N real frames. Watch fast moving edges.");

		float motion = Plugin::options.reuseMotion;
		// Gradual since build 22 (the person, 17 dic): its own ini key, ReuseTurnStep; ReuseMotion's saved values meant
		// all or nothing
		if (api->SliderFloat("Anti-ghosting on camera turns", &motion, 0.0f, 0.03f,
			motion <= 0.0f ? "off" : "%.3f (lower = safer)"))
		{
			Plugin::options.reuseMotion = std::clamp(motion, 0.0f, 0.05f);
			api->SetFloat(self, "ReuseTurnStep", Plugin::options.reuseMotion);
		}
		api->ItemTooltip("With Reuse on: each time the camera's turning changes by this much, reuse drops one step,\n"
						 "and climbs back once the turn is steady. Lower = safer, higher = saves more. 0 = off.");

		// Build 33 (Michau's suggestion)
		bool stagger = Plugin::options.reuseStagger;
		if (api->Checkbox("Stagger reuse full runs", &stagger))
			setStagger(stagger);
		api->ItemTooltip("With Reuse on: each reused part runs in full on a different real frame, so frame times stay\n"
						 "even. Same savings on average.");

		// On: mode 2 (2X, and a pair's first generated frame at 3X and up), off: 0. Mode 1 (2X only) is left to the
		// variable and the ini
		bool direct = Plugin::options.directOutput != 0;
		if (api->Checkbox("Direct output", &direct))
		{
			Plugin::options.directOutput = direct ? 2 : 0;
			api->SetInt(self, "DirectOutput", Plugin::options.directOutput);
		}
		api->ItemTooltip("XeFG writes the first generated frame of each pair straight to the game's output. Same image.");

		const char* const scaleItems[] = { "Full (as Intel's)", "3/4", "1/2" };
		int32_t scale = std::clamp(Plugin::options.unetScale.load(), 0, 2);
		const bool scaleDisabled[] = { false, false, false };
		if (api->Combo("U-Net resolution", &scale, scaleItems, 3, scaleDisabled))
		{
			Plugin::options.unetScale = scale;
			api->SetInt(self, "UNetScale", scale);
		}
		api->ItemTooltip("XeFG's blending network (its biggest cost) at 3/4 or 1/2 size per axis: faster, softer edges on\n"
						 "moving things, UI text can flicker without HUDless. Int8 dot products mode only.");

		bool sideHalf = Plugin::options.unetSideHalf;
		if (api->Checkbox("Side frames' U-Net at 1/2 (3X and up)", &sideHalf))
			setSideHalf(sideHalf);
		api->ItemTooltip("3X: the 2nd generated frame, 4X and up: the frames away from the middle run the U-Net at 1/2,\n"
						 "the rest at the resolution above. UI text can flicker on them without HUDless. Int8 dot\n"
						 "products mode only.");

		// The original's "Half-res MVs and depth" (key HalfInputs), moved here, and with an upscaler 80 % instead of
		// nothing (FrameGenerator::CaptureHalf). Where it can't apply nothing is reduced whatever the setting says
		const bool halfUsable = Plugin::halfInputsUsable;
		bool halfInputs = halfUsable && Plugin::options.halfInputs;
		api->Disabled(!halfUsable);
		if (api->Checkbox("Reduced MVs and depth", &halfInputs))
		{
			Plugin::options.halfInputs = halfInputs;
			api->SetBool(self, "HalfInputs", halfInputs);
		}
		api->ItemTooltip("Smaller motion vectors and depth for XeFG: half size at native or native AA, 80 % with an\n"
						 "upscaler. Edges of moving objects become less defined.");
		api->Disabled(false);

		bool mfgCopies = Plugin::options.mfgCopies;
		if (api->Checkbox("Optimize MFG copies", &mfgCopies))
			setMfgCopies(mfgCopies);
		api->ItemTooltip("3X and up: fewer copies for the capture and the later generated frames. Same image.");

		// Build 40 (the person, 18 dic): no longer greyed out without LatencyFleX 2, paced instead. Build 41: the pacing
		// always comes with it, no checkbox (the person: "que la casilla no haga falta")
		const char* const overlapItems[] = { "Off", "After the 1st generated frame (3X+)", "After the capture (2X too)" };
		int32_t overlap = std::clamp(Plugin::options.overlap.load(), 0, 2);
		const bool overlapDisabled[] = { false, false, false };
		if (api->Combo("Overlap XeFG with the next frame", &overlap, overlapItems, 3, overlapDisabled))
			setOverlap(overlap);
		api->ItemTooltip("The game starts its next frame before XeFG is done, both run at once. Same image.\n"
						 "After the capture overlaps the most and works at 2X too. From 5X on both overlap only\n"
						 "the last 3 generated frames (more lost fps in tests). The game can't queue more than one\n"
						 "frame ahead meanwhile (never waits with LatencyFleX). Measure with the fps (MangoHud).");
	}

	// Delta FG: the diagnostic tools in a section of their own below Speed-ups (the person, 17 dic: only what gains
	// speed among the speed-ups), "Debug lines" of the original's Settings with them. None of them is saved
	void DrawDebug()
	{
		api->Section("Debug");

		bool debugLines = Plugin::options.debugLines;
		if (api->Checkbox("Debug lines", &debugLines))
			Plugin::options.debugLines = debugLines;
		api->ItemTooltip("XeFG draws debug lines into the frames it generated. Not saved.");

		bool profile = Plugin::options.profile;
		if (api->Checkbox("Per-dispatch profile (log)", &profile))
			Plugin::options.profile = profile;
		api->ItemTooltip("Writes the GPU time of every XeFG dispatch to the log every 10 s. Costs ~40 us per\n"
						 "dispatch while on, so the times above go up. Not saved.");

		bool dump = Plugin::options.dumpShaders;
		if (api->Checkbox("Dump XeFG shaders", &dump))
			Plugin::options.dumpShaders = dump;
		api->ItemTooltip("Saves the shaders XeFG creates from now on to xefg_shaders next to the dll\n"
						 "(they're created when XeFG's context is, e.g. after changing Wave matrices). Not saved.");

		// Build 36: the async compute probe (Exports.cpp's QueueHooks). Build 43: 10 frames, and when the GPU finishes
		if (api->Button("Log queues"))
			Plugin::options.queueProbe = 10;
		api->ItemTooltip("Writes to the log, for the next 10 real frames, which GPU queue runs XeFG, every queue's\n"
						 "submissions around it and when the GPU finishes each. Changes nothing in the image.\n"
						 "Close the menu right after.");

		// Build 45: the probe for running the pair's later warps early (tablero 22)
		const char* const warpItems[] = { "Off", "Once more, alone", "Once more, beside the U-Net" };
		int32_t warp = std::clamp(Plugin::options.warpProbe.load(), 0, 2);
		const bool warpDisabled[] = { false, false, false };
		if (api->Combo("Measure: XeFG's warp twice", &warp, warpItems, 3, warpDisabled))
			Plugin::options.warpProbe = warp;
		api->ItemTooltip("Runs XeFG's warp pass (42068B) twice in every generated frame, the image doesn't change.\n"
						 "Compare the GPU time above: Off, then alone (what the warp costs), then beside the U-Net\n"
						 "(what it costs running at once with it). Overlap off while measuring. Not saved.");

		// Build 46: the composition bottom up, to read from the Infinity Cache what was written last
		const char* const bandItems[] = { "Off", "16 bands, top down", "16 bands, bottom up" };
		int32_t bands = std::clamp(Plugin::options.composeBands.load(), 0, 2);
		const bool bandDisabled[] = { false, false, false };
		if (api->Combo("Measure: composition in bands", &bands, bandItems, 3, bandDisabled))
			Plugin::options.composeBands = bands;
		api->ItemTooltip("Runs XeFG's composition (6108B) in 16 horizontal bands, the image doesn't change. Bottom up\n"
						 "reads first what the warp and the U-Net wrote last, which may still be in the GPU's\n"
						 "Infinity Cache. Compare the GPU time: Off, top down, bottom up. Overlap off. Not saved.");
	}

	void DrawTab(void*)
	{
		DrawStatus();
		DrawSettings();
		DrawSpeedups();
		DrawDebug();
	}
} // namespace

void Plugin::Report(const Status& reported)
{
	std::scoped_lock lock(mutex);
	status = reported;
	reportedAt = GetTickCount64();
}

extern "C" __declspec(dllexport) bool OptiPluginInit(const OptiPluginApi* optiApi, OptiPlugin* plugin)
{
	api = optiApi;
	self = plugin;

	Log::Info("OptiScaler plugin API version {}", api->version);

	Plugin::options.xmxNetwork = api->GetBool(self, "XmxNetwork", Plugin::options.xmxNetwork);
	Plugin::options.uiInterpolation = api->GetBool(self, "UiInterpolation", Plugin::options.uiInterpolation);
	Plugin::options.networkPort = api->GetBool(self, "NetworkPort", Plugin::options.networkPort);
	Plugin::options.shareFlows = api->GetBool(self, "ShareFlows", Plugin::options.shareFlows);
	Plugin::options.halfInputs = api->GetBool(self, "HalfInputs", Plugin::options.halfInputs);
	Plugin::options.vkd3dVulkan = api->GetBool(self, "Vkd3dVulkan", Plugin::options.vkd3dVulkan);
	Plugin::options.deepReuse = std::clamp(api->GetInt(self, "DeepReuse", Plugin::options.deepReuse), 1, 6);
	Plugin::options.coarseReuse = std::clamp(api->GetInt(self, "CoarseReuse", Plugin::options.coarseReuse), 1, 6);
	Plugin::options.refineReuse = std::clamp(api->GetInt(self, "RefineReuse", Plugin::options.refineReuse), 1, 6);
	Plugin::options.reuseMotion = std::clamp(api->GetFloat(self, "ReuseTurnStep", Plugin::options.reuseMotion), 0.0f,
		0.05f);
	Plugin::options.directOutput = std::clamp(api->GetInt(self, "DirectOutput", Plugin::options.directOutput), 0, 2);
	Plugin::options.unetScale = std::clamp(api->GetInt(self, "UNetScale", Plugin::options.unetScale), 0, 2);
	// Wmma=false is the older AMD WMMA checkbox, off
	const auto waveMatrices = api->GetInt(self, "WaveMatrices", api->GetBool(self, "Wmma", true)
		? (int32_t)Plugin::WaveMatrices::Auto : (int32_t)Plugin::WaveMatrices::Off);
	if (waveMatrices >= (int32_t)Plugin::WaveMatrices::Off && waveMatrices <= (int32_t)Plugin::WaveMatrices::DotProduct)
		Plugin::options.waveMatrices = static_cast<Plugin::WaveMatrices>(waveMatrices);

	Plugin::options.mfgCopies = api->GetBool(self, "MfgCopies", Plugin::options.mfgCopies);
	Plugin::options.reuseStagger = api->GetBool(self, "ReuseStagger", Plugin::options.reuseStagger);
	Plugin::options.unetSideHalf = api->GetBool(self, "UNetSideHalf", Plugin::options.unetSideHalf);
	// Build 37 saved OverlapNext (on: after the first generated frame), build 38 Overlap (0 to 2)
	if (api->GetBool(self, "OverlapNext", false))
		Plugin::options.overlap = 1;
	Plugin::options.overlap = std::clamp(api->GetInt(self, "Overlap", Plugin::options.overlap), 0, 2);

	return api->RegisterTab(self, "dlssg-to-xefg", "XeFG replacing DLSS Frame Generation", DrawTab, nullptr);
}
