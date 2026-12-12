// DeltaFG17 (Delta FG 17): generacion de fotogramas desde cero (proveedor custom de OptiScaler, nvngx_dlssg.dll).
// Geometria del juego (profundidad + movimiento con perspectiva) para QUE superficie va en cada sitio y su textura;
// busqueda en la imagen (a media resolucion) para lo que se mueve distinto (sombras, reflejos, ruedas). La busqueda solo
// manda en las zonas cuyo contenido no va pegado a la superficie (pruebas por zonas a 1/8). Ver NOTAS.md.
// Base ABI/plumbing: DeltaLS24 (que viene de DeltaMFG03).
#ifndef LS_NAME
#define LS_NAME "DeltaFG20"
#endif
#define LS_WIDE2(x) L##x
#define LS_WIDE(x) LS_WIDE2(x)
// DeltaLS04 = DeltaLS03 + pase para objetos finos (idea de MAKO): donde P y C no coinciden, busqueda pequena a
// resolucion completa alrededor del vector elegido.
// DeltaLS03 = DeltaLS02 + desempate a favor del vector del juego (rayas repetidas), quieto estricto al pintar (menus)
// y, en multi frame, el campo afinado para el instante de cada fase en los niveles 2..0.
// DeltaLS02 = DeltaLS01 + pintado: cada pixel elige entre el movimiento suavizado y los 4 vecinos de 1/4 el que
// hace coincidir las dos imagenes; si no coinciden, una sola muestra (sin doble exposicion).
// DeltaLS01: frame generation al estilo de Lossless Scaling (LSFG) con ayuda del juego, como proveedor custom
// (nvngx_dlssg.dll) de OptiScaler. Imagen en gris a 1/4, piramide de 7 niveles, busqueda simetrica por "forma"
// (census) + brillo; el vector del juego es solo un candidato mas. La busqueda se hace una vez por pareja de
// imagenes reales; cada fotograma inventado solo pinta. Sin variables de entorno: el diagnostico va al log.
// Base ABI/plumbing: DeltaMFG03 (Win64 D3D12 feature-provider ABI; todo el trabajo usa la lista del host).
#include <algorithm>
#include "pass_halfdown.h"
#include "pass_lpbox.h"
#include "pass_lumalevel0.h"
#include "pass_pyrdown.h"
#include "pass_censuspass.h"
#include "pass_search.h"
#include "pass_median.h"
#include "pass_transport.h"
#include "pass_refine.h"
#include "pass_medianr.h"
#include "pass_clearocc.h"
#include "pass_splatocc.h"
#include "pass_selu.h"
#include "pass_selblurh.h"
#include "pass_selblurv.h"
#include "pass_clearz.h"
#include "pass_splatz.h"
#include "pass_splatv.h"
#include "pass_pulldown.h"
#include "pass_pushup.h"
#include "pass_genvec.h"
#include "pass_evid.h"
#include "pass_aggt.h"
#include "pass_splatt.h"
#include "pass_composea.h"
#include "pass_composeb.h"
#include "pass_shclear.h"
#include "pass_shevid.h"
#include "pass_shquad.h"
#include "pass_shblurh.h"
#include "pass_shblurv.h"
#include "pass_shnear0.h"
#include "pass_shnear1.h"
#include "pass_shfill.h"
#include "pass_shmin.h"
#include "pass_corrseed.h"   // FG28 (CORR)
#include "pass_corrjfa.h"
#include "pass_corrgather.h"
#include "pass_dbg_composea.h"
#include "pass_dbg_composeb.h"
#include "pass_dbg_shmin.h"
#include "pass_dbg_paint.h"
#include <cstdarg>
#include <cstdint>
#include <cstdio>
#include <cmath>
#include <cstring>
#include <cstring>
#include <d3d12.h>
#include <new>
#include <windows.h>

using R = unsigned;
constexpr R ok = 1, bad = 0xbad00005, unsupported = 0xbad00004, failed = 0xbad00000;
#define API(name) extern "C" __declspec(dllexport) R NVSDK_NGX_D3D12_##name
// NGX has an MSVC C++ vtable with reversed overload groups.
// These slots are also valid when this DLL is built with a MinGW ABI compiler.
struct Params {
    void **vt;
    template <class T> void set(int slot, const char *key, T v) {
        reinterpret_cast<void (*)(Params *, const char *, T)>(vt[slot])(this, key, v);
    }
    template <class T> T get(int slot, const char *key, T fallback) {
        T v{};
        auto fn = reinterpret_cast<R (*)(Params *, const char *, T *)>(vt[slot]);
        return fn(this, key, &v) == ok ? v : fallback;
    }
    UINT u(const char *k, UINT def = 0) { return get(12, k, def); }
    float f(const char *k, float def) { return get(14, k, def); }
    ID3D12Resource *tex(const char *k) {
        auto ptr = get<void *>(8, k, nullptr);
        return ptr ? static_cast<ID3D12Resource *>(ptr) : get<ID3D12Resource *>(9, k, nullptr);
    }
};
extern "C" IMAGE_DOS_HEADER __ImageBase;
static void logmsg(const char *fmt, ...) {
    wchar_t path[MAX_PATH];
    DWORD n = GetModuleFileNameW((HMODULE)&__ImageBase, path, MAX_PATH);
    if (!n || n >= MAX_PATH)
        return;
    wchar_t *end = wcsrchr(path, L'\\');
    if (!end || end - path + 20 >= MAX_PATH)
        return;
    wcscpy(end + 1, LS_WIDE(LS_NAME) L".log");
    FILE *out = _wfopen(path, L"a");
    if (!out)
        return;
    static const ULONGLONG start = GetTickCount64();
    fprintf(out, "[+%llums] ", GetTickCount64() - start);
    va_list args;
    va_start(args, fmt);
    vfprintf(out, fmt, args);
    va_end(args);
    fputc('\n', out);
    fclose(out);
}
template <class T> static void drop(T *&p) {
    if (p) {
        p->Release();
        p = nullptr;
    }
}
using Tex = ID3D12Resource;
using Cmd = ID3D12GraphicsCommandList;
using State = D3D12_RESOURCE_STATES;
constexpr State readState = D3D12_RESOURCE_STATE_NON_PIXEL_SHADER_RESOURCE,
                dest = D3D12_RESOURCE_STATE_COPY_DEST, source = D3D12_RESOURCE_STATE_COPY_SOURCE,
                writeState = D3D12_RESOURCE_STATE_UNORDERED_ACCESS;
static void barrier(Cmd *cmd, Tex *r, State from, State to) {
    D3D12_RESOURCE_BARRIER b{};
    b.Transition = {r, D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES, from, to};
    cmd->ResourceBarrier(1, &b);
}
static void uavBarrier(Cmd *cmd) {
    D3D12_RESOURCE_BARRIER b{};
    b.Type = D3D12_RESOURCE_BARRIER_TYPE_UAV;
    b.UAV.pResource = nullptr;
    cmd->ResourceBarrier(1, &b);
}
static void copy(Cmd *cmd, Tex *out, State o, Tex *in, State i) {
    if (out == in)
        return;
    barrier(cmd, in, i, source);
    barrier(cmd, out, o, dest);
    cmd->CopyResource(out, in);
    barrier(cmd, out, dest, o);
    barrier(cmd, in, source, i);
}
struct Format {
    DXGI_FORMAT allocation, view;
};
static constexpr Format format(DXGI_FORMAT f) {
    switch (f) {
    case DXGI_FORMAT_R8G8B8A8_TYPELESS:
    case DXGI_FORMAT_R8G8B8A8_UNORM_SRGB:
    case DXGI_FORMAT_R8G8B8A8_UNORM:
        return {DXGI_FORMAT_R8G8B8A8_TYPELESS, DXGI_FORMAT_R8G8B8A8_UNORM};
    case DXGI_FORMAT_B8G8R8A8_TYPELESS:
    case DXGI_FORMAT_B8G8R8A8_UNORM_SRGB:
    case DXGI_FORMAT_B8G8R8A8_UNORM:
        return {DXGI_FORMAT_B8G8R8A8_TYPELESS, DXGI_FORMAT_B8G8R8A8_UNORM};
    case DXGI_FORMAT_R16G16_TYPELESS:
        return {f, DXGI_FORMAT_R16G16_FLOAT};
    case DXGI_FORMAT_R32G8X24_TYPELESS:   // profundidad
    case DXGI_FORMAT_D32_FLOAT_S8X24_UINT:
    case DXGI_FORMAT_R32_FLOAT_X8X24_TYPELESS:
        return {DXGI_FORMAT_R32G8X24_TYPELESS, DXGI_FORMAT_R32_FLOAT_X8X24_TYPELESS};
    case DXGI_FORMAT_R32_TYPELESS:
    case DXGI_FORMAT_D32_FLOAT:
    case DXGI_FORMAT_R32_FLOAT:
        return {DXGI_FORMAT_R32_TYPELESS, DXGI_FORMAT_R32_FLOAT};
    case DXGI_FORMAT_R24G8_TYPELESS:
    case DXGI_FORMAT_D24_UNORM_S8_UINT:
    case DXGI_FORMAT_R24_UNORM_X8_TYPELESS:
        return {DXGI_FORMAT_R24G8_TYPELESS, DXGI_FORMAT_R24_UNORM_X8_TYPELESS};
    case DXGI_FORMAT_R16_TYPELESS:
    case DXGI_FORMAT_D16_UNORM:
    case DXGI_FORMAT_R16_UNORM:
        return {DXGI_FORMAT_R16_TYPELESS, DXGI_FORMAT_R16_UNORM};
    case DXGI_FORMAT_R10G10B10A2_TYPELESS:
        return {f, DXGI_FORMAT_R10G10B10A2_UNORM};
    case DXGI_FORMAT_R16G16B16A16_TYPELESS:
        return {f, DXGI_FORMAT_R16G16B16A16_FLOAT};
    default:
        return {f, f};
    }
}
static bool simple(const D3D12_RESOURCE_DESC &d) {
    return d.Dimension == D3D12_RESOURCE_DIMENSION_TEXTURE2D && d.DepthOrArraySize == 1 && d.MipLevels == 1 &&
           d.SampleDesc.Count == 1 && d.Width && d.Height;
}
static bool same(const D3D12_RESOURCE_DESC &a, const D3D12_RESOURCE_DESC &b) {
    return simple(a) && simple(b) && a.Width == b.Width && a.Height == b.Height &&
           format(a.Format).view == format(b.Format).view;
}
static constexpr bool supportedFormats(const D3D12_RESOURCE_DESC d[2]) {
    auto c = format(d[0].Format).view, m = format(d[1].Format).view;
    return (c == DXGI_FORMAT_R8G8B8A8_UNORM || c == DXGI_FORMAT_B8G8R8A8_UNORM ||
            c == DXGI_FORMAT_R16G16B16A16_FLOAT || c == DXGI_FORMAT_R10G10B10A2_UNORM) &&
           (m == DXGI_FORMAT_R16G16_FLOAT || m == DXGI_FORMAT_R16G16_SNORM || m == DXGI_FORMAT_R32G32_FLOAT ||
            m == DXGI_FORMAT_R16G16B16A16_FLOAT);
}

// ---------------------------------------------------------------------------------------------------------------
constexpr UINT LEVELS = 7;
constexpr UINT RLEVELS = 3;   // multi frame: niveles afinados por instante
constexpr UINT ZLEVELS = 8;   // piramide de relleno de la geometria (nivel 0 = rejilla del render)
// Tabla de descriptores (una por cada orden actual/anterior), igual que en deltanova.hlsl:
//   SRV t0..t4 colores y vectores, t5..t11 gris actual, t12..t18 gris anterior, t19/t20 profundidad anterior/actual,
//       t21 movimiento de la anterior, t22/t23 media resolucion anterior/actual, t24/t25 paso bajo anterior/actual
//   UAV u0 resultado
//   UAV space1: u0..6 gris, u7..13 census actual, u14..20 census anterior, u21..27 flujo A, u28..34 flujo B, u35 pista,
//               u36 flowT, u37 hintT, u38..40 flowR, u41..43 flowRB, u44..51 clave, u52..59 movimiento, u60..67 alfa,
//               u68 ocupacion, u69/u70 perspectiva, u71 vector de la busqueda, u72 media res (escritura),
//               u73 paso bajo (escritura), u74..77 pruebas, u78 confianza, u79/u80 confianza en C/P,
//               u81..86 colores, u87..90 registros, u91..100 luz pegada a la pantalla (Nova15)
//   UAV space2 (FG21): u0..2 propietario de C, propietario de P y cobertura en P (buffers de 64 bits), u3 registro de donante
//                      (FG28) u4/u5 donante JFA, u6 z observada, u7 campo de correspondencia
constexpr UINT srvCount = 26, workCount = 108, fg21Count = 8, tableSize = srvCount + 1 + workCount + fg21Count;
struct Images {
    Tex *color[2]{}, *clean[2]{}, *mv[2]{}, *output{};
    Tex *depth[2]{}, *lz[ZLEVELS]{}, *lv[ZLEVELS]{}, *la[ZLEVELS]{};
    UINT zw[ZLEVELS]{}, zh[ZLEVELS]{};
    D3D12_RESOURCE_DESC depthShape{};
    bool hasDepth{};
    Tex *lum[2][LEVELS]{}, *cen[2][LEVELS]{}, *flowA[LEVELS]{}, *flowB[LEVELS]{}, *hint{};
    Tex *flowT{}, *hintT{}, *flowR[RLEVELS]{}, *flowRB[RLEVELS]{};
    bool lumRead[2]{};   // true: el gris de ese hueco esta en estado de lectura (SRV)
    UINT lw[LEVELS]{}, lh[LEVELS]{};
    // Nova
    Tex *half[2]{}, *lp[2]{};   // media resolucion y paso bajo de cada hueco
    bool halfRead[2]{}, lpRead[2]{};
    Tex *occ{}, *selA{}, *selB{}, *vecH{}, *ev[4]{}, *trT{}, *trC{}, *trP{}, *col[6]{}, *rec[4]{};
    Tex *sh[10]{};   // Nova15: shK shQa shQb shQc shQd shZ shF shN0 shN1 shL
    Tex *dbg[5]{}; // debug only: weights, donor colors and offsets
    Tex *lppC{}, *lppD{};   // FG16: candidato de la sombra nueva y su cambio respecto a la 14
    Tex *own[3]{}, *donR{};
    Tex *corr[4]{};   // FG28 (CORR): donante JFA (2, ida y vuelta), z observada, campo final (rejilla del render)   // FG21: ownC, ownP, covP (uint64 por celda de la rejilla) y registro de donante
    UINT hw{}, hh{}, ew{}, eh{}, qw{}, qh{}, nw{}, nh{};
    ID3D12DescriptorHeap *heap{};
    D3D12_RESOURCE_DESC shape[2]{};
    ~Images() {
        for (auto &t : color) drop(t);
        for (auto &t : clean) drop(t);
        for (int s = 0; s < 2; s++)
            for (UINT l = 0; l < LEVELS; l++) { drop(lum[s][l]); drop(cen[s][l]); }
        for (UINT l = 0; l < LEVELS; l++) { drop(flowA[l]); drop(flowB[l]); }
        drop(hint);
        drop(flowT); drop(hintT);
        for (UINT l = 0; l < RLEVELS; l++) { drop(flowR[l]); drop(flowRB[l]); }
        for (auto &t : mv) drop(t);
        for (auto &t : depth) drop(t);
        for (UINT l = 0; l < ZLEVELS; l++) { drop(lz[l]); drop(lv[l]); drop(la[l]); }
        for (auto &t : half) drop(t);
        for (auto &t : lp) drop(t);
        drop(occ); drop(selA); drop(selB); drop(vecH); drop(trT); drop(trC); drop(trP);
        for (auto &t : ev) drop(t);
        for (auto &t : col) drop(t);
        for (auto &t : rec) drop(t);
        for (auto &t : sh) drop(t);
        drop(lppC);
        drop(lppD);
        for (auto &t : dbg) drop(t);
        for (auto &t : own) drop(t);
        drop(donR);
        for (auto &t : corr) drop(t);
        drop(output);
        drop(heap);
    }
};

