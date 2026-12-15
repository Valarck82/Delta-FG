// DeltaFG30: base FG11 experimental, con continuidad del fondo en los huecos de oclusión.
// Cada pixel del fotograma inventado tiene dos fuentes de verdad distintas:
//  - la geometria del juego (profundidad + movimiento, llevados al instante t con perspectiva): QUE superficie va en cada
//    sitio y donde estaba en P y en C. Da la textura correcta (rayas, rejillas, petalos, edificios, cabezas).
//  - la busqueda en la imagen (como Lossless, a media resolucion): como se mueve lo que se VE (sombras, reflejos, ruedas).
// La busqueda solo manda donde lo que mueve NO va pegado a la superficie. Eso se decide por ZONAS (lo que la busqueda
// mueve junto): en cada lectura de la busqueda se comparan dos hipotesis (de donde viene en P lo que se ve en C: la del
// juego o la de la busqueda); solo cuentan los sitios donde las dos predicen cosas distintas. Las pruebas se suman en la
// zona del mismo vector (a 1/8). Zona no pegada: la luz es la de la busqueda sobre la textura de la geometria.
//
// Una vez por pareja de imagenes reales (fase 1):
//   prepareFrame   votos de HUD, menú y corte compartidos por todos los pases
//   halfDown    imagen actual a media resolucion (media 2x2)
//   lpBox       paso bajo (caja 5x5 a media resolucion): la "luz" en grande
//   lumaLevel0  gris a 1/4 de la media resolucion + pista del juego;  pyrDown, censusPass, search, median: busqueda
//   selU, selBlurH, selBlurV   donde la perspectiva explica mejor el pasado que la recta en pantalla (por zonas)
// Por cada fotograma inventado:
//   transport, refine, medianR   (multi frame) campo de la busqueda para el instante t
//   clearZ, splatZ   ocupación de P y profundidad intermedia con el mismo cálculo de superficie
//   splatV, pullDown, pushUp   movimiento y relleno en el instante t
//   genVec      vector de la busqueda por pixel (media resolucion)
//   evid, aggT, splatT   pruebas de "pegado", confianza por zonas, confianza en las imagenes fuente
//   composeA, composeB   pintado final
// La decisión de HUD es uniforme por fotograma. Elegir el descriptor antes de
// muestrear permite una sola lectura por punto, también en las ventanas 3×3.
Texture2D<float4> images[4] : register(t0);
#define prevColor images[0]
#define currColor images[1]
#define prevClean images[2]
#define currClean images[3]
Texture2D<float2> vectors   : register(t4);
Texture2D<float>  lumCs[7]  : register(t5);
Texture2D<float>  lumPs[7]  : register(t12);
Texture2D<float>  prevDepth : register(t19);
Texture2D<float>  currDepth : register(t20);
Texture2D<float2> prevVectors : register(t21);
Texture2D<float4> halfP     : register(t22);   // media resolucion de la anterior
Texture2D<float4> halfC     : register(t23);   // media resolucion de la actual
Texture2D<float4> lpP       : register(t24);   // paso bajo de la anterior (media resolucion)
Texture2D<float4> lpC       : register(t25);   // paso bajo de la actual
RWTexture2D<float4> result  : register(u0);
RWTexture2D<float> lumC[7]  : register(u0, space1);
RWTexture2D<uint>  cenC[7]  : register(u7, space1);
RWTexture2D<uint>  cenP[7]  : register(u14, space1);
RWTexture2D<uint>  flowA[7] : register(u21, space1);
RWTexture2D<uint>  flowB[7] : register(u28, space1);
RWTexture2D<uint>  hint     : register(u35, space1);
RWTexture2D<uint>  flowT    : register(u36, space1);
RWTexture2D<uint>  hintT    : register(u37, space1);
RWTexture2D<uint>  flowR[3] : register(u38, space1);
RWTexture2D<uint>  flowRB[3]: register(u41, space1);
RWTexture2D<uint>  lvZ[8]   : register(u44, space1);   // clave de profundidad (asuint(cercania+1), bit 0 = relleno)
RWTexture2D<uint>  lvV[8]   : register(u52, space1);   // movimiento (px de pantalla, dos half)
RWTexture2D<uint>  lvA[8]   : register(u60, space1);   // alfa de perspectiva (asuint)
RWTexture2D<uint>  occ      : register(u68, space1);   // ocupacion de P (rejilla del render)
RWTexture2D<uint>  selA     : register(u69, space1);   // decision de perspectiva (rejilla), asuint
RWTexture2D<uint>  selB     : register(u70, space1);
RWTexture2D<uint>  vecH     : register(u71, space1);   // vector de la busqueda (media resolucion, px de pantalla)
RWTexture2D<float4> halfW   : register(u72, space1);   // escritura de halfC
RWTexture2D<float4> lpW     : register(u73, space1);   // escritura de lpC
RWTexture2D<uint>  ev[4]    : register(u74, space1);   // 1/8: pruebas sueltas, pruebas pegadas, vector medio x, y
RWTexture2D<uint>  trT      : register(u78, space1);   // 1/8: confianza de la zona (asuint)
RWTexture2D<uint>  trCm     : register(u79, space1);   // 1/8: confianza llevada a C (0..65535)
RWTexture2D<uint>  trPm     : register(u80, space1);   // 1/8: confianza llevada a P
RWTexture2D<uint>  col[6]   : register(u81, space1);   // geometria, re-iluminada, busqueda (4 half cada una)
RWTexture2D<uint>  rec[4]   : register(u87, space1);   // registros por pixel para los pases B
RWTexture2D<uint> frameDecision : register(u91, space1);   // votos de esta pareja
SamplerState linearClamp : register(s0);
SamplerState pointClamp  : register(s1);
cbuffer Parameters : register(b0) {
    uint2 size;
    float2 motionToUV;
    float2 motionExtent;
    float2 depthExtent;
    uint reset;
    uint inverted;
    float nearOverFar;
    uint transfer;
    uint cleanPair;
    uint flags;      // bits 0..2: profundidad, silueta y diagnóstico. Bits 8..15: vista de diagnóstico.
    uint cleanCurr;
    uint options;    // bits 8..10 fase, 12..14 numero de fotogramas inventados
};
cbuffer Pass : register(b1) {
    uint level;
    uint iter;
    uint radius;
    uint lastLevel;
};
#define LEVELS 7
#define FG30_FRAME_VOTE 1
#define FG30_SHARED_OCC 1
#define CENSUS_EPS 0.004
#define BETA 2.0
#ifndef SOLO_IMAGEN
#define SOLO_IMAGEN 0
#endif
#define TIE_HINT 0.04

float peak(float3 v) { return max(v.x, max(v.y, v.z)); }
float ramp(float x, float a, float b) { return saturate((x - a) / (b - a)); }
float phaseTime() {
    uint count = (options >> 12) & 7u;
    return count <= 1u ? .5f : float((options >> 8) & 7u) / float(count + 1u);
}
bool midPhase() { return abs(phaseTime() - .5f) < 1e-4; }
uint packFlow(float2 v) { return f32tof16(v.x) | (f32tof16(v.y) << 16); }
float2 unpackFlow(uint u) { return float2(f16tof32(u), f16tof32(u >> 16)); }
uint2 dimsOf(RWTexture2D<uint> t) { uint w, h; t.GetDimensions(w, h); return uint2(w, h); }
uint2 hsize() { uint w, h; halfC.GetDimensions(w, h); return uint2(w, h); }
float2 hscale() { return float2(size) / float2(hsize()); }   // px de pantalla por px de media resolucion
float2 qmotion(float2 p) {   // vector del juego en px de pantalla: el punto p del actual estaba en p + qmotion en el anterior
    return vectors.SampleLevel(pointClamp, p / float2(size) * motionExtent, 0) * motionToUV * float2(size);
}
float2 qmotionH(float2 ph) { return qmotion(ph * hscale()) / hscale(); }   // lo mismo en px de media resolucion
float2 flowBilinear(RWTexture2D<uint> t, float2 p, uint2 d) {   // p en indices de pixel
    float2 f = p - floor(p);
    int2 i = int2(floor(p));
    int2 last = int2(d) - 1;
    int2 i0 = clamp(i, int2(0, 0), last), i1 = clamp(i + 1, int2(0, 0), last);
    float2 a = unpackFlow(t[uint2(i0.x, i0.y)]), b = unpackFlow(t[uint2(i1.x, i0.y)]);
    float2 c = unpackFlow(t[uint2(i0.x, i1.y)]), e = unpackFlow(t[uint2(i1.x, i1.y)]);
    return lerp(lerp(a, b, f.x), lerp(c, e, f.x), f.y);
}
float floatBilinear(RWTexture2D<uint> t, float2 p, float scale) {   // textura de uint con valores asuint (scale 0) o 0..65535
    uint2 d = dimsOf(t);
    float2 f = p - floor(p);
    int2 i = int2(floor(p));
    int2 last = int2(d) - 1;
    int2 i0 = clamp(i, int2(0, 0), last), i1 = clamp(i + 1, int2(0, 0), last);
    uint ua = t[uint2(i0.x, i0.y)], ub = t[uint2(i1.x, i0.y)], uc = t[uint2(i0.x, i1.y)], ue = t[uint2(i1.x, i1.y)];
    float a = scale > 0 ? float(ua) * scale : asfloat(ua), b = scale > 0 ? float(ub) * scale : asfloat(ub);
    float c = scale > 0 ? float(uc) * scale : asfloat(uc), e = scale > 0 ? float(ue) * scale : asfloat(ue);
    return lerp(lerp(a, b, f.x), lerp(c, e, f.x), f.y);
}

// ===============================================================================================================
// Media resolucion y paso bajo (una vez por pareja)
[numthreads(8, 8, 1)]
void halfDown(uint3 id : SV_DispatchThreadID, uint lane : SV_GroupIndex) {
    uint2 hs = hsize();
    if (any(id.xy >= hs)) return;
    // FG13: si el HUD tapa la escena, la búsqueda debe seguir lo que se ve.
    bool clean = ((frameDecision[uint2(0, 0)] >> 8) & 255u) >= 6;
    float4 acc = float4(0, 0, 0, 0);
    [unroll] for (uint j = 0; j < 4; j++) {
        int2 q = min(int2(id.xy * 2 + uint2(j & 1u, j >> 1)), int2(size) - 1);
        acc += images[clean ? 3u : 1u].Load(int3(q, 0));
    }
    halfW[id.xy] = acc * .25;
}
[numthreads(8, 8, 1)]
void lpBox(uint3 id : SV_DispatchThreadID) {
    uint2 hs = hsize();
    if (any(id.xy >= hs)) return;
    float4 acc = float4(0, 0, 0, 0);
    [unroll] for (int dy = -2; dy <= 2; dy++)
        [unroll] for (int dx = -2; dx <= 2; dx++)
            acc += halfC.Load(int3(clamp(int2(id.xy) + int2(dx, dy), int2(0, 0), int2(hs) - 1), 0));
    lpW[id.xy] = acc * (1.0 / 25.0);
}

