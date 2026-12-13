// Ejecuta el proveedor real sobre las texturas de una ráfaga, sin iniciar el juego.
#include <windows.h>
#include <d3d12.h>
#include <dxgi1_4.h>
#include <wrl/client.h>
#include <array>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <iostream>
#include <string>
#include <unordered_map>
#include <vector>
#ifdef FG_FFX
#include "ffx/ffx_framegeneration.h"
#include "ffx/dx12/ffx_api_dx12.h"
#endif

using Microsoft::WRL::ComPtr;
using List = ID3D12GraphicsCommandList;
using Res = ID3D12Resource;
using State = D3D12_RESOURCE_STATES;
constexpr auto CopyDst = D3D12_RESOURCE_STATE_COPY_DEST;
constexpr auto Read = D3D12_RESOURCE_STATE_NON_PIXEL_SHADER_RESOURCE;
constexpr auto Output = D3D12_RESOURCE_STATE_UNORDERED_ACCESS;

static void require(bool ok, const char *operation) {
    if (!ok) {
        std::fprintf(stderr, "fallo en %s\n", operation);
        std::exit(2);
    }
}
static void check(HRESULT hr, const char *operation) {
    if (FAILED(hr)) std::fprintf(stderr, "HRESULT %#lx\n", static_cast<unsigned long>(hr));
    require(SUCCEEDED(hr), operation);
}
static void transition(List *cmd, Res *resource, State before, State after) {
    if (before == after) return;
    D3D12_RESOURCE_BARRIER barrier{};
    barrier.Type = D3D12_RESOURCE_BARRIER_TYPE_TRANSITION;
    barrier.Transition = {resource, D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES, before, after};
    cmd->ResourceBarrier(1, &barrier);
}
struct Params {
    void **table;
    std::unordered_map<std::string, void *> ptr;
    std::unordered_map<std::string, UINT> ints;
    std::unordered_map<std::string, float> floats;
};
template<class T, auto Field>
static unsigned getParam(Params *p, const char *key, T *value) {
    const auto &data = p->*Field;
    auto found = data.find(key);
    if (found == data.end()) return 0xbad00005;
    *value = found->second;
    return 1;
}
static void setUInt(Params *p, const char *key, UINT value) { p->ints[key] = value; }
static void setPtr(Params *p, const char *key, void *value) { p->ptr[key] = value; }

struct Frame { std::array<ComPtr<Res>, 4> input; };

struct Gpu {
    ComPtr<ID3D12Device> device;
    ComPtr<ID3D12CommandQueue> queue;
    ComPtr<ID3D12CommandAllocator> alloc;
    ComPtr<List> cmd;
    ComPtr<ID3D12Fence> fence;
    ComPtr<ID3D12QueryHeap> timers;
    ComPtr<Res> times, readback;
    UINT64 serial = 0, frequency = 0;

    Gpu() {
        ComPtr<IDXGIFactory1> factory;
        check(CreateDXGIFactory1(IID_PPV_ARGS(&factory)), "CreateDXGIFactory1");
        const char *requestedName = std::getenv("FG_GPU_NAME");
        std::string request = requestedName ? requestedName : "";
        for (UINT index = 0; ; ++index) {
            ComPtr<IDXGIAdapter1> adapter;
            if (factory->EnumAdapters1(index, &adapter) == DXGI_ERROR_NOT_FOUND) break;
            DXGI_ADAPTER_DESC1 info{};
            check(adapter->GetDesc1(&info), "GetDesc1");
            if (info.Flags & DXGI_ADAPTER_FLAG_SOFTWARE) continue;
            char name[256]{};
            WideCharToMultiByte(CP_UTF8, 0, info.Description, -1, name, sizeof(name), nullptr, nullptr);
            std::fprintf(stderr, "adaptador %u %s\n", index, name);
            if (std::string(name).find(request) == std::string::npos) continue;
            HRESULT hr = D3D12CreateDevice(adapter.Get(), D3D_FEATURE_LEVEL_12_0, IID_PPV_ARGS(&device));
            if (SUCCEEDED(hr)) {
                std::fprintf(stderr, "GPU %s\n", name);
                break;
            }
            std::fprintf(stderr, "GPU %s, HRESULT %#lx\n", name, static_cast<unsigned long>(hr));
        }
        require(device.Get() != nullptr, "seleccionar GPU");
        D3D12_COMMAND_QUEUE_DESC q{};
        check(device->CreateCommandQueue(&q, IID_PPV_ARGS(&queue)), "CreateCommandQueue");
        check(queue->GetTimestampFrequency(&frequency), "GetTimestampFrequency");
        check(device->CreateCommandAllocator(q.Type, IID_PPV_ARGS(&alloc)), "CreateCommandAllocator");
        check(device->CreateCommandList(0, q.Type, alloc.Get(), nullptr, IID_PPV_ARGS(&cmd)), "CreateCommandList");
        check(device->CreateFence(0, D3D12_FENCE_FLAG_NONE, IID_PPV_ARGS(&fence)), "CreateFence");
        D3D12_QUERY_HEAP_DESC queries{D3D12_QUERY_HEAP_TYPE_TIMESTAMP, 2, 0};
        check(device->CreateQueryHeap(&queries, IID_PPV_ARGS(&timers)), "CreateQueryHeap");
        times = buffer(16, D3D12_HEAP_TYPE_READBACK);
    }

