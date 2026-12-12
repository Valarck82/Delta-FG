// Bloque 1: replay de SECUENCIA de FG17 en CPU con el orden exacto de EvaluateFeature (provider.cpp de FG17Debug),
// estado persistente entre parejas como en la GPU (texturas con hueco i/1-i, historia KABS en shL, lvV/lvA, etc.),
// grupos con memoria compartida ejecutados como fibras con barrera real, y cuantizacion de los almacenes tipados:
//   half/lp/lppC: RGBA16F (conversion por almacen tipado), result: R10G10B10A2_UNORM (la salida que se captura).
// Uso: replay <plan.txt> <dir_salida>
// Variables de entorno (todas opcionales; por defecto = modelo base):
//   FG_F16=rtz        f32tof16 hacia cero (por defecto al par)          FG_STORE16=rtz  almacen RGBA16F hacia cero
//   FG_BILIN_BITS=n   pesos bilineales cuantizados a 2^-n               FG_POINT_BITS=n coordenada de punto cuantizada
//   FG_TRANSC=1       log/exp via log2/exp2 en float                    FG_FTZ=1        denormales a cero (MXCSR)
//   FG_HIST=cold|self|L:<valor>   historia KABS para la primera pareja (la de la captura no existe: imagen 397)
//   FG_SPLATV=fwd|rev|shuf:<semilla>   orden de los escritores de splatV (carrera de lvV/lvA)
//   FG_POISON=<pareja>:<lista|all>:<semilla>   rellena texturas persistentes con basura antes de esa pareja
//   FG_DUMP=1         vuelca estados intermedios (shL, votos, carreras) en stats.txt
#include "fg17.cpp"
#include <vector>
#include <string>
#include <cstdio>
#include <functional>
#include <random>
#include <algorithm>
#include <xmmintrin.h>
#include <pmmintrin.h>
Cfg g_cfg;
int g_splatJ = -1;
// ---------------------------------------------------------------- fibras (x86-64 SysV)
extern "C" void fctx_switch(void **save, void *to);
asm(R"(
.text
.globl fctx_switch
.type fctx_switch,@function
fctx_switch:
    pushq %rbp
    pushq %rbx
    pushq %r12
    pushq %r13
    pushq %r14
    pushq %r15
    subq $8, %rsp
    stmxcsr (%rsp)
    fnstcw 4(%rsp)
    movq %rsp, (%rdi)
    movq %rsi, %rsp
    ldmxcsr (%rsp)
    fldcw 4(%rsp)
    addq $8, %rsp
    popq %r15
    popq %r14
    popq %r13
    popq %r12
    popq %rbx
    popq %rbp
    ret
)");
static const size_t STK = 512 * 1024;
static std::vector<std::vector<unsigned char>> g_stacks;
static void *g_schedSp = nullptr;
static std::vector<void *> g_laneSp;
static std::vector<char> g_done;
static int g_cur = -1, g_hitBarrier = 0;
static std::function<void(uint3, uint3, uint3, uint)> g_kern;
static uint3 g_gid, g_tdim;
static long g_divergent = 0;
void fiber_barrier() {
    if (g_cur < 0) { fprintf(stderr, "barrera fuera de fibra\n"); abort(); }
    g_hitBarrier++;
    fctx_switch(&g_laneSp[g_cur], g_schedSp);
}
extern "C" void fiber_entry() {
    int l = g_cur;
    uint3 lid((uint)(l % g_tdim.x), (uint)(l / g_tdim.x), 0u);
    uint3 id(g_gid.x * g_tdim.x + lid.x, g_gid.y * g_tdim.y + lid.y, 0u);
    g_kern(id, g_gid, lid, (uint)l);
    g_done[l] = 1;
    fctx_switch(&g_laneSp[l], g_schedSp);
    abort();
}
static void *initStack(int l) {
    unsigned char *top = g_stacks[l].data() + STK;
    uintptr_t t = (uintptr_t)top & ~uintptr_t(15);
    uint64_t *ret = (uint64_t *)(t - 16);
    *ret = (uint64_t)(uintptr_t)&fiber_entry;
    uint64_t *regs = ret - 6;
    for (int k = 0; k < 6; k++) regs[k] = 0;
    uint32_t *ctl = (uint32_t *)(regs - 1);
    unsigned int mx = _mm_getcsr(); unsigned short cw; asm volatile("fnstcw %0" : "=m"(cw));
    ctl[0] = mx; ctl[1] = cw;
    return (void *)ctl;
}
// grupos con barreras: cada hilo logico es una fibra; ronda a ronda hasta la siguiente barrera
template <class F> void dispatchFib(F fn, uint ngx, uint ngy, uint tx, uint ty) {
    int n = int(tx * ty);
    if ((int)g_stacks.size() < n) { g_stacks.resize(n); for (auto &s : g_stacks) s.resize(STK); }
    g_laneSp.assign(n, nullptr); g_done.assign(n, 0); g_tdim = uint3(tx, ty, 1u);
    g_kern = [&](uint3 id, uint3 gid, uint3 lid, uint lane) {
        if constexpr (std::is_invocable_v<F, uint3, uint3, uint3, uint>) fn(id, gid, lid, lane);
        else if constexpr (std::is_invocable_v<F, uint3, uint3, uint3>) fn(id, gid, lid);
        else if constexpr (std::is_invocable_v<F, uint3, uint>) fn(id, lane);
        else fn(id);
    };
    for (uint gy = 0; gy < ngy; gy++)
        for (uint gx = 0; gx < ngx; gx++) {
            g_gid = uint3(gx, gy, 0u);
            for (int l = 0; l < n; l++) { g_laneSp[l] = initStack(l); g_done[l] = 0; }
            int remaining = n;
            while (remaining) {
                g_hitBarrier = 0; int fin = 0;
                for (int l = 0; l < n; l++) {
                    if (g_done[l]) continue;
                    g_cur = l; fctx_switch(&g_schedSp, g_laneSp[l]);
                    if (g_done[l]) { remaining--; fin++; }
                }
                if (g_hitBarrier && fin) g_divergent++;
            }
            g_cur = -1;
        }
}
// grupos sin barreras: orden de la GPU por defecto (grupo a grupo, hilo a hilo)
static int g_order = 0;   // 0 adelante, 1 al reves, 2 grupos barajados, 3 por instruccion (ola), 4 por instruccion al reves
static unsigned g_seed = 1;
template <class F> void dispatchPlain(F fn, uint w, uint h, uint tx = 8, uint ty = 8, int order = 0) {
    uint ngx = (w + tx - 1) / tx, ngy = (h + ty - 1) / ty;
    std::vector<uint> groups(ngx * ngy);
    for (uint k = 0; k < groups.size(); k++) groups[k] = k;
    if (order == 1) std::reverse(groups.begin(), groups.end());
    if (order == 2) { std::mt19937 r(g_seed); std::shuffle(groups.begin(), groups.end(), r); }
    for (uint g : groups) {
        uint gx = g % ngx, gy = g / ngx;
        for (uint l0 = 0; l0 < tx * ty; l0++) {
            uint l = order == 1 ? tx * ty - 1 - l0 : l0;
            uint3 lid(l % tx, l / tx, 0u), gid(gx, gy, 0u), id(gx * tx + lid.x, gy * ty + lid.y, 0u);
            if constexpr (std::is_invocable_v<F, uint3, uint3, uint3, uint>) fn(id, gid, lid, l);
            else if constexpr (std::is_invocable_v<F, uint3, uint3, uint3>) fn(id, gid, lid);
            else if constexpr (std::is_invocable_v<F, uint3, uint>) fn(id, l);
            else fn(id);
        }
    }
}
// ---------------------------------------------------------------- almacenamiento
template <class T> struct Store {
    std::vector<T> v; int w = 0, h = 0;
    void make(int W, int H) { w = W; h = H; v.assign((size_t)W * H, T()); }
    void rw(RWTexture2D<T> &t) { t.w = w; t.h = h; t.data = v.data(); }
    void ro(Texture2D<T> &t) const { t.w = w; t.h = h; t.data = v.data(); }
};
static int g_store16rtz = 0;
static float q16(float f) {   // almacen tipado RGBA16F: modo propio (FG_STORE16), independiente de f32tof16 (FG_F16)
    int sv = g_cfg.f16rtz; g_cfg.f16rtz = g_store16rtz; float r = quant_f16(f); g_cfg.f16rtz = sv; return r;
}
static void quantF16(Store<float4> &s) { for (auto &p : s.v) { p.x = q16(p.x); p.y = q16(p.y); p.z = q16(p.z); p.w = q16(p.w); } }
static uint unorm(float v, float m) { if (!(v > 0)) return 0; if (v >= 1) return uint(m); return uint(std::nearbyint(v * m)); }
static std::vector<unsigned char> readFile(const std::string &fn, size_t n) {
    std::vector<unsigned char> b(n); FILE *f = fopen(fn.c_str(), "rb");
    if (!f) { fprintf(stderr, "no %s\n", fn.c_str()); exit(1); }
    size_t r = fread(b.data(), 1, n, f); fclose(f);
    if (r != n) { fprintf(stderr, "corto %s\n", fn.c_str()); exit(1); }
    return b;
}
static void decodeColor(const std::string &fn, Store<float4> &s, int W, int H) {
    auto b = readFile(fn, (size_t)W * H * 4); s.make(W, H);
    for (size_t k = 0; k < (size_t)W * H; k++) {
        uint32_t v; memcpy(&v, &b[k * 4], 4);
        s.v[k] = float4(float(v & 1023u) / 1023.f, float((v >> 10) & 1023u) / 1023.f, float((v >> 20) & 1023u) / 1023.f, float(v >> 30) / 3.f);
    }
}
static void decodeMV(const std::string &fn, Store<float2> &s, int W, int H) {
    auto b = readFile(fn, (size_t)W * H * 4); s.make(W, H);
    for (size_t k = 0; k < (size_t)W * H; k++) {
        uint16_t a, c; memcpy(&a, &b[k * 4], 2); memcpy(&c, &b[k * 4 + 2], 2);
        s.v[k] = float2(f16tof32(a), f16tof32(c));
    }
}
static void decodeDepth(const std::string &fn, Store<float> &s, int W, int H) {
    auto b = readFile(fn, (size_t)W * H * 4); s.make(W, H); memcpy(s.v.data(), b.data(), b.size());
}
// ---------------------------------------------------------------- estado persistente (Images del proveedor)
static int Zw = 0, Zh = 0;   // profundidad con tamano propio (FG_ZDIMS=WxH)
static int W, H, Rw, Rh, hw, hh, ew, eh, qw, qh, nw, nh;
static int lw[7], lh[7], zw[8], zh[8];
static Store<float4> sColor[2], sClean[2], sHalf[2], sLp[2], sRes, sLppC;
static Store<float2> sMV[2];
static Store<float> sZ[2], sLum[2][7];
static std::vector<uint64_t> sOwnC, sOwnP, sCovP;   // FG21
static Store<uint> sDonR;
static Store<uint> sCS[2]; static Store<float4> sCZ, sCF;   // FG28 (CORR)
static Store<uint> sCen[2][7], sFA[7], sFB[7], sHint, sFT, sHT, sFR[3], sFRB[3], sLZ[8], sLV[8], sLA[8], sOcc, sSelA, sSelB, sVecH,
    sEv[4], sTrT, sTrC, sTrP, sCol[6], sRec[4], sShK, sQa, sQb, sQc, sQd, sShZ, sShF, sN0, sN1, sShL, sLppD;