// ---------------------------------------------------------------------------------------------------------------
// LS11: captura en rafaga. Todo va a un solo buffer de lectura; se escribe al disco al final, en otro hilo.
static bool sidePath(const char *name, wchar_t *path) {
    DWORD n = GetModuleFileNameW((HMODULE)&__ImageBase, path, MAX_PATH);
    if (!n || n >= MAX_PATH) return false;
    wchar_t *end = wcsrchr(path, L'\\');
    if (!end || size_t(end - path) + strlen(name) + 2 >= MAX_PATH) return false;
    for (size_t j = 0; name[j]; j++) end[1 + j] = wchar_t(name[j]);
    end[1 + strlen(name)] = 0;
    return true;
}
constexpr UINT capPairs = 7, capSlots = capPairs * 8, capWait = 8, capBudget = 25;   // Nova13: 5 parejas (la primera es la imagen anterior, sin inventada): capturas mas pequenas   // Nova05: + la imagen con HUD   // LS24: + inventadas; 28 huecos como mucho   // LS19: pantalla entera + profundidad   // LS14: espera en imagenes reales
enum SlotKind : UINT { SlotReal = 0, SlotMotion = 1, SlotGen = 2, SlotRealHUD = 3, SlotDepth = 4, SlotInter = 5 };
// FG17Debug2: interruptores en tiempo de ejecucion (carpeta DeltaFG_interruptores junto a la DLL: NOMBRE.off apaga la funcion)
static const char *gFeatNames[] = {"SSTQ", "SXD", "SSTS", "SSTA", "GSH", "OKMV", "MENU", "EXH", "EXW", "EXHRA", "CUT", "LPP", "GEOPLT", "AGREE", "KABS", "MINCH", "LPPPLANO", "FRANJA", "FOLPLANO", "SXDSUAVE", "RELIT", "GAIN", "WB", "SST", "LTOPT", "HOLES", "OCLU", "HOLESGEO", "HOLESEXIT", "SXDLUZ", "OPTID", "ZIDENT",
    "BIDIR", "PROPC", "OKMV2", "COMPB2", "PDELANTE", "PBORDE", "PCAJA", "PHUECO", "PACEL",
    "IDHUECO", "IDC", "VALOPT", "BORDEID", "COVP", "OCUPA", "GEOLUZ"};   // FG22: bits 9..15 del banco 2   // FG21: 32+ = segundo banco (options bits 16+)   // FG20: SXDLUZ = bit 29 (antes el shader usaba el 30 y su .off no hacia nada), OPTID 30, ZIDENT 31   // FG19: + OCLU (26), HOLESGEO (27), HOLESEXIT (28), SXDLUZ (30)   // FG17Debug3: + FRANJA (17), FOLPLANO (18)
static UINT gFeatOff = 0, gFeatOff2 = 0;   // FG21: segundo banco
static bool gSrcCache = true;   // FG23c: SOURCECACHE.off (solo proveedor)
static bool gLuz24 = true, gHud24 = true;   // FG24: LUZ24.off / HUD24.off (flags bits 1 y 2)
static bool gC1 = true, gLuzSuave = true;   // FG25: C1.off, LUZSUAVE.off (flags bits 4, 5); FG27: sin LUZEXACTA (bit 3 libre)
static bool gVelp = true, gHueco24 = true, gUnilat = true, gLuzT = true;   // FG26: VELP.off, HUECO24.off, UNILAT.off, LUZT.off (flags bits 6-9)
static bool gTray = true;   // FG27: TRAY.off (flags bit 10)
static bool gCorrT = true, gCorrR = true;   // FG28 (CORR): CORRT.off / CORRR.off (flags bits 11 y 12 = encendidos)
static bool gSoloKey = false, gSoloFile = false;   // FG28: SOLO INTERPOLADOR (tecla 0 o SOLO_INTERPOLADOR.on)
static bool gSilueta = false;
static bool soloOn() { return gSoloKey || gSoloFile; }
static bool contourOn() { return gSilueta && !gSoloFile; }
// FG28: bits 1..13 de flags. SOLO INTERPOLADOR: todo lo nuestro apagado (los .off de todos los interruptores, OKMV del
// nucleo incluido con el bit 13) salvo MENU y CUT, que solo dan la imagen real en menus y cortes de camara.
static UINT switchFlags() {
    const UINT contour = contourOn() ? 131072u : 0u;
    if (soloOn()) return contour | 2u | 4u | 16u | 32u | 64u | 128u | 256u | 512u | 1024u | 8192u;
    // Conserva el trayecto de Silueta única sin OKMV cuando el usuario apaga BIDIR.
    const UINT baseGeometry = contour && (gFeatOff2 & 1u) ? 8192u : 0u;
    return contour | baseGeometry | (gLuz24 ? 0u : 2u) | (gHud24 ? 0u : 4u) | (gC1 ? 0u : 16u) | (gLuzSuave ? 0u : 32u) | (gVelp ? 0u : 64u) | (gHueco24 ? 0u : 128u) |
           (gUnilat ? 0u : 256u) | (gLuzT ? 0u : 512u) | (gTray ? 0u : 1024u) | (gCorrT ? 2048u : 0u) | (gCorrR ? 4096u : 0u);
}
static UINT featOffNow() { return soloOn() ? ~((1u << 6) | (1u << 10)) : gFeatOff; }   // MENU (6) y CUT (10) siguen
static UINT featOff2Now() { return soloOn() ? 0xffffu : gFeatOff2; }
static bool gInter = false;   // INTERMEDIOS.on: la tecla 9 guarda tambien los buffers intermedios de la pareja
static const char *gInterNames[] = {"rec0", "rec1", "rec2", "rec3", "col_geometria", "col_reiluminada", "col_busqueda", "lvZ", "lvV", "lvA", "vecH", "shK", "shF", "trT", "donante"};   // FG21: + registro de donante
constexpr UINT nInter = 15;
struct Slot {
    UINT kind, pair, phase, count, frame, reset, clean, aux;
    UINT x0, y0, w, h;   // recorte en la imagen de origen
    UINT tw, th;         // tamano de la imagen de origen
    DXGI_FORMAT format;
    D3D12_PLACED_SUBRESOURCE_FOOTPRINT fp;
    UINT rows;
    UINT64 rowBytes;
};
struct Burst {
    Tex *rb{};
    ID3D12Fence *fence{};
    UINT64 serial{}, size{}, used{};
    UINT wait{}, pairs{}, maxPairs{capPairs}, n{}, session{}, tick{};
    bool armed{}, recording{}, done{}, signaled{}, failed{}, full{};
    bool hunt{};            // Nova13: cazador de tirones (tecla 8): empieza sola en el proximo tiron
    float iv[capPairs]{}, med[capPairs]{};   // Nova13: tiempo entre imagenes reales de cada pareja y lo normal (ms)
    UINT stut[capPairs]{}, prevPair[capPairs]{};
    HANDLE thread{};
    volatile LONG busy{};
    UINT konst[capPairs][16]{};
    UINT zinfo[capPairs][4]{};   // LS19: invertida, subrect ancho/alto, hay profundidad
    float zplanes[capPairs][2]{};
    Slot slot[capSlots]{};
    ~Burst() {
        if (thread) { WaitForSingleObject(thread, INFINITE); CloseHandle(thread); }
        drop(rb);
        drop(fence);
    }
};
static Burst *gBurst = nullptr;
enum Pass { HalfDown, LpBox, Luma0, Pyr, Census, Search, Median, Transport, Refine, MedianR, ClearOcc, SplatOcc, SelU, SelBlurH,
            SelBlurV, ClearZ, SplatZ, SplatV, PullDown, PushUp, GenVec, Evid, AggT, SplatT, ComposeA, ComposeB,
            ShClear, ShEvid, ShQuad, ShBlurH, ShBlurV, ShNear0, ShNear1, ShFill, ShMin, CorrSeed, CorrJfa, CorrGather, DebugComposeA, DebugComposeB, DebugShMin, DebugPaint, PassCount };