// ===============================================================================================================
// Busqueda en la imagen (la de DeltaLS15/LS24, ahora sobre la media resolucion)
[numthreads(8, 8, 1)]
void lumaLevel0(uint3 id : SV_DispatchThreadID) {
    uint2 d = dimsOf(cenC[0]);
    if (any(id.xy >= d)) return;
    uint2 hs = hsize();
    float acc = 0;
    [unroll] for (uint y = 0; y < 4; y++)
        [unroll] for (uint x = 0; x < 4; x++) {
            int3 at = int3(min(id.xy * 4 + uint2(x, y), hs - 1), 0);
            float3 c = halfC.Load(at).rgb;
            float l = dot(max(c, float3(0, 0, 0)), float3(.2126, .7152, .0722));
            acc += transfer == 0 ? l / (1 + l) : l;
        }
    lumC[0][id.xy] = acc / 16;
#if !SOLO_IMAGEN
    float2 xm = (float2(id.xy) + .5) * 4;
    float2 xc = xm;
    [unroll] for (uint k = 0; k < 3; k++) xc = xm - .5 * qmotionH(xc);
    hint[id.xy] = packFlow(qmotionH(xc) / 8);
#endif
}
[numthreads(8, 8, 1)]
void pyrDown(uint3 id : SV_DispatchThreadID) {
    uint w, h; lumC[level].GetDimensions(w, h);
    if (any(id.xy >= uint2(w, h))) return;
    uint pw, ph; lumC[level - 1].GetDimensions(pw, ph);
    uint2 a = min(id.xy * 2, uint2(pw, ph) - 1), b = min(id.xy * 2 + 1, uint2(pw, ph) - 1);
    lumC[level][id.xy] = .25 * (lumC[level - 1][a] + lumC[level - 1][uint2(b.x, a.y)] +
                                lumC[level - 1][uint2(a.x, b.y)] + lumC[level - 1][b]);
}
[numthreads(8, 8, 1)]
void censusPass(uint3 id : SV_DispatchThreadID) {
    uint w, h; lumC[level].GetDimensions(w, h);
    if (any(id.xy >= uint2(w, h))) return;
    float c = lumC[level][id.xy] + CENSUS_EPS;
    uint code = 0, bit = 0;
    [unroll] for (int dy = -2; dy <= 2; dy++)
        [unroll] for (int dx = -2; dx <= 2; dx++) {
            if (dx == 0 && dy == 0) continue;
            int2 q = clamp(int2(id.xy) + int2(dx, dy), int2(0, 0), int2(w, h) - 1);
            code |= (lumC[level][uint2(q)] > c ? 1u : 0u) << bit;
            bit++;
        }
    cenC[level][id.xy] = code;
}
float2 baseAt(int2 p, uint2 d) {
    p = clamp(p, int2(0, 0), int2(d) - 1);
    if (iter > 0) return unpackFlow(flowA[level][uint2(p)]);
    if (level == lastLevel) return float2(0, 0);
    uint2 pd = dimsOf(flowA[level + 1]);
    return 2 * flowBilinear(flowA[level + 1], (float2(p) + .5) * .5 - .5, pd);
}
float cost(float2 x, float2 u, uint2 d) {
    float2 inv = 1.0 / float2(d);
    int2 last = int2(d) - 1;
    float total = 0;
    [unroll] for (int ty = -2; ty <= 2; ty += 2)
        [unroll] for (int tx = -2; tx <= 2; tx += 2) {
            float2 a = x + float2(tx, ty) + u, b = x + float2(tx, ty) - u;
            uint ca = cenP[level][uint2(clamp(int2(floor(a + .5)), int2(0, 0), last))];
            uint cb = cenC[level][uint2(clamp(int2(floor(b + .5)), int2(0, 0), last))];
            float la = lumPs[level].SampleLevel(linearClamp, (a + .5) * inv, 0);
            float lb = lumCs[level].SampleLevel(linearClamp, (b + .5) * inv, 0);
            total += float(countbits(ca ^ cb)) * (1.0 / 24.0) + BETA * abs(la - lb);
        }
    return total * (1.0 / 9.0);
}
[numthreads(8, 8, 1)]
void search(uint3 id : SV_DispatchThreadID) {
    uint2 d = dimsOf(cenC[level]);
    if (any(id.xy >= d)) return;
    float2 x = float2(id.xy);
    float2 base = baseAt(int2(id.xy), d);
    float2 bestU = base;
    float best = cost(x, base, d);
    int r = int(radius);
    for (int dy = -r; dy <= r; dy++)
        for (int dx = -r; dx <= r; dx++) {
            if (dx == 0 && dy == 0) continue;
            float2 u = base + float2(dx, dy);
            float c = cost(x, u, d);
            if (c < best - 1e-4) { best = c; bestU = u; }
        }
    const int2 nb[4] = {int2(3, 0), int2(-3, 0), int2(0, 3), int2(0, -3)};
    [unroll] for (uint k = 0; k < 4; k++) {
        float2 u = baseAt(int2(id.xy) + nb[k], d);
        float c = cost(x, u, d);
        if (c < best - 1e-4) { best = c; bestU = u; }
    }
#if !SOLO_IMAGEN
    uint2 h0 = dimsOf(hint);
    uint2 at = min(uint2((x + .5) * float(1u << level)), h0 - 1);
    float2 hu = unpackFlow(hint[at]) / float(1u << level);
    float ch = cost(x, hu, d);
    if (ch <= best + TIE_HINT) { best = min(best, ch); bestU = hu; }
#endif
    flowB[level][id.xy] = packFlow(bestU);
}
float med3(float a, float b, float c) { return max(min(a, b), min(max(a, b), c)); }
float med9(float v[9]) {
    float a = med3(v[0], v[1], v[2]), b = med3(v[3], v[4], v[5]), c = med3(v[6], v[7], v[8]);
    float lo = max(max(min(v[0], min(v[1], v[2])), min(v[3], min(v[4], v[5]))), min(v[6], min(v[7], v[8])));
    float hi = min(min(max(v[0], max(v[1], v[2])), max(v[3], max(v[4], v[5]))), max(v[6], max(v[7], v[8])));
    return med3(lo, med3(a, b, c), hi);
}
[numthreads(8, 8, 1)]
void median(uint3 id : SV_DispatchThreadID) {
    uint2 d = dimsOf(flowB[level]);
    if (any(id.xy >= d)) return;
    float vx[9], vy[9];
    uint n = 0;
    [unroll] for (int dy = -1; dy <= 1; dy++)
        [unroll] for (int dx = -1; dx <= 1; dx++) {
            int2 q = clamp(int2(id.xy) + int2(dx, dy), int2(0, 0), int2(d) - 1);
            float2 v = unpackFlow(flowB[level][uint2(q)]);
            vx[n] = v.x; vy[n] = v.y; n++;
        }
    flowA[level][id.xy] = packFlow(float2(med9(vx), med9(vy)));
}
// multi frame: el campo del instante 0.5 llevado al instante t y afinado en los niveles 2, 1 y 0
[numthreads(8, 8, 1)]
void transport(uint3 id : SV_DispatchThreadID) {
    uint2 d = dimsOf(flowA[0]);
    if (any(id.xy >= d)) return;
    float t = phaseTime();
    float2 x = float2(id.xy);
    float2 v = 2 * unpackFlow(flowA[0][id.xy]);
    [unroll] for (uint k = 0; k < 2; k++) v = 2 * flowBilinear(flowA[0], x + (t - .5f) * v, d);
    flowT[id.xy] = packFlow(v);
#if !SOLO_IMAGEN
    float2 xm = (x + .5) * 4;
    float2 xc = xm;
    [unroll] for (uint j = 0; j < 3; j++) xc = xm - (1 - t) * qmotionH(xc);
    hintT[id.xy] = packFlow(qmotionH(xc) / 4);
#endif
}
float costT(float2 x, float2 v, uint2 d, float t) {
    float2 inv = 1.0 / float2(d);
    int2 last = int2(d) - 1;
    float total = 0;
    [unroll] for (int ty = -2; ty <= 2; ty += 2)
        [unroll] for (int tx = -2; tx <= 2; tx += 2) {
            float2 a = x + float2(tx, ty) + t * v, b = x + float2(tx, ty) - (1 - t) * v;
            uint ca = cenP[level][uint2(clamp(int2(floor(a + .5)), int2(0, 0), last))];
            uint cb = cenC[level][uint2(clamp(int2(floor(b + .5)), int2(0, 0), last))];
            float la = lumPs[level].SampleLevel(linearClamp, (a + .5) * inv, 0);
            float lb = lumCs[level].SampleLevel(linearClamp, (b + .5) * inv, 0);
            total += float(countbits(ca ^ cb)) * (1.0 / 24.0) + BETA * abs(la - lb);
        }
    return total * (1.0 / 9.0);
}
float2 baseR(int2 p, uint2 d) {
    p = clamp(p, int2(0, 0), int2(d) - 1);
    if (level == lastLevel) {
        uint2 d0 = dimsOf(flowT);
        return flowBilinear(flowT, (float2(p) + .5) * float(1u << level) - .5, d0) / float(1u << level);
    }
    uint2 pd = dimsOf(flowR[level + 1]);
    return 2 * flowBilinear(flowR[level + 1], (float2(p) + .5) * .5 - .5, pd);
}
[numthreads(8, 8, 1)]
void refine(uint3 id : SV_DispatchThreadID) {
    uint2 d = dimsOf(cenC[level]);
    if (any(id.xy >= d)) return;
    float t = phaseTime();
    float2 x = float2(id.xy);
    float2 base = baseR(int2(id.xy), d);
    float2 bestV = base;
    float best = costT(x, base, d, t);
    [unroll] for (int dy = -1; dy <= 1; dy++)
        [unroll] for (int dx = -1; dx <= 1; dx++) {
            if (dx == 0 && dy == 0) continue;
            float2 v = base + float2(dx, dy);
            float c = costT(x, v, d, t);
            if (c < best - 1e-4) { best = c; bestV = v; }
        }
    const int2 nb[4] = {int2(3, 0), int2(-3, 0), int2(0, 3), int2(0, -3)};
    [unroll] for (uint k = 0; k < 4; k++) {
        float2 v = baseR(int2(id.xy) + nb[k], d);
        float c = costT(x, v, d, t);
        if (c < best - 1e-4) { best = c; bestV = v; }
    }
#if !SOLO_IMAGEN
    uint2 h0 = dimsOf(hintT);
    uint2 at = min(uint2((x + .5) * float(1u << level)), h0 - 1);
    float2 hv = unpackFlow(hintT[at]) / float(1u << level);
    float ch = costT(x, hv, d, t);
    if (ch <= best + TIE_HINT) bestV = hv;
#endif
    flowRB[level][id.xy] = packFlow(bestV);
}
[numthreads(8, 8, 1)]
void medianR(uint3 id : SV_DispatchThreadID) {
    uint2 d = dimsOf(flowRB[level]);
    if (any(id.xy >= d)) return;
    float vx[9], vy[9];
    uint n = 0;
    [unroll] for (int dy = -1; dy <= 1; dy++)
        [unroll] for (int dx = -1; dx <= 1; dx++) {
            int2 q = clamp(int2(id.xy) + int2(dx, dy), int2(0, 0), int2(d) - 1);
            float2 v = unpackFlow(flowRB[level][uint2(q)]);
            vx[n] = v.x; vy[n] = v.y; n++;
        }
    flowR[level][id.xy] = packFlow(float2(med9(vx), med9(vy)));
}
// vector completo (px de media resolucion) para el instante de esta fase
float2 fieldH(float2 p) {
    if (midPhase()) return 8 * flowBilinear(flowA[0], p * .25 - .5, dimsOf(flowA[0]));
    return 4 * flowBilinear(flowR[0], p * .25 - .5, dimsOf(flowR[0]));
}
float2 texelH(int2 q) {
    if (midPhase()) {
        uint2 d = dimsOf(flowA[0]);
        return 8 * unpackFlow(flowA[0][uint2(clamp(q, int2(0, 0), int2(d) - 1))]);
    }
    uint2 d = dimsOf(flowR[0]);
    return 4 * unpackFlow(flowR[0][uint2(clamp(q, int2(0, 0), int2(d) - 1))]);
}
float4 sampleHP(float2 p) { return halfP.SampleLevel(linearClamp, p / float2(hsize()), 0); }
float4 sampleHC(float2 p) { return halfC.SampleLevel(linearClamp, p / float2(hsize()), 0); }
float windowCostH(float2 x, float2 v, float t) {
    float total = 0;
    [unroll] for (int dy = -1; dy <= 1; dy++)
        [unroll] for (int dx = -1; dx <= 1; dx++) {
            float2 q = x + float2(dx, dy);
            total += peak(abs(sampleHP(q + t * v).rgb - sampleHC(q - (1 - t) * v).rgb));
        }
    return total * (1.0 / 9.0);
}
#define THIN_START 0.05
// LS24 generate (eleccion del vector por pixel + pase fino), a media resolucion; solo el vector
[numthreads(8, 8, 1)]
void genVec(uint3 id : SV_DispatchThreadID) {
    uint2 hs = hsize();
    if (any(id.xy >= hs)) return;
    if (reset) { vecH[id.xy] = 0; return; }
    float t = phaseTime();
    float2 x = float2(id.xy) + .5;
    int2 q0 = int2(floor(x * .25 - .5));
    float2 cand[5] = {fieldH(x), texelH(q0), texelH(q0 + int2(1, 0)), texelH(q0 + int2(0, 1)), texelH(q0 + int2(1, 1))};
    float bestErr = 1e9;
    bool bpin = true, bcin = true;
    uint bestN = 0;
    [unroll] for (uint n = 0; n < 5; n++) {
        float2 pu = (x + t * cand[n]) / float2(hs), cu = (x - (1 - t) * cand[n]) / float2(hs);
        bool pin = all(pu >= 0) && all(pu <= 1), cin = all(cu >= 0) && all(cu <= 1);
        float3 p = halfP.SampleLevel(linearClamp, pu, 0).rgb;
        float3 c = halfC.SampleLevel(linearClamp, cu, 0).rgb;
        float err = (pin && cin) ? peak(abs(p - c)) : .5;
        if (n == 0 || err < bestErr - .01) { bestErr = err; bpin = pin; bcin = cin; bestN = n; }
    }
    float2 finalV = cand[bestN];
    if (bestErr > THIN_START && bpin && bcin) {
        float2 bv = cand[bestN];
        float bestWin = windowCostH(x, bv, t);
        float2 fv = bv;
        const float2 offs[12] = {float2(1, 0), float2(-1, 0), float2(0, 1), float2(0, -1), float2(2, 0), float2(-2, 0),
                                 float2(0, 2), float2(0, -2), float2(4, 0), float2(-4, 0), float2(0, 4), float2(0, -4)};
        float c1 = 1e9, c2 = 1e9;
        uint o1 = 0, o2 = 0;
        [unroll] for (uint o = 0; o < 12; o++) {
            float2 v = bv + offs[o];
            float e = peak(abs(sampleHP(x + t * v).rgb - sampleHC(x - (1 - t) * v).rgb));
            if (e < c1) { c2 = c1; o2 = o1; c1 = e; o1 = o; }
            else if (e < c2) { c2 = e; o2 = o; }
        }
        float w1 = windowCostH(x, bv + offs[o1], t);
        if (w1 < bestWin - .005) { bestWin = w1; fv = bv + offs[o1]; }
        float w2 = windowCostH(x, bv + offs[o2], t);
        if (w2 < bestWin - .005) { bestWin = w2; fv = bv + offs[o2]; }
        finalV = fv;
    }
    vecH[id.xy] = packFlow(finalV * hscale());
}
float2 fAt(float2 x) {   // vector de la busqueda (px de pantalla) en el punto x de la pantalla
    uint2 d = dimsOf(vecH);
    return flowBilinear(vecH, x * float2(d) / float2(size) - .5, d);
}

// ===============================================================================================================
// Geometria del juego
#define ZSEP 0.10
#define LIGHT 0.04
#define PERSPMAX 2.0
#define SELW 15        // decision de perspectiva por zonas: caja de 31 celdas
float keyZ(uint k) { return asfloat(k & ~1u) - 1; }
uint2 dimsZ(uint l) { uint w, h; lvZ[l].GetDimensions(w, h); return uint2(w, h); }
uint2 grid() {
    uint w, h;
    vectors.GetDimensions(w, h);
    return max(uint2(round(float2(w, h) * motionExtent)), uint2(1, 1));
}
float2 motionAt(int2 r) {
    uint w, h;
    vectors.GetDimensions(w, h);
    return vectors.Load(int3(clamp(r, int2(0, 0), int2(w, h) - 1), 0)) * motionToUV * float2(size);
}
float2 motionLinear(float2 screen) {
    return vectors.SampleLevel(linearClamp, screen / float2(size) * motionExtent, 0) * motionToUV * float2(size);
}
float2 prevMotionAt(float2 screen) {
    uint w, h;
    prevVectors.GetDimensions(w, h);
    int2 q = int2(screen / float2(size) * motionExtent * float2(w, h));
    return prevVectors.Load(int3(clamp(q, int2(0, 0), int2(w, h) - 1), 0)) * motionToUV * float2(size);
}
float closeness(Texture2D<float> z, float2 screen) {   // cercania a la camara (mayor = mas cerca)
    uint w, h;
    z.GetDimensions(w, h);
    int2 q = int2(screen / float2(size) * depthExtent * float2(w, h));
    float d = z.Load(int3(clamp(q, int2(0, 0), int2(w, h) - 1), 0));
    return inverted ? d : 1 - d;
}
uint2 gridCell(float2 screen, uint2 R) {   // celda de la rejilla del render bajo un punto de la pantalla
    return uint2(clamp(int2(max(screen, float2(0, 0)) * float2(R) / float2(size)), int2(0, 0), int2(R) - 1));
}
// El barrido ya reparte la superficie entre celdas. Copiar la más próxima del
// vecindario 3×3 antes de proyectarla engordaba el personaje y quitaba suelo visible.
void source(int2 r, uint2 R, out float2 v, out uint key, out float best, out float2 sC) {
    sC = (float2(r) + .5) * (float2(size) / float2(R));
    best = closeness(currDepth, sC);
    v = motionAt(r);
    key = asuint(saturate(best) + 1.0) & ~1u;
}