    ComPtr<Res> resource(const D3D12_RESOURCE_DESC &desc, D3D12_HEAP_TYPE type, State state) {
        D3D12_HEAP_PROPERTIES heap{type, D3D12_CPU_PAGE_PROPERTY_UNKNOWN, D3D12_MEMORY_POOL_UNKNOWN, 1, 1};
        ComPtr<Res> result;
        check(device->CreateCommittedResource(&heap, D3D12_HEAP_FLAG_NONE, &desc, state, nullptr,
                                              IID_PPV_ARGS(&result)), "CreateCommittedResource");
        return result;
    }
    ComPtr<Res> buffer(UINT64 size, D3D12_HEAP_TYPE type) {
        D3D12_RESOURCE_DESC desc{D3D12_RESOURCE_DIMENSION_BUFFER, 0, size, 1, 1, 1,
                                 DXGI_FORMAT_UNKNOWN, {1, 0}, D3D12_TEXTURE_LAYOUT_ROW_MAJOR, D3D12_RESOURCE_FLAG_NONE};
        return resource(desc, type, type == D3D12_HEAP_TYPE_UPLOAD ? D3D12_RESOURCE_STATE_GENERIC_READ : CopyDst);
    }
    ComPtr<Res> texture(UINT w, UINT h, DXGI_FORMAT format, bool output = false) {
        D3D12_RESOURCE_DESC desc{D3D12_RESOURCE_DIMENSION_TEXTURE2D, 0, w, h, 1, 1, format,
                                 {1, 0}, D3D12_TEXTURE_LAYOUT_UNKNOWN,
                                 output ? D3D12_RESOURCE_FLAG_ALLOW_UNORDERED_ACCESS : D3D12_RESOURCE_FLAG_NONE};
        return resource(desc, D3D12_HEAP_TYPE_DEFAULT, output ? Output : CopyDst);
    }
    void submit() {
        check(cmd->Close(), "Close");
        ID3D12CommandList *lists[] = {cmd.Get()};
        queue->ExecuteCommandLists(1, lists);
        check(queue->Signal(fence.Get(), ++serial), "Signal");
        check(fence->SetEventOnCompletion(serial, nullptr), "esperar GPU");
        check(alloc->Reset(), "Reset allocator");
        check(cmd->Reset(alloc.Get(), nullptr), "Reset list");
    }
    D3D12_TEXTURE_COPY_LOCATION layout(Res *tex, UINT64 &bytes) {
        const auto desc = tex->GetDesc();
        D3D12_TEXTURE_COPY_LOCATION copy{};
        copy.Type = D3D12_TEXTURE_COPY_TYPE_PLACED_FOOTPRINT;
        device->GetCopyableFootprints(&desc, 0, 1, 0, &copy.PlacedFootprint, nullptr, nullptr, &bytes);
        return copy;
    }
    ComPtr<Res> upload(const std::string &path, UINT w, UINT h, DXGI_FORMAT format, State state) {
        auto dest = texture(w, h, format);
        UINT64 bytes;
        auto from = layout(dest.Get(), bytes);
        auto staging = buffer(bytes, D3D12_HEAP_TYPE_UPLOAD);
        from.pResource = staging.Get();
        void *data = nullptr;
        check(staging->Map(0, nullptr, &data), "Map upload");
        std::ifstream input(path, std::ios::binary);
        for (UINT y = 0; y < h; ++y)
            input.read(static_cast<char *>(data) + size_t(y) * from.PlacedFootprint.Footprint.RowPitch, w * 4);
        require(bool(input), path.c_str());
        staging->Unmap(0, nullptr);
        D3D12_TEXTURE_COPY_LOCATION to{dest.Get(), D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX, {}};
        cmd->CopyTextureRegion(&to, 0, 0, 0, &from, nullptr);
        transition(cmd.Get(), dest.Get(), CopyDst, state);
        submit();
        return dest;
    }
    void copyResult(Res *out) {
        UINT64 bytes;
        auto to = layout(out, bytes);
        if (!readback) readback = buffer(bytes, D3D12_HEAP_TYPE_READBACK);
        to.pResource = readback.Get();
        D3D12_TEXTURE_COPY_LOCATION from{out, D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX, {}};
        transition(cmd.Get(), out, Output, D3D12_RESOURCE_STATE_COPY_SOURCE);
        cmd->CopyTextureRegion(&to, 0, 0, 0, &from, nullptr);
        transition(cmd.Get(), out, D3D12_RESOURCE_STATE_COPY_SOURCE, Output);
    }
    void save(Res *out, const std::string &path) {
        UINT64 bytes;
        const auto to = layout(out, bytes);
        void *data = nullptr;
        check(readback->Map(0, nullptr, &data), "Map readback");
        std::ofstream file(path, std::ios::binary);
        const auto &shape = to.PlacedFootprint.Footprint;
        for (UINT y = 0; y < shape.Height; ++y)
            file.write(static_cast<const char *>(data) + size_t(y) * shape.RowPitch, shape.Width * 4);
        require(bool(file), path.c_str());
        readback->Unmap(0, nullptr);
    }
    double duration() {
        void *data = nullptr;
        check(times->Map(0, nullptr, &data), "Map timing");
        auto ts = static_cast<const UINT64 *>(data);
        double ms = double(ts[1] - ts[0]) * 1000 / frequency;
        times->Unmap(0, nullptr);
        return ms;
    }
};