constexpr UINT NTS = 17;   // FG22: + 15 (tras splatZ) y 16 (tras composeB, antes de ShMin)   // Nova10: marcas de tiempo por pareja (familias de pases)
struct Feature {
    UINT kcodeGroup = 0;   // FG22: razon de intervalos de la pareja (por instancia)
    bool sm66 = false;     // FG22: camino SM 6.6 de esta instancia
    UINT id{}, feature = 11;
    ID3D12Device *device{};
    ID3D12RootSignature *root{};
    ID3D12PipelineState *pso[PassCount]{};
    Images *images{};
    ID3D12CommandQueue *queue{};
    ID3D12Fence *retireFence{};
    UINT phaseBase{}, nextPhase{}, groupCount{}, lastReportedCount{};
    UINT groupReset{}, groupClean{}, groupPair{}, groupRect[2]{};
    UINT index{}, step{}, errors{}, lastRect[2]{};
    float lastMx{}, lastMy{}, lastDw{}, lastDh{}; UINT lastInv{}; bool lastParams{};   // FG17: parametros de la imagen anterior
    bool valid{}, logged{}, lastClean{};
    bool depthNow{}, depthPair{}, lastDepth{};   // LS22
    UINT frames{}, resetCount{};
    // tiempos de GPU: 5 marcas (inicio, tras copiar entradas, tras la busqueda, tras pintar, tras copiar salida)
    ID3D12QueryHeap *timerHeap{};
    Tex *timerReadback{};
    ID3D12Fence *timerFence{};
    UINT64 timerFreq{}, timerSerial{};
    bool timerPending{}, timerSignal{};
    UINT timerPhase{}, timerCount{}, timerFrame{}, timerLogs{};
    double sum[4]{}, sumPair[4]{};
    double fam[NTS - 1]{}, famPair[NTS - 1]{};   // Nova10: tiempos por familia de pases
    UINT sumN{}, sumPairN{};
    Burst *&burst = gBurst;   // LS14: una sola rafaga para todo el proceso (sobrevive a recrear el FG, p. ej. al abrir el menu)
    ~Feature() {
        if (images && queue && retireFence && SUCCEEDED(queue->Signal(retireFence, 1)))
            retireFence->SetEventOnCompletion(1, nullptr);
        delete images;
        drop(timerHeap); drop(timerReadback); drop(timerFence);
        drop(retireFence);
        drop(queue);
        for (auto &p : pso) drop(p);
        drop(root);
        drop(device);
    }
    R reject(const char *why) {
        valid = false;
        if (errors++ < 6)
            logmsg("Evaluate: %s", why);
        return bad;
    }
};
static bool gSM66 = false;   // FG27: SM 6.6 obligatorio (atomicos de 64 bits: BIDIR); sin el, initPipeline falla
static bool initPipeline(Feature &h) {
    struct Sm66Out { Feature &f; ~Sm66Out() { f.sm66 = gSM66; } } sm66Out{h};   // FG22: se guarda en la instancia al salir
    {   // FG21: SM 6.6 + Int64ShaderOps (los atomicos de 64 bits en buffers son obligatorios en 6.6); FG27: sin camino 6.0
        D3D12_FEATURE_DATA_SHADER_MODEL sm{D3D_SHADER_MODEL_6_6};
        D3D12_FEATURE_DATA_D3D12_OPTIONS1 o1{};
        const bool smOk = SUCCEEDED(h.device->CheckFeatureSupport(D3D12_FEATURE_SHADER_MODEL, &sm, sizeof(sm))) &&
                          sm.HighestShaderModel >= D3D_SHADER_MODEL_6_6;
        const bool i64 = SUCCEEDED(h.device->CheckFeatureSupport(D3D12_FEATURE_D3D12_OPTIONS1, &o1, sizeof(o1))) && o1.Int64ShaderOps;
        gSM66 = smOk && i64;
        logmsg("FG21: shader model maximo 0x%x (6.6: %s), Int64ShaderOps: %s", UINT(sm.HighestShaderModel), smOk ? "si" : "no", i64 ? "si" : "no");
        if (!gSM66) {   // FG27: sin camino SM 6.0 de respaldo
            logmsg("FG27: DeltaFG necesita SM 6.6 con Int64ShaderOps (atomicos de 64 bits); esta GPU/driver no lo ofrece: no se crea la generacion de imagenes");
            return false;
        }
    }
    D3D12_DESCRIPTOR_RANGE range[4] = {{D3D12_DESCRIPTOR_RANGE_TYPE_SRV, srvCount, 0, 0, 0},
                                       {D3D12_DESCRIPTOR_RANGE_TYPE_UAV, 1, 0, 0, srvCount},
                                       {D3D12_DESCRIPTOR_RANGE_TYPE_UAV, workCount, 0, 1, srvCount + 1},
                                       {D3D12_DESCRIPTOR_RANGE_TYPE_UAV, fg21Count, 0, 2, srvCount + 1 + workCount}};   // FG21
    D3D12_ROOT_PARAMETER p[3]{};
    p[0].ParameterType = D3D12_ROOT_PARAMETER_TYPE_DESCRIPTOR_TABLE;
    p[0].DescriptorTable = {4, range};
    p[1].ParameterType = D3D12_ROOT_PARAMETER_TYPE_32BIT_CONSTANTS;
    p[1].Constants = {0, 0, 16};
    p[2].ParameterType = D3D12_ROOT_PARAMETER_TYPE_32BIT_CONSTANTS;
    p[2].Constants = {1, 0, 4};
    D3D12_STATIC_SAMPLER_DESC sam[2]{};
    for (UINT i = 0; i < 2; i++) {
        sam[i].Filter = i ? D3D12_FILTER_MIN_MAG_MIP_POINT : D3D12_FILTER_MIN_MAG_MIP_LINEAR;
        sam[i].AddressU = sam[i].AddressV = sam[i].AddressW = D3D12_TEXTURE_ADDRESS_MODE_CLAMP;
        sam[i].MaxAnisotropy = 1;
        sam[i].ComparisonFunc = D3D12_COMPARISON_FUNC_ALWAYS;
        sam[i].ShaderRegister = i;
    }
    D3D12_ROOT_SIGNATURE_DESC rs = {3, p, 2, sam, D3D12_ROOT_SIGNATURE_FLAG_NONE};
    ID3DBlob *blob = nullptr;
    if (FAILED(D3D12SerializeRootSignature(&rs, D3D_ROOT_SIGNATURE_VERSION_1, &blob, nullptr)))
        return false;
    HRESULT hr = h.device->CreateRootSignature(0, blob->GetBufferPointer(), blob->GetBufferSize(),
                                               IID_PPV_ARGS(&h.root));
    drop(blob);
    if (FAILED(hr))
        return false;
    const D3D12_SHADER_BYTECODE code[PassCount] = {
        {p_halfDown, sizeof(p_halfDown)},
        {p_lpBox, sizeof(p_lpBox)},
        {p_lumaLevel0, sizeof(p_lumaLevel0)},
        {p_pyrDown, sizeof(p_pyrDown)},
        {p_censusPass, sizeof(p_censusPass)},
        {p_search, sizeof(p_search)},
        {p_median, sizeof(p_median)},
        {p_transport, sizeof(p_transport)},
        {p_refine, sizeof(p_refine)},
        {p_medianR, sizeof(p_medianR)},
        {p_clearOcc, sizeof(p_clearOcc)},
        {p_splatOcc, sizeof(p_splatOcc)},
        {p_selU, sizeof(p_selU)},
        {p_selBlurH, sizeof(p_selBlurH)},
        {p_selBlurV, sizeof(p_selBlurV)},
        {p_clearZ, sizeof(p_clearZ)},
        {p_splatZ, sizeof(p_splatZ)},
        {p_splatV, sizeof(p_splatV)},
        {p_pullDown, sizeof(p_pullDown)},
        {p_pushUp, sizeof(p_pushUp)},
        {p_genVec, sizeof(p_genVec)},
        {p_evid, sizeof(p_evid)},
        {p_aggT, sizeof(p_aggT)},
        {p_splatT, sizeof(p_splatT)},
        {p_composeA, sizeof(p_composeA)},
        {p_composeB, sizeof(p_composeB)},
        {p_shClear, sizeof(p_shClear)},
        {p_shEvid, sizeof(p_shEvid)},
        {p_shQuad, sizeof(p_shQuad)},
        {p_shBlurH, sizeof(p_shBlurH)},
        {p_shBlurV, sizeof(p_shBlurV)},
        {p_shNear0, sizeof(p_shNear0)},
        {p_shNear1, sizeof(p_shNear1)},
        {p_shFill, sizeof(p_shFill)},
        {p_shMin, sizeof(p_shMin)},
        {p_corrSeed, sizeof(p_corrSeed)},   // FG28 (CORR)
        {p_corrJfa, sizeof(p_corrJfa)},
        {p_corrGather, sizeof(p_corrGather)},
        {p_dbg_composeA, sizeof(p_dbg_composeA)},
        {p_dbg_composeB, sizeof(p_dbg_composeB)},
        {p_dbg_shMin, sizeof(p_dbg_shMin)},
        {p_dbg_paint, sizeof(p_dbg_paint)},
    };
    static const char *names[PassCount] = {"halfDown", "lpBox", "lumaLevel0", "pyrDown", "censusPass", "search", "median", "transport", "refine", "medianR", "clearOcc", "splatOcc", "selU", "selBlurH", "selBlurV", "clearZ", "splatZ", "splatV", "pullDown", "pushUp", "genVec", "evid", "aggT", "splatT", "composeA", "composeB", "shClear", "shEvid", "shQuad", "shBlurH", "shBlurV", "shNear0", "shNear1", "shFill", "shMin", "corrSeed", "corrJfa", "corrGather", "debugComposeA", "debugComposeB", "debugShMin", "debugPaint"};
    D3D12_COMPUTE_PIPELINE_STATE_DESC desc{};
    desc.pRootSignature = h.root;
    for (UINT i = 0; i < PassCount; i++) {
        desc.CS = code[i];
        if (FAILED(h.device->CreateComputePipelineState(&desc, IID_PPV_ARGS(&h.pso[i])))) {   // FG27: sin respaldo SM 6.0
            logmsg("CreateFeature: pass %s failed", names[i]);
            return false;
        }
    }
    D3D12_QUERY_HEAP_DESC qd{D3D12_QUERY_HEAP_TYPE_TIMESTAMP, NTS, 0};
    D3D12_RESOURCE_DESC d{};
    d.Dimension = D3D12_RESOURCE_DIMENSION_BUFFER;
    d.Width = NTS * sizeof(UINT64);
    d.Height = d.DepthOrArraySize = d.MipLevels = d.SampleDesc.Count = 1;
    d.Layout = D3D12_TEXTURE_LAYOUT_ROW_MAJOR;
    D3D12_HEAP_PROPERTIES heap{};
    heap.CreationNodeMask = heap.VisibleNodeMask = 1;
    heap.Type = D3D12_HEAP_TYPE_READBACK;
    if (FAILED(h.device->CreateQueryHeap(&qd, IID_PPV_ARGS(&h.timerHeap))) ||
        FAILED(h.device->CreateCommittedResource(&heap, D3D12_HEAP_FLAG_NONE, &d, dest, nullptr,
                                                 IID_PPV_ARGS(&h.timerReadback))) ||
        FAILED(h.device->CreateFence(0, D3D12_FENCE_FLAG_NONE, IID_PPV_ARGS(&h.timerFence)))) {
        drop(h.timerHeap); drop(h.timerReadback); drop(h.timerFence);
        logmsg("gpu timing unavailable");
    }
    return true;
}
static bool texture(Feature &h, D3D12_RESOURCE_DESC desc, bool writable, Tex **out) {
    desc.Layout = D3D12_TEXTURE_LAYOUT_UNKNOWN;
    desc.Alignment = 0;
    desc.Format = format(desc.Format).allocation;
    desc.Flags = writable ? D3D12_RESOURCE_FLAG_ALLOW_UNORDERED_ACCESS : D3D12_RESOURCE_FLAG_NONE;
    D3D12_HEAP_PROPERTIES props{};
    props.Type = D3D12_HEAP_TYPE_DEFAULT;
    props.CreationNodeMask = props.VisibleNodeMask = 1;
    return SUCCEEDED(h.device->CreateCommittedResource(
        &props, D3D12_HEAP_FLAG_NONE, &desc, writable ? writeState : readState, nullptr, IID_PPV_ARGS(out)));
}
static bool depthFormat(const D3D12_RESOURCE_DESC &d) {
    auto v = format(d.Format).view;
    return simple(d) && (v == DXGI_FORMAT_R32_FLOAT_X8X24_TYPELESS || v == DXGI_FORMAT_R32_FLOAT ||
                         v == DXGI_FORMAT_R24_UNORM_X8_TYPELESS || v == DXGI_FORMAT_R16_UNORM);
}
static bool createImages(Feature &h, Images &a, const D3D12_RESOURCE_DESC d[2], const D3D12_RESOURCE_DESC *zd) {
    memcpy(a.shape, d, sizeof(a.shape));
    for (UINT i = 0; i < 2; i++)
        if (!texture(h, d[0], false, &a.color[i]))
            return false;
    if (!texture(h, d[1], false, &a.mv[0]) || !texture(h, d[1], false, &a.mv[1]) || !texture(h, d[0], true, &a.output))
        return false;
    if (zd && depthFormat(*zd) && texture(h, *zd, false, &a.depth[0]) && texture(h, *zd, false, &a.depth[1])) {
        a.depthShape = *zd;
        a.hasDepth = true;
    } else { drop(a.depth[0]); drop(a.depth[1]); }   // sin profundidad: solo la busqueda
    const UINT W = UINT(d[0].Width), H = d[0].Height;
    a.hw = (W + 1) / 2; a.hh = (H + 1) / 2;
    a.ew = (W + 7) / 8; a.eh = (H + 7) / 8;
    auto make = [&](UINT w, UINT ht, DXGI_FORMAT f, Tex **out) {
        D3D12_RESOURCE_DESC r = d[0];
        r.Width = w; r.Height = ht; r.Format = f; r.MipLevels = 1; r.DepthOrArraySize = 1;
        r.SampleDesc.Count = 1; r.SampleDesc.Quality = 0;
        return texture(h, r, true, out);
    };
    {
        UINT zw = UINT(d[1].Width), zh = d[1].Height;
        for (UINT l = 0; l < ZLEVELS; l++) {
            a.zw[l] = zw; a.zh[l] = zh;
            if (!make(zw, zh, DXGI_FORMAT_R32_UINT, &a.lz[l]) || !make(zw, zh, DXGI_FORMAT_R32_UINT, &a.lv[l]) ||
                !make(zw, zh, DXGI_FORMAT_R32_UINT, &a.la[l]))
                return false;
            zw = (zw + 1) / 2;
            zh = (zh + 1) / 2;
        }
        if (!make(a.zw[0], a.zh[0], DXGI_FORMAT_R32_UINT, &a.occ) || !make(a.zw[0], a.zh[0], DXGI_FORMAT_R32_UINT, &a.selA) ||
            !make(a.zw[0], a.zh[0], DXGI_FORMAT_R32_UINT, &a.selB))
            return false;
    }
    for (UINT s = 0; s < 2; s++)   // se crean en escritura (UAV); halfRead/lpRead = false
        if (!make(a.hw, a.hh, DXGI_FORMAT_R16G16B16A16_FLOAT, &a.half[s]) || !make(a.hw, a.hh, DXGI_FORMAT_R16G16B16A16_FLOAT, &a.lp[s]))
            return false;
    if (!make(a.hw, a.hh, DXGI_FORMAT_R32_UINT, &a.vecH)) return false;
    for (auto &t : a.ev) if (!make(a.ew, a.eh, DXGI_FORMAT_R32_UINT, &t)) return false;
    if (!make(a.ew, a.eh, DXGI_FORMAT_R32_UINT, &a.trT) || !make(a.ew, a.eh, DXGI_FORMAT_R32_UINT, &a.trC) ||
        !make(a.ew, a.eh, DXGI_FORMAT_R32_UINT, &a.trP))
        return false;
    for (auto &t : a.col) if (!make(W, H, DXGI_FORMAT_R32_UINT, &t)) return false;
    for (auto &t : a.rec) if (!make(W, H, DXGI_FORMAT_R32_UINT, &t)) return false;
    a.qw = (a.hw + 1) / 2; a.qh = (a.hh + 1) / 2; a.nw = (W + 31) / 32; a.nh = (H + 31) / 32;
    {   // Nova15: luz pegada a la pantalla
        const UINT sw[10] = {a.hw, a.qw, a.qw, a.qw, a.qw, a.qw, a.qw, a.nw, a.nw, 16}, sht[10] = {a.hh, a.qh, a.qh, a.qh, a.qh, a.qh, a.qh, a.nh, a.nh, 1};
        for (UINT k = 0; k < 10; k++) if (!make(sw[k], sht[k], DXGI_FORMAT_R32_UINT, &a.sh[k])) return false;
        if (!make(W, H, DXGI_FORMAT_R16G16B16A16_FLOAT, &a.lppC) || !make(W, H, DXGI_FORMAT_R32_UINT, &a.lppD)) return false;
        for (auto &t : a.dbg) if (!make(W,H,DXGI_FORMAT_R32_UINT,&t)) return false;
        if (!make(W, H, DXGI_FORMAT_R32_UINT, &a.donR)) return false;   // FG21
        for (UINT k = 0; k < 4; k++) if (!make(a.zw[0], a.zh[0], k < 2 ? DXGI_FORMAT_R32_UINT : DXGI_FORMAT_R32G32B32A32_FLOAT, &a.corr[k])) return false;   // FG28
        for (auto &t : a.own) {   // FG21: buffers estructurados de uint64 (una celda de la rejilla del render cada uno)
            D3D12_RESOURCE_DESC b{};
            b.Dimension = D3D12_RESOURCE_DIMENSION_BUFFER;
            b.Width = UINT64(a.zw[0]) * a.zh[0] * 8;
            b.Height = b.DepthOrArraySize = b.MipLevels = b.SampleDesc.Count = 1;
            b.Layout = D3D12_TEXTURE_LAYOUT_ROW_MAJOR;
            b.Flags = D3D12_RESOURCE_FLAG_ALLOW_UNORDERED_ACCESS;
            D3D12_HEAP_PROPERTIES props{};
            props.Type = D3D12_HEAP_TYPE_DEFAULT;
            props.CreationNodeMask = props.VisibleNodeMask = 1;
            if (FAILED(h.device->CreateCommittedResource(&props, D3D12_HEAP_FLAG_NONE, &b, D3D12_RESOURCE_STATE_COMMON, nullptr, IID_PPV_ARGS(&t))))
                return false;
        }
    }
    if (!texture(h, d[0], false, &a.clean[0]) || !texture(h, d[0], false, &a.clean[1])) {
        drop(a.clean[0]); drop(a.clean[1]);
    }
    // busqueda: gris a 1/4 de la media resolucion (1/8 de la pantalla) y sus niveles
    UINT w = (a.hw + 3) / 4, ht = (a.hh + 3) / 4;
    for (UINT l = 0; l < LEVELS; l++) {
        a.lw[l] = w; a.lh[l] = ht;
        for (int s = 0; s < 2; s++)
            if (!make(w, ht, DXGI_FORMAT_R32_FLOAT, &a.lum[s][l]) || !make(w, ht, DXGI_FORMAT_R32_UINT, &a.cen[s][l]))
                return false;
        if (!make(w, ht, DXGI_FORMAT_R32_UINT, &a.flowA[l]) || !make(w, ht, DXGI_FORMAT_R32_UINT, &a.flowB[l]))
            return false;
        if (l == 0 && (!make(w, ht, DXGI_FORMAT_R32_UINT, &a.hint) || !make(w, ht, DXGI_FORMAT_R32_UINT, &a.flowT) ||
                       !make(w, ht, DXGI_FORMAT_R32_UINT, &a.hintT)))
            return false;
        if (l < RLEVELS && (!make(w, ht, DXGI_FORMAT_R32_UINT, &a.flowR[l]) || !make(w, ht, DXGI_FORMAT_R32_UINT, &a.flowRB[l])))
            return false;
        w = (w + 1) / 2;
        ht = (ht + 1) / 2;
    }
    D3D12_DESCRIPTOR_HEAP_DESC hd = {D3D12_DESCRIPTOR_HEAP_TYPE_CBV_SRV_UAV, 2 * tableSize,
                                     D3D12_DESCRIPTOR_HEAP_FLAG_SHADER_VISIBLE, 0};
    if (FAILED(h.device->CreateDescriptorHeap(&hd, IID_PPV_ARGS(&a.heap))))
        return false;
    h.step = h.device->GetDescriptorHandleIncrementSize(hd.Type);
    auto cpu = a.heap->GetCPUDescriptorHandleForHeapStart();
    UINT written = 0;
    auto srv = [&](Tex *t, DXGI_FORMAT f) {
        D3D12_SHADER_RESOURCE_VIEW_DESC s{};
        s.ViewDimension = D3D12_SRV_DIMENSION_TEXTURE2D;
        s.Texture2D.MipLevels = 1;
        s.Format = f;
        s.Shader4ComponentMapping = D3D12_DEFAULT_SHADER_4_COMPONENT_MAPPING;
        h.device->CreateShaderResourceView(t, &s, cpu);
        cpu.ptr += h.step;
        written++;
    };
    auto uav = [&](Tex *t, DXGI_FORMAT f) {
        D3D12_UNORDERED_ACCESS_VIEW_DESC u{};
        u.ViewDimension = D3D12_UAV_DIMENSION_TEXTURE2D;
        u.Format = f;
        h.device->CreateUnorderedAccessView(t, nullptr, &u, cpu);
        cpu.ptr += h.step;
        written++;
    };
    const DXGI_FORMAT cf = format(d[0].Format).view, mf = format(d[1].Format).view;
    const DXGI_FORMAT U32 = DXGI_FORMAT_R32_UINT, F16 = DXGI_FORMAT_R16G16B16A16_FLOAT;
    for (UINT i = 0; i < 2; i++) {   // i = hueco del fotograma actual
        srv(a.color[1 - i], cf);
        srv(a.color[i], cf);
        srv(a.mv[i], mf);
        srv(a.clean[1 - i] ? a.clean[1 - i] : a.color[1 - i], cf);
        srv(a.clean[i] ? a.clean[i] : a.color[i], cf);
        for (UINT l = 0; l < LEVELS; l++) srv(a.lum[i][l], DXGI_FORMAT_R32_FLOAT);
        for (UINT l = 0; l < LEVELS; l++) srv(a.lum[1 - i][l], DXGI_FORMAT_R32_FLOAT);
        const DXGI_FORMAT zf = a.hasDepth ? format(a.depthShape.Format).view : DXGI_FORMAT_R32_FLOAT;
        srv(a.depth[1 - i], zf);
        srv(a.depth[i], zf);
        srv(a.mv[1 - i], mf);
        srv(a.half[1 - i], F16);
        srv(a.half[i], F16);
        srv(a.lp[1 - i], F16);
        srv(a.lp[i], F16);
        uav(a.output, cf);
        for (UINT l = 0; l < LEVELS; l++) uav(a.lum[i][l], DXGI_FORMAT_R32_FLOAT);
        for (UINT l = 0; l < LEVELS; l++) uav(a.cen[i][l], U32);
        for (UINT l = 0; l < LEVELS; l++) uav(a.cen[1 - i][l], U32);
        for (UINT l = 0; l < LEVELS; l++) uav(a.flowA[l], U32);
        for (UINT l = 0; l < LEVELS; l++) uav(a.flowB[l], U32);
        uav(a.hint, U32);
        uav(a.flowT, U32);
        uav(a.hintT, U32);
        for (UINT l = 0; l < RLEVELS; l++) uav(a.flowR[l], U32);
        for (UINT l = 0; l < RLEVELS; l++) uav(a.flowRB[l], U32);
        for (UINT l = 0; l < ZLEVELS; l++) uav(a.lz[l], U32);
        for (UINT l = 0; l < ZLEVELS; l++) uav(a.lv[l], U32);
        for (UINT l = 0; l < ZLEVELS; l++) uav(a.la[l], U32);
        uav(a.occ, U32);
        uav(a.selA, U32);
        uav(a.selB, U32);
        uav(a.vecH, U32);
        uav(a.half[i], F16);
        uav(a.lp[i], F16);
        for (auto t : a.ev) uav(t, U32);
        uav(a.trT, U32);
        uav(a.trC, U32);
        uav(a.trP, U32);
        for (auto t : a.col) uav(t, U32);
        for (auto t : a.rec) uav(t, U32);
        for (auto t : a.sh) uav(t, U32);
        uav(a.lppC, F16);
        uav(a.lppD, U32);
        for (auto t : a.dbg) uav(t, U32);
        for (auto t : a.own) {   // FG21: space2 u0..u2
            D3D12_UNORDERED_ACCESS_VIEW_DESC u{};
            u.ViewDimension = D3D12_UAV_DIMENSION_BUFFER;
            u.Format = DXGI_FORMAT_UNKNOWN;
            u.Buffer.NumElements = a.zw[0] * a.zh[0];
            u.Buffer.StructureByteStride = 8;
            h.device->CreateUnorderedAccessView(t, nullptr, &u, cpu);
            cpu.ptr += h.step;
            written++;
        }
        uav(a.donR, U32);   // FG21: space2 u3
        for (UINT k = 0; k < 4; k++) uav(a.corr[k], k < 2 ? U32 : DXGI_FORMAT_R32G32B32A32_FLOAT);   // FG28: space2 u4..u7
    }
    if (written != 2 * tableSize) {
        logmsg("descriptores: %u escritos, esperados %u", written, 2 * tableSize);
        return false;
    }
    return true;
}
// media resolucion / paso bajo de un hueco: a lectura (SRV) o a escritura (UAV)
static void texState(Cmd *cmd, Tex *t, bool &isRead, bool read) {
    if (isRead == read) return;
    barrier(cmd, t, read ? writeState : readState, read ? readState : writeState);
    isRead = read;
}
// el gris de un hueco: a lectura (SRV) para la busqueda, a escritura (UAV) para rehacer la piramide
static void lumState(Cmd *cmd, Images &a, UINT slot, bool read) {
    if (a.lumRead[slot] == read) return;
    D3D12_RESOURCE_BARRIER b[LEVELS]{};
    for (UINT l = 0; l < LEVELS; l++)
        b[l].Transition = {a.lum[slot][l], D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES, read ? writeState : readState,
                           read ? readState : writeState};
    cmd->ResourceBarrier(LEVELS, b);
    a.lumRead[slot] = read;
}