bool coversCell(int2 cell, float2 projected, uint2 resolution) {
    // Excluye los pesos marginales. Un cuarto de celda de solape conserva
    // la cobertura del plano al girar sin extender los contornos finos.
    return all(cell >= 0) && all(cell < int2(resolution)) && all(abs(float2(cell)-projected) < .75);
}
// visibilidad en el instante t: distancia lineal en el tiempo entre P y C (no la de C: el suelo de abajo, muy cerca en C,
// estaba lejos y debajo de la moto poco antes)
uint keyAtT(float best, float cPp, float t) {
    float cPu = clamp(cPp, best / PERSPMAX, best * PERSPMAX);
    float Zt = (1 - t) / max(cPu, 1e-7) + t / max(best, 1e-7);
    float clt = best > 1e-6 ? 1 / Zt : best;
    return asuint(saturate(clt) + 1.0) & ~1u;
}
// LS25: la perspectiva solo donde explica mejor el pasado (P-1 con el movimiento propio de P) que la recta en pantalla
float selRaw(float2 sCp, float2 v, float cC, float cP) {
    float2 sP = sCp + v;
    float2 m = prevMotionAt(sP);
    float2 sQ = sP + m;
    float el = length(v - m);
    float zC = 1 / max(cC, 1e-7), zP = 1 / max(cP, 1e-7), zQ = 2 * zP - zC;
    if (!(cC > 1e-6 && cP > 1e-6 && zQ > .2 * zP)) return 0;
    float2 e0 = float2(size) * .5;
    float2 q = e0 + (2 * (sP - e0) * zP - (sCp - e0) * zC) / zQ;
    return length(q - sQ) < el ? 1.0 : 0.0;
}
[numthreads(8, 8, 1)]
void selU(uint3 id : SV_DispatchThreadID) {
    uint2 R = grid();
    if (any(id.xy >= R)) return;
    float2 v, sC;
    uint key;
    float best;
    source(int2(id.xy), R, v, key, best, sC);
    float cPp = closeness(prevDepth, sC + v);
    selB[id.xy] = asuint(selRaw(sC, v, best, cPp));
}
groupshared float selTile[64 + 2 * SELW];
[numthreads(64, 1, 1)]
void selBlurH(uint3 id : SV_DispatchThreadID, uint3 gid : SV_GroupID, uint3 lid : SV_GroupThreadID) {
    uint2 R = grid();
    int x0 = int(gid.x) * 64 - SELW, y = min(int(gid.y), int(R.y) - 1);
    for (uint k = lid.x; k < 64 + 2 * SELW; k += 64)
        selTile[k] = asfloat(selB[uint2(clamp(x0 + int(k), 0, int(R.x) - 1), y)]);
    GroupMemoryBarrierWithGroupSync();
    if (any(id.xy >= R)) return;
    float acc = 0;
    for (int d = 0; d <= 2 * SELW; d++) acc += selTile[lid.x + d];
    selA[id.xy] = asuint(acc / (2 * SELW + 1));
}
[numthreads(1, 64, 1)]
void selBlurV(uint3 id : SV_DispatchThreadID, uint3 gid : SV_GroupID, uint3 lid : SV_GroupThreadID) {
    uint2 R = grid();
    int y0 = int(gid.y) * 64 - SELW, x = min(int(gid.x), int(R.x) - 1);
    for (uint k = lid.y; k < 64 + 2 * SELW; k += 64)
        selTile[k] = asfloat(selA[uint2(x, clamp(y0 + int(k), 0, int(R.y) - 1))]);
    GroupMemoryBarrierWithGroupSync();
    if (any(id.xy >= R)) return;
    float acc = 0;
    for (int d = 0; d <= 2 * SELW; d++) acc += selTile[lid.y + d];
    selB[id.xy] = asuint(acc / (2 * SELW + 1));   // decision final en selB
}
float selAt(float2 screen) { return asfloat(selB[gridCell(screen, grid())]); }
// alfa de perspectiva: lo que se acerca va mas rapido al final; el punto esta en P + alfa*(C-P)
float alphaOf(float t, float cC, float cP, float u) {
    float rho = clamp(cP / max(cC, 1e-7), 1 / PERSPMAX, PERSPMAX);
    float ap = t * rho / ((1 - t) + t * rho);
    return t + u * (ap - t);
}
[numthreads(8, 8, 1)]
void clearZ(uint3 id : SV_DispatchThreadID) {
    if (any(id.xy >= dimsZ(0))) return;
    // Ambas rejillas tienen el tamaño de los vectores. Limpia también el margen de la subregión.
    lvZ[0][id.xy] = 0;
    occ[id.xy] = 0;
}
void sourceT(int2 r, uint2 R, out float2 v, out uint key, out float2 target, out float al) {
    float best;
    float2 sC;
    source(r, R, v, key, best, sC);
    float t = phaseTime();
    float cPp = closeness(prevDepth, sC + v);
    al = alphaOf(t, best, cPp, asfloat(selB[uint2(r)]));
    key = keyAtT(best, cPp, t);
    float2 toScreen = float2(size) / float2(R);
    target = ((float2(r) + .5) * toScreen + (1 - al) * v) / toScreen - .5;
}
[numthreads(8, 8, 1)]
void splatZ(uint3 id : SV_DispatchThreadID) {
    uint2 R = grid();
    if (any(id.xy >= R)) return;
    float2 v, tp;
    uint key;
    float al;
    sourceT(int2(id.xy), R, v, key, tp, al);
    // La ocupación usa el trayecto completo hacia P. Se comparten la superficie y su clave en t.
    float2 toScreen = float2(size) / float2(R);
    float2 prev = ((float2(id.xy) + .5) * toScreen + v) / toScreen - .5;
    int2 b = int2(floor(tp)), bp = int2(floor(prev));
    [unroll] for (int j = 0; j < 4; j++) {
        int2 offset = int2(j & 1, j >> 1);
        int2 q = b + offset, qp = bp + offset;
        if (coversCell(qp,prev,R)) InterlockedMax(occ[uint2(qp)], key);
        if (coversCell(q,tp,R)) InterlockedMax(lvZ[0][uint2(q)], key);
    }
}
[numthreads(8, 8, 1)]
void splatV(uint3 id : SV_DispatchThreadID) {
    uint2 R = grid();
    if (any(id.xy >= R)) return;
    float2 v, tp;
    uint key;
    float al;
    sourceT(int2(id.xy), R, v, key, tp, al);
    int2 b = int2(floor(tp));
    [unroll] for (int j = 0; j < 4; j++) {
        int2 q = b + int2(j & 1, j >> 1);
        if (coversCell(q,tp,R) && lvZ[0][uint2(q)] == key) {
            lvV[0][uint2(q)] = packFlow(v);
            lvA[0][uint2(q)] = asuint(al);
        }
    }
}
[numthreads(8, 8, 1)]
void pullDown(uint3 id : SV_DispatchThreadID) {
    uint2 d = dimsZ(level), dc = level == 1 ? grid() : dimsZ(level - 1);
    if (any(id.xy >= d)) return;
    uint bestK = 0, bestV = 0, bestA = 0;
    [unroll] for (int j = 0; j < 4; j++) {
        uint2 c = min(id.xy * 2 + uint2(j & 1, j >> 1), dc - 1);
        uint k = lvZ[level - 1][c];
        if (k != 0 && (bestK == 0 || k < bestK)) { bestK = k; bestV = lvV[level - 1][c]; bestA = lvA[level - 1][c]; }
    }
    lvZ[level][id.xy] = bestK;
    lvV[level][id.xy] = bestV;
    lvA[level][id.xy] = bestA;
}
[numthreads(8, 8, 1)]
void pushUp(uint3 id : SV_DispatchThreadID) {
    uint2 d = level == 0 ? grid() : dimsZ(level);
    if (any(id.xy >= d)) return;
    if (lvZ[level][id.xy] != 0) return;
    uint2 dp = dimsZ(level + 1);
    float2 pc = (float2(id.xy) + .5) * .5 - .5;
    uint ks[17], vs[17], as_[17];
    float ws[17];
    uint n = 0, kmin = 0xffffffffu;
    [unroll] for (int dy = -1; dy <= 1; dy++)
        [unroll] for (int dx = -1; dx <= 1; dx++) {
            int2 q = clamp(int2(id.xy / 2) + int2(dx, dy), int2(0, 0), int2(dp) - 1);
            uint k = lvZ[level + 1][uint2(q)];
            float2 w2 = max(float2(0, 0), 1.5 - abs(pc - float2(q)));
            ks[n] = k; vs[n] = lvV[level + 1][uint2(q)]; as_[n] = lvA[level + 1][uint2(q)]; ws[n] = w2.x * w2.y; n++;
            if (k != 0) kmin = min(kmin, k);
            if (dx == 0 && dy == 0) continue;
            int2 s2 = clamp(int2(id.xy) + int2(dx, dy), int2(0, 0), int2(d) - 1);
            uint k2 = lvZ[level][uint2(s2)];
            k2 = (k2 & 1u) == 0 ? k2 : 0;
            ks[n] = k2; vs[n] = lvV[level][uint2(s2)]; as_[n] = lvA[level][uint2(s2)]; ws[n] = 2; n++;
            if (k2 != 0) kmin = min(kmin, k2);
        }
    if (kmin == 0xffffffffu) return;
    float zmin = keyZ(kmin);
    float2 acc = float2(0, 0);
    float accA = 0, sw = 0;
    [unroll] for (uint j = 0; j < 17; j++)
        if (ks[j] != 0 && keyZ(ks[j]) <= zmin * (1 + ZSEP) + 1e-4) {
            acc += ws[j] * unpackFlow(vs[j]);
            accA += ws[j] * asfloat(as_[j]);
            sw += ws[j];
        }
    lvZ[level][id.xy] = kmin | 1u;
    lvV[level][id.xy] = packFlow(acc / max(sw, 1e-6));
    lvA[level][id.xy] = asuint(accA / max(sw, 1e-6));
}

// ===============================================================================================================
// Pruebas de "pegado" y confianza por zonas (1/8 de la pantalla)
#define AGG_R 12
#define EPS_T 10.0
#define FAR 0.60       // la busqueda pinta fondo sobre lo de delante si lee algo un 60 % mas lejos
#define NEAR 0.60      // o lo de delante sobre el fondo
#define SC_T 0.12      // la busqueda coincide consigo misma en grande (log)
#define SCF_T 0.08     // o a resolucion completa
#define SSTB_A 0.10     // sombra con tinte: todo al menos un 10 % mas oscuro (log)
#define SSTB_B 0.20     // y el azul baja al menos un 20 % menos que el rojo (log)
#define SSTP_T 0.03     // luz quieta: la diferencia de luz en el mismo sentido en los tres colores (log)
#define FMAX_K 2.5      // vector de la busqueda valido hasta 2.5 veces el movimiento del juego + 48 px
#define FMAX_B 48.0
#define GEOC_A 0.04     // muestras del juego del mismo color
#define GEOC_B 0.08
#define SILHS_T 0.04   // busqueda comprobada a resolucion completa (para cuando las muestras del juego no coinciden)
#define GMAX 4.0
#define STEX 0.5
#define SST_T 0.16     // luz quieta en pantalla: P y C con la misma luz en el mismo sitio (log)
#define SSTD_T 0.35    // y tan distinta de la de las muestras del juego que manda aunque la zona parezca pegada (log)
#ifndef SSTQ_ON
#define SSTQ_ON 1      // luz quieta solo con forma de sombra en los tres colores
#endif
#define SSTQ_A 0.35
#define SSTQ_B 1.3
#ifndef SSTS_ON
#define SSTS_ON 1      // luz quieta: si la busqueda vale en las dos imagenes, tiene que estar de acuerdo con ella
#endif
#define SSTS_T 0.10
#ifndef SSTA_ON
#define SSTA_ON 1      // luz quieta: no si la luz del pixel va pegada al suelo (textura que se repite: paso de cebra)
#endif
#define SSTA_MV 4.0    // solo con movimiento (px)
#define SSTA_IT 2      // pasos para encontrar a donde va en C lo que P tenia en el pixel
// Interruptores de diagnóstico (solo de compilación). A 1 todos = Unificada sin cambios.
// Cada uno a 0 apaga una sola ruta que pone "lo quieto en pantalla", para medir cuál rompe cada defecto.
#ifndef RUTA_TAPADO
#define RUTA_TAPADO 1      // resolveCoveredBackground (cian en la vista 1)
#endif
#ifndef RUTA_REVELADO
#define RUTA_REVELADO 1    // revealedBackground (cian en la vista 1)
#endif
#ifndef RUTA_QUIETA
#define RUTA_QUIETA 1      // resolveStationaryAppearance (blanco en la vista 1)
#endif
#ifndef RUTA_SILUETA
#define RUTA_SILUETA 1     // Silueta única: ancla y sustitución en composeB
#endif
#ifndef RUTA_SILQUIETA
#define RUTA_SILQUIETA 1   // silueta quieta de composeB (P(x) y C(x) iguales -> lerp(Px, Cx))
#endif
#ifndef RUTA_LUZQUIETA
#define RUTA_LUZQUIETA 1   // luz quieta en pantalla (useS)
#endif
#ifndef SILU_CERCA
#define SILU_CERCA 0       // Silueta única sobre suelo rápido solo cerca de lo que sigue la cámara (0 = como la Unificada)
#endif
#ifndef SILU_CERCA_R
#define SILU_CERCA_R 128.0 // radio en px a 2560 de ancho
#endif
#ifndef GSH_ON
#define GSH_ON 1       // re-iluminar con una sola muestra solo con forma de sombra
#endif
#define GSH_K 0.2
#ifndef OKMV_ON
#define OKMV_ON 1      // P no vale si lo que muestra no se movia como el punto (rueda delante del suelo)
#endif
#define OKMV_LO 0.3
#define OKMV_HI 3.0
#ifndef MENU_ON
#define MENU_ON 1      // menu encima del juego: solo la busqueda
#endif
#ifndef EXH_ON
#define EXH_ON 1       // hueco de lo que sale por el borde: prolongar el desplazamiento a P de los vecinos validos
#endif
#ifndef EXW_ON
#define EXW_ON 1       // en lo que sale por el borde, la busqueda manda dentro de la zona
#endif
#ifndef EXH_RA
#define EXH_RA 1       // re-anclar los dos vecinos con el movimiento del juego interpolado
#endif
#define EXH_ST 8.0     // pasos de la busqueda del primer punto valido (px)
#define EXH_N 48       // hasta 48 pasos (384 px)
#define EXH_B 4.0      // el punto de C del vecino sale por el borde (a menos de 4 px)
#define EXH_DS 48.0    // segundo vecino, 48 px mas alla, para la pendiente de la prolongacion (8 px: ruidosa)
#define EXH_LO 0.3     // movimiento propio de P en la direccion del suelo: entre 0.3 y 3 veces
#define EXH_HI 3.0
#define HOLE_TR 0.3    // un hueco solo pasa a la busqueda en zona que no va pegada
#define SILH_K 0.25    // silueta quieta: P y C iguales en el pixel (frente a lo que pone la geometria)
float3 lpAtP(float2 s) { return lpP.SampleLevel(linearClamp, s / float2(size), 0).rgb; }
float3 lpAtC(float2 s) { return lpC.SampleLevel(linearClamp, s / float2(size), 0).rgb; }
float3 lg3(float3 a) { return log(a + .03); }
bool inside(float2 s) { return all(s >= 0) && all(s < float2(size)); }
uint2 edims() { return dimsOf(trT); }
void evidence(float2 x, float2 f, float t, out float un, out float at) {
    float2 sc = x - (1 - t) * f, sp = x + t * f;
    bool inC = inside(sc), inP = inside(sp);
    float3 lCs = lg3(lpAtC(sc)), lPs = lg3(lpAtP(sp));
    float2 gp = sc + motionLinear(sc);   // hipotesis del juego: de donde viene en P lo que la busqueda lee en C
    float Dcs = closeness(currDepth, sc);
    uint kp = occ[gridCell(gp, grid())];
    float Dp = kp != 0 ? keyZ(kp) : 0;
    bool visP = kp != 0 && Dp <= Dcs * 1.1 + 1e-6 && inside(gp);
    float3 lPg = lg3(lpAtP(gp));
    float info = ramp(peak(abs(lPg - lPs)), .04, .12) * ((visP && inC && inP) ? 1.0 : 0.0);
    float eg = peak(abs(lCs - lPg)), es = peak(abs(lCs - lPs));
    float s = ramp(eg - es, -.03, .03);
    un = info * s;
    at = info * (1 - s);
}
[numthreads(8, 8, 1)]
void evid(uint3 id : SV_DispatchThreadID) {
    uint2 E = edims();
    if (any(id.xy >= E)) return;
    trCm[id.xy] = 0;
    trPm[id.xy] = 0;
    float t = phaseTime();
    float U = 0, A = 0, n = 0;
    float2 fs = float2(0, 0);
    for (uint sy = 0; sy < 8; sy += 2)
        for (uint sx = 0; sx < 8; sx += 2) {
            uint2 pix = id.xy * 8 + uint2(sx, sy);
            if (any(pix >= size)) continue;
            float2 x = float2(pix) + .5;
            float2 f = fAt(x);
            float un, at;
            evidence(x, f, t, un, at);
            U += 4 * un;
            A += 4 * at;
            fs += f;
            n += 1;
        }
    fs /= max(n, 1.0);
    ev[0][id.xy] = asuint(U);
    ev[1][id.xy] = asuint(A);
    ev[2][id.xy] = asuint(fs.x);
    ev[3][id.xy] = asuint(fs.y);
}
#define AGG_T (8 + 2 * AGG_R)
groupshared float4 aggTile[AGG_T * AGG_T];   // pruebas sueltas, pegadas, vector medio
[numthreads(8, 8, 1)]
void aggT(uint3 id : SV_DispatchThreadID, uint3 gid : SV_GroupID, uint3 lid : SV_GroupThreadID) {
    uint2 E = edims();
    int2 base = int2(gid.xy) * 8 - AGG_R;
    for (uint k = lid.y * 8 + lid.x; k < AGG_T * AGG_T; k += 64) {
        int2 q = base + int2(k % AGG_T, k / AGG_T);
        float4 v = float4(0, 0, 1e9, 1e9);   // fuera: sin pruebas
        if (all(q >= 0) && all(q < int2(E))) {
            uint2 u = uint2(q);
            v = float4(asfloat(ev[0][u]), asfloat(ev[1][u]), asfloat(ev[2][u]), asfloat(ev[3][u]));
        }
        aggTile[k] = v;
    }
    GroupMemoryBarrierWithGroupSync();
    if (any(id.xy >= E)) return;
    float2 v = aggTile[(lid.y + AGG_R) * AGG_T + lid.x + AGG_R].zw;
    float tol = 2 + .1 * length(v);
    float tol2 = tol * tol;
    float su = 0, sa = 0;
    for (int dy = 0; dy <= 2 * AGG_R; dy++)
        [unroll] for (int dx = 0; dx <= 2 * AGG_R; dx++) {
            float4 n = aggTile[(lid.y + dy) * AGG_T + lid.x + dx];
            // La prueba radial solo compara distancias. Evita una raíz por vecino.
            float2 diff = n.zw - v;
            // Si un vecino no vota, sumar cero evita bifurcar la onda por cada muestra.
            float vote = dot(diff, diff) < tol2 ? 1.0 : 0.0;
            su += vote * n.x;
            sa += vote * n.y;
        }
    trT[id.xy] = asuint(su / (su + sa + EPS_T));
}
[numthreads(8, 8, 1)]
void splatT(uint3 id : SV_DispatchThreadID) {
    uint2 E = edims();
    if (any(id.xy >= E)) return;
    float t = phaseTime();
    uint q16 = uint(saturate(asfloat(trT[id.xy])) * 65535 + .5);
    if (q16 == 0) return;   // Un máximo atómico con cero no modifica la confianza.
    float2 v = float2(asfloat(ev[2][id.xy]), asfloat(ev[3][id.xy]));
    float2 tc = float2(id.xy) - (1 - t) * v / 8, tp = float2(id.xy) + t * v / 8;
    int2 bc = int2(floor(tc)), bp = int2(floor(tp));
    [unroll] for (int j = 0; j < 4; j++) {
        int2 o = int2(j & 1, j >> 1);
        int2 qc = bc + o, qp = bp + o;
        if (all(qc >= 0) && all(qc < int2(E))) InterlockedMax(trCm[uint2(qc)], q16);
        if (all(qp >= 0) && all(qp < int2(E))) InterlockedMax(trPm[uint2(qp)], q16);
    }
}
float trustAt(float2 s) { return floatBilinear(trT, s / 8 - .5, 0); }
float trustCAt(float2 s) { return floatBilinear(trCm, s / 8 - .5, 1.0 / 65535); }
float trustPAt(float2 s) { return floatBilinear(trPm, s / 8 - .5, 1.0 / 65535); }