template<typename Fn>
static Fn exported(HMODULE dll, const char *name) {
    auto fn = GetProcAddress(dll, name);
    require(fn != nullptr, name);
    return reinterpret_cast<Fn>(fn);
}

#ifdef FG_FFX
static void checkFfx(ffxReturnCode_t result, const char *operation) {
    if (result != FFX_API_RETURN_OK) std::fprintf(stderr, "FidelityFX status %#x\n", unsigned(result));
    require(result == FFX_API_RETURN_OK, operation);
}
struct FidelityFx {
    ffxContext ctx{};
    PfnFfxDestroyContext destroy{};
    PfnFfxConfigure configure{};
    PfnFfxDispatch submit{};
    UINT64 frame = 0;

    void init(HMODULE dll, Gpu &gpu, UINT w, UINT h, UINT mw, UINT mh) {
        auto create = exported<PfnFfxCreateContext>(dll, "ffxCreateContext");
        destroy = exported<PfnFfxDestroyContext>(dll, "ffxDestroyContext");
        configure = exported<PfnFfxConfigure>(dll, "ffxConfigure");
        submit = exported<PfnFfxDispatch>(dll, "ffxDispatch");
        auto query = exported<PfnFfxQuery>(dll, "ffxQuery");
        ffxCreateBackendDX12Desc backend{};
        backend.header.type = FFX_API_CREATE_CONTEXT_DESC_TYPE_BACKEND_DX12;
        backend.device = gpu.device.Get();
        ffxCreateContextDescFrameGeneration desc{};
        desc.header.type = FFX_API_CREATE_CONTEXT_DESC_TYPE_FRAMEGENERATION;
        desc.header.pNext = &backend.header;
        desc.flags = FFX_FRAMEGENERATION_ENABLE_DEPTH_INVERTED | FFX_FRAMEGENERATION_ENABLE_HIGH_DYNAMIC_RANGE;
        desc.displaySize = {w, h};
        desc.maxRenderSize = {mw, mh};
        desc.backBufferFormat = ffxApiGetSurfaceFormatDX12(DXGI_FORMAT_R10G10B10A2_UNORM);
        checkFfx(create(&ctx, &desc.header, nullptr), "ffxCreateContext");
        ffxQueryGetProviderVersion version{};
        version.header.type = FFX_API_QUERY_DESC_TYPE_GET_PROVIDER_VERSION;
        if (query(&ctx, &version.header) == FFX_API_RETURN_OK && version.versionName)
            std::fprintf(stderr, "FidelityFX %s / id %#llx\n", version.versionName,
                         static_cast<unsigned long long>(version.versionId));
    }
    void evaluate(List *cmd, const Frame &in, Res *out, UINT w, UINT h, UINT mw, UINT mh, float mx, float my, bool reset) {
        ++frame;
        ffxConfigureDescFrameGeneration conf{};
        conf.header.type = FFX_API_CONFIGURE_DESC_TYPE_FRAMEGENERATION;
        conf.frameGenerationEnabled = true;
        conf.flags = FFX_FRAMEGENERATION_FLAG_NO_SWAPCHAIN_CONTEXT_NOTIFY;
        conf.generationRect = {0, 0, int(w), int(h)};
        conf.HUDLessColor = ffxApiGetResourceDX12(in.input[1].Get(), FFX_API_RESOURCE_STATE_COPY_DEST);
        conf.frameID = frame;
        checkFfx(configure(&ctx, &conf.header), "ffxConfigure");
        ffxDispatchDescFrameGenerationPrepareCameraInfo camera{};
        camera.header.type = FFX_API_DISPATCH_DESC_TYPE_FRAMEGENERATION_PREPARE_CAMERAINFO;
        camera.cameraForward[2] = camera.cameraUp[1] = camera.cameraRight[0] = 1.f;
        ffxDispatchDescFrameGenerationPrepare prep{};
        prep.header.type = FFX_API_DISPATCH_DESC_TYPE_FRAMEGENERATION_PREPARE;
        prep.header.pNext = &camera.header;
        prep.commandList = cmd;
        prep.frameID = frame;
        prep.renderSize = {mw, mh};
        prep.motionVectorScale = {mx, my};
        prep.frameTimeDelta = 1000.f / 30;
        prep.cameraNear = .01f;
        prep.cameraFar = 75000.f;
        // La ráfaga de DeltaFG no guarda la cámara de FSR. Se usa un eje neutro y 60° para cronometrar.
        prep.cameraFovAngleVertical = 1.0472f;
        prep.viewSpaceToMetersFactor = 1.f;
        prep.depth = ffxApiGetResourceDX12(in.input[3].Get(), FFX_API_RESOURCE_STATE_COPY_DEST);
        prep.motionVectors = ffxApiGetResourceDX12(in.input[2].Get(), FFX_API_RESOURCE_STATE_COPY_DEST);
        checkFfx(submit(&ctx, &prep.header), "ffxDispatch Prepare");
        ffxDispatchDescFrameGeneration gen{};
        gen.header.type = FFX_API_DISPATCH_DESC_TYPE_FRAMEGENERATION;
        gen.commandList = cmd;
        gen.presentColor = ffxApiGetResourceDX12(in.input[0].Get(), FFX_API_RESOURCE_STATE_COMPUTE_READ);
        gen.outputs[0] = ffxApiGetResourceDX12(out, FFX_API_RESOURCE_STATE_UNORDERED_ACCESS);
        gen.numGeneratedFrames = 1;
        gen.backbufferTransferFunction = FFX_API_BACKBUFFER_TRANSFER_FUNCTION_PQ;
        gen.minMaxLuminance[0] = .0001f;
        gen.minMaxLuminance[1] = 1000.f;
        gen.generationRect = conf.generationRect;
        gen.frameID = frame;
        gen.reset = reset;
        checkFfx(submit(&ctx, &gen.header), "ffxDispatch FrameGeneration");
    }
    void close() { checkFfx(destroy(&ctx, nullptr), "ffxDestroyContext"); }
};
#endif