// ---------------------------------------------------------------------------------------------------------------
// tiempos: se marcan en una evaluacion de cada 61 y se leen cuando la GPU la ha terminado
static void pollTimer(Feature &h) {
    if (!h.timerPending || !h.queue || !h.timerFence) return;
    if (h.timerSignal) {
        if (FAILED(h.queue->Signal(h.timerFence, ++h.timerSerial))) { h.timerPending = false; return; }
        h.timerSignal = false;
    }
    UINT64 done = h.timerFence->GetCompletedValue();
    if (done == UINT64_MAX || done < h.timerSerial) return;
    if (!h.timerFreq) h.queue->GetTimestampFrequency(&h.timerFreq);
    void *tp = nullptr;
    D3D12_RANGE tr{0, NTS * sizeof(UINT64)};
    if (h.timerFreq && SUCCEEDED(h.timerReadback->Map(0, &tr, &tp))) {
        const UINT64 *t = static_cast<const UINT64 *>(tp);
        auto span = [&](int a, int b) { return t[b] >= t[a] ? double(t[b] - t[a]) * 1000.0 / double(h.timerFreq) : -1.0; };
        // marcas: 0 inicio, 1 entradas, 2 media res + paso bajo, 3 gris/piramide/census, 4 busqueda+mediana,
        // 5 perspectiva, 6 transporte (multi frame), 7 ocupacion, 8 splat Z/V, 9 relleno (pull/push), 10 genVec,
        // 11 pruebas+confianza, 12 composeA, 13 composeB, 14 salida
        double fm[NTS - 1];
        for (UINT q = 0; q + 1 < NTS; q++) fm[q] = span(int(q), int(q + 1));
        // FG22: huecos libres de fm (0, 13, 14, 15; no se imprimian): clearZ+splatZ, splatV, composeB solo, ShMin
        double xs[4] = {span(7, 15), span(15, 8), span(12, 16), span(16, 13)};
        fm[0] = xs[0]; fm[13] = xs[1]; fm[14] = xs[2]; fm[15] = xs[3];
        double ms[4] = {span(0, 1), span(1, 6), span(6, 13), span(13, 14)};
        D3D12_RANGE none{0, 0};
        h.timerReadback->Unmap(0, &none);
        {
            double *fs = h.timerPhase == 1 ? h.famPair : h.fam;
            for (UINT q = 0; q + 1 < NTS; q++) fs[q] += fm[q] > 0 ? fm[q] : 0;
            if (h.timerLogs < 400)
                logmsg("gpuMs detalle frame=%u fase=%u/%u medio+pasobajo=%.3f piramide+census=%.3f busqueda=%.3f "
                       "perspectiva+sombra=%.3f transporte=%.3f ocupacion=%.3f splatZV=%.3f relleno=%.3f genVec=%.3f "
                       "pruebas+confianza=%.3f composeA=%.3f composeB=%.3f",
                       h.timerFrame, h.timerPhase, h.timerCount, fm[1], fm[2], fm[3], fm[4], fm[5], fm[6], fm[7], fm[8],
                       fm[9], fm[10], fm[11], fm[12]);
            if (h.timerLogs < 400)
                logmsg("gpuMs separado frame=%u fase=%u/%u splatZ=%.3f splatV=%.3f composeB_solo=%.3f shMin=%.3f",
                       h.timerFrame, h.timerPhase, h.timerCount, fm[0], fm[13], fm[14], fm[15]);
        }
        bool pair = h.timerPhase == 1;
        double *s = pair ? h.sumPair : h.sum;
        for (int i = 0; i < 4; i++) s[i] += ms[i];
        (pair ? h.sumPairN : h.sumN)++;
        if (h.timerLogs++ < 400)
            logmsg("gpuMs frame=%u fase=%u/%u copiarEntradas=%.3f busqueda=%.3f pintar=%.3f copiarSalida=%.3f total=%.3f",
                   h.timerFrame, h.timerPhase, h.timerCount, ms[0], ms[1], ms[2], ms[3], ms[0] + ms[1] + ms[2] + ms[3]);
        if ((h.sumPairN + h.sumN) % 10 == 0) {
            auto avg = [](double *v, UINT n, int i) { return n ? v[i] / n : 0.0; };
            logmsg("media gpuMs: fase con busqueda (n=%u) entradas=%.3f busqueda=%.3f pintar=%.3f salida=%.3f | "
                   "fases solo pintar (n=%u) pintar=%.3f salida=%.3f",
                   h.sumPairN, avg(h.sumPair, h.sumPairN, 0), avg(h.sumPair, h.sumPairN, 1), avg(h.sumPair, h.sumPairN, 2),
                   avg(h.sumPair, h.sumPairN, 3), h.sumN, avg(h.sum, h.sumN, 2), avg(h.sum, h.sumN, 3));
            double *fp = h.famPair;
            UINT n = h.sumPairN ? h.sumPairN : 1;
            logmsg("media detalle (fase con busqueda, n=%u): medio+pasobajo=%.3f piramide+census=%.3f busqueda=%.3f "
                   "perspectiva+sombra=%.3f transporte=%.3f ocupacion=%.3f splatZV=%.3f relleno=%.3f genVec=%.3f "
                   "pruebas+confianza=%.3f composeA=%.3f composeB=%.3f",
                   h.sumPairN, fp[1] / n, fp[2] / n, fp[3] / n, fp[4] / n, fp[5] / n, fp[6] / n, fp[7] / n, fp[8] / n,
                   fp[9] / n, fp[10] / n, fp[11] / n, fp[12] / n);
            logmsg("media separada (fase con busqueda, n=%u): splatZ=%.3f splatV=%.3f composeB_solo=%.3f shMin=%.3f",
                   h.sumPairN, fp[0] / n, fp[13] / n, fp[14] / n, fp[15] / n);
        }
    }
    h.timerPending = false;
}