// ===============================================================================================================
// Los mismos puntos de FG13/14, evaluados una vez por pareja.
uint frameVote(uint lane) {
    uint vote = 0;
    if (!reset && lane < 16) {
        float2 p = float2((lane % 4) + .5, (lane / 4) + .5) * .25 * float2(size);
        vote = length(motionLinear(p)) > .35 * float(size.x) ? 1u : 0u;
    }
    bool pair = cleanPair && !reset;
    if (lane < 8 && (cleanCurr || pair)) {
        uint2 loc = uint2(float2((lane % 4) + .5, (lane / 4) + .5) * float2(.25, .5) * float2(size));
        int3 s = int3(loc, 0);
        float3 c = currColor.Load(s).rgb;
        if (peak(abs(c - currClean.Load(s).rgb)) <= .007 + .012 * peak(abs(c))) {
            if (cleanCurr) vote |= 1u << 8;
            if (pair) {
                float3 p = prevColor.Load(s).rgb;
                if (peak(abs(p - prevClean.Load(s).rgb)) <= .007 + .012 * peak(abs(p))) vote |= 1u << 16;
            }
        }
    }
    return vote;
}

groupshared uint frameVotes;
[numthreads(8, 8, 1)]
void prepareFrame(uint3 id : SV_DispatchThreadID, uint lane : SV_GroupIndex) {
#ifdef __cplusplus
    uint combined = 0;
    for (uint i = 0; i < 16; ++i) combined += frameVote(i);
    frameDecision[uint2(0, 0)] = combined;
#else
    // Suma por wave y después por grupo. Funciona con el tamaño de wave que elija la GPU.
    if (lane == 0) frameVotes = 0;
    GroupMemoryBarrierWithGroupSync();
    uint subtotal = WaveActiveSum(frameVote(lane));
    if (WaveIsFirstLane()) InterlockedAdd(frameVotes, subtotal);
    GroupMemoryBarrierWithGroupSync();
    if (lane == 0) frameDecision[uint2(0, 0)] = frameVotes;
#endif
}