int main(int argc, char **argv) {
    require(argc >= 5, "medir plan vueltas etiqueta DLL [etiqueta DLL...]");
    std::ifstream plan(argv[1]);
    UINT w, h, mw, mh, zw, zh, zdw, zdh, count;
    float mx, my;
    plan >> w >> h >> mw >> mh >> zw >> zh >> zdw >> zdh >> mx >> my >> count;
    plan.ignore(1024, '\n');
    require(bool(plan) && count > 1, "cabecera");
    Gpu gpu;
    const DXGI_FORMAT fmt[] = {DXGI_FORMAT_R10G10B10A2_UNORM, DXGI_FORMAT_R10G10B10A2_UNORM,
                               DXGI_FORMAT_R16G16_FLOAT, DXGI_FORMAT_R32_FLOAT};
    const UINT widths[] = {w, w, mw, zw}, heights[] = {h, h, mh, zh};
    std::vector<Frame> frames(count);
    for (Frame &frame : frames)
        for (UINT slot = 0; slot < 4; ++slot) {
            std::string path;
            require(bool(std::getline(plan, path)) && !path.empty(), "archivo RAW");
            frame.input[slot] = gpu.upload(path, widths[slot], heights[slot], fmt[slot], slot ? CopyDst : Read);
        }
    auto out = gpu.texture(w, h, fmt[0], true);
    void *table[16]{};
    table[0] = reinterpret_cast<void *>(setPtr);
    table[3] = reinterpret_cast<void *>(setUInt);
    table[4] = reinterpret_cast<void *>(setUInt);
    table[8] = table[9] = reinterpret_cast<void *>(getParam<void *, &Params::ptr>);
    table[12] = reinterpret_cast<void *>(getParam<UINT, &Params::ints>);
    table[14] = reinterpret_cast<void *>(getParam<float, &Params::floats>);
    Params p{table};
    p.ints = {{"DLSSG.EnableInterp", 1}, {"DLSSG.IsRecording", 1}, {"DLSSG.ColorBuffersHDR", 1},
              {"DLSSG.DepthInverted", 1}, {"DLSSG.DepthSubrectWidth", zdw},
              {"DLSSG.DepthSubrectHeight", zdh}, {"DLSSG.MultiFrameCount", 1}};
    p.floats = {{"DLSSG.MvecScaleX", mx}, {"DLSSG.MvecScaleY", my},
                {"DLSSG.CameraNear", .01f}, {"DLSSG.CameraFar", 75000.f}, {"DLSSG.CameraFOV", 1.0472f}};
    p.ptr = {{"DLSSG.OutputInterpolated", out.Get()}, {"DLSSG.CmdQueue", gpu.queue.Get()}};
    const int runs = std::atoi(argv[2]);
    require(runs >= 2, "vueltas");
    std::puts("version,vuelta,par,ms");
    for (int arg = 3; arg + 1 < argc; arg += 2) {
        const char *label = argv[arg];
        HMODULE dll = LoadLibraryExA(argv[arg + 1], nullptr, LOAD_WITH_ALTERED_SEARCH_PATH);
        require(dll != nullptr, argv[arg + 1]);
        unsigned (*evaluate)(List *, void *, Params *, void *) = nullptr;
        unsigned (*release)(void *) = nullptr;
        void *feature = nullptr;
#ifdef FG_FFX
        FidelityFx fsr;
        if (GetProcAddress(dll, "ffxCreateContext")) fsr.init(dll, gpu, w, h, mw, mh);
        else
#endif
        {
            auto init = exported<unsigned (*)(UINT64, const wchar_t *, ID3D12Device *, unsigned, const void *)>(
                dll, "NVSDK_NGX_D3D12_Init_Ext");
            auto create = exported<unsigned (*)(List *, UINT, Params *, void **)>(dll, "NVSDK_NGX_D3D12_CreateFeature");
            evaluate = exported<decltype(evaluate)>(dll, "NVSDK_NGX_D3D12_EvaluateFeature");
            release = exported<decltype(release)>(dll, "NVSDK_NGX_D3D12_ReleaseFeature");
            require(init(0, L".", gpu.device.Get(), 0, nullptr) == 1, "Init_Ext");
            require(create(gpu.cmd.Get(), 11, &p, &feature) == 1, "CreateFeature");
        }
        for (int run = 0; run < runs; ++run) {
            for (UINT index = 0; index < count; ++index) {
                const auto &res = frames[index].input;
                p.ints["DLSSG.Reset"] = index == 0;
                p.ptr["DLSSG.Backbuffer"] = res[0].Get();
                p.ptr["DLSSG.HUDLess"] = res[1].Get();
                p.ptr["DLSSG.MVecs"] = res[2].Get();
                p.ptr["DLSSG.Depth"] = res[3].Get();
                const bool save = (run == runs - 1 && index && !std::getenv("FG_NO_RAW"));
                auto cmd = gpu.cmd.Get();
                cmd->EndQuery(gpu.timers.Get(), D3D12_QUERY_TYPE_TIMESTAMP, 0);
#ifdef FG_FFX
                if (fsr.ctx) fsr.evaluate(cmd, frames[index], out.Get(), w, h, mw, mh, mx, my, index == 0);
                else
#endif
                    require(evaluate(cmd, feature, &p, nullptr) == 1, "EvaluateFeature");
                cmd->EndQuery(gpu.timers.Get(), D3D12_QUERY_TYPE_TIMESTAMP, 1);
                cmd->ResolveQueryData(gpu.timers.Get(), D3D12_QUERY_TYPE_TIMESTAMP, 0, 2, gpu.times.Get(), 0);
                if (save) gpu.copyResult(out.Get());
                gpu.submit();
                std::printf("%s,%d,%u,%.5f\n", label, run, index, gpu.duration());
                if (save) gpu.save(out.Get(), std::string(label) + "_" + std::to_string(index) + ".raw");
            }
        }
#ifdef FG_FFX
        if (fsr.ctx) fsr.close();
        else
#endif
            require(release(feature) == 1, "ReleaseFeature");
        FreeLibrary(dll);
    }
}