// ---------------------------------------------------------------------------------------------------------------
// Nova13: tiempo entre imagenes reales (reloj de la CPU al llegar cada imagen real) y tirones. Un tiron: la imagen tarda
// mas de 2.5 veces lo normal (mediana de las ultimas 64) y al menos 20 ms mas. Va al log y a las rafagas.
static LARGE_INTEGER gQpf{};
static LONGLONG gLastReal = 0;
static float gIv[64]{}, gLastIv = 0, gMedIv = 0;
static UINT gIvN = 0, gStutters = 0;
static bool gStutterNow = false;
static float gPrevIv = 0;            // FG21: intervalo de la pareja anterior (Q->P)
static bool gPrevStutter = false;
static void realFrameTick(UINT frame) {
    gPrevIv = gLastIv; gPrevStutter = gStutterNow;
    LARGE_INTEGER now{};
    QueryPerformanceCounter(&now);
    if (!gQpf.QuadPart) QueryPerformanceFrequency(&gQpf);
    gStutterNow = false;
    gLastIv = 0;
    if (gLastReal && gQpf.QuadPart) {
        float iv = float(double(now.QuadPart - gLastReal) * 1000.0 / double(gQpf.QuadPart));
        gLastIv = iv;
        UINT n = gIvN < 64 ? gIvN : 64;
        if (n >= 16) {
            float tmp[64];
            memcpy(tmp, gIv, sizeof(float) * n);
            std::nth_element(tmp, tmp + n / 2, tmp + n);
            gMedIv = tmp[n / 2];
            gStutterNow = iv > 2.5f * gMedIv && iv > gMedIv + 20.f && iv < 5000.f;
        }
        if (iv < 5000.f) { gIv[gIvN % 64] = iv; gIvN++; }
        if (gStutterNow && (++gStutters <= 50 || gStutters % 20 == 0))
            logmsg("tiron %u: la imagen real %u tardo %.1f ms (lo normal: %.1f ms)", gStutters, frame, iv, gMedIv);
    }
    gLastReal = now.QuadPart;
}