static void pc(uint l, uint it, uint r, uint top) { level = l; iter = it; radius = r; lastLevel = top; }
static void allocate() {
    hw = (W + 1) / 2; hh = (H + 1) / 2; ew = (W + 7) / 8; eh = (H + 7) / 8; qw = (hw + 1) / 2; qh = (hh + 1) / 2;
    nw = (W + 31) / 32; nh = (H + 31) / 32;
    { int w = Rw, h = Rh; for (int l = 0; l < 8; l++) { zw[l] = w; zh[l] = h; sLZ[l].make(w, h); sLV[l].make(w, h); sLA[l].make(w, h); w = (w + 1) / 2; h = (h + 1) / 2; } }
    sOcc.make(Rw, Rh); sSelA.make(Rw, Rh); sSelB.make(Rw, Rh);
    for (int s = 0; s < 2; s++) { sHalf[s].make(hw, hh); sLp[s].make(hw, hh); }
    sVecH.make(hw, hh); for (auto &t : sEv) t.make(ew, eh); sTrT.make(ew, eh); sTrC.make(ew, eh); sTrP.make(ew, eh);
    for (auto &t : sCol) t.make(W, H); for (auto &t : sRec) t.make(W, H);
    sShK.make(hw, hh); sQa.make(qw, qh); sQb.make(qw, qh); sQc.make(qw, qh); sQd.make(qw, qh); sShZ.make(qw, qh); sShF.make(qw, qh);
    sN0.make(nw, nh); sN1.make(nw, nh); sShL.make(16, 1); sLppC.make(W, H); sLppD.make(W, H); sRes.make(W, H);
    { int w = (hw + 3) / 4, h = (hh + 3) / 4;
      for (int l = 0; l < 7; l++) { lw[l] = w; lh[l] = h; for (int s = 0; s < 2; s++) { sLum[s][l].make(w, h); sCen[s][l].make(w, h); }
        sFA[l].make(w, h); sFB[l].make(w, h); if (l < 3) { sFR[l].make(w, h); sFRB[l].make(w, h); } w = (w + 1) / 2; h = (h + 1) / 2; }
      sHint.make(lw[0], lh[0]); sFT.make(lw[0], lh[0]); sHT.make(lw[0], lh[0]); }
    sOwnC.assign((size_t)Rw * Rh, 0); sOwnP.assign((size_t)Rw * Rh, 0); sCovP.assign((size_t)Rw * Rh, 0); sDonR.make(W, H);
    sCS[0].make(Rw, Rh); sCS[1].make(Rw, Rh); sCZ.make(Rw, Rh); sCF.make(Rw, Rh);   // FG28 (CORR)
    for (int s = 0; s < 2; s++) { sColor[s].make(W, H); sClean[s].make(W, H); sMV[s].make(Rw, Rh); sZ[s].make(Zw, Zh); }
}
static void bindAll(int i) {   // tabla de descriptores del hueco i (createImages)
    sColor[1 - i].ro(prevColor); sColor[i].ro(currColor); sMV[i].ro(vectors); sClean[1 - i].ro(prevClean); sClean[i].ro(currClean);
    for (int l = 0; l < 7; l++) { sLum[i][l].ro(lumCs[l]); sLum[1 - i][l].ro(lumPs[l]); sLum[i][l].rw(lumC[l]); sCen[i][l].rw(cenC[l]); sCen[1 - i][l].rw(cenP[l]); }
    sZ[1 - i].ro(prevDepth); sZ[i].ro(currDepth); sMV[1 - i].ro(prevVectors);
    sHalf[1 - i].ro(halfP); sHalf[i].ro(halfC); sLp[1 - i].ro(lpP); sLp[i].ro(lpC);
    sRes.rw(result);
    prevColor.kind = currColor.kind = prevClean.kind = currClean.kind = 1;
    vectors.kind = prevVectors.kind = halfP.kind = halfC.kind = lpP.kind = lpC.kind = 2;
    for (int l = 0; l < 7; l++) lumCs[l].kind = lumPs[l].kind = 4;
    prevDepth.kind = currDepth.kind = 4;
    for (int l = 0; l < 7; l++) { sFA[l].rw(flowA[l]); sFB[l].rw(flowB[l]); }
    sHint.rw(hint); sFT.rw(flowT); sHT.rw(hintT); for (int l = 0; l < 3; l++) { sFR[l].rw(flowR[l]); sFRB[l].rw(flowRB[l]); }
    for (int l = 0; l < 8; l++) { sLZ[l].rw(lvZ[l]); sLV[l].rw(lvV[l]); sLA[l].rw(lvA[l]); }
    sOcc.rw(occ); sSelA.rw(selA); sSelB.rw(selB); sVecH.rw(vecH); sHalf[i].rw(halfW); sLp[i].rw(lpW);
    for (int k = 0; k < 4; k++) sEv[k].rw(ev[k]); sTrT.rw(trT); sTrC.rw(trCm); sTrP.rw(trPm);
    for (int k = 0; k < 6; k++) sCol[k].rw(col[k]); for (int k = 0; k < 4; k++) sRec[k].rw(rec[k]);
    sShK.rw(shK); sQa.rw(shQa); sQb.rw(shQb); sQc.rw(shQc); sQd.rw(shQd); sShZ.rw(shZ); sShF.rw(shF); sN0.rw(shN0); sN1.rw(shN1); sShL.rw(shL);
    sLppC.rw(lppC); sLppD.rw(lppD);
    ownC.data = sOwnC.data(); ownC.n = sOwnC.size(); ownP.data = sOwnP.data(); ownP.n = sOwnP.size();
    covP.data = sCovP.data(); covP.n = sCovP.size(); sDonR.rw(donR);
    sCS[0].rw(corrS[0]); sCS[1].rw(corrS[1]); sCZ.rw(corrZ); sCF.rw(corrF);   // FG28 (CORR)
}
// ---------------------------------------------------------------- utilidades de prueba
static void poisonU(Store<uint> &s, std::mt19937 &r) { for (auto &v : s.v) v = r(); }
static void poisonF(Store<float4> &s, std::mt19937 &r) { std::uniform_real_distribution<float> u(0, 1); for (auto &v : s.v) v = float4(u(r), u(r), u(r), u(r)); }
static void poison(const std::string &what, unsigned seed) {
    std::mt19937 r(seed);
    auto has = [&](const char *n) { return what == "all" || ("," + what + ",").find(std::string(",") + n + ",") != std::string::npos; };
    if (has("flow")) { for (auto &t : sFA) poisonU(t, r); for (auto &t : sFB) poisonU(t, r); poisonU(sHint, r); poisonU(sFT, r); poisonU(sHT, r); for (auto &t : sFR) poisonU(t, r); for (auto &t : sFRB) poisonU(t, r); }
    if (has("lvZ")) for (auto &t : sLZ) poisonU(t, r);
    if (has("lvVA")) { for (auto &t : sLV) poisonU(t, r); for (auto &t : sLA) poisonU(t, r); }
    if (has("occsel")) { poisonU(sOcc, r); poisonU(sSelA, r); poisonU(sSelB, r); }
    if (has("vecH")) poisonU(sVecH, r);
    if (has("ev")) { for (auto &t : sEv) poisonU(t, r); poisonU(sTrT, r); poisonU(sTrC, r); poisonU(sTrP, r); }
    if (has("colrec")) { for (auto &t : sCol) poisonU(t, r); for (auto &t : sRec) poisonU(t, r); }
    if (has("sh")) { poisonU(sShK, r); poisonU(sQa, r); poisonU(sQb, r); poisonU(sQc, r); poisonU(sQd, r); poisonU(sShZ, r); poisonU(sShF, r); poisonU(sN0, r); poisonU(sN1, r); }
    if (has("lpp")) { poisonF(sLppC, r); poisonU(sLppD, r); }
    if (has("result")) poisonF(sRes, r);
    if (has("curlum")) { /* el hueco actual se recalcula en la fase 1 */ int dummy = 0; (void)dummy; }
}
// ---------------------------------------------------------------- EvaluateFeature (fase 1, count 1)
struct FrameIn { std::string hud, clean, mv, z; };
static FILE *g_stats = nullptr;
static std::vector<unsigned char> g_contMap;
static std::string g_outDir;
static int g_index = 0;
static bool g_valid = false, g_lastDepth = false, g_lastClean = false;
static uint g_konst[16];
static int g_resetAt = -1;   // FG_RESET_AT: reset del juego (DLSSG.Reset) en esa imagen
static void evaluate(const FrameIn &fin, int fidx, const std::string &histMode, int poisonPair, const std::string &poisonWhat, unsigned poisonSeed) {
    int i = g_index;
    decodeColor(fin.hud, sColor[i], W, H);
    decodeColor(fin.clean, sClean[i], W, H);
    decodeMV(fin.mv, sMV[i], Rw, Rh);
    decodeDepth(fin.z, sZ[i], Zw, Zh);
    bool useClean = true, depthNow = true;
    uint kreset = (g_valid && fidx != g_resetAt) ? 0u : 1u;
    bool depthPair = depthNow && g_lastDepth;
    bool zpass = !kreset && depthPair;
    // constantes (struct Frame; las de la captura salvo reset/cleanPair/flags, que dependen de la historia del replay)
    size = uint2(g_konst[0], g_konst[1]);
    motionToUV = float2(asfloat(g_konst[2]), asfloat(g_konst[3]));
    motionExtent = float2(asfloat(g_konst[4]), asfloat(g_konst[5]));
    depthExtent = float2(asfloat(g_konst[6]), asfloat(g_konst[7]));
    reset = kreset; inverted = g_konst[9]; featOff = (g_konst[10] | (uint)strtoul(getenv("FG_OFF") ? getenv("FG_OFF") : "0", nullptr, 0)) & ~(uint)strtoul(getenv("FG_ON") ? getenv("FG_ON") : "0", nullptr, 0); transfer = g_konst[11];
    cleanPair = (useClean && g_lastClean && g_valid) ? 1u : 0u; flags = (zpass ? 1u : 0u) | ((g_konst[13] & 4094u) & ~(uint)strtoul(getenv("FG_FLAGSCLR") ? getenv("FG_FLAGSCLR") : "0", nullptr, 0)) | (getenv("FG_LUZ24OFF") ? 2u : 0u) | (getenv("FG_HUD24OFF") ? 4u : 0u) | (uint)strtoul(getenv("FG_FLAGSX") ? getenv("FG_FLAGSX") : "0", nullptr, 0); /* FG24-FG26: bits 1-9 de la captura o del entorno */ cleanCurr = useClean ? 1u : 0u; options = g_konst[15];
    {   // FG21: segundo banco (options 16..31) y razon de intervalos (options 0..7) si la captura no la trae
        uint off2 = (uint)strtoul(getenv("FG_OFF2") ? getenv("FG_OFF2") : "0", nullptr, 0), on2 = (uint)strtoul(getenv("FG_ON2") ? getenv("FG_ON2") : "0", nullptr, 0);
        options = (options & 0xffffu) | ((((options >> 16) | off2) & ~on2) << 16);
        if ((options & 0x8000u) == 0 && (options & 255u) == 0) options |= (uint)strtoul(getenv("FG_KCODE") ? getenv("FG_KCODE") : "64", nullptr, 0) & 255u;
    }
    if (fidx > 0 && fidx != g_resetAt && (reset != g_konst[8] || cleanPair != g_konst[12] || flags != g_konst[13] || cleanCurr != g_konst[14]))
        fprintf(stderr, "aviso: constantes del replay distintas de la captura en la imagen %d\n", fidx);
    linearClamp.mode = 1; pointClamp.mode = 0;
    bindAll(i);
    if (fidx == poisonPair) poison(poisonWhat, poisonSeed);
    // historia KABS para la primera pareja con geometria: la de la imagen 397 no existe en la captura
    if (fidx == 1 && histMode.rfind("L:", 0) == 0) {
        float L = strtof(histMode.c_str() + 2, nullptr); uint cnt = 1000000u;
        int v = (int)std::nearbyint(L * 32.f * cnt);
        sShL.v[0] = sShL.v[1] = sShL.v[2] = (uint)v; sShL.v[3] = cnt; sShL.v[12] = 0xDE170002u;
    }
    pc(0, 0, 0, 0);
    dispatchFib(halfDown, (hw + 7) / 8, (hh + 7) / 8, 8, 8); quantF16(sHalf[i]);
    dispatchPlain(lpBox, hw, hh); quantF16(sLp[i]);
    pc(0, 0, 0, 6); dispatchPlain(lumaLevel0, lw[0], lh[0]);
    for (int l = 1; l < 7; l++) { pc(l, 0, 0, 6); dispatchPlain(pyrDown, lw[l], lh[l]); }
    for (int l = 0; l < 7; l++) { pc(l, 0, 0, 6); dispatchPlain(censusPass, lw[l], lh[l]); }
    if (!kreset)
        for (int l = 6; l >= 0; l--) {
            int iters = l >= 2 ? 2 : 1;
            for (int it = 0; it < iters; it++) {
                int r = (l == 6 && it == 0) ? 3 : 1;
                pc(l, it, r, 6); dispatchPlain(search, lw[l], lh[l]);
                pc(l, it, r, 6); dispatchPlain(median, lw[l], lh[l]);
            }
        }
    if (zpass) {
        pc(0, 0, 0, 0); dispatchPlain(selU, zw[0], zh[0]);
        dispatchFib(selBlurH, (zw[0] + 63) / 64, zh[0], 64, 1);
        dispatchFib(selBlurV, zw[0], (zh[0] + 63) / 64, 1, 64);
    }
    pc(0, 0, 0, 0);
    if (fidx == 1 && histMode == "self" && zpass) {   // aproximacion del ejecutor Debug original: historia = esta misma pareja
        dispatchPlain(shClear, 1, 1, 1, 1); dispatchFib(shEvid, (hw + 7) / 8, (hh + 7) / 8, 8, 8);
    }
    if (!zpass || kreset) dispatchPlain(shClear, 1, 1, 1, 1);
    if (zpass && !kreset) {
        dispatchPlain(shClear, 1, 1, 1, 1);
        pc(0, FON(11u) ? 0 : 1, 0, 0);
        dispatchFib(shEvid, (hw + 7) / 8, (hh + 7) / 8, 8, 8);
        pc(0, 0, 0, 0);
        if (FON(11u)) {
        dispatchPlain(shQuad, qw, qh); dispatchPlain(shBlurH, qw, qh); dispatchPlain(shBlurV, qw, qh);
        dispatchPlain(shNear0, nw, nh); dispatchPlain(shNear1, nw, nh); dispatchPlain(shFill, qw, qh);
        }
    }
    uint contested = 0;
    if (zpass) {
        pc(0, 0, 0, 7); dispatchPlain(clearZ, zw[0], zh[0]); dispatchPlain(splatZ, zw[0], zh[0]);
        {   // FG28 (CORR): z observada, JFA (pasos 256..1), reunion; antes de splatV (transportP) y de composeA (relleno)
            pc(0, 0, 0, 0); dispatchPlain(corrSeed, zw[0], zh[0]);
            uint np = 0; for (uint st = 256; st >= 1; st /= 2) { pc(0, np, st, 0); dispatchPlain(corrJfa, zw[0], zh[0]); np++; }
            pc(0, np, 0, 0); dispatchPlain(corrGather, zw[0], zh[0]);
            pc(0, 0, 0, 7);
        }
        if (g_stats) {   // carrera de splatV: celdas cuyo resultado depende del orden de los escritores
            auto V0 = sLV[0].v, A0 = sLA[0].v;
            dispatchPlain(splatV, zw[0], zh[0], 8, 8, 0); auto Vf = sLV[0].v, Af = sLA[0].v;
            sLV[0].v = V0; sLA[0].v = A0;
            dispatchPlain(splatV, zw[0], zh[0], 8, 8, 1);
            g_contMap.assign(Vf.size(), 0);
            for (size_t k = 0; k < Vf.size(); k++) { bool c = (Vf[k] != sLV[0].v[k] || Af[k] != sLA[0].v[k]); contested += c; g_contMap[k] = c; }
            sLV[0].v = V0; sLA[0].v = A0;
        }
        if (g_order >= 3) {   // modelo de ola: cada instruccion de escritura j la ejecutan todos los hilos del grupo (gana el ultimo carril)
            uint ngx = (zw[0] + 7) / 8, ngy = (zh[0] + 7) / 8;
            for (uint g0 = 0; g0 < ngx * ngy; g0++) {
                uint g = g_order == 4 ? ngx * ngy - 1 - g0 : g0, gx = g % ngx, gy = g / ngx;
                for (int j = 0; j < 4; j++) {
                    g_splatJ = j;
                    for (uint l0 = 0; l0 < 64; l0++) { uint l = g_order == 4 ? 63 - l0 : l0; splatV(uint3(gx * 8 + l % 8, gy * 8 + l / 8, 0u)); }
                }
            }
            g_splatJ = -1;
        } else dispatchPlain(splatV, zw[0], zh[0], 8, 8, g_order);
        for (int l = 1; l < 8; l++) { pc(l, 0, 0, 7); dispatchPlain(pullDown, zw[l], zh[l]); }
        for (int l = 6; l >= 0; l--) { pc(l, 0, 0, 7); dispatchPlain(pushUp, zw[l], zh[l]); }
    }
    pc(0, 0, 0, 0);
    dispatchPlain(genVec, hw, hh);
    if (zpass) { dispatchPlain(evid, ew, eh); dispatchFib(aggT, (ew + 7) / 8, (eh + 7) / 8, 8, 8); dispatchPlain(splatT, ew, eh); }
    dispatchFib(composeA, (W + 7) / 8, (H + 7) / 8, 8, 8); quantF16(sLppC);
    if (zpass) dispatchFib(composeB, (W + 7) / 8, (H + 7) / 8, 8, 8);
    if (zpass && !kreset) dispatchPlain(shMin, W, H);
#ifdef MASKS
    {   // mapas de decision (solo lectura del estado tras la pareja; no cambia el calculo)
        std::vector<unsigned char> mk((size_t)W * H, 0);
        for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
            size_t k = (size_t)y * W + x; uint r3 = sRec[3].v[k]; unsigned char b = 0;
            if (r3 & 2u) b |= 1; if (sLppC.v[k].w >= 0) b |= 2;
            if (sLppC.v[k].w >= 0 && sRes.v[k].x == sLppC.v[k].x && sRes.v[k].y == sLppC.v[k].y && sRes.v[k].z == sLppC.v[k].z) b |= 4;
            if (r3 & 1u) b |= 8; if (r3 & 4u) b |= 16;
            int gx = std::min(x * Rw / W, Rw - 1), gy = std::min(y * Rh / H, Rh - 1);
            if (g_contMap.size() && g_contMap[(size_t)gy * Rw + gx]) b |= 32;
            float2 m = sMV[i].v[(size_t)gy * Rw + gx]; if ((m.x * m.x + m.y * m.y) * 4 > 64 * 64) b |= 64;
            if ((sLZ[0].v[(size_t)gy * Rw + gx] & 1u) != 0) b |= 128;   // celda rellena (hueco de la geometria)
            mk[k] = b;
        }
        FILE *f = fopen((g_outDir + "/masks_" + std::to_string(fidx) + ".raw").c_str(), "wb"); fwrite(mk.data(), 1, mk.size(), f); fclose(f);
    }