// Pintado final
float4 srcP(bool useHUD, float2 s) {
    float2 u = s / float2(size);
    return images[useHUD ? 2u : 0u].SampleLevel(linearClamp, u, 0);
}
float4 srcC(bool useHUD, float2 s) {
    float2 u = s / float2(size);
    return images[useHUD ? 3u : 1u].SampleLevel(linearClamp, u, 0);
}
float4 loadP(bool useHUD, int2 p) {
    int3 at = int3(clamp(p, int2(0, 0), int2(size) - 1), 0);
    return images[useHUD ? 2u : 0u].Load(at);
}
float4 loadC(bool useHUD, int2 p) {
    int3 at = int3(clamp(p, int2(0, 0), int2(size) - 1), 0);
    return images[useHUD ? 3u : 1u].Load(at);
}
void storeColor(uint slot, uint2 id, float4 c) {
    if (transfer != 0) {   // imagen codificada (0..1): 10 bits por canal como el RGB10A2 (la mitad de memoria)
        uint3 q = uint3(saturate(c.rgb) * 1023 + .5);
        col[slot * 2][id] = q.x | (q.y << 10) | (q.z << 20) | (uint(saturate(c.a) * 3 + .5) << 30);
        return;
    }
    col[slot * 2][id] = f32tof16(c.r) | (f32tof16(c.g) << 16);
    col[slot * 2 + 1][id] = f32tof16(c.b) | (f32tof16(c.a) << 16);
}
float4 loadColor(uint slot, uint2 id) {
    uint a = col[slot * 2][id];
    if (transfer != 0)
        return float4(float(a & 1023u), float((a >> 10) & 1023u), float((a >> 20) & 1023u), float(a >> 30) * (1023.0 / 3.0)) / 1023.0;
    uint b = col[slot * 2 + 1][id];
    return float4(f16tof32(a), f16tof32(a >> 16), f16tof32(b), f16tof32(b >> 16));
}
uint pack2(float a, float b) { return f32tof16(a) | (f32tof16(b) << 16); }
float2 unpack2(uint u) { return float2(f16tof32(u), f16tof32(u >> 16)); }
bool farther(float a, float D) { return max(a, 1e-7) * (1 + FAR) < max(D, 1e-7); }
bool nearer(float a, float D) { return max(D, 1e-7) * (1 + NEAR) < max(a, 1e-7); }
#define LUMW float3(.3, .59, .11)
// geometria del juego en el pixel x (como DeltaLS20/LS25: perspectiva, re-anclaje, ocupacion, huecos con el movimiento
// propio de P)
void geoResolve(float2 x, float t, bool useHUD, out float4 gC, out float4 gP, out float4 og, out bool okC, out bool okP,
                out float D, out uint key, out float2 c, out float2 p, out bool exitHole) {
    uint2 R = grid();
    uint2 r = gridCell(x, R);
    key = lvZ[0][r];
    float2 v = unpackFlow(lvV[0][r]);
    bool got = key != 0 && (key & 1u) == 0;
    float A = key != 0 ? asfloat(lvA[0][r]) : t;
    D = key != 0 ? keyZ(key) : 0;
    c = x - (1 - A) * v;
    // Un hueco hereda un vector. Solo una proyección directa admite el reanclaje.
    // Si c ya cae en el centro del texel que se proyectó, el cálculo original
    // usa su vector exacto. Interpolar de nuevo introduciría movimiento de la otra
    // capa por el redondeo a FP16, amplificándolo en el segundo ajuste.
    float2 gridPos = c * float2(R) / float2(size);
    float2 offset = gridPos - floor(gridPos) - .5;
    [branch] if (got && dot(offset,offset) > .0004) {
        [unroll] for (uint it = 0; it < 2; it++) {
            float2 m = motionLinear(c);
            float c1 = closeness(currDepth, c), c2 = closeness(prevDepth, c + m);
            float rh = (c1 < 1e-6 || c2 < 1e-6) ? 1.0 : clamp(c2 / c1, 1 / PERSPMAX, PERSPMAX);
            float a2 = t * rh / ((1 - t) + t * rh);
            a2 = t + selAt(c) * (a2 - t);
            float2 nc = x - (1 - a2) * m;
            bool same = abs(closeness(currDepth, nc) - D) <= ZSEP * max(D, 1e-7) && length(m - v) < 4 + .1 * length(v);
            // Con los mismos datos, el segundo intento devolvería el mismo rechazo.
            if (!same) break;
            // En un borde subpíxel, volver a filtrar un punto ya convergido puede
            // amplificar un error de redondeo mezclando el vector del vecino.
            float2 step = nc - c;
            c = nc; A = a2; v = m;
            // Un octavo de texel de salida basta para el ajuste subpíxel en 2×.
            if (dot(step,step) < .015625) break;
        }
    }
    p = c + v;
    bool cin = all(c >= 0) && all(c <= float2(size)), pin = all(p >= 0) && all(p <= float2(size));
    float sC = closeness(currDepth, c), sP = closeness(prevDepth, p);
    okC = key != 0 && cin && (got || sC <= D * (1 + ZSEP) + 1e-6);
    okP = key != 0 && pin && sP <= D * (1 + ZSEP) + 1e-6 && sP >= D * (1 - ZSEP) - 1e-6;
    if (got) {   // ocupacion: en P ese sitio no lo tapa algo de C mas cercano
        uint kp = occ[gridCell(p, R)];
        float Dp = kp != 0 ? keyZ(kp) : 0;
        okP = pin && kp != 0 && Dp <= D * (1 + ZSEP) + 1e-6;
    }
    gC = srcC(useHUD, c);
    gP = srcP(useHUD, p);
#if EXH_ON
    // hueco de lo que sale por el borde (en C ya no esta; suelo que se acerca deprisa por abajo): desde el pixel se camina
    // en la direccion de su vector (hacia P, donde estan los puntos validos) hasta la primera celda valida x0; si su punto
    // de C sale por el borde, el desplazamiento a P de x0 se prolonga con el de x1 (el suelo acelera por la perspectiva:
    // el movimiento propio de P, a velocidad constante, se queda corto y salta)
    bool exUsed = false;
    exitHole = false;
    if (key != 0 && !got && dot(v, v) > 64) {
        float2 u = v / length(v);
        float dd = 0;
        [loop] for (uint i = 1; i <= EXH_N; i++) {
            float2 q = x + u * (i * EXH_ST);
            if (any(q < 0) || any(q >= float2(size))) break;
            uint kq = lvZ[0][gridCell(q, R)];
            if (kq != 0 && (kq & 1u) == 0) { dd = i * EXH_ST; break; }
        }
        if (dd > 0) {
            float h = EXH_ST * .5;
            [unroll] for (uint s = 0; s < 3; s++) {   // afinar a 1 px (4, 2, 1): el primer punto valido
                float2 q = x + u * (dd - h);
                uint kq = lvZ[0][gridCell(q, R)];
                if (all(q >= 0) && all(q < float2(size)) && kq != 0 && (kq & 1u) == 0) dd -= h;
                h *= .5;
            }
            float2 x0 = x + u * dd, x1 = x0 + u * EXH_DS;
            uint2 r0 = gridCell(x0, R), r1 = gridCell(x1, R);
            float2 v0 = unpackFlow(lvV[0][r0]), v1 = unpackFlow(lvV[0][r1]);
            float A0 = asfloat(lvA[0][r0]), A1 = asfloat(lvA[0][r1]);
            float2 c0 = x0 - (1 - A0) * v0, c1 = x1 - (1 - A1) * v1;
#if EXH_RA
            // re-anclar en el propio sitio de C (el vector de la celda es constante a trozos: la prolongacion lo amplifica
            // y salen escalones en los bordes de las rayas)
            v0 = motionLinear(c0); c0 = x0 - (1 - A0) * v0;
            v1 = motionLinear(c1); c1 = x1 - (1 - A1) * v1;
#endif
            bool ex0 = any(c0 < EXH_B) || any(c0 > float2(size) - EXH_B);
            uint k1 = lvZ[0][r1];
            bool ok1 = all(x1 >= 0) && all(x1 < float2(size)) && k1 != 0 && (k1 & 1u) == 0;
            float2 o0 = c0 + v0 - x0, o1 = c1 + v1 - x1;
            float2 pe = x + o0 + (o0 - o1) * (dd / EXH_DS);
            bool pine = all(pe >= 0) && all(pe <= float2(size));
            // lo que P muestra alli se movia en la direccion del suelo (algo menos por la perspectiva); la rueda que lo
            // tapa en P, casi nada
            float pr = dot(prevMotionAt(pe), v0) / max(dot(v0, v0), 1.0);
            bool mvok = dot(v0, v0) < 64 || (pr > EXH_LO && pr < EXH_HI);
            exitHole = ex0;   // sale por el borde de C (con o sin muestra prolongada)
            if (ex0 && ok1 && pine && mvok) {
                gP = srcP(useHUD, pe);
                okP = true;
                okC = false;
                p = pe;
                exUsed = true;
            }
        }
    }
    if (key != 0 && !got && !exUsed) {   // hueco: el punto de P cuyo propio movimiento lo trae aqui
#else
    exitHole = false;
    if (key != 0 && !got) {   // hueco: el punto de P cuyo propio movimiento lo trae aqui
#endif
        float2 vh = v;
        [unroll] for (uint k = 0; k < 3; k++) vh = prevMotionAt(x + A * vh);
        float2 p2 = x + A * vh;
        bool conv = length(prevMotionAt(p2) - vh) < 1.5 + .05 * length(vh);
        bool pin2 = all(p2 >= 0) && all(p2 <= float2(size));
        if (pin2 && conv) {
            gP = srcP(useHUD, p2);
            okP = true;
            okC = false;
            p = p2;
        }   // si no converge: el vector del relleno (vecinos de C) con su prueba de profundidad (giros: campo suave)
    }
#if OKMV_ON
    // lo que P muestra en p tiene que haberse movido en la direccion del punto (el suelo que se acerca, algo menos por la
    // perspectiva). La rueda que lo tapaba en P va con la camara y casi no se mueve: P no vale (rueda duplicada en el tunel
    // a 4x: la profundidad de la rueda y del suelo que tapa es casi la misma)
    {
        float2 vv = p - c;
#if EXH_ON
        bool chk = okP && !exUsed && dot(vv, vv) >= 64 * 64;
#else
        bool chk = okP && dot(vv, vv) >= 64 * 64;
#endif
        if (chk) {
            float pr = dot(prevMotionAt(p), vv) / max(dot(vv, vv), 1.0);
            if (!(pr > OKMV_LO && pr < OKMV_HI)) okP = false;
        }
    }
#endif
    float tn = t >= .5 ? 1.0 : 0.0;
    float wC = (okC && okP) ? t : (okC ? 1.0 : (okP ? 0.0 : tn));
    if (!okC && !okP) {
        gC = loadC(useHUD, int2(x));
        gP = loadP(useHUD, int2(x));
    }
    if (okC && okP) wC = lerp(wC, tn, saturate((peak(abs(gC.rgb - gP.rgb)) - LIGHT) / LIGHT));
    og = lerp(gP, gC, wC);
}
// Las tres marcas viajan en rec[3] junto a los estados de FG09.
#define SIL_GEO 8u
#define SIL_OPT 16u
#define SIL_ANCHOR 32u
// Bits superiores de rec[3]: describen composeA sin cambiar su selección.
#define DBG_RESET (1u << 8)
#define DBG_CUT (1u << 9)
#define DBG_MENU (1u << 10)
#define DBG_HUD (1u << 11)
#define DBG_NODEPTH (1u << 12)
#define DBG_GP (1u << 13)
#define DBG_GC (1u << 14)
#define DBG_OP (1u << 15)
#define DBG_OC (1u << 16)
#define DBG_FILLED (1u << 17)
#define DBG_MISSING (1u << 18)
#define DBG_EXIT (1u << 19)
#define DBG_PAINT (1u << 20)
#define DBG_CLEAN_COLOR (1u << 21)
#define DBG_REVEALED (1u << 22)
#define DBG_CONTINUOUS (1u << 23)
#define DBG_SCREEN_APPEARANCE (1u << 24)
#define DBG_DIRECT (1u << 25)
#define PAN_TEST (1u << 26)

uint diagnosticView() {
    uint view = (flags >> 8) & 255u;
    return view ? view : 33u;   // El banco CPU y la antigua máscara gris usan la vista 33.
}

float silhouetteScale() { return max(.25, float(size.x) / 2560.0); }

bool blocksBackground(float2 tap, float2 v, float speed2, float localZ) {
    return inside(tap) && closeness(currDepth, tap) >= 1.16 * localZ &&
           dot(qmotion(tap), v) <= .4 * speed2;
}

bool matchesPreviousBackground(float2 p, float2 v, float localZ) {
    if (!inside(p)) return false;
    float z = closeness(prevDepth, p);
    // El historial de P corresponde a otro intervalo y puede invertir el sentido al cambiar el giro.
    return z >= .84 * localZ && z <= 1.19 * localZ &&
           abs(dot(prevMotionAt(p), v)) >= .35 * dot(v, v);
}

bool continueBackgroundMotion(float2 x, float t, float localZ, float2 native, float2 fill, out float2 v) {
    v = fill;
    float2 center = motionLinear(x);
    // Junto a la rueda un filtro bilineal puede leer movimiento de dos capas.
    float2 mixed = center - native;
    if (dot(mixed, mixed) > .0016 * dot(native, native)) center = native;
    // Muestrea el lado visible, alejándose del punto donde el personaje tapa el fondo en C.
    float speed2 = dot(center, center);
    [loop] for (uint attempt = 0; attempt < 2; ++attempt) {
        // Si el primer punto cruza otro borde, comprueba un punto más próximo.
        float radius = attempt == 0 ? .4 : .22;
        float2 step = radius * (1 - t) * center;
        float2 probe = x + step;
        float step2 = dot(step, step);
        if (!inside(probe) || step2 < 4 || abs(closeness(currDepth, probe) - localZ) > .08 * localZ) continue;
        float2 gradient = motionLinear(probe) - center;
        if (dot(gradient, gradient) > .01 * speed2) continue;
        // Continúa el gradiente hasta la coordenada inversa de C y ajusta una vez esa distancia.
        float2 estimate = center - gradient / radius;
        float distance = (1 - t) * dot(estimate, step) / step2;
        float2 candidate = center - distance * gradient;
        float2 residual = candidate - fill;
        if (dot(residual, residual) > .09 * speed2) continue;
        v = candidate;
        return true;
    }
    return false;
}

bool coveredBySlowerSurface(float2 q, float2 movement, float z, bool previous) {
    if (!inside(q)) return false;
    float2 own = previous ? prevMotionAt(q) : qmotion(q);
    if (dot(own, own) >= .44 * dot(movement, movement)) return false;
    // La rueda y el pavimento casi coinciden en profundidad en el punto de contacto.
    return (previous ? closeness(prevDepth, q) : closeness(currDepth, q)) >= .96 * z;
}

bool sameBackgroundSample(float2 q, float2 movement, float z, bool previous) {
    if (!inside(q)) return false;
    float2 own = previous ? prevMotionAt(q) : qmotion(q);
    float2 error = own - movement;
    if (dot(error, error) > .1156 * dot(movement, movement)) return false;
    float actualZ = previous ? closeness(prevDepth, q) : closeness(currDepth, q);
    return actualZ >= .74 * z && actualZ <= 1.28 * z;
}

bool readVisibleBackground(float2 q, float2 movement, float z, bool previous, bool useHUD,
                           out float4 color) {
    color = float4(0, 0, 0, 0);
    if (!inside(q)) return false;
    int2 base = int2(floor(q - .5));
    float2 f = q - .5 - float2(base);
    float weight = 0;
    // Profundidad y movimiento corresponden al texel que realmente aporta color.
    [unroll] for (int j = 0; j < 4; ++j) {
        int2 pixel = base + int2(j & 1, j >> 1);
        float w = ((j & 1) ? f.x : 1-f.x) * ((j & 2) ? f.y : 1-f.y);
        if (w > 0 && sameBackgroundSample(float2(pixel)+.5, movement, z, previous)) {
            color += w * (previous ? loadP(useHUD, pixel) : loadC(useHUD, pixel));
            weight += w;
        }
    }
    color /= max(weight, 1e-6);
    return weight >= .25;
}

bool touchesSlowSurface(float2 q, float2 movement, float z, bool previous) {
    // El color reconstruido puede extender el borde fuera de su profundidad y movimiento.
    const float2 offsets[8] = {float2(1,0), float2(-1,0), float2(0,1), float2(0,-1),
                               float2(.71,.71), float2(.71,-.71), float2(-.71,.71), float2(-.71,-.71)};
    float radius = max(5.0, 21 * silhouetteScale());
    [loop] for (int k = 0; k < 8; ++k) {
        if (coveredBySlowerSurface(q + radius * offsets[k], movement, z, previous)) return true;
    }
    return false;
}

// La perspectiva estira el vector del asfalto a lo largo del trayecto. Un giro de rueda
// también cambia su dirección. Verifica dirección, escala y profundidad por separado.
bool followsSurface(float2 projected, float2 atPixel, float speed2) {
    float scale = dot(projected, atPixel) / speed2;
    float2 sideways = atPixel - scale * projected;
    return scale > .65 && scale < 1.45 && dot(sideways, sideways) <= 1 + .0036 * speed2;
}

// La posición en pantalla puede mostrar fondo en ambos extremos mientras una
// extremidad la atraviesa en t. Validar las capas en los donantes evita borrarla.
bool directSurface(float2 x, float2 p, float2 c, float D, bool okP, float error) {
    if (D <= 1e-6) return false;
    float2 v = p - c;
    float speed2 = dot(v, v);
    float2 residual = qmotion(c) - v;
    if (dot(residual, residual) > 1 + .0025 * speed2) return false;
    float zC = closeness(currDepth, c), zP = closeness(prevDepth, p);
    // En una desoclusión, D arrastra la cercanía del primer plano de P.
    // Con proyección directa inmóvil, C ya muestra el fondo exactamente en x.
    if (speed2 < .01 && zP > 1.25 * zC && zC > 1e-6) return true;
    if (abs(zC - D) > .18 * D) return false;
    float zp = closeness(prevDepth, x), zc = closeness(currDepth, x);
    bool crossing = D > 1.15 * min(zp, zc) && max(zp, zc) < 1.12 * D;
    bool pair = okP && abs(zP-D) < .18 * D && error <= GEOC_A;
    if (crossing && pair) return true;
    if (abs(zp-D) > .12 * D && abs(zc-D) > .12 * D) return false;
    if (speed2 < 4) return pair && speed2 < .01;
    // Una sombra fija puede coincidir en los dos donantes de suelo. Si el
    // movimiento local se separa de la trayectoria, conserva la recuperación RGB.
    float2 local = qmotion(x);
    float2 diff = local - v;
    return pair && dot(diff,diff) <= .04 * speed2 &&
        followsSurface(v, local, speed2) && followsSurface(v, prevMotionAt(p), speed2);
}

// Si un objeto tapa un extremo, su profundidad no sirve para interpolar el suelo.
// En una superficie plana la profundidad inversa es afín en pantalla. Con la
// cámara a altura constante el peso de P es t * z(x) / z(c).
bool singleSurface(float2 x, float t, bool useHUD, float2 mc, float z, float2 p, float2 c, out float4 color) {
    color = 0;
    float m2 = dot(mc,mc);
    float2 approxC = x - (1-t)*mc;
    float2 approxP = x + t*mc;
    bool hideP = coveredBySlowerSurface(p,mc,z,true) || coveredBySlowerSurface(approxP,mc,z,true);
    bool hideC = blocksBackground(c,mc,m2,z) || blocksBackground(approxC,mc,m2,z);
    if (!hideP && !hideC) return false;
    float2 v = mc;
    float alpha = t;
    if (hideP) {
        // Un primer paso lineal puede caer sobre la otra capa aunque el punto
        // correcto esté a la vista. Arranca entonces con la pendiente de la zona libre.
        [branch] if (hideC) {
            if (!continueBackgroundMotion(x,t,z,mc,mc,v)) return false;
            // La zona entre x y C puede estar libre aunque el lado de P quede tapado.
            float slope = (closeness(currDepth,x-.25*v)-z)/max(z,1e-7);
            if (abs(slope) > .06) return false;
            alpha = t/(1 + 4*(1-t)*slope);
        }
        // Invertir la proyección de C, usando solo la capa que sigue el vector local.
        [unroll] for (int i=0; i<3; i++) {
            float2 q = x-(1-alpha)*v;
            float zq = closeness(currDepth,q);
            float2 mv = motionLinear(q);
            if (abs(zq-z) > .16*z || !followsSurface(mc,mv,m2)) return false;
            v = mv;
            alpha = t*z/max(zq,1e-7);
        }
        float2 donor = x-(1-alpha)*v;
        if (!sameBackgroundSample(donor,mc,z,false) ||
            !coveredBySlowerSurface(x+alpha*v,mc,z,true)) return false;
        color = srcC(useHUD,donor);
    } else {
        // Cuando C queda oculto, mide la pendiente del plano por el lado visible.
        if (!continueBackgroundMotion(x,t,z,mc,mc,v)) return false;
        float2 probe = x + .25 * v;
        float slope = (z - closeness(currDepth,probe)) / max(z,1e-7);
        if (abs(slope) > .06 || !sameBackgroundSample(probe,mc,z,false)) return false;
        [unroll] for (int j=0; j<2; j++) alpha = t / (1 + 4*(1-alpha)*slope);
        float2 donor = x+alpha*v;
        if (!sameBackgroundSample(donor,mc,z,true) ||
            !blocksBackground(x-(1-alpha)*v,mc,m2,z)) return false;
        color = srcP(useHUD,donor);
    }
    return true;
}

bool resolveCoveredBackground(float2 x, float t, bool useHUD, float2 p, float2 c,
                              bool okP, bool okC, float2 sp, float2 sc,
                              float4 gP, float4 gC, float4 o15, float3 LgP, float3 LgC,
                              bool hasReveal, float4 reveal, out float4 color) {
    color = float4(0, 0, 0, 0);
    float2 mc = qmotion(x);
    float speed2 = dot(mc, mc);
    float minSpeed = 16 * silhouetteScale();
    if (speed2 < minSpeed * minSpeed) return false;
    float2 mp = prevMotionAt(x);
    float2 historyError = mp - mc;
    // P usa el intervalo anterior. Solo corrobora el fondo si el movimiento sigue siendo comparable.
    if (dot(historyError, historyError) > .0484 * speed2) return false;
    float zp = closeness(prevDepth, x), zc = closeness(currDepth, x);
    if (zc <= 1e-6 || zp < .78 * zc || zp > 1.28 * zc) return false;

    float4 screenP = loadP(useHUD, int2(x)), screenC = loadC(useHUD, int2(x));
    float4 screen = lerp(screenP, screenC, t);
    [branch] if (midPhase() && abs(zp-zc) < .035*zc && (!okP || !okC)) {
        if (singleSurface(x,t,useHUD,mc,zc,p,c,color)) {
            // El RGB de la rueda y su sombra se extienden más que su profundidad.
            // Si ambos reales ven una zona estable más clara, exige la comprobación
            // del entorno antes de aceptar una sola muestra oscura.
            float3 fall = min(screenP.rgb,screenC.rgb) - color.rgb;
            bool darkCopy = min(fall.x,min(fall.y,fall.z)) > .025 && peak(fall) > .055;
            // También puede llegar asfalto iluminado al interior de una sombra.
            // En el contacto con la rueda, confirmar la apariencia local y dejar
            // que la validación del entorno decida en las dos direcciones.
            bool brightCopy = all(color.rgb > screen.rgb + .05) &&
                peak(abs(o15.rgb-screen.rgb)) < .10;
            if ((!darkCopy && !brightCopy) || peak(abs(screenP.rgb-screenC.rgb)) >= .10) return true;
            // En una pendiente, el punto más cercano ya sobresale en profundidad
            // aunque los dos estén en el suelo. A mitad de trayecto la suma de
            // las dos desviaciones compensa la pendiente de primer orden.
            float sourceP = closeness(prevDepth,p), sourceC = closeness(currDepth,c);
            if (sourceP + sourceC > 2.28*zc) return true;
        }
    }
    float distP = peak(abs(gP.rgb - screen.rgb)), distC = peak(abs(gC.rgb - screen.rgb));
    float distO = peak(abs(o15.rgb - screen.rgb));
    if (peak(abs(LgP - LgC)) < .026 && max(max(distP,distC),distO) < .054 &&
        (!hasReveal || peak(abs(reveal.rgb - screen.rgb)) < .054)) return false;

    bool edgeC = coveredBySlowerSurface(c, mc, zc, false);
    if (!edgeC) edgeC = touchesSlowSurface(c, mc, min(zc,closeness(currDepth,c)), false);
    bool edgeP = coveredBySlowerSurface(p, mp, zp, true);
    if (!edgeP) edgeP = touchesSlowSurface(p, mp, min(zp,closeness(prevDepth,p)), true);
    if (!edgeC && !edgeP) {
        if (!coveredBySlowerSurface(sp, mp, zp, true) && !coveredBySlowerSurface(sc, mc, zc, false))
            return false;
    }

    float4 P = 0, C = 0;
    bool visibleP = !edgeP && okP && readVisibleBackground(p, mp, zp, true, useHUD, P);
    bool visibleC = !edgeC && okC && readVisibleBackground(c, mc, zc, false, useHUD, C);
    bool agreed = peak(abs(lpAtP(x) - lpAtC(x))) < .036 &&
                  peak(abs(screenP.rgb - screenC.rgb)) < .124;
    if (!agreed) {
        if (visibleP == visibleC) return false;
        color = visibleP ? P : C;
        return true;
    }
    // Conserva la luz observada en la capa de destino cuando los reproyectados traen otra apariencia.
    // Un fondo que solo ven los originales en x nunca debe mezclarse con la silueta reproyectada.
    color = screen;
    float diffP = visibleP ? peak(abs(P.rgb - screen.rgb)) : 1e6;
    float diffC = visibleC ? peak(abs(C.rgb - screen.rgb)) : 1e6;
    if (min(diffP,diffC) < .038) color = diffP < diffC ? P : C;
    return true;
}

bool resolveStationaryAppearance(float2 x, float t, bool useHUD, float2 p, float2 c, float2 flow,
                                 bool okP, bool okC, float4 gP, float4 gC, float4 og,
                                 float3 LgP, float3 LgC, float4 op, float4 oc, float4 o15,
                                 out float4 color) {
    color = 0;
    float2 displacement = p - c;
    float distance2 = dot(displacement, displacement);
    // La trayectoria material se mueve bastante más que el borde visible.
    if (!(okP || okC) || distance2 < 64 || dot(flow, flow) > .0625 * distance2) return false;
    if (peak(abs(op.rgb - oc.rgb)) > .135 && peak(o15.rgb)<.81) return false;
    float2 motion = qmotion(x), mismatch = displacement - motion;
    float motion2 = dot(motion, motion);
    // En una superficie con flujo uniforme, una coincidencia en pantalla puede ser solo periodicidad.
    if (dot(mismatch, mismatch) < max(4.0, .01 * max(distance2,motion2))) return false;
    float4 realP = loadP(useHUD, int2(x)), realC = loadC(useHUD, int2(x));
    float4 screen = lerp(realP, realC, t);
    float error = peak(abs(realP.rgb-realC.rgb));
    // Conserva una banda luminosa cuando el contraste existe en ambos
    // reales y en la coincidencia óptica de la superficie lenta.
    if (peak(min(min(realP.rgb,realC.rgb),o15.rgb)-og.rgb)>.38 &&
        distance2 > 9*max(1.0,motion2) && dot(flow,flow) < 16) {
        color = screen;
        return true;
    }
    if (error > .074) return false;
    // RAW 23357. En el contacto rueda/suelo ambos extremos proyectados pueden
    // ser asfalto iluminado. El neumático se mueve mucho menos en ambos reales
    // y su apariencia en x coincide con la óptica. Comprueba a resolución completa
    // porque el filtro de luz incluye el suelo al lado del borde.
    // En la banda del neumático, un solo extremo válido también puede traer
    // asfalto. Comprueba la discrepancia real y la velocidad de ambas capas.
    [branch] if (error < .045 && dot(flow,flow) < 1 &&
        distance2 > 9 * max(1.0,motion2) && peak(abs(o15.rgb-screen.rgb)) < .035 &&
        peak(abs(og.rgb-screen.rgb)) > .09) {
        float2 previous = prevMotionAt(x);
        if (9 * dot(previous,previous) < distance2) {
            color = screen;
            return true;
        }
    }
    if (peak(abs(lpAtP(x) - lpAtC(x))) > .042) return false;
    float3 discrepancy = screen.rgb - og.rgb;
    if (min(discrepancy.r,min(discrepancy.g,discrepancy.b)) < .027 ||
        peak(discrepancy) < .048 || peak(abs(o15.rgb - screen.rgb)) > .10) return false;
    float2 history = prevMotionAt(x) - motion;
    if (dot(history, history) > .0625 * max(1, motion2)) return false;
    // Un patrón repetido puede coincidir en pantalla y seguir el movimiento del suelo.
    // Verifica ambas direcciones con los originales para mantener su reproyección.
    float2 nativeP = x + motion, nativeC = x - motion;
    [unroll] for (int i = 0; i < 2; ++i) nativeC = x - motionLinear(nativeC);
    if (inside(nativeP) && inside(nativeC) &&
        peak(abs(srcP(useHUD,nativeP).rgb - realC.rgb)) < .052 &&
        peak(abs(srcC(useHUD,nativeC).rgb - realP.rgb)) < .052) return false;
    // Comprueba si el color arrastrado sigue en el mismo sitio en ambos reales.
    // Así la óptica solo gana con evidencia de que la apariencia no sigue a la geometría.
    bool stationaryP = okP && inside(p) && peak(abs(gP.rgb - og.rgb)) < .076 &&
                       peak(abs(gP.rgb - srcC(useHUD,p).rgb)) <= .097 && peak(abs(LgP-lpAtC(p))) <= .065;
    bool stationaryC = okC && inside(c) && peak(abs(gC.rgb - og.rgb)) < .076 &&
                       peak(abs(gC.rgb - srcP(useHUD,c).rgb)) <= .097 && peak(abs(LgC-lpAtP(c))) <= .065;
    if (!stationaryP && !stationaryC) return false;
    color = peak(abs(o15.rgb - screen.rgb)) < .046 ? o15 : screen;
    return true;
}

bool revealedBackground(float2 x, float2 c, float2 sc, float t, uint key, bool useHUD,
                        out float4 color, out bool continuous) {
    color = float4(0, 0, 0, 0);
    continuous = false;
    // Solo en huecos del barrido: una proyección directa ya dispone de geometría del juego.
    if ((key & 1u) == 0 || !inside(c)) return false;
    float2 v = unpackFlow(lvV[0][gridCell(x, grid())]);
    float speed2 = dot(v, v);
    float minSpeed = 48 * silhouetteScale();
    if (speed2 < minSpeed * minSpeed) return false;

    // La profundidad de un hueco se hereda de otra celda. Usa aquí la capa que se ve
    // en C, y comprueba que su vector coincide con el del fondo propagado.
    float localZ = closeness(currDepth, x);
    float2 native = qmotion(x);
    float2 delta = native - v;
    if (localZ <= 1e-6 || dot(delta, delta) > .09 * speed2) return false;
    // La geometría y el flujo óptico pueden caer en lados distintos de un mismo borde.
    float2 offset = sc - c;
    bool opticalBlocked = dot(offset, offset) <= .0625 * speed2 && blocksBackground(sc, v, speed2, localZ);
    if (!opticalBlocked && !blocksBackground(c, v, speed2, localZ)) return false;

    float2 refined;
    if (continueBackgroundMotion(x, t, localZ, native, v, refined)) {
        float2 p = x + t * refined, q = x - (1 - t) * refined;
        if (matchesPreviousBackground(p, refined, localZ) && inside(q)) {
            // Comprueba el otro extremo de la trayectoria. Toda la franja usa P para
            // evitar una costura entre dos fotogramas cuando C vuelve a mostrar el asfalto.
            float z = closeness(currDepth, q);
            float2 mismatch = motionLinear(q) - refined;
            float refined2 = dot(refined, refined);
            bool visible = abs(z - localZ) <= .12 * localZ && dot(mismatch, mismatch) <= .0036 * refined2;
            if (visible || blocksBackground(q, refined, refined2, localZ)) {
                color = srcP(useHUD, p);
                continuous = true;
                return true;
            }
        }
    }
    // Conserva la reparación de la cabeza si la superficie no permite estimar un gradiente.
    float2 donor = x + t * v;
    if (!matchesPreviousBackground(donor, v, localZ)) return false;
    color = srcP(useHUD, donor);
    return true;
}

bool silhouetteAnchor(float2 x, float t, out float2 ap, out float2 ac, out float2 movement) {
    float2 mp = prevMotionAt(x), mc = qmotion(x);   // Punto: no mezcla moto y asfalto en una discontinuidad.
    movement = .5 * (mp + mc);
    float local = length(movement) / silhouetteScale();
    ap = x;
    ac = x;
    if (max(length(mp), length(mc)) < 42 * silhouetteScale()) {
        // Dentro de la moto seguida, alinea el desplazamiento pequeño que comparten las dos imágenes.
        if (dot(mp, mc) >= 0 && length(mp - mc) <= 16 * silhouetteScale()) {
            ap += t * movement;
            ac -= (1 - t) * movement;
        } else {
            movement = float2(0, 0);   // La rueda puede girar sin cambiar el sitio de su silueta.
        }
    } else if (local < 22 || dot(mp, mc) < .55 * length(mp) * length(mc)) {
        return false;   // Los vectores contradicen una colocación estable en este punto.
    }
#if SILU_CERCA
    else {
        // Suelo rápido que coincide en P y C en el mismo sitio: una raya repetida que avanzó justo
        // una vez su separación. Solo es silueta si cerca hay algo que sigue a la cámara (moto, rueda).
        bool near = false;
        float slow2 = 42 * 42 * silhouetteScale() * silhouetteScale();
        [loop] for (uint ring = 1; ring <= 3 && !near; ring++) {
            float rr = SILU_CERCA_R * silhouetteScale() * ring / 3;
            [unroll] for (uint d = 0; d < 8; d++) {
                float2 q = x + rr * float2(cos(d * 0.785398), sin(d * 0.785398));
                float2 mq = qmotion(clamp(q, 0, float2(size) - 1));
                near = near || dot(mq, mq) < slow2;
            }
        }
        if (!near) return false;
    }
#endif
    if (!inside(ap) || !inside(ac)) return false;
    float zp = closeness(prevDepth, ap), zc = closeness(currDepth, ac);
    return min(zp, zc) > 1e-6 && max(zp, zc) < 1.19 * min(zp, zc);   // Debe verse la misma capa.
}

bool crossesSilhouette(float2 x, float2 tap, float2 native, float2 movement,
                       float3 anchor, float tolerance, bool previous) {
    float scale = silhouetteScale();
    if (!inside(tap) || length(tap - x) < 2 * scale) return false;
    float speed = length(movement);
    if (speed > 22 * scale && dot(native, movement) < .45 * dot(movement, movement)) return true;
    if (speed <= 22 * scale && length(native - movement) > 32 * scale) return true;
    float3 p = lpAtP(tap), c = lpAtC(tap);
    float contrast = dot(abs((previous ? p : c) - anchor), float3(1,1,1)) / 3;
    // Si el contorno existe en las dos imágenes en el sitio del donante, arrastrarlo duplica su forma.
    return contrast > .01075 * tolerance && peak(abs(p - c)) < .028 * tolerance + .65 * contrast;
}

uint classifySilhouette(float2 x, float t, bool useHUD, float2 p, float2 c, bool okP, bool okC,
                        float2 sp, float2 sc, float2 flow) {
    float displacement = max(length(flow), max(okP ? length(p - x) : 0, okC ? length(c - x) : 0));
    if (displacement < 2 * silhouetteScale()) return 0;   // Ninguna ruta transporta una silueta en este punto.
    float2 ap, ac, movement;
    if (!silhouetteAnchor(x, t, ap, ac, movement)) return 0;
    float3 lp = lpAtP(ap), lc = lpAtC(ac);
    float3 anchor = lerp(lp, lc, t);
    float tolerance = max(1.0, peak(abs(anchor)));
    // Contrasta formas en paso bajo y confirma a resolución completa antes de proteger el píxel.
    if (peak(abs(lp - lc)) >= .059 * tolerance ||
        peak(abs(srcP(useHUD, ap).rgb - srcC(useHUD, ac).rgb)) >= .19 * tolerance) return 0;

    bool geo = (okP && crossesSilhouette(x, p, prevMotionAt(p), movement, anchor, tolerance, true)) ||
               (okC && crossesSilhouette(x, c, qmotion(c), movement, anchor, tolerance, false));
    float speed = length(movement);
    bool wrongFlow = speed > 22 * silhouetteScale()
        ? dot(flow, movement) < .55 * speed * speed || length(flow - movement) > .72 * speed
        : length(flow - movement) > 32 * silhouetteScale();
    bool opt = wrongFlow ||
               crossesSilhouette(x, sp, prevMotionAt(sp), movement, anchor, tolerance, true) ||
               crossesSilhouette(x, sc, qmotion(sc), movement, anchor, tolerance, false);
    return SIL_ANCHOR | (geo ? SIL_GEO : 0u) | (opt ? SIL_OPT : 0u);
}

void bypassComposition(uint2 id, float4 color, uint reason) {
    // Los vecinos de composeB esperan ceros cuando este píxel ya trae su resultado.
    rec[0][id] = 0;
    rec[1][id] = 0;
    rec[2][id] = 0;
    rec[3][id] = 2u | reason;
    result[id] = color;
}

// pase A: geometria, busqueda y luz en cada pixel; guarda colores y registros para los pases B
[numthreads(8, 8, 1)]
void composeA(uint3 id : SV_DispatchThreadID, uint lane : SV_GroupIndex) {
    if (any(id.xy >= size)) return;
    uint votes = frameDecision[uint2(0, 0)];
    uint hudMatches = (votes >> 16) & 255u;
    bool useHUD = hudMatches >= 6;
    bool cut = (votes & 255u) >= 8;
    float4 original = currColor.Load(int3(id.xy, 0));
    if (reset || cut) {
        bypassComposition(id.xy, original, reset ? DBG_RESET : DBG_CUT);
        return;
    }
#if MENU_ON
    // FG14: el menú desplazado se conserva entero. Su fondo sin HUD no representa lo que se ve.
    if (cleanPair && hudMatches <= 1) {
        bypassComposition(id.xy, original, DBG_MENU);
        return;
    }
#endif
    if (useHUD) {
        float3 scene = currClean.Load(int3(id.xy, 0)).rgb;
        if (peak(abs(original.rgb - scene)) > .003 + .004 * peak(abs(scene))) {
            bypassComposition(id.xy, original, DBG_HUD);
            return;
        }
    }
    float t = phaseTime();
    float2 x = float2(id.xy) + .5;
    // --- geometria
    float4 gC = 0, gP = 0, og = 0;
    bool okC = false, okP = false;
    float D = 0;
    uint key = 0;
    float2 c = x, p = x;
    bool exitHole = false;
    if (flags & 1u) geoResolve(x, t, useHUD, gC, gP, og, okC, okP, D, key, c, p, exitHole);
    // --- geometria: textura (normalizada por su luz) y luz de sus dos muestras
    float3 LgC = lpAtC(c), LgP = lpAtP(p);
    float3 nC = (gC.rgb + .03) / (LgC + .03), nP = (gP.rgb + .03) / (LgP + .03);
    float texRaw = peak(abs(nC - nP));
    bool direct = false;
    [branch] if ((flags & 3u) == 3u && !exitHole && inside(p)) {
        // P es la única vista del fondo quieto que C acaba de tapar.
        bool stillP = false;
        [branch] if (key & 1u) {
            float2 m = prevMotionAt(x);
            stillP = dot(m,m) < .01 && closeness(currDepth,x) > 1.25 * closeness(prevDepth,x);
            if (stillP) og = loadP(useHUD, int2(x));
        }
        direct = stillP || (okC && (key & 1u) == 0u &&
            directSurface(x, p, c, D, okP, peak(abs(gC.rgb-gP.rgb))));
    }
    // Una sombra que viaja con la cámara queda en x mientras el suelo se desplaza.
    // Dos muestras del mismo asfalto iluminado pueden coincidir fuera de ella.
    // Solo reabre la composición si ambos reales mantienen la zona oscura y la
    // óptica se mueve mucho menos que la geometría. Una raya de color sigue su plano.
    float3 loss = original.rgb-og.rgb;
    // RAW 4429. Al proyectar dos zonas oscuras sobre asfalto iluminado
    // se pierde el hueco de luz. Una sombra atenúa los tres canales,
    // con menos caída en azul. La pintura repetida puede engañar al flujo.
    bool checkDark = loss.r > .055 && loss.b > .42*loss.r && loss.b < .88*loss.r &&
                     loss.g > loss.b && loss.g < 1.12*loss.r;
    bool checkShade = direct && okP && okC && (checkDark || all(loss < -.06));
    float2 f = 0;
    if (!direct || checkShade || (flags & 4u)) f = fAt(x);
    [branch] if (checkShade) {
        float2 v = p-c;
        float speed2 = dot(v,v);
        if (speed2 >= 64 && dot(f,f) < .0625*speed2 &&
            followsSurface(v,qmotion(x),speed2) && abs(closeness(currDepth,x)-D) < .12*D) {
            float4 before = loadP(useHUD,int2(x));
            if (checkDark) {
                if (peak(abs(lpAtP(x)-lpAtC(x))) < .05)
                    og = lerp(before,original,t);
            } else if (peak(abs(before.rgb-original.rgb)) < .09) direct = false;
        }
    }
    // Los vecinos de composeB aún necesitan texRaw. Solo el diagnóstico pide
    // también el candidato óptico cuando ya se conoce el resultado.
    [branch] if (direct) {
        rec[0][id.xy] = pack2(texRaw, 0);
        rec[1][id.xy] = 0;
        rec[2][id.xy] = 0;
        rec[3][id.xy] = DBG_DIRECT | DBG_PAINT;
        result[id.xy] = og;
        if ((flags & 4u) == 0u) return;
    }
    // --- busqueda: vector de media resolucion, muestras a resolucion completa (como LS15)
    float2 sp = x + t * f, sc = x - (1 - t) * f;
    float4 a = srcP(useHUD, sp), b = srcC(useHUD, sc);
    bool pin = all(sp >= 0) && all(sp <= float2(size)), cin = all(sc >= 0) && all(sc <= float2(size));
    float err = peak(abs(a.rgb - b.rgb));
    bool chooseDonor = pin == cin && err > .1;
    bool checkStill = dot(f, f) < 4;
    float still = 0, stillLum = 0;
    // La ventana 3×3 solo influye cuando hay empate por luminancia o el flujo es casi nulo.
    [branch] if (chooseDonor || checkStill) {
        [unroll] for (int sy = -1; sy <= 1; sy++)
            [unroll] for (int sx = -1; sx <= 1; sx++) {
                int2 q = int2(id.xy) + int2(sx, sy);
                float3 pq = loadP(useHUD, q).rgb, cq = loadC(useHUD, q).rgb;
                still = max(still, peak(abs(pq - cq)));
                stillLum += dot(lerp(pq, cq, t), LUMW) / 9;
            }
    }
    float wc = t;
    if (pin != cin) wc = cin ? 1.0 : 0.0;
    else if (chooseDonor) {
        float alone = abs(dot(b.rgb, LUMW) - stillLum) < abs(dot(a.rgb, LUMW) - stillLum) ? 1.0 : 0.0;
        wc = lerp(t, alone, saturate((err - .1) / .1));
    }
    float4 o15 = lerp(a, b, wc);
    if (checkStill && still < .02) o15 = lerp(loadP(useHUD, int2(id.xy)), loadC(useHUD, int2(id.xy)), t);
    if ((flags & 1u) == 0) {
        bypassComposition(id.xy, o15, DBG_NODEPTH | (useHUD ? DBG_CLEAN_COLOR : 0u));
        return;
    }
    // --- busqueda: validez y luz en grande
    bool inC = inside(sc), inP = inside(sp);
    float zsc = closeness(currDepth, sc), zsp = closeness(prevDepth, sp);
    // vector de la busqueda mucho mas largo que el movimiento del juego en ese sitio: encaje por casualidad (suelo liso o
    // rayas repetidas con mucho movimiento) -> la busqueda no vale ahi
    bool okf = length(f) <= FMAX_K * length(p - c) + FMAX_B;
    bool vC = okf && inC && !farther(zsc, D) && key != 0, vP = okf && inP && !farther(zsp, D) && key != 0;
    float3 LsP = lpAtP(sp), LsC = lpAtC(sc);
    // la busqueda coincide consigo misma: en grande, o a resolucion completa (en el borde nitido de una sombra la luz en
    // grande de sus dos lecturas difiere aunque las dos esten en el mismo sitio de la sombra)
    bool sCons = peak(abs(lg3(LsP) - lg3(LsC))) < SC_T || err < SCF_T;
    bool bothS = vC && vP && sCons;
    float3 Lt = bothS ? lerp(LsP, LsC, t) : ((vP && !inC) ? LsP : LsC);
    bool hasL = bothS || (vP && !inC) || (vC && !inP);
    uint meta = 0;
    if (flags & 4u) {
        meta = (okP ? DBG_GP : 0u) | (okC ? DBG_GC : 0u) |
            (vP ? DBG_OP : 0u) | (vC ? DBG_OC : 0u) |
            ((key & 1u) ? DBG_FILLED : 0u) | (key == 0u ? DBG_MISSING : 0u) |
            (exitHole ? DBG_EXIT : 0u) | (useHUD ? DBG_CLEAN_COLOR : 0u);
    }
    if (direct) {
        rec[3][id.xy] = meta | DBG_DIRECT | DBG_PAINT;
        storeColor(0, id.xy, og);
        storeColor(1, id.xy, og);
        storeColor(2, id.xy, o15);
        uint view = diagnosticView();
        if (view == 33u) col[1][id.xy] = 0u;
        if (view == 1u || view == 18u) col[1][id.xy] = 255u;
        return;
    }
    // luz quieta en pantalla (sombra de algo que va con la camara: la moto), comprobada en tres sitios: en este pixel y en
    // los sitios de las muestras del juego, P y C tienen la misma luz en el mismo sitio de la pantalla (una raya pintada
    // que se mueve con el suelo no lo cumple en sus fuentes). Con una sola muestra del juego basta su sitio. Esa es la luz
    // en t (la busqueda puede seguir el grano del asfalto dentro de la sombra y traer suelo iluminado)
    bool useS = false;
    bool preserveMovingTexture = false;
    float difS = 0;
    {
        float3 lsP = lpAtP(x), lsC = lpAtC(x);
        float3 Ls = lerp(lsP, lsC, t), Lg = lerp(LgP, LgC, t);
        float3 logScreenP = lg3(lsP), logScreenC = lg3(lsC), logScreen = lg3(Ls);
        float3 logGeoP = lg3(LgP), logGeoC = lg3(LgC);
        bool cX = peak(abs(logScreenP - logScreenC)) < SST_T;
        // La prueba de tres sitios solo admite luz quieta si primero coincide en x.
        [branch] if (cX && (okP || okC)) {
            float3 lref = okP && okC ? Lg : (okC ? LgC : LgP);
            float3 dd = logScreen - lg3(lref);
            bool shade = (max(dd.r, max(dd.g, dd.b)) < -SSTP_T || min(dd.r, min(dd.g, dd.b)) > SSTP_T);
#if SSTQ_ON
            float3 ad = abs(dd);
            shade = shade && min(ad.r, min(ad.g, ad.b)) > SSTQ_A * max(ad.r, max(ad.g, ad.b)) &&
                    ad.b <= SSTQ_B * ad.r;
#endif
            if (shade && peak(abs(dd)) > .06) {
                bool agreesP = !okP || peak(abs(logGeoP - lg3(lpAtC(p)))) < SST_T;
                bool agreesC = !okC || peak(abs(lg3(lpAtP(c)) - logGeoC)) < SST_T;
                useS = agreesP && agreesC;
            }
        }
#if SSTS_ON
        // La óptica puede reconocer las rayas repetidas que engañan a la luz quieta.
        if (useS && bothS && peak(abs(logScreen - lg3(lerp(LsP, LsC, t)))) > SSTS_T) useS = false;
#endif
        bool movingShadow = cX && okC && okP && vC && vP;
        bool attached = false;
#if SSTA_ON
        // Solo seguimos la textura si su resultado puede vetar una sombra o proteger pintura.
        float range = max(1.0, max(peak(abs(gP.rgb)), peak(abs(gC.rgb))));
        bool paint = (flags & 2u) && okP && okC && inside(p) && inside(c) &&
                     peak(abs(gP.rgb - gC.rgb)) <= GEOC_B * range;
        [branch] if (useS || movingShadow || paint) {
            float2 ma = motionLinear(x);
            if (dot(ma, ma) > SSTA_MV * SSTA_MV &&
                peak(abs(logScreenC - lg3(lpAtP(x + ma)))) < SST_T) {
                float2 qa = x - ma;
                [unroll] for (uint ia = 0; ia < SSTA_IT; ia++) qa = x - motionLinear(qa);
                attached = peak(abs(logScreenP - lg3(lpAtC(qa)))) < SST_T;
            }
        }
        // RAW 4538. La pintura repetida puede coincidir en pantalla.
        // Si los donantes viajan con la superficie y observan el mismo
        // cambio de color, el ancla de silueta no debe volver a copiarla.
        float3 delta = Ls-Lg;
        // Una raya blanca también cambia de color al pasar bajo la
        // sombra de la moto (336). Reserva este veto para pintura cálida.
        bool warm = max(Ls.r-Ls.b,Lg.r-Lg.b) > .06;
        bool material = warm && peak(delta)+peak(-delta) > .105 && peak(abs(lsP-lsC)) < .09;
        float2 v = p-c;
        if (paint && material && dot(v,v)>64 && (key & 1u)==0u &&
            followsSurface(v,qmotion(x),dot(v,v))) attached = true;
        if (attached) useS = false;
        preserveMovingTexture = attached && paint;
#endif
        // Una sombra que se mueve debe coincidir también en óptica y cambiar los tres canales.
        if (!useS && !attached && movingShadow && peak(abs(lg3(LsP) - lg3(LsC))) < SST_T &&
            peak(abs(lg3(lerp(LsP, LsC, t)) - logScreen)) < SST_T) {
            float3 dl = logScreen - lg3(Lg);
            bool dk = max(dl.r, max(dl.g, dl.b)) < -SSTB_A && dl.b - dl.r > SSTB_B;
            bool br = min(dl.r, min(dl.g, dl.b)) > SSTB_A && dl.r - dl.b > SSTB_B;
            useS = dk || br;
#if SSTQ_ON
            float3 adl = abs(dl);
            useS = useS && min(adl.r, min(adl.g, adl.b)) > SSTQ_A * max(adl.r, max(adl.g, adl.b));
#endif
        }
#if !RUTA_LUZQUIETA
        useS = false;
#endif
        if (useS) {
            float dP = okP ? peak(abs(logScreen - logGeoP)) : 0;
            float dC = okC ? peak(abs(logScreen - logGeoC)) : 0;
            difS = max(dP, dC);
            Lt = Ls;
            hasL = true;
        }
    }
    float both = (okC && okP) ? 1.0 : 0.0, oneC = (okC && !okP) ? 1.0 : 0.0, oneP = (okP && !okC) ? 1.0 : 0.0;
    float lt = dot(Lt, LUMW), lP = dot(LgP, LUMW), lC = dot(LgC, LUMW), den = lC - lP;
    float wl = saturate((lt - lP) / (abs(den) < 1e-4 ? 1e-4 : den));
    float lightChg = ramp(peak(abs(lg3(LgC) - lg3(LgP))), .06, .12);
    float wb = both * (t + lightChg * (wl - t)) + oneC;
    float4 gbase = lerp(gP, gC, wb);
    float3 Lb = lerp(LgP, LgC, wb);
    float3 gain = clamp((Lt + .03) / (Lb + .03), 1 / GMAX, GMAX);
    float4 relit = float4(gbase.rgb * gain, gbase.a);
    // --- confianza: solo consulta el campo cuando puede cambiar una mezcla.
    bool nvC = vC && !nearer(zsc, D), nvP = vP && !nearer(zsp, D);
    bool sv1 = (nvP && (nvC || !inC)) || (nvC && (nvP || !inP));
    bool nada = !okC && !okP;
    // lo que sale (o entra) por el borde: la otra imagen no puede tenerlo y la busqueda no se puede comprobar -> geometria
    bool cOut = any(c < 0) || any(c >= float2(size)), pOut = any(p < 0) || any(p >= float2(size));
    bool singleOutside = (okP && !okC && cOut) || (okC && !okP && pOut);
    // las dos muestras del juego tienen el mismo color: el punto va pegado y con la misma luz en P y en C; no hay nada que
    // re-iluminar ni que buscar (rayas pintadas que se acercan: la luz en grande engana por el cambio de tamano)
    float gm = both * (1 - ramp(peak(abs(gC.rgb - gP.rgb)), GEOC_A, GEOC_B)) * (useS ? 0.0 : 1.0);
    bool litOverride = useS && difS > SSTD_T;
    bool needsLightTrust = !litOverride && hasL && !nada && !singleOutside && gm < 1;
    bool holeOptical = key != 0 && (key & 1u) != 0 && inC && inP && vC && vP && sCons && err < .06;
    bool singleOptical = sv1 && (oneC + oneP > 0);
    float trC = 0, trP = 0, trS = 0;
    [branch] if (needsLightTrust || holeOptical || singleOptical) {
        if (okC) trC = trustCAt(c);
        if (okP) trP = trustPAt(p);
        if (needsLightTrust || holeOptical)
            trS = max(trustAt(x), max(trC * wb, trP * (1 - wb)));
    }
    float Uraw = litOverride ? 1.0 : (needsLightTrust ? trS * (1 - gm) : 0.0);
#if GSH_ON
    // con una sola muestra del juego (franja junto a lo que se mueve: el fondo que aparece al lado del personaje), la luz
    // de la busqueda solo vale si el cambio tiene forma de sombra (los tres colores juntos y en proporcion parecida). Si
    // no, la busqueda esta leyendo otro material (el asfalto gris que sigue al personaje sobre una raya amarilla del fondo)
    // y re-iluminar con eso deja la raya medio borrada (mancha amarilla transparente)
    [branch] if (Uraw > 0 && oneC + oneP > 0) {
        float3 dg = lg3(Lt) - lg3(Lb), ag = abs(dg);
        bool shp = (max(dg.r, max(dg.g, dg.b)) < 0 || min(dg.r, min(dg.g, dg.b)) > 0) &&
                   min(ag.r, min(ag.g, ag.b)) > GSH_K * max(ag.r, max(ag.g, ag.b));
        if (max(ag.r, max(ag.g, ag.b)) > .06 && !shp) Uraw = 0;
    }
#endif
    float singleTerm = singleOptical ? oneC * trC + oneP * trP : 0.0;
#if EXW_ON
    // lo que sale por el borde de C: la muestra de P sola no se puede comprobar; la busqueda (comprobada en las dos
    // imagenes) manda dentro de la zona (probado lo contrario, que la muestra de P mande: algo peor)
    if (exitHole && okP) singleTerm = 1;
#endif
    storeColor(0, id.xy, og);
    storeColor(1, id.xy, relit);
    storeColor(2, id.xy, o15);
    rec[0][id.xy] = pack2(texRaw, Uraw);
    rec[1][id.xy] = pack2(both * (bothS ? 1.0 : 0.0) * (1 - gm), singleTerm);
    // para los pases B: donde la geometria lo explica todo (dos muestras, misma luz, y la textura se mira alli) no se
    // re-ilumina; y cuanto difieren las dos muestras del juego (una tapada sin que la profundidad lo vea)
    rec[2][id.xy] = pack2(both * (1 - lightChg) * (useS ? 0.0 : 1.0), both * ramp(peak(abs(gC.rgb - gP.rgb)), .15, .3));
    // hueco de la geometria (trayectoria sin comprobar) y la busqueda comprobada en las dos imagenes: la busqueda
    bool holeS = holeOptical && trS > HOLE_TR;
    // Sin un ancla en este píxel, los votos vecinos tampoco pueden activar la sustitución en composeB.
    bool protect = (flags & 2u) != 0;
    uint silhouette = protect && !preserveMovingTexture && RUTA_SILUETA
        ? classifySilhouette(x, t, useHUD, p, c, okP, okC, sp, sc, f) : 0u;
    meta |= (((nada && (vC || vP)) || holeS) ? 1u : 0u) |
            ((vC && vP && err < SILHS_T) ? 4u : 0u) | silhouette;
    if (preserveMovingTexture && (flags & 4u)) meta |= DBG_PAINT;
    // Conserva los registros que leen los vecinos para que la decisión sea local.
    float4 revealed = 0, surface;
    bool continuous;
    [branch] if (!protect || exitHole) {
        rec[3][id.xy] = meta;
        return;
    }
    // La proyección tiene acceso a los reales en el pase B. Mantén
    // intacta la composición de FG31 si no se puede verificar el plano.
    if ((!okC || (key & 1u) || (abs(p.x-c.x)>.04*size.x && abs(p.x-c.x)>2*abs(p.y-c.y))) && midPhase()) meta |= PAN_TEST;
    bool hasReveal = RUTA_REVELADO && !okC &&
                     revealedBackground(x, c, sc, t, key, useHUD, revealed, continuous);
    if (RUTA_TAPADO && resolveCoveredBackground(x, t, useHUD, p, c, okP, okC, sp, sc, gP, gC, o15, LgP, LgC,
                                 hasReveal, revealed, surface)) {
        meta |= DBG_REVEALED;
        storeColor(0, id.xy, surface);
        result[id.xy] = surface;
    } else if (hasReveal) {
        meta |= DBG_REVEALED | ((continuous && (flags & 4u)) ? DBG_CONTINUOUS : 0u);
        storeColor(0, id.xy, revealed);
        result[id.xy] = revealed;
    } else if (RUTA_QUIETA && (meta & 1u) == 0u &&
               resolveStationaryAppearance(x, t, useHUD, p, c, f, okP, okC, gP, gC, og,
                                           LgP, LgC, a, b, o15, surface)) {
        meta |= DBG_SCREEN_APPEARANCE;
        result[id.xy] = surface;
    }
    rec[3][id.xy] = meta;
}

uint packDiagnosticWeights(float geo, float relit, float opt, float real) {
    float4 w = saturate(float4(geo, relit, opt, real)) * 255 + .5;
    return uint(w.x) | (uint(w.y) << 8) | (uint(w.z) << 16) | (uint(w.w) << 24);
}

uint nearbySilhouette(int2 center, uint flagsAtCenter) {
    uint suspects = flagsAtCenter;
    // Une discontinuidades del contorno en las ocho direcciones hasta 8 px a 2560.
    // El centro debe corroborar su propia capa aunque el voto venga de un vecino.
    int radius = max(2, int(8 * silhouetteScale() + .5));
    const int2 directions[8] = {int2(1,0), int2(-1,0), int2(0,1), int2(0,-1),
                                int2(1,1), int2(-1,-1), int2(1,-1), int2(-1,1)};
    [unroll] for (uint i = 0; i < 8; ++i) {
        int2 q = clamp(center + directions[i] * (radius / 2), int2(0, 0), int2(size) - 1);
        int2 r = clamp(center + directions[i] * radius, int2(0, 0), int2(size) - 1);
        suspects |= rec[3][uint2(q)] | rec[3][uint2(r)];
    }
    return suspects;
}
// RAW 4371. El vector anterior pertenece a otro giro. La proyección de
// una superficie plana entre cámaras es una homografía. Reconstrúyela
// con cuatro vectores actuales alrededor de la zona que tapa el actor.
float panDet(float2 u,float2 v) { return u.x*v.y-u.y*v.x; }

// La profundidad tiene menos resolución que el color. En el margen del
// pelo el centro aún puede leer calzada aunque el RGB ya incluya cabeza.
bool panEdge(Texture2D<float> depth, float2 at, float z) {
    float2 h = 2.0*float2(size)/float2(grid());
    float2 dx = float2(h.x,0), dy = float2(0,h.y);
    float horizontal = max(closeness(depth,at+dx),closeness(depth,at-dx));
    float vertical = max(closeness(depth,at+dy),closeness(depth,at-dy));
    return max(horizontal,vertical)>1.3*z;
}

bool panGround(float2 x, bool useHUD, out float4 color) {
    color = 0;
    float2 mc = qmotion(x);
    if (abs(mc.x)<.04*size.x || abs(mc.x)<2*abs(mc.y)) return false;
    float z = closeness(currDepth,x);
    if (z<=1e-6 || abs(z-closeness(prevDepth,x))>.10*z) return false;
    // El bordillo a la altura de la cabeza puede invalidar toda una
    // fila. Usa una zona baja y ancha del campo visual. La quinta muestra
    // en x descarta el modelo donde no coincide con el movimiento nativo.
    float2 lo = float2(size)*float2(.31,.46);
    float2 hi = float2(size)*float2(.69,.60);
    float2 span = hi-lo;
    float2 a = lo+motionLinear(lo);
    float2 b = float2(hi.x,lo.y)+motionLinear(float2(hi.x,lo.y));
    float2 c = float2(lo.x,hi.y)+motionLinear(float2(lo.x,hi.y));
    float2 d = hi+motionLinear(hi);
    float2 e = b-d, f = c-d, w = a-b-c+d;
    float det = panDet(e,f);
    if (abs(det)<.2*span.x*span.y) return false;
    float2 k = float2(panDet(w,f),panDet(e,w))/det;
    // RAW 336 y 39414. La moto también produce movimiento lateral,
    // pero su perspectiva varía sobre todo con la altura. Exige un giro
    // horizontal con el signo opuesto al flujo y visible a ambos lados.
    if (abs(k.x)>.65 || abs(k.x)<max(.045,2*abs(k.y)) || k.x*mc.x>=0) return false;
    if ((a.x-lo.x)*mc.x<=0 || (b.x-hi.x)*mc.x<=0 ||
        (c.x-lo.x)*mc.x<=0 || (d.x-hi.x)*mc.x<=0) return false;
    // La predicción en x debe coincidir con un quinto vector que no entró
    // en el ajuste. Un vehículo o una pared pueden invalidar una esquina.
    float2 u = (b-a)*(1+k.x), v = (c-a)*(1+k.y);
    float2 st = (x-lo)/span;
    float scale = 1+dot(k,st);
    if (scale<.25) return false;
    float2 check = a+(u*st.x+v*st.y)/scale-x-mc;
    // En el bordillo la altura local difiere ligeramente del plano.
    // Tolera ese margen solo cuando el otro extremo queda oculto.
    float error2 = dot(check,check);
    float tolerance2 = 6.25*silhouetteScale()*silhouetteScale();
    if (error2 > max(tolerance2,.000625*dot(mc,mc))) return false;
    // Resolver x=(P(q)+q)/2. La coordenada opuesta se obtiene por simetría.
    float2 q = x-.5*mc;
    [unroll] for (int j=0;j<4;j++) {
        st = (q-lo)/span;
        float2 prev = a+(u*st.x+v*st.y)/max(.25,1+dot(k,st));
        q = x-.5*(prev-q);
    }
    float2 p = 2*x-q;
    if (!inside(q) || !inside(p)) return false;
    float zp = closeness(prevDepth,p), zc = closeness(currDepth,q);
    float2 residual = qmotion(q)-(p-q);
    bool seeC = abs(zc-z)<.25*z && dot(residual,residual)<max(1.0,2.56*tolerance2);
    bool seeP = abs(zp-z)<.25*z;
    if (seeP && !seeC && zc>1.16*z) color = srcP(useHUD,p);
    else if (seeC && !seeP && zp>1.16*z) color = srcC(useHUD,q);
    else if (seeC && seeP && error2 <= tolerance2) {
        float4 P = srcP(useHUD,p), C = srcC(useHUD,q);
        color = lerp(P,C,.5);
        // No promediar el borde de una silueta con una franja despejada.
        [branch] if (peak(abs(P.rgb-C.rgb))>.04) {
            bool nearP = panEdge(prevDepth,p,zp);
            bool nearC = panEdge(currDepth,q,zc);
            if (nearP != nearC) color = nearC ? P : C;
        }
    }
    else return false;
    return true;
}

// pase B: textura comparada en 5x5 -> peso de la busqueda donde la geometria no explica lo que se ve; pesos suavizados
// 3x3 y mezcla final. Todo en memoria compartida (bloque 8x8 con 3 pixeles de margen).
groupshared uint bRec0[14 * 14], bRec1[14 * 14];
groupshared float bA[10 * 10], bI[10 * 10], bU[10 * 10];
[numthreads(8, 8, 1)]
void composeB(uint3 id : SV_DispatchThreadID, uint3 gid : SV_GroupID, uint3 lid : SV_GroupThreadID, uint lane : SV_GroupIndex) {
    bool useHUD = ((frameDecision[uint2(0, 0)] >> 16) & 255u) >= 6;
    int2 base = int2(gid.xy) * 8 - 3;
    uint li = lid.y * 8 + lid.x;
    for (uint k = li; k < 14 * 14; k += 64) {
        uint2 q = uint2(clamp(base + int2(k % 14, k / 14), int2(0, 0), int2(size) - 1));
        bRec0[k] = rec[0][q];
        bRec1[k] = rec[1][q];
    }
    GroupMemoryBarrierWithGroupSync();
    for (uint k2 = li; k2 < 10 * 10; k2 += 64) {
        int2 p = int2(k2 % 10, k2 / 10) + 2;   // en el bloque de 14
        float tex = 0;
        [unroll] for (int dy = -2; dy <= 2; dy++)
            [unroll] for (int dx = -2; dx <= 2; dx++) tex += unpack2(bRec0[(p.y + dy) * 14 + p.x + dx]).x;
        tex *= 1.0 / 25.0;
        float sameTex = 1 - ramp(tex, .06, .12);
        float2 r1 = unpack2(bRec1[p.y * 14 + p.x]);
        float Araw = r1.x * (1 - sameTex);
        bA[k2] = Araw;
        bI[k2] = Araw + r1.y;
        uint2 q2 = uint2(clamp(base + p, int2(0, 0), int2(size) - 1));
        bU[k2] = unpack2(bRec0[p.y * 14 + p.x]).y * (1 - unpack2(rec[2][q2]).x * sameTex);
    }
    GroupMemoryBarrierWithGroupSync();
    if (any(id.xy >= size)) return;
    uint fl = rec[3][id.xy];
    [branch] if (fl & PAN_TEST) {
        float4 ground;
        if (panGround(float2(id.xy)+.5,useHUD,ground)) {
            result[id.xy] = ground;
            if (flags & 4u) {
                uint view = diagnosticView();
                if (view == 33u) col[1][id.xy] = 0u;
                else if (view == 1u || view == 18u)
                    col[1][id.xy] = packDiagnosticWeights(1,0,0,0);
            }
            return;
        }
    }
    if (fl & (2u | DBG_REVEALED | DBG_SCREEN_APPEARANCE | DBG_DIRECT)) return;
    float U = 0, A = 0, inner = 0;
    [unroll] for (int ey = 0; ey <= 2; ey++)
        [unroll] for (int ex = 0; ex <= 2; ex++) {
            uint kk = (lid.y + ey) * 10 + lid.x + ex;
            U += bU[kk];
            A += bA[kk];
            inner += bI[kk];
        }
    U *= 1.0 / 9.0; A *= 1.0 / 9.0; inner *= 1.0 / 9.0;
    float4 og = loadColor(0, id.xy), relit = loadColor(1, id.xy), o15 = loadColor(2, id.xy);
    float4 innerC = lerp(relit, o15, inner);
    float4 outer = lerp(og, o15, STEX * A);
    float4 outc = lerp(outer, innerC, U);
    if (fl & 1u) outc = o15;
    float inc = unpack2(rec[2][id.xy]).y;
    // las dos muestras del juego no son lo mismo (una tapada sin que la profundidad lo vea: rueda que gira y se mueve en
    // pantalla) y la busqueda se comprueba a resolucion completa en las dos imagenes: la busqueda
    if (fl & 4u) outc = lerp(outc, o15, inc);
    // silueta quieta: las dos muestras del juego no son lo mismo (p.ej. el suelo bajo una rueda: misma profundidad, la
    // superficie gira pero la silueta no se mueve) y en este pixel P y C muestran lo mismo, distinto de lo que queda ->
    // eso quieto lo tapa tambien en t
    float realContribution = 0;
    if (RUTA_SILQUIETA && inc > 0) {
        float4 Px = loadP(useHUD, int2(id.xy)), Cx = loadC(useHUD, int2(id.xy));
        float dO = min(peak(abs(outc.rgb - Px.rgb)), peak(abs(outc.rgb - Cx.rgb)));
        // El centro ya está en registros y el máximo solo puede subir.
        float dS = peak(abs(Px.rgb - Cx.rgb));
        [branch] if (dO > .15 && dS < SILH_K * dO) {
            [unroll] for (int sy = -1; sy <= 1; sy++)
                [unroll] for (int sx = -1; sx <= 1; sx++) {
                    if (sx == 0 && sy == 0) continue;
                    int2 q = int2(id.xy) + int2(sx, sy);
                    dS = max(dS, peak(abs(loadP(useHUD, q).rgb - loadC(useHUD, q).rgb)));
                }
        }
        if (dS < SILH_K * dO && dO > .15) {
            outc = lerp(outc, lerp(Px, Cx, phaseTime()), inc);
            realContribution = inc;
        }
    }
    bool protectedSilhouette = false;
    if ((fl & SIL_ANCHOR) != 0) {
        float optical = (fl & 1u) ? 1.0 : (1 - U) * STEX * A + U * inner;
        if (fl & 4u) optical = lerp(optical, 1.0, inc);
        // Solo se sustituye la mezcla si una ruta sospechosa tiene peso visible.
        uint visible = (optical < .90 ? SIL_GEO : 0u) | (optical > .10 ? SIL_OPT : 0u);
        if ((fl & visible) || (nearbySilhouette(int2(id.xy), fl) & visible)) {
            float t = phaseTime();
            float2 ap, ac, movement;
            if (silhouetteAnchor(float2(id.xy) + .5, t, ap, ac, movement)) {
                float4 realP = srcP(useHUD, ap), realC = srcC(useHUD, ac);
                // Una ruta sospechosa puede acertar igualmente. Conserva la textura si el
                // color mezclado ya está dentro del intervalo que muestran ambos originales.
                float3 lo = min(realP.rgb, realC.rgb), hi = max(realP.rgb, realC.rgb);
                float outside = peak(max(lo - outc.rgb, outc.rgb - hi));
                if (outside > .016 * max(1.0, peak(abs(hi)))) {
                    outc = lerp(realP, realC, t);
                    protectedSilhouette = true;
                }
            }
        }
    }
    result[id.xy] = outc;
    // Los colores temporales ya se leyeron. El pase de debug usa este registro después de la captura RAW.
    if (flags & 4u) {
        uint mode = diagnosticView();
        if (mode == 33u) col[1][id.xy] = protectedSilhouette ? 1u : 0u;
        else if (mode == 1u || mode == 18u) {
            // La ranura se recicla después de leer los donantes, solo en las vistas de pesos.
            float geo = (1 - U) * (1 - STEX * A), relit = U * (1 - inner);
            float opt = (1 - U) * STEX * A + U * inner;
            if (fl & 1u) { geo = 0; relit = 0; opt = 1; }
            if (fl & 4u) { geo *= 1-inc; relit *= 1-inc; opt = lerp(opt, 1.0, inc); }
            if (protectedSilhouette) realContribution = 1;
            col[1][id.xy] = packDiagnosticWeights(geo*(1-realContribution), relit*(1-realContribution),
                                                 opt*(1-realContribution), realContribution);
        }
    }
}

// Paletas de FG28 para profundidad, movimiento y validez de donantes.
float3 debugInvalid(uint2 px) { float v = (((px.x+px.y)/6u)&1u) ? .30 : .035; return float3(v,v,v); }
float3 debugDepth(float d, uint2 px) {
    if (!(d>0 && d<1)) return debugInvalid(px);
    // Log scale of normalized closeness, not metric distance: reveals distant road detail.
    float v = saturate((log(max(d,1e-7)) / log(10.0f) + 7.0f)/7.0f);
    return float3(v,v,v);
}
float3 debugMotion(float2 v, uint2 px) {
    float m = length(v);
    if (!(m>=0 && m<1e8)) return float3(1,0,1);
    if (m < .05) return float3(.12,.12,.12);
    float2 n = v/max(m,.001f);
    // Direction: right red, left cyan, down green, up magenta. Logarithmic amplitude.
    float3 rgb = saturate(float3(.5+.5*n.x, .5+.5*n.y, .5-.5*n.x));
    return rgb*(.35+.65*saturate(log(1+m)/log(129.0f)));
}
float3 debugPair(bool p, bool c) {
    if (p && c) return float3(.12,1,.15);
    if (p) return float3(.10,.45,1);
    if (c) return float3(1,.65,0);
    return float3(1,.05,.12);
}
// Número de la vista en la esquina, dibujado sin recursos adicionales.
uint debugDigit(uint d) {
    if(d==0u)return 0x3fu; if(d==1u)return 0x06u; if(d==2u)return 0x5bu; if(d==3u)return 0x4fu;
    if(d==4u)return 0x66u; if(d==5u)return 0x6du; if(d==6u)return 0x7du; if(d==7u)return 0x07u;
    if(d==8u)return 0x7fu; return 0x6fu;
}
bool debugDigitPixel(uint d, uint x, uint y) {
    uint m=debugDigit(d);
    return ((m&1u)!=0 && y<=2u && x>=2u && x<=9u) || ((m&2u)!=0 && x>=9u && y>=2u && y<=8u) ||
           ((m&4u)!=0 && x>=9u && y>=10u && y<=16u) || ((m&8u)!=0 && y>=16u && x>=2u && x<=9u) ||
           ((m&16u)!=0 && x<=2u && y>=10u && y<=16u) || ((m&32u)!=0 && x<=2u && y>=2u && y<=8u) ||
           ((m&64u)!=0 && y>=8u && y<=10u && x>=2u && x<=9u);
}

[numthreads(8, 8, 1)]
void paintSilhouetteDebug(uint3 id : SV_DispatchThreadID) {
    if (any(id.xy >= size)) return;
    uint meta = rec[3][id.xy], mode = diagnosticView();
    bool revealed = (meta & DBG_REVEALED) != 0;
    bool bypass = (meta & 2u) != 0;
    bool geo = (flags & 1u) != 0 && !reset;
    if (mode == 33u) {
        // Máscara de uso real de Silueta única, incluida la recuperación del fondo.
        if (!revealed && (meta & DBG_SCREEN_APPEARANCE) == 0u && (!geo || bypass || col[1][id.xy] == 0u)) return;
        float marker = transfer == 2u ? .51 : .77;
        result[id.xy] = float4(marker, marker, marker, 1);
        return;
    }

    float2 x = float2(id.xy) + .5;
    float4 context = currColor.Load(int3(id.xy, 0));
    float3 rgb = debugInvalid(id.xy);
    bool shade = false, displayColor = false;
    if (mode == 1u || mode == 18u) {
        // La composición conservó el color original del juego en estas rutas.
        if (revealed) rgb = float3(0, 1, 1);
        else if (meta & DBG_SCREEN_APPEARANCE) rgb = float3(1, 1, 1);
        else if (meta & DBG_NODEPTH) rgb = float3(.10, .28, 1);
        else if (bypass) rgb = context.rgb;
        else {
            uint w = col[1][id.xy];
            float3 weight = float3(w & 255u, (w >> 8) & 255u, (w >> 16) & 255u) / 255.0;
            float real = float(w >> 24) / 255.0;
            if (mode == 18u) rgb = weight + float3(real, real, real);
            else if (real >= .62) rgb = float3(1, 1, 1);
            else if (weight.x >= .62) rgb = float3(.08, 1, .12);
            else if (weight.y >= .62) rgb = float3(1, .48, 0);
            else if (weight.z >= .62) rgb = float3(.10, .28, 1);
            else rgb = debugInvalid(id.xy);
        }
        displayColor = bypass && !revealed && (meta & DBG_NODEPTH) == 0;
        shade = !displayColor;
    } else if (mode == 2u || mode == 3u) {
        if (geo) rgb = debugDepth(mode == 2u ? closeness(currDepth, x) : closeness(prevDepth, x), id.xy);
    } else if (mode == 4u || mode == 5u || mode == 9u || mode == 23u) {
        if (geo) {
            uint2 cell = gridCell(x, grid());
            uint key = lvZ[0][cell];
            if (mode == 4u && key) rgb = debugDepth(keyZ(key), id.xy);
            if (mode == 5u) rgb = key == 0u ? float3(1,.05,.05) : ((key & 1u) ? float3(1,.62,0) : float3(.1,1,.2));
            if (mode == 9u && key) rgb = debugMotion(unpackFlow(lvV[0][cell]), id.xy);
            if (mode == 23u) {
                uint occupancy = occ[cell];
                rgb = occupancy ? debugDepth(keyZ(occupancy), id.xy) : float3(1,.05,.05);
            }
        }
    } else if (mode >= 6u && mode <= 8u) {
        if (mode == 6u || !reset)
            rgb = debugMotion(mode == 6u ? qmotion(x) : (mode == 7u ? prevMotionAt(x) : fAt(x)), id.xy);
    } else if ((mode == 10u || mode == 11u) && !bypass) {
        uint pBit = mode == 10u ? DBG_GP : DBG_OP, cBit = mode == 10u ? DBG_GC : DBG_OC;
        rgb = debugPair((meta & pBit) != 0, (meta & cBit) != 0);
        shade = true;
    } else if (mode == 12u) {
        rgb = (meta & DBG_PAINT) ? float3(0,1,1) : context.rgb;
        displayColor = (meta & DBG_PAINT) == 0;
    } else if (mode == 17u && geo && !bypass) {
        rgb = lerp(float3(.05,.15,.95), float3(1,.10,.03), saturate(trustAt(x)));
        shade = true;
    } else if (mode >= 19u && mode <= 21u && !bypass) {
        rgb = loadColor(mode - 19u, id.xy).rgb;
        displayColor = true;
    } else if (mode == 24u) {
        if (meta & DBG_RESET) rgb = float3(1,.05,.05);
        else if (meta & DBG_CUT) rgb = float3(1,.65,0);
        else if (meta & DBG_MENU) rgb = float3(.8,0,1);
        else if (meta & DBG_HUD) rgb = float3(1,1,0);
        else if (meta & DBG_NODEPTH) rgb = float3(.1,.3,1);
        else rgb = float3(.1,.8,.1);
        shade = true;
    } else if (mode >= 27u && mode <= 30u && !bypass) {
        // Solo estas cuatro vistas vuelven a calcular el par geométrico y sus posiciones.
        float4 gc, gp, geometry;
        bool okC, okP, exitHole;
        float depth;
        uint key;
        float2 c, p;
        geoResolve(x, phaseTime(), (meta & DBG_CLEAN_COLOR) != 0, gc, gp, geometry,
                   okC, okP, depth, key, c, p, exitHole);
        bool previous = mode == 27u || mode == 29u;
        bool valid = previous ? okP : okC;
        if (!valid) rgb = float3(1,.05,.05);
        else if (mode < 29u) {
            rgb = previous ? gp.rgb : gc.rgb;
            displayColor = true;
        } else rgb = debugMotion((previous ? p : c) - x, id.xy);
    } else if (mode == 32u && !bypass) {
        if (meta & DBG_CONTINUOUS) rgb = float3(0,1,1);
        else if (revealed) rgb = float3(.25,.48,1);
        else if (meta & DBG_MISSING) rgb = float3(1,0,0);
        else if (meta & DBG_EXIT) rgb = float3(1,0,1);
        else if (meta & DBG_FILLED) rgb = float3(1,.6,0);
        else rgb = float3(.1,1,.1);
        shade = true;
    } else if ((mode == 34u || mode == 35u) && !(meta & (DBG_RESET | DBG_CUT | DBG_MENU | DBG_HUD))) {
        // Enseña la muestra óptica incluso si fue rechazada por profundidad en la vista 11.
        bool previous = mode == 34u;
        float t = phaseTime();
        float2 tap = x + (previous ? t : t - 1) * fAt(x);
        if (inside(tap)) {
            bool clean = (meta & DBG_CLEAN_COLOR) != 0;
            rgb = previous ? srcP(clean, tap).rgb : srcC(clean, tap).rgb;
            displayColor = true;
        }
    }
    if (shade) rgb *= .76 + .24 * saturate(dot(context.rgb, LUMW));
    if (!displayColor && transfer == 2u) rgb *= .58;
    if (id.x < 34u && id.y < 25u) {
        bool ink = false;
        if (id.y >= 3u && id.y < 22u && id.x >= 3u && id.x < 15u)
            ink = debugDigitPixel(mode / 10u, id.x - 3u, id.y - 3u);
        if (id.y >= 3u && id.y < 22u && id.x >= 18u && id.x < 30u)
            ink = debugDigitPixel(mode % 10u, id.x - 18u, id.y - 3u);
        rgb = ink ? float3(1,1,1) * (transfer == 2u ? .58 : 1.0) : float3(.035,.035,.035);
    }
    result[id.xy] = float4(rgb, context.a);
}