// ---------------------------------------------------------------------------------------------------------------
// LS11: rafaga. El archivo DeltaFG_captura.txt (se mira cada 30 evaluaciones) la arranca.
// Nova04: tambien la tecla 9 (la de arriba o la del teclado numerico), al pulsarla.
static bool gDebugProvenance = false;
static UINT gDebugView = 1;
static const char *debugViewName[] = {"OFF", "procedencia final", "depth actual", "depth anterior", "depth interpolada", "cobertura geometrica", "MV actual", "MV anterior", "flujo optico", "MV interpolado", "validez geometria P/C", "validez optica P/C", "plano y GEOPLT", "sombra P", "sombra C", "zona y exclusion LPP", "motivo LPP", "confianza zona", "pesos finales", "geometria", "relit", "optica", "candidato LPP", "ocupacion P", "bypass/reset/HUD", "evidencia RAW P", "evidencia RAW C", "donante geometrico P", "donante geometrico C", "desplazamiento donante P", "desplazamiento donante C", "magnitud propuesta LPP", "clave de geoResolve"};
static void debugToggle() {
    static bool keyWas = false, sixWas = false;
    const bool keyNow = (GetAsyncKeyState('7') & 0x8000) || (GetAsyncKeyState(VK_NUMPAD7) & 0x8000);
    const bool sixNow = (GetAsyncKeyState('6') & 0x8000) || (GetAsyncKeyState(VK_NUMPAD6) & 0x8000);
    const bool shift = (GetAsyncKeyState(VK_SHIFT) & 0x8000) != 0;
    if (keyNow && !keyWas) {
        gDebugProvenance = !gDebugProvenance;
        logmsg("debug tecla 7: %s; vista %u %s", gDebugProvenance ? "ON" : "OFF", gDebugView, debugViewName[gDebugView]);
    }
    if (sixNow && !sixWas && gDebugProvenance) {
        constexpr UINT last = UINT(sizeof(debugViewName)/sizeof(debugViewName[0])-1);
        gDebugView = shift ? (gDebugView==1 ? last : gDebugView-1) : (gDebugView==last ? 1 : gDebugView+1);
        logmsg("debug vista %u: %s",gDebugView,debugViewName[gDebugView]);
    }
    keyWas=keyNow; sixWas=sixNow;
    static bool zeroWas = false;   // FG28: tecla 0 = SOLO INTERPOLADOR (otra vez: vuelve todo)
    const bool zeroNow = (GetAsyncKeyState('0') & 0x8000) || (GetAsyncKeyState(VK_NUMPAD0) & 0x8000);
    if (zeroNow && !zeroWas) {
        gSoloKey = !gSoloKey;
        logmsg("tecla 0: SOLO INTERPOLADOR %s%s", soloOn() ? (contourOn() ? "ON (SILUETA_UNICA sin extras)" : "ON (interpolador base)")
                          : (contourOn() ? "OFF (SILUETA_UNICA + interruptores)" : "OFF (interruptores normales)"),
               gSoloFile ? " [SOLO_INTERPOLADOR.on presente: sigue encendido]" : "");
    }
    zeroWas = zeroNow;
}
static bool sidePath(const char *name, wchar_t *path);
static void logmsg(const char *fmt, ...);
static void featPoll() {   // FG17Debug2: lee la carpeta de interruptores (cada 30 imagenes reales)
    static UINT tick = 0;
    if (tick++ % 30) return;
    UINT off = 0, off2 = 0; wchar_t path[MAX_PATH]; char name[96];
    for (UINT b = 0; b < sizeof(gFeatNames) / sizeof(gFeatNames[0]); b++) {
        snprintf(name, sizeof(name), "DeltaFG_interruptores\\%s.off", gFeatNames[b]);
        if (sidePath(name, path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES) { if (b < 32) off |= 1u << b; else off2 |= 1u << (b - 32); }
    }
    bool silhouette = sidePath("DeltaFG_interruptores\\SILUETA_UNICA.on", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES;
    if (silhouette != gSilueta || tick == 1) logmsg("SILUETA_UNICA.on presente: %s", silhouette ? "si" : "no");
    gSilueta = silhouette;
    // Con SILUETA_UNICA, LPP corrige la sombra fuera del contorno recuperado. LPP.off tiene prioridad.
    if (!gSilueta && !(sidePath("DeltaFG_interruptores\\LPP.on", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES)) off |= 1u << 11;
    // FG22: IDC y BORDEID tambien apagados por defecto (en el banco: vallas mas rotas / bordes mas dentados); X.on los enciende
    if (!(sidePath("DeltaFG_interruptores\\IDC.on", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES)) off2 |= 1u << 10;
    if (!(sidePath("DeltaFG_interruptores\\BORDEID.on", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES)) off2 |= 1u << 12;
    bool inter = sidePath("DeltaFG_interruptores\\INTERMEDIOS.on", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES;
    if (off != gFeatOff || off2 != gFeatOff2 || inter != gInter || tick == 1) {
        char list[768] = ""; for (UINT b = 0; b < sizeof(gFeatNames) / sizeof(gFeatNames[0]); b++) if ((b < 32 ? off >> b : off2 >> (b - 32)) & 1u) { strcat(list, " "); strcat(list, gFeatNames[b]); }
        logmsg("interruptores: apagadas:%s (mascara %08x, banco 2 %04x); intermedios en la captura: %s", (off | off2) ? list : " ninguna", off, off2, inter ? "si" : "no");
    }
    gFeatOff = off; gFeatOff2 = off2 & 0xffffu; gInter = inter;
    bool sca = !(sidePath("DeltaFG_interruptores\\SOURCECACHE.off", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES);
    bool l24 = !(sidePath("DeltaFG_interruptores\\LUZ24.off", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES);
    bool h24 = !(sidePath("DeltaFG_interruptores\\HUD24.off", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES);
    if (l24 != gLuz24 || h24 != gHud24 || tick == 1)
        logmsg("FG24: luz del suelo por razones (LUZ24): %s; HUD sobre el fondo (HUD24): %s", l24 ? "si" : "no (LUZ24.off)", h24 ? "si" : "no (HUD24.off)");
    gLuz24 = l24; gHud24 = h24;
    bool c1 = !(sidePath("DeltaFG_interruptores\\C1.off", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES);
    bool ls = !(sidePath("DeltaFG_interruptores\\LUZSUAVE.off", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES);
    if (c1 != gC1 || ls != gLuzSuave || tick == 1)
        logmsg("FG25: candidatos ponderados (LUZSUAVE): %s; inner con veto (C1): %s", ls ? "si" : "no", c1 ? "si" : "no");
    gC1 = c1; gLuzSuave = ls;
    bool vp = !(sidePath("DeltaFG_interruptores\\VELP.off", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES);
    bool hu = !(sidePath("DeltaFG_interruptores\\HUECO24.off", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES);
    bool un = !(sidePath("DeltaFG_interruptores\\UNILAT.off", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES);
    bool lt = !(sidePath("DeltaFG_interruptores\\LUZT.off", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES);
    if (vp != gVelp || hu != gHueco24 || un != gUnilat || lt != gLuzT || tick == 1)
        logmsg("FG26: velocidad de P calibrada por su superficie (VELP): %s; donante de un solo lado sin busqueda (UNILAT): %s; LUZ24 fuera del relleno (HUECO24): %s; mezcla en t continua (LUZT): %s",
               vp ? "si" : "no", un ? "si" : "no", hu ? "si" : "no", lt ? "si" : "no");
    gVelp = vp; gHueco24 = hu; gUnilat = un; gLuzT = lt;
    bool tr = !(sidePath("DeltaFG_interruptores\\TRAY.off", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES);
    if (tr != gTray || tick == 1)
        logmsg("FG27: trayectoria de P por el campo de su superficie (TRAY): %s; sin SM 6.0, sin LUZEXACTA/IDC/BORDEID/FRANJA; OKMV y OKMV2 en el nucleo", tr ? "si" : "no");
    gTray = tr;
    bool ct = !(sidePath("DeltaFG_interruptores\\CORRT.off", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES);
    bool cr = !(sidePath("DeltaFG_interruptores\\CORRR.off", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES);
    bool so = sidePath("DeltaFG_interruptores\\SOLO_INTERPOLADOR.on", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES;
    if (ct != gCorrT || cr != gCorrR || so != gSoloFile || tick == 1)
        logmsg("FG28: correspondencia P->C en el transporte de P (CORRT): %s; en el relleno (CORRR): %s; SOLO_INTERPOLADOR.on: %s (tecla 0: %s)",
               ct ? "si" : "no", cr ? "si" : "no", so ? "si" : "no", gSoloKey ? "on" : "off");
    gCorrT = ct; gCorrR = cr; gSoloFile = so;
    if (sca != gSrcCache || tick == 1)
        logmsg("FG23d: occ fusionado en ClearZ/SplatZ; cache de source: %s", sca ? "si" : "no (SOURCECACHE.off)");
    gSrcCache = sca;
}
static void burstTrigger(Feature &h, const D3D12_RESOURCE_DESC &cd, UINT count) {
    UINT W = UINT(cd.Width), H = cd.Height;
    static bool keyWas = false, key8Was = false;
    bool keyNow = (GetAsyncKeyState('9') & 0x8000) || (GetAsyncKeyState(VK_NUMPAD9) & 0x8000);
    bool keyHit = keyNow && !keyWas;
    keyWas = keyNow;
    // Nova13: tecla 8 = cazador de tirones: la rafaga se prepara y empieza SOLA en el proximo tiron (con la imagen de
    // antes del tiron). Otra vez la 8: se desarma. La 9 mientras caza: rafaga normal enseguida.
    bool k8 = (GetAsyncKeyState('8') & 0x8000) || (GetAsyncKeyState(VK_NUMPAD8) & 0x8000);
    bool huntHit = k8 && !key8Was;
    key8Was = k8;
    if (h.burst && h.burst->hunt && (huntHit || keyHit)) {
        h.burst->hunt = false;
        if (huntHit) { logmsg("captura: cazador de tirones desarmado"); return; }
    }
    if (h.burst && (h.burst->armed || h.burst->recording || h.burst->done || h.burst->thread)) {
        if (keyHit || huntHit) logmsg("captura: tecla ignorada (aun se esta haciendo o escribiendo la anterior)");
        return;
    }
    if (huntHit) logmsg("captura: tecla 8 (cazador de tirones)");
    else if (!keyHit) {
        static UINT tick = 0;
        if (++tick % 30) return;
        wchar_t trig[MAX_PATH];
        if (!sidePath("DeltaFG_captura.txt", trig) || GetFileAttributesW(trig) == INVALID_FILE_ATTRIBUTES) return;
        wchar_t doneName[MAX_PATH];
        if (!sidePath("DeltaFG_captura_hecha.txt", doneName) || !MoveFileExW(trig, doneName, MOVEFILE_REPLACE_EXISTING))
            DeleteFileW(trig);
    } else
        logmsg("captura: tecla 9");
    if (!h.burst) {
        h.burst = new (std::nothrow) Burst;
        if (!h.burst) return;
    }
    Burst &b = *h.burst;
    static bool allocInter = false;   // FG17Debug2: el buffer se reserva otra vez si cambia INTERMEDIOS.on
    if (b.rb && allocInter != gInter) { drop(b.rb); drop(b.fence); }
    allocInter = gInter;
    bool fresh = !b.rb;   // Nova04: la primera vez se reserva la memoria (puede dar un tiron); despues empieza enseguida
    if (!b.rb) {
        // LS19: la pantalla entera con el formato de la imagen, por cada hueco (real, movimiento, profundidad)
        D3D12_RESOURCE_DESC c = cd;
        c.Width = W;
        c.Height = H;
        c.MipLevels = 1;
        c.Flags = D3D12_RESOURCE_FLAG_NONE;
        D3D12_PLACED_SUBRESOURCE_FOOTPRINT fp{};
        UINT rows = 0;
        UINT64 rowBytes = 0, one = 0;
        h.device->GetCopyableFootprints(&c, 0, 1, 0, &fp, &rows, &rowBytes, &one);
        if (!one || one == UINT64(-1)) one = UINT64(W) * H * 8;
        // LS24: real, movimiento, profundidad y las inventadas de cada pareja; con mas inventadas, menos parejas
        UINT per = 4 + (count ? count : 1) + (gInter ? nInter : 0);   // Nova05: + la imagen real con HUD; FG17Debug2: + intermedios
        b.maxPairs = capBudget / per;
        if (b.maxPairs > capPairs) b.maxPairs = capPairs;
        if (b.maxPairs < 3) b.maxPairs = 3;
        if (gInter) b.maxPairs = 2;   // FG17Debug2: imagen anterior + 1 pareja con intermedios (memoria de lectura ~0.56 GB)
        UINT slots = b.maxPairs * per;
        b.size = (one + 1024) * slots;
        D3D12_RESOURCE_DESC d{};
        d.Dimension = D3D12_RESOURCE_DIMENSION_BUFFER;
        d.Width = b.size;
        d.Height = d.DepthOrArraySize = d.MipLevels = d.SampleDesc.Count = 1;
        d.Layout = D3D12_TEXTURE_LAYOUT_ROW_MAJOR;
        D3D12_HEAP_PROPERTIES heap{};
        heap.Type = D3D12_HEAP_TYPE_READBACK;
        heap.CreationNodeMask = heap.VisibleNodeMask = 1;
        if (FAILED(h.device->CreateCommittedResource(&heap, D3D12_HEAP_FLAG_NONE, &d, dest, nullptr, IID_PPV_ARGS(&b.rb))) ||
            FAILED(h.device->CreateFence(0, D3D12_FENCE_FLAG_NONE, IID_PPV_ARGS(&b.fence)))) {
            drop(b.rb);
            drop(b.fence);
            logmsg("captura: no se pudo reservar %llu bytes", (unsigned long long)b.size);
            return;
        }
    }
    b.session = UINT(GetTickCount64() / 1000 % 1000000);
    b.pairs = b.n = 0;
    b.used = 0;
    b.failed = b.full = false;
    if (huntHit) {
        b.hunt = true;
        b.armed = false;
        logmsg("captura: cazador de tirones armado (rafaga %u, %llu MB): se graba sola en el proximo tiron", b.session,
               (unsigned long long)(b.size >> 20));
        return;
    }
    b.armed = true;
    b.wait = fresh ? capWait : 1;   // la reserva puede dar un tiron: se espera a que la camara siga normal
    logmsg("captura: rafaga %u preparada (%llu MB); empieza en %u imagenes reales", b.session,
           (unsigned long long)(b.size >> 20), b.wait);
}
// copia un recorte de src (pantalla x0..x1, y0..y1 en px de pantalla, escalado al tamano de src) al buffer
static void burstCopy(Feature &h, Cmd *cmd, Tex *src, State st, float sx, float sy, UINT W, UINT H, Slot s) {
    Burst &b = *h.burst;
    if (b.n >= capSlots || !src) return;
    auto d = src->GetDesc();
    UINT X0 = 0, X1 = W, Y0 = 0, Y1 = H;   // LS19: pantalla entera
    UINT x0 = UINT(fmaxf(floorf(X0 * sx) - 2.f, 0.f)), x1 = UINT(ceilf(X1 * sx) + 2.f);
    UINT y0 = UINT(fmaxf(floorf(Y0 * sy) - 2.f, 0.f)), y1 = UINT(ceilf(Y1 * sy) + 2.f);
    if (x1 > d.Width) x1 = UINT(d.Width);
    if (y1 > d.Height) y1 = d.Height;
    if (s.kind == SlotDepth) { x0 = y0 = 0; x1 = UINT(d.Width); y1 = d.Height; }
    if (x1 <= x0 || y1 <= y0) return;
    D3D12_RESOURCE_DESC c = d;
    c.Width = x1 - x0;
    c.Height = y1 - y0;
    c.MipLevels = 1;
    c.Flags = D3D12_RESOURCE_FLAG_NONE;
    UINT64 total = 0;
    s.x0 = x0; s.y0 = y0; s.w = x1 - x0; s.h = y1 - y0;
    s.format = d.Format;
    s.tw = UINT(d.Width); s.th = d.Height;
    h.device->GetCopyableFootprints(&c, 0, 1, b.used, &s.fp, &s.rows, &s.rowBytes, &total);
    if (b.used + total > b.size) { b.full = true; return; }
    b.used = (b.used + total + 511) & ~UINT64(511);
    barrier(cmd, src, st, source);
    D3D12_TEXTURE_COPY_LOCATION to{}, from{};
    to.pResource = b.rb;
    to.Type = D3D12_TEXTURE_COPY_TYPE_PLACED_FOOTPRINT;
    to.PlacedFootprint = s.fp;
    from.pResource = src;
    from.Type = D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX;
    from.SubresourceIndex = 0;
    D3D12_BOX box{x0, y0, 0, x1, y1, 1};
    bool whole = s.kind == SlotDepth;   // la profundidad se copia entera (D3D12 no deja recortar depth-stencil)
    cmd->CopyTextureRegion(&to, 0, 0, 0, &from, whole ? nullptr : &box);
    barrier(cmd, src, source, st);
    b.slot[b.n++] = s;
}
static void burstWrite(Burst &b, const BYTE *base) {
    static const char *kinds[] = {"real", "movimiento", "inventada", "real_hud", "profundidad", "intermedio"};
    char name[96];
    wchar_t path[MAX_PATH];
    snprintf(name, sizeof(name), "DeltaLS_rafaga_%u.txt", b.session);
    FILE *head = sidePath(name, path) ? _wfopen(path, L"w") : nullptr;
    if (!head) { logmsg("captura: no se pudo escribir %s", name); return; }
    fprintf(head, "%s rafaga\nparejas %u\n", LS_NAME, b.pairs);
    for (UINT q = 0; q < b.pairs; q++) {
        fprintf(head, "constants %u", q);
        for (UINT j = 0; j < 16; j++) fprintf(head, " %08x", b.konst[q][j]);
        fprintf(head, "\n");
        fprintf(head, "profundidad %u invertida=%u subrect=%u,%u near=%g far=%g\n", q, b.zinfo[q][0], b.zinfo[q][1], b.zinfo[q][2],
                b.zplanes[q][0], b.zplanes[q][1]);
        fprintf(head, "tiempo %u ms=%.2f normal=%.2f tiron=%u anterior=%u\n", q, b.iv[q], b.med[q], b.stut[q], b.prevPair[q]);
    }
    for (UINT j = 0; j < b.n; j++) {
        const Slot &s = b.slot[j];
        UINT bpp = s.w ? UINT(s.rowBytes / s.w) : 0;
        snprintf(name, sizeof(name), "DeltaLS_rafaga_%u_%02u.raw", b.session, j);
        char kn[48]; if (s.kind == SlotInter) snprintf(kn, sizeof(kn), "inter_%s", gInterNames[s.aux % nInter]); else snprintf(kn, sizeof(kn), "%s", kinds[s.kind]);
        fprintf(head, "slot %u kind=%s pair=%u phase=%u count=%u frame=%u reset=%u clean=%u format=%d bpp=%u size=%ux%u crop=%u,%u,%u,%u file=%s\n",
                j, kn, s.pair, s.phase, s.count, s.frame, s.reset, s.clean, int(s.format), bpp, s.tw, s.th, s.x0,
                s.y0, s.w, s.h, name);
        FILE *out = sidePath(name, path) ? _wfopen(path, L"wb") : nullptr;
        if (!out || !bpp) { if (out) fclose(out); continue; }
        for (UINT y = 0; y < s.h; y++)
            fwrite(base + s.fp.Offset + UINT64(y) * s.fp.Footprint.RowPitch, bpp, s.w, out);
        fclose(out);
    }
    fclose(head);
}
static DWORD WINAPI burstThread(void *arg) {
    Burst &b = *static_cast<Burst *>(arg);
    void *ptr = nullptr;
    D3D12_RANGE range{0, SIZE_T(b.used)};
    if (SUCCEEDED(b.rb->Map(0, &range, &ptr))) {
        burstWrite(b, static_cast<const BYTE *>(ptr));
        D3D12_RANGE none{0, 0};
        b.rb->Unmap(0, &none);
    } else b.failed = true;
    InterlockedExchange(&b.busy, 0);
    return 0;
}
static void burstPoll(Feature &h) {
    if (!h.burst) return;
    Burst &b = *h.burst;
    if (b.thread && !b.busy) {
        WaitForSingleObject(b.thread, INFINITE);
        CloseHandle(b.thread);
        b.thread = nullptr;
        logmsg(b.failed ? "captura: rafaga %u fallo al escribir" : "captura: rafaga %u escrita (%u imagenes, %u parejas)",
               b.session, b.n, b.pairs);
        return;
    }
    if (!b.done || !h.queue) return;
    if (!b.signaled) {
        if (FAILED(h.queue->Signal(b.fence, ++b.serial))) { b.done = false; logmsg("captura: fallo la senal"); return; }
        b.signaled = true;
        return;
    }
    UINT64 c = b.fence->GetCompletedValue();
    if (c == UINT64_MAX || c < b.serial) return;
    b.done = false;
    b.signaled = false;
    InterlockedExchange(&b.busy, 1);
    b.thread = CreateThread(nullptr, 0, burstThread, &b, 0, nullptr);
    if (!b.thread) burstThread(&b);
}

// ---------------------------------------------------------------------------------------------------------------
static R settings(Feature *h, Params *p) {
    if (!h || !p)
        return bad;
    p->set(3, "DLSSG.MustCallEval", 1);
    p->set(3, "DLSSG.BurstCaptureRunning", 0);
    return ok;
}
static R estimate(UINT, UINT, UINT, UINT, UINT, UINT, UINT, UINT, UINT, size_t *bytes) {
    if (!bytes)
        return bad;
    *bytes = 512ull << 20;
    return ok;
}
API(PopulateParameters_Impl)(Params *p) {
    if (!p)
        return bad;
    p->set(0, "DLSSG.GetCurrentSettingsCallback", (void *)settings);
    p->set(0, "DLSSG.EstimateVRAMCallback", (void *)estimate);
    p->set(3, "DLSSG.MultiFrameCountMax", 5);
    p->set(3, "FrameGeneration.Available", 1);
    return ok;
}
API(PopulateDeviceParameters_Impl)(ID3D12Device *, Params *p) {
    return NVSDK_NGX_D3D12_PopulateParameters_Impl(p);
}
API(Init_Ext)(UINT64, const wchar_t *, ID3D12Device *d, unsigned, const void *) {
    logmsg(LS_NAME " (desde cero: geometria del juego con perspectiva para la textura + busqueda a media resolucion para lo que se mueve distinto; la busqueda solo manda en zonas que no van pegadas a la superficie) Init");
    return d ? ok : bad;
}
API(Init)(UINT64 id, const wchar_t *path, ID3D12Device *d, const void *info, unsigned v) {
    return NVSDK_NGX_D3D12_Init_Ext(id, path, d, v, info);
}
API(Shutdown)() { return ok; }
API(Shutdown1)(ID3D12Device *) { return ok; }
API(GetScratchBufferSize)(UINT, const Params *, size_t *n) {
    if (!n)
        return bad;
    *n = 0;
    return ok;
}
struct Requirement {
    UINT flags, architecture;
    char os[32];
};
API(GetFeatureRequirements)(void *, const void *, Requirement *r) {
    if (!r)
        return bad;
    r->flags = 0;
    r->architecture = 0;
    strcpy(r->os, "10.0.0");
    return ok;
}
API(CreateFeature)(Cmd *cmd, UINT feature, Params *p, Feature **out) {
    if (!out)
        return bad;
    *out = nullptr;
    if (!cmd || !p)
        return bad;
    if (feature != 11)
        return unsupported;
    auto h = new (std::nothrow) Feature;
    if (!h)
        return failed;
    static volatile LONG ids;
    h->id = InterlockedIncrement(&ids);
    if (FAILED(cmd->GetDevice(IID_PPV_ARGS(&h->device))) || !initPipeline(*h) ||
        FAILED(h->device->CreateFence(0, D3D12_FENCE_FLAG_NONE, IID_PPV_ARGS(&h->retireFence)))) {
        logmsg("CreateFeature: pipeline failed");
        delete h;
        return failed;
    }
    settings(h, p);
    *out = h;
    logmsg("CreateFeature: feature=%u pipeline ready", h->id);
    gLastReal = 0;   // Nova13: el tiempo hasta la primera imagen de un FG nuevo no es un tiron
    return ok;
}
API(ReleaseFeature)(Feature *h) {
    if (!h)
        return bad;
    if (gBurst && (gBurst->armed || gBurst->recording)) logmsg("captura: el juego recreo el FG durante la rafaga; sigue en el siguiente");
    logmsg("ReleaseFeature: feature=%u recorded=%u resets=%u rejected=%u", h->id, h->frames, h->resetCount, h->errors);
    delete h;
    return ok;
}
struct Frame {
    UINT w, h;
    float mx, my, mw, mh, dw, dh;
    UINT reset, inverted;
    float ratio;
    UINT transfer, cleanPair, flags, cleanCurr, options;
};
static_assert(sizeof(Frame) == 64);
struct PassConst {
    UINT level, iter, radius, lastLevel;
};
static void dispatchZ(Cmd *cmd, Images &a, UINT level) {   // LS22: niveles de la rejilla del render
    PassConst c{level, 0, 0, ZLEVELS - 1};
    cmd->SetComputeRoot32BitConstants(2, 4, &c, 0);
    cmd->Dispatch((a.zw[level] + 7) / 8, (a.zh[level] + 7) / 8, 1);
}
static void dispatchLevel(Cmd *cmd, Images &a, UINT level, UINT iter, UINT radius, UINT top = LEVELS - 1) {
    PassConst c{level, iter, radius, top};
    cmd->SetComputeRoot32BitConstants(2, 4, &c, 0);
    cmd->Dispatch((a.lw[level] + 7) / 8, (a.lh[level] + 7) / 8, 1);
}
static void dispatchSize(Cmd *cmd, UINT w, UINT ht) {   // Nova: pases sin nivel
    PassConst c{0, 0, 0, 0};
    cmd->SetComputeRoot32BitConstants(2, 4, &c, 0);
    cmd->Dispatch((w + 7) / 8, (ht + 7) / 8, 1);
}

API(EvaluateFeature)(Cmd *cmd, Feature *h, Params *p, void *) {
    if (!cmd || !h || !p)
        return bad;
    Tex *color = p->tex("DLSSG.Backbuffer"), *real = p->tex("DLSSG.OutputReal");
    bool enabled = p->u("DLSSG.EnableInterp") != 0;
    Tex *out = p->tex("DLSSG.OutputInterpolated"), *mv = p->tex("DLSSG.MVecs");
    if (!color || (enabled && (!out || !mv)))
        return h->reject("missing color/output/MVecs");
    auto cd = color->GetDesc();
    if (!simple(cd) || (real && !same(cd, real->GetDesc())) ||
        (enabled && (!same(cd, out->GetDesc()) || out == color || out == real)))
        return h->reject("incompatible output or alias");
    Tex *hudless = enabled ? p->tex("DLSSG.HUDLess") : nullptr;
    Tex *depthTex = enabled ? p->tex("DLSSG.Depth") : nullptr;
    bool useClean = hudless && hudless != color && hudless != real && hudless != out && same(cd, hudless->GetDesc()) &&
                    !p->u("DLSSG.HUDLessSubrectBaseX") && !p->u("DLSSG.HUDLessSubrectBaseY");
    if (useClean) {
        UINT w = p->u("DLSSG.HUDLessSubrectWidth"), ht = p->u("DLSSG.HUDLessSubrectHeight");
        useClean = (!w || w == cd.Width) && (!ht || ht == cd.Height);
    }
    Frame k{};
    bool realDone = false;
    const bool groupInProgress = h->nextPhase != 0;
    UINT rect[2]{};
    UINT count = 1, phase = 1, base = 0;
    if (enabled) {
        count = p->u("DLSSG.MultiFrameCount", 1);
        if (!count) count = 1;
        if (count > 5) return h->reject("MFG count exceeds five");
        if (count > 1) {
            UINT raw = p->u("DLSSG.MultiFrameIndex", ~0u);
            if (!h->nextPhase || count != h->groupCount) {
                if (raw > 1) return h->reject("missing first MFG phase");
                base = raw;
            } else {
                base = h->phaseBase;
                if (raw == base) h->nextPhase = 0;   // grupo abandonado, la real anterior sigue intacta
                else if (raw != base + h->nextPhase) return h->reject("unexpected MFG phase order");
            }
            phase = raw - base + 1;
            if (phase > count) return h->reject("MFG index outside group");
        }
        D3D12_RESOURCE_DESC d[] = {cd, mv->GetDesc()};
        if (!h->logged) {
            logmsg("input backbuffer %llux%u DXGI=%d; motion %llux%u DXGI=%d; output DXGI=%d; HUDLess=%s",
                   (unsigned long long)d[0].Width, d[0].Height, (int)d[0].Format, (unsigned long long)d[1].Width,
                   d[1].Height, (int)d[1].Format, int(out->GetDesc().Format), hudless ? "present" : "absent");
            if (depthTex) {
                auto zd = depthTex->GetDesc();
                logmsg("profundidad %llux%u DXGI=%d usable=%u invertida=%u near=%g far=%g", (unsigned long long)zd.Width,
                       zd.Height, (int)zd.Format, depthFormat(zd) ? 1u : 0u, p->u("DLSSG.DepthInverted"), p->f("DLSSG.CameraNear", 0), p->f("DLSSG.CameraFar", 0));
            } else logmsg("profundidad: el juego no la da");
            h->logged = true;
        }
        if (!supportedFormats(d))
            return h->reject("unsupported input format");
        if (!simple(d[1]))
            return h->reject("unsupported motion shape");
        if (p->u("DLSSG.BackbufferSubrectBaseX") || p->u("DLSSG.BackbufferSubrectBaseY") ||
            p->u("DLSSG.MVecsSubrectBaseX") || p->u("DLSSG.MVecsSubrectBaseY"))
            return h->reject("offset subrect unsupported");
        UINT bw = p->u("DLSSG.BackbufferSubrectWidth"), bh = p->u("DLSSG.BackbufferSubrectHeight");
        if ((bw && bw != cd.Width) || (bh && bh != cd.Height))
            return h->reject("partial backbuffer");
        UINT bounds[] = {UINT(d[1].Width), d[1].Height};
        rect[0] = p->u("DLSSG.MVecsSubrectWidth");
        rect[1] = p->u("DLSSG.MVecsSubrectHeight");
        for (int i = 0; i < 2; i++) {
            if (!rect[i]) rect[i] = bounds[i];
            if (rect[i] > bounds[i]) return h->reject("subrect exceeds texture");
        }
        if (!h->images) {
            D3D12_FEATURE_DATA_FORMAT_SUPPORT support{format(cd.Format).view};
            if (FAILED(h->device->CheckFeatureSupport(D3D12_FEATURE_FORMAT_SUPPORT, &support, sizeof(support))) ||
                !(support.Support2 & D3D12_FORMAT_SUPPORT2_UAV_TYPED_STORE))
                return h->reject("output format lacks typed UAV store");
            auto images = new (std::nothrow) Images;
            D3D12_RESOURCE_DESC zdesc{};
            if (depthTex) zdesc = depthTex->GetDesc();
            if (!images || !createImages(*h, *images, d, depthTex ? &zdesc : nullptr)) {
                delete images;
                return h->reject("texture allocation failed");
            }
            h->images = images;
            logmsg("work images: quarter %ux%u, coarsest %ux%u, HUD-less copies %s, profundidad %s (rejilla %ux%u)", images->lw[0],
                   images->lh[0], images->lw[LEVELS - 1], images->lh[LEVELS - 1], images->clean[0] ? "yes" : "no",
                   images->hasDepth ? "yes" : "NO: sin veto, como LS15", images->zw[0], images->zh[0]);
        } else {
            for (UINT i = 0; i < 2; i++)
                if (!same(h->images->shape[i], d[i]))
                    return h->reject("texture resize: recreate FG feature");
        }
        useClean = useClean && h->images->clean[0];
        k.cleanPair = useClean && h->lastClean && h->valid;
        k.cleanCurr = useClean;
        k.options = (phase << 8) | (count << 12);
        k.w = UINT(cd.Width);
        k.h = cd.Height;
        k.mx = p->f("DLSSG.MvecScaleX", 1.f) / rect[0];
        k.my = p->f("DLSSG.MvecScaleY", 1.f) / rect[1];
        k.mw = float(rect[0]) / bounds[0];
        k.mh = float(rect[1]) / bounds[1];
        k.dw = k.dh = 1;
        {   // LS22: profundidad de esta imagen real
            bool depthNow = depthTex && h->images->hasDepth && same(depthTex->GetDesc(), h->images->depthShape) &&
                            !p->u("DLSSG.DepthSubrectBaseX") && !p->u("DLSSG.DepthSubrectBaseY");
            if (depthNow) {
                auto zd = depthTex->GetDesc();
                UINT zw = p->u("DLSSG.DepthSubrectWidth"), zh = p->u("DLSSG.DepthSubrectHeight");
                if (!zw || zw > zd.Width) zw = UINT(zd.Width);
                if (!zh || zh > zd.Height) zh = zd.Height;
                k.dw = float(zw) / float(zd.Width);
                k.dh = float(zh) / float(zd.Height);
            }
            k.inverted = p->u("DLSSG.DepthInverted");
            if (phase == 1) { h->depthNow = depthNow; h->depthPair = depthNow && h->lastDepth; }
        }
        // FG17: los vectores y la profundidad de la imagen anterior se leen con la escala y el formato de la actual: si
        // cambian de una imagen a otra (resolucion dinamica, otro formato de profundidad), la pareja no se puede usar -> reset
        const bool paramsChanged = h->lastParams && (k.mx != h->lastMx || k.my != h->lastMy || k.dw != h->lastDw || k.dh != h->lastDh || k.inverted != h->lastInv);
        k.reset = (phase == 1 && groupInProgress) || !h->valid || p->u("DLSSG.Reset") || memcmp(rect, h->lastRect, sizeof(rect)) || (phase == 1 && paramsChanged);
        k.transfer = format(cd.Format).view == DXGI_FORMAT_R16G16B16A16_FLOAT ? 0 : (p->u("DLSSG.ColorBuffersHDR") ? 2 : 1);
        if (phase == 1) { featPoll(); debugToggle(); }
        { UINT fo = featOffNow(); memcpy(&k.ratio, &fo, sizeof(UINT)); }   // FG17Debug2: mascara de funciones apagadas (el shader no usaba este campo)
    }
    if (enabled && phase > 1) {
        if (memcmp(rect, h->groupRect, sizeof(rect))) return h->reject("subrect changed inside real frame");
        k.reset = h->groupReset;
        k.cleanCurr = h->groupClean;
        k.cleanPair = h->groupPair;
    }
    auto queue = static_cast<ID3D12CommandQueue *>(p->get<void *>(8, "DLSSG.CmdQueue", nullptr));
    if (queue && h->queue && queue != h->queue)
        return h->reject("command queue changed; recreate feature");
    if (queue && !h->queue) {
        queue->AddRef();
        h->queue = queue;
    }
    if (phase == 1) pollTimer(*h);   // como en DeltaMFG03: solo al empezar una pareja
    burstPoll(*h);
    if (enabled && phase == 1) realFrameTick(h->frames + 1);   // Nova13: antes de la rafaga (el cazador lo usa)
    if (enabled) {   // FG21: segundo banco (options 16..31) y dt(P->C)/dt(Q->P) en options 0..7 (codigo/64; 0 = sin transporte de P)
        if (phase == 1) {
            UINT kc = 0;
            if (gLastIv > 0 && gPrevIv > 0 && !gStutterNow && !gPrevStutter && h->valid && !k.reset) {
                const float r = gLastIv / gPrevIv;
                if (r >= .25f && r <= 3.9f) kc = UINT(r * 64.f + .5f);
            }
            h->kcodeGroup = kc;
        }
        k.options = (k.options & 0x7700u) | (gSrcCache ? 0u : 0x800u) | 0x8000u | h->kcodeGroup | ((featOff2Now() | (h->sm66 ? 0u : 1u)) << 16);   // sin SM 6.6: BIDIR apagado; bit 15: razon presente
    }
    if (enabled && phase == 1) burstTrigger(*h, cd, count);
    bool own = !p->u("DLSSG.IsRecording");
    if (own) {
        auto alloc = static_cast<ID3D12CommandAllocator *>(p->get<void *>(8, "DLSSG.CmdAlloc", nullptr));
        if (!alloc || FAILED(cmd->Reset(alloc, nullptr)))
            return h->reject("command list reset failed");
    }
    p->set(4, "DLSSG.FlushRequired", 0u);
    if (enabled) {
        ++h->frames;
        if (k.reset && (++h->resetCount < 5 || h->resetCount % 120 == 0))
            logmsg("feature=%u frame=%u history reset: fresh=%u host=%u rectChanged=%u resets=%u", h->id, h->frames,
                   !h->valid, p->u("DLSSG.Reset"), memcmp(rect, h->lastRect, sizeof(rect)) != 0, h->resetCount);
        bool timed = h->timerHeap && h->queue && !h->timerPending && (h->frames < 4 || h->frames % 31 == 0);
        Images &a = *h->images;
        UINT i = h->index;
        if (timed) cmd->EndQuery(h->timerHeap, D3D12_QUERY_TYPE_TIMESTAMP, 0);
        if (phase == 1) {
            if (useClean) copy(cmd, a.clean[i], readState, hudless, dest);
            copy(cmd, a.color[i], readState, color, readState);
            copy(cmd, a.mv[i], readState, mv, dest);
            if (h->depthNow) copy(cmd, a.depth[i], readState, depthTex, dest);
        }
        // LS11: rafaga: al empezar cada pareja, la imagen real (sin HUD si la hay) y el movimiento del juego
        Burst *bu = h->burst;
        bool startNow = false;
        if (bu && phase == 1 && bu->armed) {
            if (bu->wait) bu->wait--;
            else { bu->armed = false; bu->recording = true; startNow = true; }
        }
        if (bu && phase == 1 && bu->hunt && gStutterNow) {   // Nova13: cazador de tirones
            bu->hunt = false; bu->recording = true; startNow = true;
            logmsg("captura: tiron de %.1f ms (lo normal %.1f ms): rafaga %u empieza", gLastIv, gMedIv, bu->session);
        }
        if (bu && bu->recording && bu->full && phase == 1) {   // LS19: sin el hueco de la inventada, el lleno se mira aqui
            bu->recording = false; bu->done = bu->n > 0; logmsg("captura: buffer lleno, se escribe lo que hay");
        }
        k.flags = ((!k.reset && h->depthPair) ? 1u : 0u) | switchFlags();   // FG24/FG25/FG26: bits 1-9 = LUZ24.off, HUD24.off, LUZEXACTA.on, C1.off, LUZSUAVE.off, VELP.off, HUECO24.off, UNILAT.off, LUZT.off   // FG17: antes de guardar las constantes de la captura (antes se guardaba flags=0)
        bool burstNow = bu && bu->recording && !bu->full;
        if (burstNow && phase == 1) {
            // Nova13: al empezar, primero la imagen real ANTERIOR (sigue en el otro hueco): la primera pareja grabada ya
            // tiene su P (antes se perdia la primera; con el cazador es la imagen de antes del tiron). Sin inventada.
            if (startNow && bu->pairs == 0 && h->valid && bu->maxPairs > 1) {
                UINT q = bu->pairs++, j = i ^ 1u;
                memcpy(bu->konst[q], &k, sizeof(k));
                bu->iv[q] = 0; bu->med[q] = gMedIv; bu->stut[q] = 0; bu->prevPair[q] = 1;
                Slot s{};
                s.pair = q; s.phase = phase; s.count = count; s.frame = h->frames - 1; s.reset = 0; s.clean = h->lastClean;
                s.kind = SlotReal;
                burstCopy(*h, cmd, h->lastClean ? a.clean[j] : a.color[j], readState, 1.f, 1.f, k.w, k.h, s);
                if (h->lastClean) {
                    s.kind = SlotRealHUD;
                    burstCopy(*h, cmd, a.color[j], readState, 1.f, 1.f, k.w, k.h, s);
                }
                s.kind = SlotMotion;
                auto md = a.mv[j]->GetDesc();
                burstCopy(*h, cmd, a.mv[j], readState, float(md.Width) * k.mw / k.w, float(md.Height) * k.mh / k.h, k.w, k.h, s);
                if (h->lastDepth && a.depth[j]) {
                    bu->zinfo[q][0] = p->u("DLSSG.DepthInverted");
                    bu->zinfo[q][1] = p->u("DLSSG.DepthSubrectWidth");
                    bu->zinfo[q][2] = p->u("DLSSG.DepthSubrectHeight");
                    bu->zinfo[q][3] = 1;
                    bu->zplanes[q][0] = p->f("DLSSG.CameraNear", 0);
                    bu->zplanes[q][1] = p->f("DLSSG.CameraFar", 0);
                    s.kind = SlotDepth;
                    burstCopy(*h, cmd, a.depth[j], readState, 1.f, 1.f, k.w, k.h, s);
                }
            }
            if (bu->pairs >= bu->maxPairs) { bu->recording = false; bu->done = true; burstNow = false; }
            else {
                UINT q = bu->pairs++;
                memcpy(bu->konst[q], &k, sizeof(k));
                bu->iv[q] = gLastIv; bu->med[q] = gMedIv; bu->stut[q] = gStutterNow ? 1u : 0u; bu->prevPair[q] = 0;
                Slot s{};
                s.pair = q; s.phase = phase; s.count = count; s.frame = h->frames; s.reset = k.reset; s.clean = useClean;
                s.kind = SlotReal;
                burstCopy(*h, cmd, useClean ? a.clean[i] : a.color[i], readState, 1.f, 1.f, k.w, k.h, s);
                if (useClean) {   // Nova05: tambien la imagen que se ve (con HUD o menu)
                    s.kind = SlotRealHUD;
                    burstCopy(*h, cmd, a.color[i], readState, 1.f, 1.f, k.w, k.h, s);
                }
                s.kind = SlotMotion;
                auto md = a.mv[i]->GetDesc();
                burstCopy(*h, cmd, a.mv[i], readState, float(md.Width) * k.mw / k.w, float(md.Height) * k.mh / k.h, k.w, k.h, s);
                if (depthTex) {   // LS19: profundidad del juego (tal cual, entera)
                    bu->zinfo[q][0] = p->u("DLSSG.DepthInverted");
                    bu->zinfo[q][1] = p->u("DLSSG.DepthSubrectWidth");
                    bu->zinfo[q][2] = p->u("DLSSG.DepthSubrectHeight");
                    bu->zinfo[q][3] = 1;
                    bu->zplanes[q][0] = p->f("DLSSG.CameraNear", 0);
                    bu->zplanes[q][1] = p->f("DLSSG.CameraFar", 0);
                    s.kind = SlotDepth;
                    burstCopy(*h, cmd, depthTex, dest, 1.f, 1.f, k.w, k.h, s);
                } else if (q == 0) logmsg("captura: el juego no da profundidad (DLSSG.Depth)");
            }
        }
        if (timed) cmd->EndQuery(h->timerHeap, D3D12_QUERY_TYPE_TIMESTAMP, 1);
        const bool zpass = !k.reset && h->depthPair;   // geometria del juego para esta pareja
        k.flags = (zpass ? 1u : 0u) | switchFlags();   // FG24/FG25/FG26: bits 1-9 = LUZ24.off, HUD24.off, LUZEXACTA.on, C1.off, LUZSUAVE.off, VELP.off, HUECO24.off, UNILAT.off, LUZT.off
        cmd->SetComputeRootSignature(h->root);
        cmd->SetDescriptorHeaps(1, &a.heap);
        auto gpu = a.heap->GetGPUDescriptorHandleForHeapStart();
        gpu.ptr += UINT64(i) * tableSize * h->step;
        cmd->SetComputeRootDescriptorTable(0, gpu);
        cmd->SetComputeRoot32BitConstants(1, 16, &k, 0);
        auto run = [&](Pass ps, UINT w, UINT ht) {
            cmd->SetPipelineState(h->pso[ps]);
            dispatchSize(cmd, w, ht);
            uavBarrier(cmd);
        };
        auto TS = [&](UINT q) { if (timed) cmd->EndQuery(h->timerHeap, D3D12_QUERY_TYPE_TIMESTAMP, q); };
        UINT offNow = 0;
        memcpy(&offNow, &k.ratio, sizeof(offNow));
        const bool lppSkip = ((offNow >> 11) & 1u) != 0 && !gInter && !gDebugProvenance;   // FG22: LPP apagado: sin sus pases
        texState(cmd, a.half[1 - i], a.halfRead[1 - i], true);
        texState(cmd, a.lp[1 - i], a.lpRead[1 - i], true);
        if (phase == 1) {
            // media resolucion y paso bajo de la imagen actual (siempre: la proxima pareja los usa)
            texState(cmd, a.half[i], a.halfRead[i], false);
            run(HalfDown, a.hw, a.hh);
            texState(cmd, a.half[i], a.halfRead[i], true);
            texState(cmd, a.lp[i], a.lpRead[i], false);
            run(LpBox, a.hw, a.hh);
            texState(cmd, a.lp[i], a.lpRead[i], true);
            TS(2);
            // gris, pista del juego, piramide y census del fotograma actual
            lumState(cmd, a, i, false);
            cmd->SetPipelineState(h->pso[Luma0]);
            dispatchLevel(cmd, a, 0, 0, 0);
            uavBarrier(cmd);
            cmd->SetPipelineState(h->pso[Pyr]);
            for (UINT l = 1; l < LEVELS; l++) {
                dispatchLevel(cmd, a, l, 0, 0);
                uavBarrier(cmd);
            }
            cmd->SetPipelineState(h->pso[Census]);
            for (UINT l = 0; l < LEVELS; l++)
                dispatchLevel(cmd, a, l, 0, 0);
            uavBarrier(cmd);
            lumState(cmd, a, i, true);
            lumState(cmd, a, 1 - i, true);
            TS(3);
            if (!k.reset) {
                for (int l = LEVELS - 1; l >= 0; l--) {
                    UINT iters = l >= 2 ? 2 : 1;
                    for (UINT it = 0; it < iters; it++) {
                        UINT radius = (l == int(LEVELS - 1) && it == 0) ? 3 : 1;
                        cmd->SetPipelineState(h->pso[Search]);
                        dispatchLevel(cmd, a, UINT(l), it, radius);
                        uavBarrier(cmd);
                        cmd->SetPipelineState(h->pso[Median]);
                        dispatchLevel(cmd, a, UINT(l), it, radius);
                        uavBarrier(cmd);
                    }
                }
            }
            TS(4);
            if (zpass) {   // decision de perspectiva (no depende del instante)
                run(SelU, a.zw[0], a.zh[0]);
                cmd->SetPipelineState(h->pso[SelBlurH]);   // grupos de 64 en fila
                cmd->Dispatch((a.zw[0] + 63) / 64, a.zh[0], 1);
                uavBarrier(cmd);
                cmd->SetPipelineState(h->pso[SelBlurV]);   // grupos de 64 en columna
                cmd->Dispatch(a.zw[0], (a.zh[0] + 63) / 64, 1);
                uavBarrier(cmd);
            }
            if (!zpass || k.reset) run(ShClear, 1, 1);   // FG17: sin geometria o reset: borra la historia de KABS (shClear con reset)
            if (zpass && !k.reset) {   // Nova15: luz pegada a la pantalla (no depende del instante)
                run(ShClear, 1, 1);
                if (lppSkip) {
                    PassConst c{0, 1, 0, 0};
                    cmd->SetPipelineState(h->pso[ShEvid]);
                    cmd->SetComputeRoot32BitConstants(2, 4, &c, 0);
                    cmd->Dispatch((a.hw + 7) / 8, (a.hh + 7) / 8, 1);
                    uavBarrier(cmd);
                } else run(ShEvid, a.hw, a.hh);
                if (!lppSkip) {   // FG22: solo los lee lppApply (LPP)
                    run(ShQuad, a.qw, a.qh);
                    run(ShBlurH, a.qw, a.qh);
                    run(ShBlurV, a.qw, a.qh);
                    run(ShNear0, a.nw, a.nh);
                    run(ShNear1, a.nw, a.nh);
                    run(ShFill, a.qw, a.qh);
                }
            }
        }
        else { TS(2); TS(3); TS(4); }
        TS(5);
        // multi frame: fases que no son el instante 0.5
        if (!k.reset && count > 1 && phase * 2 != count + 1) {
            cmd->SetPipelineState(h->pso[Transport]);
            dispatchLevel(cmd, a, 0, 0, 0);
            uavBarrier(cmd);
            for (int l = RLEVELS - 1; l >= 0; l--) {
                cmd->SetPipelineState(h->pso[Refine]);
                dispatchLevel(cmd, a, UINT(l), 0, 0, RLEVELS - 1);
                uavBarrier(cmd);
                cmd->SetPipelineState(h->pso[MedianR]);
                dispatchLevel(cmd, a, UINT(l), 0, 0, RLEVELS - 1);
                uavBarrier(cmd);
            }
        }
        TS(6);
        if (zpass) {   // la geometria del juego llevada al instante de esta fase (con perspectiva) y su relleno
            TS(7);   // FG23d (P1): occ fusionado en ClearZ/SplatZ; su coste pasa al tramo splatZ
            cmd->SetPipelineState(h->pso[ClearZ]);
            dispatchZ(cmd, a, 0);
            uavBarrier(cmd);
            cmd->SetPipelineState(h->pso[SplatZ]);
            dispatchZ(cmd, a, 0);
            uavBarrier(cmd);
            if (!soloOn() && (gCorrT || gCorrR) && (featOff2Now() & 1u) == 0) {   // FG28 (CORR): z observada, JFA 256..1, reunion
                cmd->SetPipelineState(h->pso[CorrSeed]);
                dispatchZ(cmd, a, 0);
                uavBarrier(cmd);
                cmd->SetPipelineState(h->pso[CorrJfa]);
                UINT np = 0;
                for (UINT st = 256; st >= 1; st /= 2, np++) {
                    PassConst c{0, np, st, 0};
                    cmd->SetComputeRoot32BitConstants(2, 4, &c, 0);
                    cmd->Dispatch((a.zw[0] + 7) / 8, (a.zh[0] + 7) / 8, 1);
                    uavBarrier(cmd);
                }
                cmd->SetPipelineState(h->pso[CorrGather]);
                PassConst c{0, np, 0, 0};
                cmd->SetComputeRoot32BitConstants(2, 4, &c, 0);
                cmd->Dispatch((a.zw[0] + 7) / 8, (a.zh[0] + 7) / 8, 1);
                uavBarrier(cmd);
            }
            TS(15);
            cmd->SetPipelineState(h->pso[SplatV]);
            dispatchZ(cmd, a, 0);
            uavBarrier(cmd);
            TS(8);
            cmd->SetPipelineState(h->pso[PullDown]);
            for (UINT l = 1; l < ZLEVELS; l++) {
                dispatchZ(cmd, a, l);
                uavBarrier(cmd);
            }
            cmd->SetPipelineState(h->pso[PushUp]);
            for (int l = ZLEVELS - 2; l >= 0; l--) {
                dispatchZ(cmd, a, UINT(l));
                uavBarrier(cmd);
            }
        }
        else { TS(7); TS(15); TS(8); }
        TS(9);
        run(GenVec, a.hw, a.hh);
        TS(10);
        if (zpass) {
            run(Evid, a.ew, a.eh);
            run(AggT, a.ew, a.eh);
            run(SplatT, a.ew, a.eh);
        }
        TS(11);
        run(gDebugProvenance ? DebugComposeA : ComposeA, k.w, k.h);
        TS(12);
        if (zpass) run(gDebugProvenance ? DebugComposeB : ComposeB, k.w, k.h);
        TS(16);   // FG22: composeB sin ShMin
        if (zpass && !k.reset && !lppSkip && k.transfer != 0) run(gDebugProvenance ? DebugShMin : ShMin, k.w, k.h);   // FG16: la sombra nueva solo donde cambia como una sombra entera
        TS(13);
        if (burstNow && bu->pairs > 0) {   // LS24: cada imagen inventada, para comparar con el banco
            Slot s{};
            s.kind = SlotGen; s.pair = bu->pairs - 1; s.phase = phase; s.count = count; s.frame = h->frames;
            s.reset = k.reset; s.clean = useClean;
            burstCopy(*h, cmd, a.output, writeState, 1.f, 1.f, k.w, k.h, s);
            if (gInter && k.flags) {   // FG17Debug2: buffers intermedios de esta pareja (despues de composeB/shMin)
                Tex *it[nInter] = {a.rec[0], a.rec[1], a.rec[2], a.rec[3], a.col[0], a.col[2], a.col[4], a.lz[0], a.lv[0], a.la[0], a.vecH, a.sh[0], a.sh[6], a.trT, a.donR};
                for (UINT j = 0; j < nInter; j++) {
                    auto td = it[j]->GetDesc();
                    s.kind = SlotInter; s.aux = j;
                    burstCopy(*h, cmd, it[j], writeState, float(td.Width) / k.w, float(td.Height) / k.h, k.w, k.h, s);
                }
            }
        }
        // Key 9 saved the uncolored output above. Only the displayed generated frame is recolored.
        if (gDebugProvenance) {
            cmd->SetPipelineState(h->pso[DebugPaint]);
            PassConst dc{gDebugView,0,0,0};
            cmd->SetComputeRoot32BitConstants(2,4,&dc,0);
            cmd->Dispatch((k.w+7)/8,(k.h+7)/8,1);
            uavBarrier(cmd);
        }
        copy(cmd, out, writeState, a.output, writeState);
        if (real && real != color) copy(cmd, real, writeState, color, readState);
        realDone = true;
        if (timed) {
            cmd->EndQuery(h->timerHeap, D3D12_QUERY_TYPE_TIMESTAMP, 14);
            cmd->ResolveQueryData(h->timerHeap, D3D12_QUERY_TYPE_TIMESTAMP, 0, NTS, h->timerReadback, 0);
            h->timerPending = true;
            h->timerSignal = true;
            h->timerPhase = phase;
            h->timerCount = count;
            h->timerFrame = h->frames;
        }
    }
    if (real && real != color && !realDone)
        copy(cmd, real, writeState, color, readState);
    if (own && FAILED(cmd->Close()))
        return h->reject("command list close failed");
    if (enabled) {
        if (!h->valid)
            logmsg("dispatch recorded %ux%u; motion scale UV %g %g", k.w, k.h, k.mx, k.my);
        if (phase == 1) {
            h->groupReset = k.reset;
            h->groupClean = k.cleanCurr;
            h->groupPair = k.cleanPair;
            memcpy(h->groupRect, rect, sizeof(rect));
            if (h->lastReportedCount != count) logmsg("feature=%u mode=%ux (busqueda una vez por pareja)", h->id, count + 1);
            h->lastReportedCount = count;
        }
        if (phase < count) {
            h->phaseBase = base;
            h->groupCount = count;
            h->nextPhase = phase;
            return ok;
        }
        memcpy(h->lastRect, rect, sizeof(rect));
        h->lastMx = k.mx; h->lastMy = k.my; h->lastDw = k.dw; h->lastDh = k.dh; h->lastInv = k.inverted; h->lastParams = true;
        h->index ^= 1;
    }
    h->nextPhase = 0;
    h->lastClean = enabled && useClean;
    h->lastDepth = enabled && h->depthNow;
    h->valid = enabled;
    return ok;
}
API(EvaluateFeature_C)(Cmd *cmd, Feature *h, Params *p, void *cb) {
    return NVSDK_NGX_D3D12_EvaluateFeature(cmd, h, p, cb);
}