#endif
    if (g_stats) {
        uint holes0 = 0; for (auto k : sLZ[0].v) holes0 += (k == 0);
        uint nlpp = 0; for (auto &c : sLppC.v) nlpp += (c.w >= 0);
        fprintf(g_stats, "frame %d i=%d reset=%u cleanPair=%u flags=%u hudMatches=%u contestedSplatV=%u lvZ0_vacias=%u lppC=%u shL", fidx, i,
                reset, cleanPair, flags, hudMatches, contested, holes0, nlpp);
        for (int k = 0; k < 16; k++) fprintf(g_stats, " %08x", sShL.v[k]);
        fprintf(g_stats, " L6=%g\n", asfloat(sShL.v[6]));
    }
    if (getenv("FG_DUMP_COL") && zpass) {   // FG24: og, relit, busqueda y registros de composeA de esta pareja
        const char *nm[7] = {"og", "relit", "o15", "rec0", "rec1", "rec2", "rec3"};
        const std::vector<uint32_t> *src[7] = {&sCol[0].v, &sCol[2].v, &sCol[4].v, &sRec[0].v, &sRec[1].v, &sRec[2].v, &sRec[3].v};
        for (int k = 0; k < 7; k++) { FILE *f = fopen((g_outDir + "/" + nm[k] + "_" + std::to_string(fidx) + ".raw").c_str(), "wb"); fwrite(src[k]->data(), 4, src[k]->size(), f); fclose(f); }
    }
    if (getenv("FG_DUMP_OWN") && zpass) {   // FG26: propietarios de P en t y cobertura de P por C (rejilla del render)
        FILE *f = fopen((g_outDir + "/ownP_" + std::to_string(fidx) + ".raw").c_str(), "wb"); fwrite(sOwnP.data(), 8, sOwnP.size(), f); fclose(f);
        f = fopen((g_outDir + "/covP_" + std::to_string(fidx) + ".raw").c_str(), "wb"); fwrite(sCovP.data(), 8, sCovP.size(), f); fclose(f);
        f = fopen((g_outDir + "/ownC_" + std::to_string(fidx) + ".raw").c_str(), "wb"); fwrite(sOwnC.data(), 8, sOwnC.size(), f); fclose(f);
    }
    if (getenv("FG_DUMP_LV") && zpass) {   // FG27: ocupacion de P y clave/vector/A del splat de C (rejilla del render)
        auto dmp = [&](const char *n, Store<uint> &st) { FILE *f = fopen((g_outDir + "/" + n + "_" + std::to_string(fidx) + ".raw").c_str(), "wb"); fwrite(st.v.data(), 4, st.v.size(), f); fclose(f); };
        dmp("occ", sOcc); dmp("lvZ", sLZ[0]); dmp("lvV", sLV[0]); dmp("lvA", sLA[0]);
    }
    if (getenv("FG_DUMP_CORR") && zpass) {   // FG28: campo final (re, im, valido, distancia)
        FILE *f = fopen((g_outDir + "/corrF_" + std::to_string(fidx) + ".raw").c_str(), "wb"); fwrite(sCF.v.data(), 16, sCF.v.size(), f); fclose(f);
    }
    if (getenv("FG_DUMP_DON") && zpass) {   // FG21: registro de donante de esta pareja (clase, veto, D)
        FILE *f = fopen((g_outDir + "/don_" + std::to_string(fidx) + ".raw").c_str(), "wb"); fwrite(sDonR.v.data(), 4, sDonR.v.size(), f); fclose(f);
    }
    g_lastClean = useClean; g_lastDepth = depthNow; g_valid = true;
    g_index ^= 1;
}
static void writeOut(const std::string &fn) {
    std::vector<uint32_t> o(sRes.v.size());
    for (size_t k = 0; k < o.size(); k++) {
        const float4 &c = sRes.v[k];
        o[k] = unorm(c.x, 1023) | (unorm(c.y, 1023) << 10) | (unorm(c.z, 1023) << 20) | (unorm(c.w, 3) << 30);
    }
    FILE *f = fopen(fn.c_str(), "wb"); fwrite(o.data(), 4, o.size(), f); fclose(f);
}
int main(int argc, char **argv) {
    if (argc < 3) { fprintf(stderr, "uso: replay plan.txt dir\n"); return 1; }
    auto env = [](const char *n, const char *d) { const char *v = getenv(n); return std::string(v ? v : d); };
    g_cfg.f16rtz = env("FG_F16", "rne") == "rtz";
    g_store16rtz = env("FG_STORE16", "rne") == "rtz";
    g_cfg.bilinBits = atoi(env("FG_BILIN_BITS", "0").c_str());
    g_cfg.pointBits = atoi(env("FG_POINT_BITS", "0").c_str());
    g_cfg.bilinTrunc = env("FG_BILIN_MODE", "round") == "trunc";
    g_cfg.bilinKinds = atoi(env("FG_BILIN_KINDS", "7").c_str());
    g_cfg.filtRound = atoi(env("FG_FILT_ROUND", "0").c_str());   // resultado del filtrado redondeado a fp16 (mascara de formatos)
    g_cfg.filtRtz = env("FG_FILT_MODE", "rne") == "rtz";
    g_cfg.transc = atoi(env("FG_TRANSC", "0").c_str());
    if (atoi(env("FG_FTZ", "0").c_str())) _mm_setcsr(_mm_getcsr() | 0x8040);
    g_resetAt = atoi(env("FG_RESET_AT", "-1").c_str());
    std::string hist = env("FG_HIST", "cold"), sv = env("FG_SPLATV", "fwd");
    if (sv == "rev") g_order = 1; else if (sv == "wave") g_order = 3; else if (sv == "wave_rev") g_order = 4; else if (sv.rfind("shuf:", 0) == 0) { g_order = 2; g_seed = atoi(sv.c_str() + 5); }
    std::string pz = env("FG_POISON", ""); int poisonPair = -1; std::string poisonWhat; unsigned poisonSeed = 1;
    if (!pz.empty()) { size_t a = pz.find(':'), b = pz.find(':', a + 1); poisonPair = atoi(pz.substr(0, a).c_str()); poisonWhat = pz.substr(a + 1, b - a - 1); poisonSeed = atoi(pz.substr(b + 1).c_str()); }
    std::string out = argv[2]; g_outDir = out;
    if (env("FG_DUMP", "0") != "0") g_stats = fopen((out + "/stats.txt").c_str(), "w");
    FILE *p = fopen(argv[1], "r"); if (!p) return 1;
    int nf; char buf[4][1024];
    if (fscanf(p, "%d %d %d %d", &W, &H, &Rw, &Rh) != 4) return 1;
    for (int k = 0; k < 16; k++) if (fscanf(p, "%x", &g_konst[k]) != 1) return 1;
    if (fscanf(p, "%d", &nf) != 1) return 1;
    { std::string zd = env("FG_ZDIMS", ""); if (zd.empty()) { Zw = Rw; Zh = Rh; } else sscanf(zd.c_str(), "%dx%d", &Zw, &Zh); }
    std::vector<FrameIn> frames(nf);
    for (int f = 0; f < nf; f++) { if (fscanf(p, "%1023s %1023s %1023s %1023s", buf[0], buf[1], buf[2], buf[3]) != 4) return 1; frames[f] = {buf[0], buf[1], buf[2], buf[3]}; }
    fclose(p);
    allocate();
    for (int f = 0; f < nf; f++) {
        evaluate(frames[f], f, hist, poisonPair, poisonWhat, poisonSeed);
        if (f > 0) writeOut(out + "/out_" + std::to_string(f) + ".raw");
        fprintf(stderr, "imagen %d hecha\n", f);
    }
    if (g_stats) { fprintf(g_stats, "barreras_divergentes %ld\n", g_divergent); fclose(g_stats); }
    return 0;
}
