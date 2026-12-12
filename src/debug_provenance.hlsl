// DeltaNova14: generacion de fotogramas desde cero, con todo lo aprendido en DeltaLS, DeltaFSR y DeltaSurface.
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
//   halfDown    imagen actual a media resolucion (media 2x2)
//   lpBox       paso bajo (caja 5x5 a media resolucion): la "luz" en grande
//   lumaLevel0  gris a 1/4 de la media resolucion + pista del juego;  pyrDown, censusPass, search, median: busqueda
//   clearOcc / splatOcc   mapa de ocupacion de P (cada punto de C en su sitio de P, gana el mas cercano)
//   selU, selBlurH, selBlurV   donde la perspectiva explica mejor el pasado que la recta en pantalla (por zonas)
// Por cada fotograma inventado:
//   transport, refine, medianR   (multi frame) campo de la busqueda para el instante t
//   clearZ, splatZ, splatV, pullDown, pushUp   geometria del juego llevada al instante t (con perspectiva) y huecos
//   genVec      vector de la busqueda por pixel (media resolucion)
//   evid, aggT, splatT   pruebas de "pegado", confianza por zonas, confianza en las imagenes fuente
//   composeA, composeB   pintado final
Texture2D<float4> prevColor : register(t0);
Texture2D<float4> currColor : register(t1);
Texture2D<float2> vectors   : register(t2);
Texture2D<float4> prevClean : register(t3);
Texture2D<float4> currClean : register(t4);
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
// Nova15: luz pegada a la pantalla (sombra de lo que sigue la camara: la moto, el personaje)
RWTexture2D<uint>  shK      : register(u91, space1);   // 1/2: estado de sombra de P y de C (8+8 bits, 255 = no se sabe), pruebas, objeto seguido
RWTexture2D<uint>  shQa     : register(u92, space1);   // 1/4: estado sabido en las 4 celdas (P, C), objeto
RWTexture2D<uint>  shQb     : register(u93, space1);   // 1/4: P y C coinciden / no coinciden en el mismo sitio de la pantalla
RWTexture2D<uint>  shQc     : register(u94, space1);   // 1/4: color (log) de P
RWTexture2D<uint>  shQd     : register(u95, space1);   // 1/4: color (log) de C
RWTexture2D<uint>  shZ      : register(u96, space1);   // 1/4: zona (acuerdo medio, cantidad de pruebas)
RWTexture2D<uint>  shF      : register(u97, space1);   // 1/4: estados rellenos, junto al objeto, zona
RWTexture2D<uint>  shN0     : register(u98, space1);   // 1/32: hay objeto seguido
RWTexture2D<uint>  shN1     : register(u99, space1);   // 1/32: cerca del objeto seguido
RWTexture2D<uint>  shL      : register(u100, space1);  // 16x1: factor de sombra (sumas, cuenta), movimiento tipico, cercania del suelo,
                                                        // 6: factor de la imagen anterior, 7: plano valido, 8-10: plano de profundidad
// Delta FG 16: la sombra nueva se guarda aparte y se decide al final, comparando con la imagen de la 14
RWTexture2D<float4> lppC    : register(u101, space1);  // candidato (a < 0 = no hay)
RWTexture2D<uint>  lppD     : register(u102, space1);  // cuanto cambia el candidato respecto a la 14 (asuint)
// FG21 (BIDIR): transporte de P hacia t con propietario unico (SM 6.6: atomicos de 64 bits). FG27: sin camino SM 6.0.
RWStructuredBuffer<uint64_t> ownC : register(u0, space2);   // propietario de la capa C en t: clave en t | indice de origen
RWStructuredBuffer<uint64_t> ownP : register(u1, space2);   // propietario de la capa P en t: clave en t | clase | indice
RWStructuredBuffer<uint64_t> covP : register(u2, space2);   // cobertura en P: escritor de C (cercania en C | indice)
RWTexture2D<uint>   corrS[2] : register(u4, space2);    // FG28 (CORR): donante observado mas cercano (JFA; indice de celda de P)
RWTexture2D<float4> corrZ    : register(u6, space2);    // FG28 (CORR): razon compleja observada en las celdas de P que C ve
RWTexture2D<float4> corrF    : register(u7, space2);    // FG28 (CORR): campo final (re, im, valido, distancia al donante)
RWTexture2D<uint>  donR     : register(u3, space2);   // registro de donante por pixel: clase (0-2), veto (3), D f16 (16-31)
RWTexture2D<uint> dbg[5] : register(u103, space1); // final weights, gP, gC, P offset, C offset (debug only)
SamplerState linearClamp : register(s0);
SamplerState pointClamp  : register(s1);
cbuffer Parameters : register(b0) {
    uint2 size;
    float2 motionToUV;
    float2 motionExtent;
    float2 depthExtent;
    uint reset;
    uint inverted;
    uint featOff;    // FG17Debug2: funciones apagadas en tiempo de ejecucion (bit = apagada)
    uint transfer;
    uint cleanPair;
    uint flags;      // bit 0: hay geometria del juego para esta pareja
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
#define CENSUS_EPS 0.004
#define BETA 2.0
#ifndef SOLO_IMAGEN
#define SOLO_IMAGEN 0
#endif
#define TIE_HINT 0.04

bool FON(uint b) { return ((featOff >> b) & 1u) == 0; }   // FG17Debug2: funcion encendida
// FG21: segundo banco de 16 interruptores en options bits 16..31 (0 = encendido; capturas antiguas = todo encendido)
// 0 BIDIR, 1 PROPC, 2 OKMV2, 3 COMPB2, 4 PDELANTE, 5 PBORDE, 6 PCAJA, 7 PHUECO, 8 PACEL
bool FON2(uint b) { return ((options >> (16u + b)) & 1u) == 0; }
bool bidir() { return FON2(0u) && (flags & 1u) != 0; }
// dt(P->C) / dt(P-1->P) en options bits 0..7 (codigo/64); 0 = intervalos no validos (reset, tiron, historia): sin transporte
float kRatio() { return float(options & 255u) / 64.0; }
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
groupshared uint hdMatch[8];
[numthreads(8, 8, 1)]
void halfDown(uint3 id : SV_DispatchThreadID, uint lane : SV_GroupIndex) {
    // Nova13: la busqueda se hace sobre lo que se VE. Con imagen sin HUD, se usa la limpia solo si esta imagen la
    // cumple (los mismos 8 puntos de prueba que el pintado, que entonces usara las limpias); si no (menu, lista de
    // recompensas, pantalla de inicio: todo lo que se mueve esta en el HUD), la que se ve. Antes la busqueda miraba el
    // fondo quieto del menu y daba vectores 0: el menu salia mezclado (texto doble, rayas arriba y abajo de las cajas)
    bool clean = false;
    if (cleanCurr) {
        if (lane < 8) {
            uint2 loc = uint2((float2((lane % 4) + .5, (lane / 4) + .5) * float2(.25, .5)) * float2(size));
            float3 c = currColor.Load(int3(loc, 0)).rgb;
            hdMatch[lane] = peak(abs(c - currClean.Load(int3(loc, 0)).rgb)) <= .007 + .012 * peak(abs(c)) ? 1u : 0u;
        }
        GroupMemoryBarrierWithGroupSync();
        uint n = 0;
        [unroll] for (uint i = 0; i < 8; i++) n += hdMatch[i];
        clean = n >= 6;
    }
    uint2 hs = hsize();
    if (any(id.xy >= hs)) return;
    float4 acc = float4(0, 0, 0, 0);
    [unroll] for (uint j = 0; j < 4; j++) {
        int2 q = min(int2(id.xy * 2 + uint2(j & 1u, j >> 1)), int2(size) - 1);
        acc += clean ? currClean.Load(int3(q, 0)) : currColor.Load(int3(q, 0));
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
        float err = .5;
        if (pin && cin) {   // OPT O1: fuera de dominio el error es .5 sin muestrear
            float3 p = halfP.SampleLevel(linearClamp, pu, 0).rgb;
            float3 c = halfC.SampleLevel(linearClamp, cu, 0).rgb;
            err = peak(abs(p - c));
        }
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
#ifndef CPPID_ON
#define CPPID_ON 0     // FG21 (D, cPp de sourceT por identidad): desactivado, ver sourceT
#endif
#define BD_IDR 1.5     // FG21: misma superficie entre P y C si la razon de cercanias esta en [1/1.5, 1.5]
#define BD_SUP 0.10    // FG21: apoyo de la velocidad de P: vecinos de la misma superficie con |m_n - m| < 1 + 10 % |m|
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
// el punto de C que va a esta celda: el mas cercano de 3x3 (bordes del objeto de delante)
void sourceRaw(int2 r, uint2 R, out float2 v, out uint key, out float best, out float2 sC, out int2 chosen) {
    float2 toScreen = float2(size) / float2(R);
    best = -1;
    int2 bestN = r;
    [unroll] for (int dy = -1; dy <= 1; dy++)
        [unroll] for (int dx = -1; dx <= 1; dx++) {
            int2 n = clamp(r + int2(dx, dy), int2(0, 0), int2(R) - 1);
            float z = closeness(currDepth, (float2(n) + .5) * toScreen);
            if (z > best) { best = z; bestN = n; }
        }
    chosen = bestN;
    v = motionAt(bestN);
    key = asuint(saturate(best) + 1.0) & ~1u;
    sC = (float2(bestN) + .5) * toScreen;
}
void source(int2 r, uint2 R, out float2 v, out uint key, out float best, out float2 sC) {
    // Only first generated phase (and ordinary 2x) until provider certifies group depth metadata.
    uint ph = (options >> 8) & 7u;
    if ((options & 0x800u) != 0 || ph > 1u) { int2 chosen; sourceRaw(r, R, v, key, best, sC, chosen); return; }
    uint code = selA[uint2(r)] >> 6;
    int2 bestN = code < 9u ? r + int2(int(code % 3u) - 1, int(code / 3u) - 1) : r;
    float2 toScreen = float2(size) / float2(R);
    sC = (float2(bestN) + .5) * toScreen;
    best = code < 9u ? closeness(currDepth, sC) : -1.0;
    v = motionAt(bestN);
    key = asuint(saturate(best) + 1.0) & ~1u;
}
// visibilidad en el instante t: distancia lineal en el tiempo entre P y C (no la de C: el suelo de abajo, muy cerca en C,
// estaba lejos y debajo de la moto poco antes)
uint keyAtT(float best, float cPp, float t) {
    float cPu = clamp(cPp, best / PERSPMAX, best * PERSPMAX);
    float Zt = (1 - t) / max(cPu, 1e-7) + t / max(best, 1e-7);
    float clt = best > 1e-6 ? 1 / Zt : best;
    return asuint(saturate(clt) + 1.0) & ~1u;
}
[numthreads(8, 8, 1)]
void clearOcc(uint3 id : SV_DispatchThreadID) {
    if (any(id.xy >= grid())) return;
    occ[id.xy] = 0;
}
[numthreads(8, 8, 1)]
void splatOcc(uint3 id : SV_DispatchThreadID) {
    uint2 R = grid();
    if (any(id.xy >= R)) return;
    float2 v, sC;
    uint key;
    float best;
    source(int2(id.xy), R, v, key, best, sC);
    key = keyAtT(best, closeness(prevDepth, sC + v), phaseTime());
    float2 toScreen = float2(size) / float2(R);
    float2 tp = ((float2(id.xy) + .5) * toScreen + v) / toScreen - .5;
    int2 b = int2(floor(tp));
    [unroll] for (int j = 0; j < 4; j++) {
        int2 q = b + int2(j & 1, j >> 1);
        if (all(q >= 0) && all(q < int2(R))) InterlockedMax(occ[uint2(q)], key);
    }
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
    int2 chosen;
    sourceRaw(int2(id.xy), R, v, key, best, sC, chosen);
    float cPp = closeness(prevDepth, sC + v);
    int2 delta = chosen - int2(id.xy);
    uint code = best > -1.0 ? uint((delta.y + 1) * 3 + delta.x + 1) : 9u;
    selB[id.xy] = uint(selRaw(sC, v, best, cPp)) | (code << 1);
}
groupshared float selTile[64 + 2 * SELW];
[numthreads(64, 1, 1)]
void selBlurH(uint3 id : SV_DispatchThreadID, uint3 gid : SV_GroupID, uint3 lid : SV_GroupThreadID) {
    uint2 R = grid();
    int x0 = int(gid.x) * 64 - SELW, y = min(int(gid.y), int(R.y) - 1);
    for (uint k = lid.x; k < 64 + 2 * SELW; k += 64)
        selTile[k] = float(selB[uint2(clamp(x0 + int(k), 0, int(R.x) - 1), y)] & 1u);
    GroupMemoryBarrierWithGroupSync();
    if (any(id.xy >= R)) return;
    float acc = 0;
    for (int d = 0; d <= 2 * SELW; d++) acc += selTile[lid.x + d];
    selA[id.xy] = uint(acc) | ((selB[id.xy] >> 1) << 6);
}
[numthreads(1, 64, 1)]
void selBlurV(uint3 id : SV_DispatchThreadID, uint3 gid : SV_GroupID, uint3 lid : SV_GroupThreadID) {
    uint2 R = grid();
    int y0 = int(gid.y) * 64 - SELW, x = min(int(gid.x), int(R.x) - 1);
    for (uint k = lid.y; k < 64 + 2 * SELW; k += 64)
        selTile[k] = float(selA[uint2(x, clamp(y0 + int(k), 0, int(R.y) - 1))] & 63u) / (2 * SELW + 1);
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
    lvZ[0][id.xy] = 0;
    uint2 R = grid();
    if (all(id.xy < R)) occ[id.xy] = 0;   // OPT P1 (FG23d): antes clearOcc (mismo dominio: despacho zw0 x zh0, id < R)
    if (bidir() && all(id.xy < R)) {   // FG21
        uint ix = id.y * R.x + id.x;
        ownC[ix] = 0; ownP[ix] = 0; covP[ix] = 0;
    }
}
void sourceT(int2 r, uint2 R, out float2 v, out uint key, out float2 target, out float al, out float best, out float2 sC, out float rawP) {
    source(r, R, v, key, best, sC);
    float t = phaseTime();
    rawP = closeness(prevDepth, sC + v);
    float cPp = rawP;
    // FG21 (CPPID): la profundidad leida en P solo vale si es de la misma superficie (algo mas cercano en P, como la
    // furgoneta delante del fondo, daba una razon falsa); si no se comprueba, sin cambio de perspectiva
    // probado con la cota 1.5 y con PERSPMAX: rompe bordes de objetos cercanos que se acercan (poste de 6003); pendiente
#if CPPID_ON
    if (bidir() && !(cPp >= best / PERSPMAX && cPp <= best * PERSPMAX)) cPp = best;   // fuera del modelo de la clave
#endif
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
    float best; float2 sC; float rawP;
    sourceT(int2(id.xy), R, v, key, tp, al, best, sC, rawP);
    {   // OPT P1 (FG23d): el escritor de splatOcc (misma fuente, misma P cruda y clave; splatZ no lee occ)
#if CPPID_ON
        uint occKey = keyAtT(best, rawP, phaseTime());
#else
        uint occKey = key;
#endif
        float2 toScreenOcc = float2(size) / float2(R);
        float2 tpOcc = ((float2(id.xy) + .5) * toScreenOcc + v) / toScreenOcc - .5;
        int2 bo = int2(floor(tpOcc));
        [unroll] for (int jo = 0; jo < 4; jo++) {
            int2 qo = bo + int2(jo & 1, jo >> 1);
            if (all(qo >= 0) && all(qo < int2(R))) InterlockedMax(occ[uint2(qo)], occKey);
        }
    }
    int2 b = int2(floor(tp));
    bool bd = bidir();
    uint64_t me = (uint64_t(key) << 32) | uint64_t(id.y * R.x + id.x);
    [unroll] for (int j = 0; j < 4; j++) {
        int2 q = b + int2(j & 1, j >> 1);
        if (all(q >= 0) && all(q < int2(R))) {
            InterlockedMax(lvZ[0][uint2(q)], key);
            if (bd) InterlockedMax(ownC[uint(q.y) * R.x + uint(q.x)], me);   // FG21: propietario unico (clave | indice)
        }
    }
    if (bd) {   // FG21 (A): mapa de cobertura EN P: cada escritor de C marca su punto de P (gana el mas cercano en C)
        float2 toScreen = float2(size) / float2(R);
        int2 bp = int2(floor((sC + v) / toScreen - .5));
        uint64_t mc = (uint64_t(asuint(best)) << 32) | uint64_t(id.y * R.x + id.x);
        if (FON2(13u)) {   // FG22 (COVP): la cercania que P ve en el punto de P del escritor, si es de su superficie (banda de identidad)
            float cPw = rawP;
            mc = (cPw >= best / BD_IDR && cPw <= best * BD_IDR) ? ((uint64_t(asuint(cPw)) << 32) | uint64_t(id.y * R.x + id.x)) : 0;
        }
        if (mc != 0)
        [unroll] for (int j2 = 0; j2 < 4; j2++) {
            int2 q = bp + int2(j2 & 1, j2 >> 1);
            if (all(q >= 0) && all(q < int2(R))) InterlockedMax(covP[uint(q.y) * R.x + uint(q.x)], mc);
        }
    }
}
// FG28 (CORR): modelo unico de correspondencia P->C. El desplazamiento P->C de un punto de P es -z * m (m: su movimiento
// P-1->P; z: numero complejo, escala y giro). z se mide donde C ve el punto (su escritor de C: z = vC / m) y se lleva a
// lo que solo ve P desde los donantes observados de su misma superficie mas cercanos. Sustituye a la razon de tiempos
// del juego (transporte) y a la razon 1 (relleno), que en las 14 capturas fallaban hasta un factor 2.
#define CORR_S 320.0      // en la distancia del JFA, 10 % de cercania = 32 celdas
#define CORR_MAXD 192.0   // sin donante de su superficie a menos de esto (celdas): sin autoridad
float2 cmul(float2 a, float2 b) { return float2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }
float2 cdivz(float2 a, float2 b) { float d = max(dot(b, b), 1e-12); return float2(a.x * b.x + a.y * b.y, a.y * b.x - a.x * b.y) / d; }
bool corrOnT() { return bidir() && (flags & 2048u) != 0; }
bool corrOnR() { return bidir() && (flags & 4096u) != 0; }
bool corrAny() { return bidir() && (flags & 6144u) != 0; }
float corrLogZ(uint2 c, uint2 R) {
    float2 toScreen = float2(size) / float2(R);
    return log(max(closeness(prevDepth, (float2(c) + .5) * toScreen), 1e-12));
}
float corrDist(uint2 p, float lzp, uint s, uint2 R) {
    if (s == 0xffffffffu) return 1e30;
    uint2 c = uint2(s % R.x, s / R.x);
    float2 d = float2(c) - float2(p);
    float dz = CORR_S * (corrLogZ(c, R) - lzp);
    return dot(d, d) + dz * dz;
}
[numthreads(8, 8, 1)]
void corrSeed(uint3 id : SV_DispatchThreadID) {   // z observada (despues de splatZ: covP completo)
    uint2 R = grid();
    if (any(id.xy >= R)) return;
    corrZ[id.xy] = float4(0, 0, 0, 0);
    corrS[0][id.xy] = 0xffffffffu;
    if (!corrAny()) return;
    float2 toScreen = float2(size) / float2(R);
    float2 sq = (float2(id.xy) + .5) * toScreen;
    float cPq = closeness(prevDepth, sq);
    if (!(cPq > 1e-6)) return;
    uint64_t cv = covP[id.y * R.x + id.x];
    if (cv == 0) return;
    float cO = asfloat(uint(cv >> 32));
    if (!(FON2(13u) ? abs(cPq - cO) <= ZSEP * cPq : (cPq >= cO / BD_IDR && cPq <= cO * BD_IDR))) return;   // como transportP
    float2 m = prevMotionAt(sq);
    if (length(m) < 8 * toScreen.x) return;   // sin movimiento propio la razon no se define
    uint ri = uint(cv & 0xffffffffu);
    float2 vr, sCr;
    uint kr2;
    float br;
    source(int2(ri % R.x, ri / R.x), R, vr, kr2, br, sCr);
    float2 z = cdivz(vr, m);
    float a = length(z);
    if (!(a > .125 && a < 8)) return;
    corrZ[id.xy] = float4(z.x, z.y, 1, 0);
    corrS[0][id.xy] = id.y * R.x + id.x;
}
[numthreads(8, 8, 1)]
void corrJfa(uint3 id : SV_DispatchThreadID) {   // radius = paso (celdas); iter = numero de pase (origen = iter & 1)
    uint2 R = grid();
    if (any(id.xy >= R)) return;
    uint src = iter & 1u;
    float lzp = corrLogZ(id.xy, R);
    uint best = corrS[src][id.xy];
    float bd = corrDist(id.xy, lzp, best, R);
    int st = int(radius);
    [unroll] for (int dy = -1; dy <= 1; dy++)
        [unroll] for (int dx = -1; dx <= 1; dx++) {
            if (dx == 0 && dy == 0) continue;
            int2 n = int2(id.xy) + int2(dx, dy) * st;
            if (any(n < 0) || any(n >= int2(R))) continue;
            uint sn = corrS[src][uint2(n)];
            float d = corrDist(id.xy, lzp, sn, R);
            if (d < bd) { bd = d; best = sn; }
        }
    corrS[1 - src][id.xy] = best;
}
[numthreads(8, 8, 1)]
void corrGather(uint3 id : SV_DispatchThreadID) {   // iter = numero de pases del JFA (donde quedo)
    uint2 R = grid();
    if (any(id.xy >= R)) return;
    float4 own = corrZ[id.xy];
    if (own.z > 0) { corrF[id.xy] = float4(own.x, own.y, 1, 0); return; }
    corrF[id.xy] = float4(0, 0, 0, 0);
    if (!corrAny()) return;
    uint fin = iter & 1u;
    uint s0 = corrS[fin][id.xy];
    if (s0 == 0xffffffffu) return;
    float lzp = corrLogZ(id.xy, R);
    if (lzp < -20) return;
    float r = max(4.0, length(float2(uint2(s0 % R.x, s0 / R.x)) - float2(id.xy)));
    if (r > CORR_MAXD) return;
    float lm[25], an[25];
    uint n = 0;
    [loop] for (int j = 0; j < 25; j++) {
        float2 o = float2(float(j % 5) - 2, float(j / 5) - 2) * (.5 * r);
        int2 g = clamp(int2(round(float2(id.xy) + o)), int2(0, 0), int2(R) - 1);
        uint sj = corrS[fin][uint2(g)];
        if (sj == 0xffffffffu) continue;
        uint2 c = uint2(sj % R.x, sj / R.x);
        if (abs(corrLogZ(c, R) - lzp) >= .1) continue;   // otra superficie
        float2 z = corrZ[c].xy;
        lm[n] = log(length(z)); an[n] = atan2(z.y, z.x); n++;
    }
    if (n == 0) return;
    [loop] for (uint a = 1; a < n; a++) {
        float v1 = lm[a], v2 = an[a];
        int b = int(a) - 1;
        [loop] while (b >= 0 && lm[b] > v1) { lm[b + 1] = lm[b]; b--; }
        lm[b + 1] = v1;
        b = int(a) - 1;
        [loop] while (b >= 0 && an[b] > v2) { an[b + 1] = an[b]; b--; }
        an[b + 1] = v2;
    }
    float L = (n & 1u) != 0 ? lm[n / 2] : .5 * (lm[n / 2 - 1] + lm[n / 2]);
    float G = (n & 1u) != 0 ? an[n / 2] : .5 * (an[n / 2 - 1] + an[n / 2]);
    corrF[id.xy] = float4(exp(L) * cos(G), exp(L) * sin(G), 1, r);
}
float2 corrMotionAt(float2 pos) {   // FG28 (CORRR): movimiento de P llevado a P->C (si hay campo); si no, el de FG27
    float2 mp = prevMotionAt(pos);
    if (!corrOnR()) return mp;
    float4 f = corrF[gridCell(pos, grid())];
    return f.z > 0 ? cmul(f.xy, mp) : mp;
}
// FG26 (VELP): la velocidad con la que se lleva P hacia t es la de SU superficie entre P y C, medida en los puntos de esa
// superficie que C si ve (sus escritores de C: desplazamiento real P->C), no la de P-1->P por la razon de tiempos. En NTE
// (45957, vista lateral a 176 km/h) el suelo se movio P-1->P un 25-37 % mas que P->C: con la recta de P el fondo que
// la rueda descubre no llegaba a su hueco (relleno y OCUPA: arco translucido con la forma de la rueda) y la busqueda de
// aceleracion (PACEL) mandaba suelo cercano x2,25 al otro lado (rayas a la derecha de la rueda trasera). Calibra la
// razon lambda = |P->C| / (kr |P-1->P|) con los vecinos certificados de la misma superficie y el mismo modelo de
// movimiento (5x5); si no hay, caminando por la recta del movimiento a los dos lados hasta el primero (sin cruzar otra
// superficie). Si los vecinos que C ve no siguen la recta ni calibrada (giro, cambio de sentido), no se transporta.
// Sin calibracion: como FG25. Interruptor: flags bit 6 (VELP.off).
#define VELP_N 48       // pasos de la caminata por cada lado
#define VELP_ST 10.0    // px de pantalla por paso (hasta 480 px)
float velpWalk(float2 sq, float cPq, float2 m, float lm, float kr, uint2 R, out bool found) {
    float2 u = m / lm;
    float wsum = 0, lw = 0;
    [unroll] for (int sd = 0; sd < 2; sd++) {
        float2 du = sd == 0 ? u : -u;
        [loop] for (uint i = 1; i <= VELP_N; i++) {
            float2 sn = sq + du * (float(i) * VELP_ST);
            if (any(sn < 0) || any(sn >= float2(size))) break;
            float cn = closeness(prevDepth, sn);
            if (abs(cn - cPq) > 2 * ZSEP * cPq) break;   // otra superficie en medio: no se mira a traves
            uint2 n = gridCell(sn, R);
            uint64_t c2 = covP[n.y * R.x + n.x];
            if (c2 == 0) continue;
            float cOn = asfloat(uint(c2 >> 32));
            if (FON2(13u) ? !(abs(cn - cOn) <= ZSEP * cn) : !(cn >= cOn / BD_IDR && cn <= cOn * BD_IDR)) continue;
            float2 mn = prevMotionAt(sn);
            if (length(mn - m) >= 2 + .25 * lm) break;   // otro modelo de movimiento: no calibra
            uint ri = uint(c2 & 0xffffffffu);
            float2 vr, sCr;
            uint k2;
            float br;
            source(int2(ri % R.x, ri / R.x), R, vr, k2, br, sCr);
            float2 km = kr * mn;
            float kk = dot(km, km);
            if (kk < 64.0) break;
            float ln = dot(vr, km) / kk;
            if (length(vr - ln * km) < 2 + .15 * length(vr)) { float w = 1 / (float(i) * VELP_ST); lw += w * ln; wsum += w; }
            break;
        }
    }
    found = wsum > 0;
    return found ? lw / wsum : 1.0;
}
// factor de velocidad del propietario de P. Con VELP, bits 23-29: 0..8 sin calibrar (aceleracion PACEL 1 + n/4);
// 9..127 calibrado: lambda = 2^((n - 73) / 32), de 1/4 a 3,2 (paso 2,2 %)
float velpF(uint lo) {
    if ((flags & 64u) != 0) return 1 + float((lo >> 23) & 63u) / 16;
    uint n = (lo >> 23) & 127u;
    return n < 9u ? 1 + float(n) / 4 : exp(float(int(n) - 73) * (0.693147181 / 32));
}
// FG21: transporte de una celda q de P hacia el instante t con su movimiento propio (P->P-1), velocidad constante.
// Solo si C no la representa (mapa de cobertura en P, identidad por la razon de cercanias). La velocidad es una hipotesis:
// necesita apoyo de vecinos de la misma superficie, y los vecinos que C si representa (su movimiento real P->C) no pueden
// contradecir la recta (frenada, giro, cambio de sentido). Clase: 2 = en C sale de la pantalla, 1 = dentro (se valida al
// leer con C). Propietario: clave en t (64 bits: 32 de cercania | clase, velocidad comprobada, indice).
void transportP(int2 q, uint2 R) {
    float kr = kRatio();
    if (kr <= 0 || R.x * R.y > 8388608u) return;   // FG22: el indice del propietario de P tiene 23 bits
    float2 toScreen = float2(size) / float2(R);
    float2 sq = (float2(q) + .5) * toScreen;
    float cPq = closeness(prevDepth, sq);
    if (!(cPq > 1e-6)) return;   // sin profundidad (cielo): no se transporta
    uint64_t cv = covP[uint(q.y) * R.x + uint(q.x)];
    if (cv != 0) {
        float cO = asfloat(uint(cv >> 32));
        if (FON2(13u) ? abs(cPq - cO) <= ZSEP * cPq : (cPq >= cO / BD_IDR && cPq <= cO * BD_IDR)) return;   // representado por C
    }
    float2 m = prevMotionAt(sq);
    float lm = length(m);
    uint nS = 0, nA = 0, nGood = 0, nBad = 0, nR = 0;
    float rsum = 0;
    bool velp = (flags & 64u) == 0;   // FG26 (VELP)
    float lsum = 0;
    uint nL = 0, nLb = 0;
    [loop] for (int dy = -2; dy <= 2; dy++)
        [loop] for (int dx = -2; dx <= 2; dx++) {
            if (dx == 0 && dy == 0) continue;
            int2 n = clamp(q + int2(dx, dy), int2(0, 0), int2(R) - 1);
            float2 sn = (float2(n) + .5) * toScreen;
            float cn = closeness(prevDepth, sn);
            if (abs(cn - cPq) > ZSEP * cPq) continue;   // otra superficie
            float2 mn = prevMotionAt(sn);
            if (abs(dx) <= 1 && abs(dy) <= 1) { nS++; if (length(mn - m) < 1 + BD_SUP * lm) nA++; }
            uint64_t c2 = covP[uint(n.y) * R.x + uint(n.x)];
            if (c2 == 0) continue;
            float cOn = asfloat(uint(c2 >> 32));
            if (FON2(13u) ? !(abs(cn - cOn) <= ZSEP * cn) : !(cn >= cOn / BD_IDR && cn <= cOn * BD_IDR)) continue;
            uint ri = uint(c2 & 0xffffffffu);   // vecino certificado: su escritor de C
            float2 vr, sCr;
            uint kr2;
            float br;
            source(int2(ri % R.x, ri / R.x), R, vr, kr2, br, sCr);
            if (length(vr - kr * mn) < 2 + .25 * kr * length(mn)) nGood++; else nBad++;
            if (velp && length(mn - m) < 2 + .25 * lm) {   // FG26 (VELP): mismo modelo de movimiento: calibra
                float2 km = kr * mn;
                float kk = dot(km, km);
                if (kk >= 64.0) {
                    float ln = dot(vr, km) / kk;
                    if (length(vr - ln * km) < 2 + .15 * length(vr)) { lsum += ln; nL++; } else nLb++;
                }
            }
            rsum += (FON2(13u) ? br : cOn) / max(cn, 1e-7);   // razon C/P (con COVP, cOn ya es de P)
            nR++;
        }
    if (nS < 3 || nA * 2 < nS) return;   // (B) velocidad sin apoyo de la misma superficie
    bool cal = false;   // FG26 (VELP)
    float lamQ = 1;
    uint lcode = 0u;
    float4 cz = corrF[uint2(q)];
    bool corr = corrOnT() && cz.z > 0;   // FG28 (CORRT): con campo manda la correspondencia
    float2 mE = corr ? cmul(cz.xy, m) / kr : m;   // movimiento equivalente: kr * mE = z * m
    if (corr) { cal = true; lcode = 73u; lamQ = 1; }
    if (velp && !corr && kr * lm >= 8) {
        float lam = 1;
        if (nL > 0) { lam = lsum / float(nL); cal = true; if (nLb > nL) return; }   // no siguen ni la recta calibrada
        else if (nLb > 0) return;
        else lam = velpWalk(sq, cPq, m, lm, kr, R, cal);
        if (cal) {
            if (lam < .25 || lam > 3.2) return;   // fuera del modelo: P no sabe donde esta en t
            lcode = uint(clamp(round(log(lam) * (32 / 0.693147181)) + 73, 9.0, 127.0));
            lamQ = exp(float(int(lcode) - 73) * (0.693147181 / 32));
        }
    }
    // FG27 (TRAY): sin calibracion, la recta en pantalla supone velocidad constante. Cerca de la camara la perspectiva la
    // desmiente (60490: guardarrail a 2 m con vectores de miles de px; la recta lo saca por arriba y PDELANTE lo pinta
    // sobre el cielo). La trayectoria sigue el campo de movimiento de SU superficie (el de P en los sitios por los que
    // pasa, mientras siga en ella: profundidad continua y mismo sentido), en pasos de <= 48 px; donde la deja (poste
    // estrecho, borde de pantalla) sigue recta: sin evidencia no se cambia nada. La razon con la recta viaja como la
    // de VELP. flags bit 10 (TRAY.off)
    if (velp && !corr && !cal && (flags & 1024u) == 0 && kr * lm >= 32) {
        float2 pos = sq, vel = m, acc = float2(0, 0);
        float zprev = cPq, tau = 0;
        bool on = true, moved = false;
        [loop] for (uint k = 0; k < 24 && tau < kr; k++) {
            float sp = length(vel);
            if (sp < 1e-3) break;
            float dt = min(kr - tau, 48 / sp);
            float2 st = -vel * dt;
            pos += st; acc += st; tau += dt;
            if (!on) continue;
            if (any(pos < 0) || any(pos >= float2(size))) { on = false; continue; }
            float zn = closeness(prevDepth, pos);
            float2 mn = prevMotionAt(pos);
            if (abs(zn - zprev) > ZSEP * zprev || dot(mn, m) <= 0) { on = false; continue; }   // deja su superficie
            vel = mn; zprev = zn; moved = true;
        }
        if (tau < kr) acc += -vel * (kr - tau);
        float2 km = kr * m;
        float lamT = dot(acc, -km) / max(dot(km, km), 1e-6);
        if (moved && abs(lamT - 1) > .05) {
            if (lamT < .25 || lamT > 3.2) return;   // la perspectiva la frena o acelera fuera del modelo: P no sabe donde esta
            cal = true;
            lcode = uint(clamp(round(log(lamT) * (32 / 0.693147181)) + 73, 9.0, 127.0));
            lamQ = exp(float(int(lcode) - 73) * (0.693147181 / 32));
        }
    }
    if (!cal && nBad > nGood) return;    // (B) casos negativos: los vecinos que C ve no siguen la recta
    float rho = nR > 0 ? clamp(rsum / float(nR), 1 / PERSPMAX, PERSPMAX) : 1.0;   // (D) razon C/P de los vecinos
    float t = phaseTime();
    // donde lo deja la recta en C: fuera de la pantalla (clase 2) o tapado alli por algo de C (clase 1). Si C muestra
    // alli otra cosa visible (mas lejana y sin tapar), la recta no vale: el objeto que se acerca acelera en la pantalla
    // (furgoneta que sale). PACEL: la menor aceleracion s (1.1..3 veces) con la que sale o queda tapado; si no, nada.
    float cCe = rho * cPq;
    uint cls = 0u, sc = 0u;
    [loop] for (uint is = 0; is <= 8; is++) {
        if (is > 0 && (!FON2(8u) || cal)) break;   // FG26 (VELP): calibrada, sin busqueda de aceleracion
        float sk = cal ? lamQ : (is == 0 ? 1.0 : 1.0 + .25 * float(is));   // 1, 1.25 .. 3
        float2 xs = sq - sk * kr * mE;
        if (any(xs < 0) || any(xs >= float2(size))) { cls = 2u; sc = cal ? lcode : uint(round((sk - 1) * 16)); break; }
        float zc = closeness(currDepth, xs);
        bool accepted = zc > cCe * (1 + ZSEP) + 1e-6;
        if (!accepted && zc >= cCe * (1 - ZSEP) - 1e-6)
            accepted = length(xs + motionLinear(xs) - sq) > 2 + .25 * sk * kr * lm;
        if (accepted) { cls = 1u; sc = cal ? lcode : uint(round((sk - 1) * 16)); break; }
        if (all(m == float2(0, 0))) break; // 4: todas las siguientes pruebas son identicas
    }
    if (cls == 0u) return;
    float kt = t * kr * (cal ? lamQ : (1 + float(sc) / 16));
    float2 xt = sq - kt * mE;
    uint key = keyAtT(rho * cPq, cPq, t);
    uint lo = (cls << 30) | (velp ? ((cal ? sc : sc / 4u) << 23) : (((nGood > 0 ? 1u : 0u) << 29) | (sc << 23))) | uint(q.y * int(R.x) + q.x);
    uint64_t me = (uint64_t(key) << 32) | uint64_t(lo);
    // PCAJA: splat conservador: la caja entre su posicion en t y la de sus vecinos de la misma superficie (lo que se
    // estira al transportarlo no deja huecos por los que se vea el fondo); hasta 6 celdas por eje
    float2 lo2 = xt, hi2 = xt;
    if (FON2(6u)) {
        [unroll] for (uint jn = 1; jn < 4; jn++) {
            int2 n = q + int2(jn & 1, jn >> 1);
            if (any(n >= int2(R))) continue;
            float2 sn = (float2(n) + .5) * toScreen;
            if (abs(closeness(prevDepth, sn) - cPq) > ZSEP * cPq) continue;
            float4 czn = corrF[uint2(n)];
            float2 xn = sn - kt * (corr ? cmul(czn.z > 0 ? czn.xy : cz.xy, prevMotionAt(sn)) / kr : prevMotionAt(sn));
            lo2 = min(lo2, xn); hi2 = max(hi2, xn);
        }
    }
    int2 b0 = int2(floor(lo2 / toScreen - .5)), b1 = int2(floor(hi2 / toScreen - .5)) + 1;
    if (any(b1 - b0 > int2(6, 6))) { b0 = int2(floor(xt / toScreen - .5)); b1 = b0 + 1; }
    b0 = max(b0, int2(0, 0)); b1 = min(b1, int2(R) - 1);
    [loop] for (int oy = b0.y; oy <= b1.y; oy++)
        [loop] for (int ox = b0.x; ox <= b1.x; ox++)
            InterlockedMax(ownP[uint(oy) * R.x + uint(ox)], me);
}
[numthreads(8, 8, 1)]
void splatV(uint3 id : SV_DispatchThreadID) {
    uint2 R = grid();
    if (any(id.xy >= R)) return;
    float2 v, tp;
    uint key;
    float al;
    float best; float2 sC; float rawP;
    sourceT(int2(id.xy), R, v, key, tp, al, best, sC, rawP);
    int2 b = int2(floor(tp));
    bool own1 = bidir() && FON2(1u);
    uint64_t me = (uint64_t(key) << 32) | uint64_t(id.y * R.x + id.x);
    [unroll] for (int j = 0; j < 4; j++) {
        int2 q = b + int2(j & 1, j >> 1);
        if (all(q >= 0) && all(q < int2(R))) {
            if (own1) { if (ownC[uint(q.y) * R.x + uint(q.x)] != me) continue; }
            else
            { if (lvZ[0][uint2(q)] != key) continue; }
            lvV[0][uint2(q)] = packFlow(v);
            lvA[0][uint2(q)] = asuint(al);
        }
    }
    if (bidir()) transportP(int2(id.xy), R);   // FG21: la celda id de P hacia t (si C no la representa)
}
[numthreads(8, 8, 1)]
void pullDown(uint3 id : SV_DispatchThreadID) {
    uint2 d = dimsZ(level), dc = level == 1 ? grid() : dimsZ(level - 1);
    if (any(id.xy >= d)) return;
    uint bestK = 0, bestV = 0, bestA = 0;
    uint2 bestC = uint2(0, 0);
    [unroll] for (int j = 0; j < 4; j++) {
        uint2 c = min(id.xy * 2 + uint2(j & 1, j >> 1), dc - 1);
        uint k = lvZ[level - 1][c];
        if (k != 0 && (bestK == 0 || k < bestK)) { bestK = k; bestC = c; }
    }
    if (bestK != 0) { bestV = lvV[level - 1][bestC]; bestA = lvA[level - 1][bestC]; }   // OPT G3: solo el ganador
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
#ifndef SXD_ON
#define SXD_ON 1       // la porcion de suelo entra o sale de una sombra que va con la pantalla (moto girando sobre rayas):
#endif                 // se toma la muestra del juego del estado que toca (P o C), sin re-iluminar
#define SXD_G 0.30     // cambio de luz minimo (log, media de los tres colores) de la porcion de suelo entre P y C
#define SXD_X 0.20     // cambio del suelo que esta en este sitio de la pantalla
#define SXD_K 1.5      // decision clara: |cambio| > K*SXD_X (o < SXD_X/2 para "sin cambio")
#ifndef SSTS_ON
#define SSTS_ON 1      // luz quieta: si la busqueda vale en las dos imagenes, tiene que estar de acuerdo con ella
#endif
#define SSTS_T 0.10
#ifndef SSTA_ON
#define SSTA_ON 1      // luz quieta: no si la luz del pixel va pegada al suelo (textura que se repite: paso de cebra)
#endif
#define SSTA_MV 4.0    // solo con movimiento (px)
#define SSTA_IT 2      // pasos para encontrar a donde va en C lo que P tenia en el pixel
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
#define MENU_ON 1      // menu encima del juego: la imagen real (Nova14; antes solo la busqueda)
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
float mean3(float3 a) { return (a.r + a.g + a.b) * (1.0 / 3.0); }
bool inside(float2 s) { return all(s >= 0) && all(s < float2(size)); }
uint2 edims() { return dimsOf(trT); }
void evidence(float2 x, float t, out float un, out float at, out float2 f) {   // OPT C1: devuelve tambien fAt(x)
    f = fAt(x);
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
            float un, at;
            float2 fx;
            evidence(x, t, un, at, fx);
            U += 4 * un;
            A += 4 * at;
            fs += fx;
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
    float su = 0, sa = 0;
    for (int dy = 0; dy <= 2 * AGG_R; dy++)
        for (int dx = 0; dx <= 2 * AGG_R; dx++) {
            float4 n = aggTile[(lid.y + dy) * AGG_T + lid.x + dx];
            if (n.x == 0 && n.y == 0) continue;   // OPT C2: sin pruebas no suma
            if (length(n.zw - v) < tol) { su += n.x; sa += n.y; }
        }
    trT[id.xy] = asuint(su / (su + sa + EPS_T));
}
[numthreads(8, 8, 1)]
void splatT(uint3 id : SV_DispatchThreadID) {
    uint2 E = edims();
    if (any(id.xy >= E)) return;
    float t = phaseTime();
    uint q16 = uint(saturate(asfloat(trT[id.xy])) * 65535 + .5);
    if (q16 == 0u) return;   // OPT C1: max con cero no cambia nada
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
// Pintado final
#ifndef CUT_ON
#define CUT_ON 1       // corte de camara sin aviso del juego (vectores enormes en casi toda la pantalla): la imagen real
#endif
#define CUT_K 0.35     // |movimiento| > CUT_K * ancho de pantalla en al menos 8 de 16 puntos de prueba
groupshared uint cutVotes[16];
bool cutDecision(uint lane) {
    if (lane < 16) {
        float2 loc = float2((lane % 4) + .5, (lane / 4) + .5) * .25 * float2(size);
        cutVotes[lane] = length(motionLinear(loc)) > CUT_K * float(size.x) ? 1u : 0u;
    }
    GroupMemoryBarrierWithGroupSync();
    uint n = 0;
    [unroll] for (uint i = 0; i < 16; i++) n += cutVotes[i];
    return n >= 8;
}
groupshared uint matches[8];
static uint hudMatches = 8;   // puntos de prueba donde la imagen con HUD coincide con la limpia (8 = todos)
bool hudDecision(uint lane) {
    bool useHUD = false;
    if (cleanPair && !reset) {
        if (lane < 8) {
            uint2 loc = uint2((float2((lane % 4) + .5, (lane / 4) + .5) * float2(.25, .5)) * float2(size));
            int3 s = int3(loc, 0);
            float3 c = currColor.Load(s).rgb, p = prevColor.Load(s).rgb;
            float ce = peak(abs(c - currClean.Load(s).rgb));
            float pe = peak(abs(p - prevClean.Load(s).rgb));
            matches[lane] = (ce <= .007 + .012 * peak(abs(c)) && pe <= .007 + .012 * peak(abs(p))) ? 1u : 0u;
        }
        GroupMemoryBarrierWithGroupSync();
        uint count = 0;
        [unroll] for (uint i = 0; i < 8; i++) count += matches[i];
        useHUD = count >= 6;
        hudMatches = count;
    }
    return useHUD;
}
float4 srcP(bool useHUD, float2 s) {
    float2 u = s / float2(size);
    return useHUD ? prevClean.SampleLevel(linearClamp, u, 0) : prevColor.SampleLevel(linearClamp, u, 0);
}
float4 srcC(bool useHUD, float2 s) {
    float2 u = s / float2(size);
    return useHUD ? currClean.SampleLevel(linearClamp, u, 0) : currColor.SampleLevel(linearClamp, u, 0);
}
float4 loadP(bool useHUD, int2 p) {
    int3 at = int3(clamp(p, int2(0, 0), int2(size) - 1), 0);
    return useHUD ? prevClean.Load(at) : prevColor.Load(at);
}
float4 loadC(bool useHUD, int2 p) {
    int3 at = int3(clamp(p, int2(0, 0), int2(size) - 1), 0);
    return useHUD ? currClean.Load(at) : currColor.Load(at);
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
uint packC10(float3 c) { uint3 q = uint3(saturate(c) * 1023 + .5); return q.x | (q.y << 10) | (q.z << 20); }   // FG17Debug4
float3 unpackC10(uint a) { return float3(float(a & 1023u), float((a >> 10) & 1023u), float((a >> 20) & 1023u)) / 1023.0; }
float2 unpack2(uint u) { return float2(f16tof32(u), f16tof32(u >> 16)); }
bool farther(float a, float D) { return max(a, 1e-7) * (1 + FAR) < max(D, 1e-7); }
bool nearer(float a, float D) { return max(D, 1e-7) * (1 + NEAR) < max(a, 1e-7); }
#define LUMW float3(.3, .59, .11)
// geometria del juego en el pixel x (como DeltaLS20/LS25: perspectiva, re-anclaje, ocupacion, huecos con el movimiento
// propio de P)
void geoResolve(float2 x, float t, bool useHUD, out float4 gC, out float4 gP, out float4 og, out bool okC, out bool okP,
                out float D, out uint key, out float2 c, out float2 p, out bool exitHole, out bool exitOk, out uint donor,
                out bool occO) {   // FG26 (UNILAT): la otra imagen no ve el punto porque otra superficie lo tapa alli (o sale)
    uint2 R = grid();
    uint2 r = gridCell(x, R);
    key = lvZ[0][r];
    float2 v = unpackFlow(lvV[0][r]);
    bool got = key != 0 && (key & 1u) == 0;
    float A = key != 0 ? asfloat(lvA[0][r]) : t;
    D = key != 0 ? keyZ(key) : 0;
    c = x - (1 - A) * v;
    if (got)   // OPT G1: sin escritor directo el re-anclaje no cambia nada (same exige got)
    [unroll] for (uint it = 0; it < 2; it++) {   // re-anclar: el movimiento del juego en el propio sitio de C
        float2 m = motionLinear(c);
        float c1 = closeness(currDepth, c), c2 = closeness(prevDepth, c + m);
        float rh = (c1 < 1e-6 || c2 < 1e-6) ? 1.0 : clamp(c2 / c1, 1 / PERSPMAX, PERSPMAX);
        float a2 = t * rh / ((1 - t) + t * rh);
        a2 = t + selAt(c) * (a2 - t);
        float2 nc = x - (1 - a2) * m;
        bool same = got && abs(closeness(currDepth, nc) - D) <= ZSEP * max(D, 1e-7) && length(m - v) < 4 + .1 * length(v);
        if (same) { c = nc; A = a2; v = m; }
    }
    p = c + v;
    bool cin = all(c >= 0) && all(c <= float2(size)), pin = all(p >= 0) && all(p <= float2(size));
    float sC = closeness(currDepth, c), sP = closeness(prevDepth, p);
    // FG20 (ZIDENT): un escritor directo (got) no certifica la lectura de C si su cercania alli es imposible para la
    // trayectoria de la clave (keyAtT limita la razon a [1/PERSPMAX, PERSPMAX]); antes got aprobaba C aunque el
    // re-anclaje fallara y c cayera en otra superficie (estructuras finas, vegetacion)
    bool gotOk = got && (!FON(31u) || (sC >= D / PERSPMAX && sC <= D * PERSPMAX));
    okC = key != 0 && cin && (gotOk || sC <= D * (1 + ZSEP) + 1e-6);
    okP = key != 0 && pin && sP <= D * (1 + ZSEP) + 1e-6 && sP >= D * (1 - ZSEP) - 1e-6;
    if (got) {   // ocupacion: en P ese sitio no lo tapa algo de C mas cercano
        uint kp = occ[gridCell(p, R)];
        float Dp = kp != 0 ? keyZ(kp) : 0;
        okP = pin && kp != 0 && Dp <= D * (1 + ZSEP) + 1e-6;
    }
    donor = got ? 1u : (key != 0 ? 3u : 0u);   // FG21: 1 C directo, 2 P directo, 3 relleno (hueco), 0 nada
    bool pWin = false, ocUsed = false, exVeto = false;   // FG22: EXH veto por identidad (no se reabre)
    float DPd = 0;
    float2 pPd = float2(0, 0);
    float2 xsP = float2(-1, -1);   // FG26 (UNILAT)
    if (bidir()) {   // FG21: candidato P directo (propietario de la capa P en esta celda)
        uint64_t op = ownP[r.y * R.x + r.x];
        if (op != 0) {
            uint kP = uint(op >> 32), lo = uint(op & 0xffffffffu), qi = lo & 0x7fffffu, cls = lo >> 30;
            float2 toScreen = float2(size) / float2(R);
            float2 sq = (float2(int2(qi % R.x, qi / R.x)) + .5) * toScreen;
            float2 m = prevMotionAt(sq);
            float kr = kRatio();
            float4 czo = corrF[uint2(qi % R.x, qi / R.x)];
            float2 wo = (corrOnT() && czo.z > 0) ? cmul(czo.xy, m) : kr * velpF(lo) * m;   // FG28 (CORRT)
            float2 pp = x + t * wo;   // FG26 (VELP)
            xsP = pp - wo;   // FG26 (UNILAT): donde esta ese punto en C   // el punto de P que el propietario lleva a x
            float cPq = closeness(prevDepth, sq);
            DPd = keyZ(kP);
            bool ok = all(pp >= 0) && all(pp <= float2(size)) && abs(closeness(prevDepth, pp) - cPq) <= ZSEP * cPq;   // identidad en P
            if (ok) {   // validacion en el destino (C en t, no la trayectoria que lo eligio): no lo tapa algo de C quieto
                float zx = closeness(currDepth, x);
                float2 mx = motionLinear(x);
                ok = !(zx > DPd * (1 + 2 * ZSEP) + 1e-6 && dot(mx, mx) < 16.0);
            }
            if (ok && !got && FON2(7u)) {   // hueco de muestreo (a menos de 2 celdas por los dos lados hay escritores de C de la misma
                // superficie): el relleno de C es el bueno; P solo en huecos de verdad (desoclusion, salida)
                bool gapH = false, gapV = false;
                [unroll] for (uint ax = 0; ax < 2; ax++) {
                    float za = -1, zb = -1;
                    [unroll] for (int st = 1; st <= 2; st++) {
                        int2 o = ax == 0 ? int2(st, 0) : int2(0, st);
                        uint ka = lvZ[0][uint2(clamp(int2(r) - o, int2(0, 0), int2(R) - 1))];
                        uint kb = lvZ[0][uint2(clamp(int2(r) + o, int2(0, 0), int2(R) - 1))];
                        if (za < 0 && ka != 0 && (ka & 1u) == 0) za = keyZ(ka);
                        if (zb < 0 && kb != 0 && (kb & 1u) == 0) zb = keyZ(kb);
                    }
                    bool g = za > 0 && zb > 0 && abs(za - zb) <= ZSEP * max(za, zb);
                    if (FON2(9u) && DPd > max(za, zb) * (1 + 2 * ZSEP) + 1e-6) g = false;   // FG22 (IDHUECO): P delante
                    if (ax == 0) gapH = g; else gapV = g;
                }
                if (FON2(7u) && (gapH || gapV)) ok = false;
            }
            pPd = pp;
            if (ok && !got) pWin = true;   // hueco o sin clave: el relleno solo si no hay candidato directo
            else if (ok && FON2(4u) && DPd > D * (1 + 2 * ZSEP) + 1e-6) pWin = true;   // PDELANTE: P claramente mas cercano en t
        }
    }
#if EXH_ON
    // hueco de lo que sale por el borde (en C ya no esta; suelo que se acerca deprisa por abajo): desde el pixel se camina
    // en la direccion de su vector (hacia P, donde estan los puntos validos) hasta la primera celda valida x0; si su punto
    // de C sale por el borde, el desplazamiento a P de x0 se prolonga con el de x1 (el suelo acelera por la perspectiva:
    // el movimiento propio de P, a velocidad constante, se queda corto y salta)
    bool exUsed = false; exitOk = false;
    exitHole = false;
    bool ocCand = false; float2 ocPe = 0;   // FG17Debug7 (OCLU): prolongacion de EXH para huecos interiores
    if (key != 0 && !got && dot(v, v) > 64 && FON(7u)) {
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
    if (FON(9u)) {   // EXH_RA (interruptor)
            // re-anclar en el propio sitio de C (el vector de la celda es constante a trozos: la prolongacion lo amplifica
            // y salen escalones en los bordes de las rayas)
            v0 = motionLinear(c0); c0 = x0 - (1 - A0) * v0;
            v1 = motionLinear(c1); c1 = x1 - (1 - A1) * v1;
    }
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
            ocCand = !ex0 && ok1 && pine && mvok; ocPe = pe;   // FG17Debug7 (OCLU)
            // FG20 (ZIDENT): el donante prolongado tiene que ser de la superficie de su vecino (profundidad en P compatible
            // con la de x0 segun el modelo de la clave); antes aceptaba algo ~3 veces mas cercano (restos de la furgoneta)
            float zx0 = keyZ(lvZ[0][r0]), zpe = pine ? closeness(prevDepth, pe) : 0;
            bool exhId = !FON(31u) || (zpe >= zx0 / PERSPMAX && zpe <= zx0 * PERSPMAX);
            exVeto = ex0 && ok1 && pine && mvok && !exhId;
            if (ex0 && ok1 && pine && mvok && exhId) {

                okP = true;
                okC = false;
                p = pe;
                exUsed = true; exitOk = true;
            }
        }
    }
    if (key != 0 && !got && !exUsed && !pWin) {   // hueco: el punto de P cuyo propio movimiento lo trae aqui
#else
    exitHole = false;
    if (key != 0 && !got && !pWin) {   // hueco: el punto de P cuyo propio movimiento lo trae aqui
#endif
        float2 vh = v;
        [unroll] for (uint k = 0; k < 3; k++) vh = corrMotionAt(x + A * vh);   // FG28 (CORRR)
        float2 p2 = x + A * vh;
        bool conv = length(corrMotionAt(p2) - vh) < 1.5 + .05 * length(vh);
        bool pin2 = all(p2 >= 0) && all(p2 <= float2(size));
        if (pin2 && conv) {

            okP = true;
            okC = false;
            p = p2;
        }   // si no converge: el vector del relleno (vecinos de C) con su prueba de profundidad (giros: campo suave)
        else if (FON(26u)) {   // FG17Debug7 (OCLU): no converge (el campo salta en el borde de un objeto): el fondo
            // la primera celda valida en 8 direcciones; de ellas la MAS LEJANA (el fondo, no el objeto que tapa); su
            // desplazamiento a P lleva al suelo que P ve aqui
            float bz = 1e9; float2 ob = 0; float2 vb = 0; bool fnd = false;
            [loop] for (int od = 0; od < 8; od++) {
                float2 du = float2(cos(od * 0.785398), sin(od * 0.785398));
                [loop] for (int oi = 1; oi <= 24; oi++) {
                    float2 q = x + du * (oi * 8.0);
                    if (any(q < 0) || any(q >= float2(size))) break;
                    uint2 rq = gridCell(q, R);
                    uint kq = lvZ[0][rq];
                    if (kq != 0 && (kq & 1u) == 0) {
                        float Dq = keyZ(kq);
                        if (Dq < bz) {
                            float2 vq = unpackFlow(lvV[0][rq]); float Aq = asfloat(lvA[0][rq]);
                            float2 cq = q - (1 - Aq) * vq;
                            bz = Dq; ob = cq + vq - q; vb = vq; fnd = true;
                        }
                        break;
                    }
                }
            }
            float2 pe = x + ob;
            bool pine = all(pe >= 0) && all(pe <= float2(size));
            float zp = pine ? closeness(prevDepth, pe) : 0;
            float pr = dot(prevMotionAt(pe), vb) / max(dot(vb, vb), 1.0);
            bool mvok = dot(vb, vb) < 64 || (pr > EXH_LO && pr < EXH_HI);
            if (fnd && pine && mvok && zp <= bz * (1 + 2 * ZSEP) + 1e-6 && zp >= bz * (1 - 2 * ZSEP) - 1e-6) {

                okP = true;
                okC = false;
                p = pe;
                ocUsed = true;
            }
        }
    }
#if EXH_ON
    if (pWin && exUsed && FON2(5u)) pWin = false;   // PBORDE: en la salida por el borde, EXH certificado manda (respaldo)
#endif
    if (pWin) { p = pPd; okP = true; okC = false; D = DPd; donor = 2u; }
    bool okmv2 = bidir();   // FG27: OKMV2 en el nucleo (sin interruptor)
    if (okmv2) {   // FG21 (OKMV2): se valida con pruebas que no eligieron el donante
        if (got && !pWin && okP) {   // C directo: el candidato real del propietario; movimiento propio y profundidad de P en su extremo
            uint64_t oc = ownC[r.y * R.x + r.x];
            if (oc != 0 && uint(oc >> 32) == key) {
                uint ri = uint(oc & 0xffffffffu);
                float2 v0, s0;
                uint k0;
                float b0;
                source(int2(ri % R.x, ri / R.x), R, v0, k0, b0, s0);
                float2 pO = s0 + v0;
                if (dot(v0, v0) >= 64 * 64) {
                    float pr = dot(prevMotionAt(pO), v0) / max(dot(v0, v0), 1.0);
                    float zO = closeness(prevDepth, pO), zp = closeness(prevDepth, p);
                    if (!(pr > OKMV_LO && pr < OKMV_HI) || abs(zp - zO) > 2 * ZSEP * max(zO, 1e-7)) okP = false;
                }
            }
        }
        if (!got && !pWin && okP) {   // relleno (P por su movimiento): C en el destino; el generico mantiene su prueba de FG20
            float zx = closeness(currDepth, x);
            float2 mx = motionLinear(x);
            if (zx > D * (1 + 2 * ZSEP) + 1e-6 && dot(mx, mx) < 16.0) okP = false;
#if EXH_ON
            bool generic = !exUsed && !ocUsed;
#else
            bool generic = !ocUsed;
#endif
            float2 vv = p - c;
            if (generic && dot(vv, vv) >= 64 * 64) {
                float pr = dot(prevMotionAt(p), vv) / max(dot(vv, vv), 1.0);
                if (!(pr > OKMV_LO && pr < OKMV_HI)) okP = false;
            }
        }
    }
    if (!okmv2 && !pWin && (flags & 8192u) == 0) {   // FG27: OKMV en el nucleo (sin interruptor; camino sin BIDIR); FG28: flags bit 13 = SOLO INTERPOLADOR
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
    }
    if (bidir() && FON2(14u) && (!got || !(okC || okP)) && !pWin && key != 0 && !exitHole) {   // FG22b (OCUPA)
        float zPx = closeness(prevDepth, x), zCx = closeness(currDepth, x), zm = min(zPx, zCx);
        bool same = D * (1 + 2 * ZSEP) < zm && zm > 1e-6 && abs(zPx - zCx) <= ZSEP * max(zPx, zCx) &&
                    peak(abs(loadP(useHUD, int2(x)).rgb - loadC(useHUD, int2(x)).rgb)) < .2;   // y del mismo color (contacto rueda/suelo: misma profundidad, otro material)
        if (same) { c = x; p = x; okC = true; okP = true; D = lerp(zPx, zCx, t); donor = 5u; }   // salidas: EXH
    }
    // FG26 (UNILAT): certificado de un solo lado = en la otra imagen, donde estaria el punto, hay OTRA superficie DELANTE
    // (mas cercana que el punto, con margen) o el punto esta fuera. Si alli esta la misma superficie (neumatico que gira
    // visto de atras: el punto girado sigue en el neumatico), una mas lejana (el fondo por el borde: el punto tenia que
    // verse; error de trayectoria, no oclusion), o el movimiento no cuadra sin que la profundidad lo pruebe (en una
    // superficie que gira el movimiento cambia de un sitio a otro), un solo lado no esta probado y no hay autoridad
    occO = false;
    if (okC && !okP && donor == 1u) occO = any(p < 0) || any(p >= float2(size)) || closeness(prevDepth, p) > D * (1 + ZSEP) + 1e-6;
    else if (okP && !okC && donor == 2u) occO = any(xsP < 0) || any(xsP >= float2(size)) || closeness(currDepth, xsP) > D * (1 + ZSEP) + 1e-6;
    float tn = t >= .5 ? 1.0 : 0.0;
    float wC = (okC && okP) ? t : (okC ? 1.0 : (okP ? 0.0 : tn));
    if (!okC && !okP) {
        gC = loadC(useHUD, int2(x));
        gP = loadP(useHUD, int2(x));
    } else {
        gC = srcC(useHUD, c);
        gP = srcP(useHUD, p);
    }
    if (okC && okP) wC = lerp(wC, tn, saturate((peak(abs(gC.rgb - gP.rgb)) - LIGHT) / LIGHT));
    og = lerp(gP, gC, wC);
}
// pase A: geometria, busqueda y luz en cada pixel; guarda colores y registros para los pases B
// ======================================================================================================================
// Nova15: luz pegada a la pantalla. Cuando la camara sigue a la moto (o al personaje), su sombra se queda casi quieta en
// la pantalla y el suelo pasa por debajo: la porcion de suelo de un pixel puede estar al sol en las dos imagenes reales y
// en sombra en medio (manchas blancas en la sombra), o la geometria trae la sombra movida con el suelo. Aqui se mira en
// cada imagen real donde hay sombra SIN que la pintura engane: se compara cada trozo de suelo con el MISMO trozo en la
// otra imagen (la pintura se cancela); si no cambio de luz, el tono (la sombra al sol es azulada) solo si es muy claro,
// y si no, lo que digan los vecinos de color parecido. Luego, solo cerca de lo que sigue la camara y donde P y C coinciden
// en la pantalla, se elige la muestra del juego que tiene la luz de ese sitio, o se re-ilumina si ninguna la tiene.
// No depende del instante: se calcula una vez por pareja de imagenes reales.
#define LPP_ON 1
#define LPP_T 0.30       // cambio de luz claro (log)
#define LPP_FR 0.35      // objeto seguido: se mueve menos que esta fraccion del movimiento tipico
#define LPP_ZF 0.30      // y esta cerca de la camara (fraccion de la cercania del suelo de abajo)
#define LPP_TL 0.10      // tono: claramente al sol (log azul/rojo)
#define LPP_TS 0.17      // tono: claramente en sombra
#define LPP_ZT 0.65      // zona: P y C coinciden en la pantalla al menos en esta fraccion
#define LPP_MINE 0.003   // zona: pruebas minimas alrededor
#define LPP_NEARF 0.13   // cerca del objeto seguido: fraccion del ancho
#define LPP_GF 5         // relleno por vecinos de color parecido: radio (celdas de 1/4)
#define LPP_GFS 0.12     // parecido de color (log)
#define LPP_MMIN 24.0    // el suelo tiene que resbalar al menos esto bajo la sombra (px a 1920 de ancho)
#define LPP_DEC 0.25     // estado en t claro
#define LPP_CONS 0.25    // las mascaras cuadran con la diferencia real de las dos muestras
#define LPP_OBJD 16.0    // lejos del objeto seguido (px a 1920)
#define LPP_QIT 6
#define LPP_KABS 0.25    // FG16: sol/sombra solo si el salto es el de una sombra entera (|r - L| < KABS |L|)
#define LPP_MINCH 0.10   // FG16: no tocar si el cambio (media 5x5) es menor que esto: casi nunca es la sombra que falta
#define LPP_G3 8.0       // FG16: solo sobre el plano del suelo (profundidad), comprobado a +-8 px (a 1920) en x y en la muestra
#define LPP_PTOL 0.03    // FG16: tolerancia relativa de la profundidad al plano
#define GEO_T 0.90       // FG17: geometria pura en el suelo solo si la 14 no esta casi segura de que la luz cambio (trS < esto)
#define GEO_A 0.10       // FG17: y las dos muestras del juego dicen lo mismo (diferencia maxima)
#define GEO_R 16.0       // FG17: y alrededor (+-16 px) todo es el plano del suelo
#define LPP_ACCS 32.0    // FG17: escala de las sumas del factor de sombra (antes 1024: con 1.8 M pruebas se desbordaba el entero de 32 bits y cambiaba de signo)
float3 lgp(float3 a) { return log(max(a, 0) + .03); }
float max3(float3 a) { return max(a.x, max(a.y, a.z)); }
float min3(float3 a) { return min(a.x, min(a.y, a.z)); }
float lppScale() { return float(size.x) / 1920.0; }
uint2 hdims() { uint w, h; halfC.GetDimensions(w, h); return uint2(w, h); }
uint2 qdims() { return dimsOf(shQa); }
int lppK(float3 r, bool v) {   // 1 sombra, 0 luz, -1 no se sabe (cambio con forma de sombra: todo en el mismo sentido)
    float3 a = abs(r);
    bool shp = (max3(r) < 0 || min3(r) > 0) && min3(a) > .35 * max3(a);
    float m = mean3(r);
    return (v && shp && m < -LPP_T) ? 1 : ((v && shp && m > LPP_T) ? 0 : -1);
}
int lppKabs(float3 r, bool v, float L) {   // FG16: relativo -> absoluto solo con el salto de una sombra entera
    float3 a = abs(r);
    bool shp = (max3(r) < 0 || min3(r) > 0) && min3(a) > .35 * max3(a);
    float m = mean3(r), tol = LPP_KABS * abs(L);
    return (v && shp && abs(m - L) < tol) ? 1 : ((v && shp && abs(m + L) < tol) ? 0 : -1);
}
float lppLprev() {   // factor de sombra medio de la imagen anterior (si no hay, uno tipico)
    if (shL[uint2(11, 0)] != 0xDE170001u) return -.667;   // FG17: sin historia valida (arranque, reset, pocas pruebas)
    float L = asfloat(shL[uint2(6, 0)]);
    return (L < -.1 && L > -3.0) ? L : -.667;
}
float rawDepth(Texture2D<float> z, float2 screen) {   // profundidad tal cual (afin en pantalla para un plano)
    uint w, h;
    z.GetDimensions(w, h);
    int2 q = int2(screen / float2(size) * depthExtent * float2(w, h));
    return z.Load(int3(clamp(q, int2(0, 0), int2(w, h) - 1), 0));
}
bool lppOnPlane(float2 xf) {   // FG16: en el plano del suelo (y profundidad valida)
    if (shL[uint2(7, 0)] == 0u || !inside(xf)) return false;
    float d = closeness(currDepth, xf);   // FG17: cercania (igual con profundidad invertida o convencional)
    if (!(d > 1e-6 && d < 1 - 1e-6)) return false;
    float2 u = xf / float2(size);
    float pz = asfloat(shL[uint2(8, 0)]) * u.x + asfloat(shL[uint2(9, 0)]) * u.y + asfloat(shL[uint2(10, 0)]);
    return abs(pz - d) < LPP_PTOL * abs(d);
}
bool lppPlane3(float2 xf) {   // y alrededor (+-8 px a 1920)
    float g = LPP_G3 * lppScale();
    [unroll] for (int dy = -1; dy <= 1; dy++)
        [unroll] for (int dx = -1; dx <= 1; dx++)
            if (!lppOnPlane(xf + float2(dx, dy) * g)) return false;
    return true;
}
bool lppFol(float2 xf, float medM, float zb) {   // lo que va con la camara: poco movimiento y cerca
    bool f = inside(xf) && length(motionLinear(xf)) < LPP_FR * max(medM, 1.0) && closeness(currDepth, xf) > LPP_ZF * zb;
    // FG17Debug3 (FOLPLANO): moverse poco cerca del punto de fuga o al girar no es ir con la camara: el suelo nunca lo es
    if (f && FON(18u)) f = !lppOnPlane(xf);
    return f;
}
bool geoPlane(float2 xf) {   // FG17: suelo (plano de profundidad) en x y a +-GEO_R px
    [unroll] for (int dy = -1; dy <= 1; dy++)
        [unroll] for (int dx = -1; dx <= 1; dx++)
            if (!lppOnPlane(xf + float2(dx, dy) * GEO_R)) return false;
    return true;
}
bool lppNeutral(float3 c) {
    float chr = log((c.b + .02) / (c.r + .02)), rg = abs(log((c.r + .02) / (c.g + .02)));
    return rg < .15 && chr > -.2 && chr < .6;
}
float lppChr(float3 c) { return log((c.b + .02) / (c.r + .02)); }
float3 box3(Texture2D<float4> T, int2 p) {
    uint2 d; T.GetDimensions(d.x, d.y);
    float3 a = 0;
    [unroll] for (int dy = -1; dy <= 1; dy++)
        [unroll] for (int dx = -1; dx <= 1; dx++) a += T.Load(int3(clamp(p + int2(dx, dy), int2(0, 0), int2(d) - 1), 0)).rgb;
    return a / 9;
}
uint lppPack(float v) { return v < 0 ? 255u : uint(saturate(v) * 254 + .5); }
float lppUnpack(uint u) { return u == 255u ? -1.0 : float(u) / 254.0; }
float lppMedian16(float v[16]) {
    [unroll] for (uint i = 1; i < 16; i++) {
        float x = v[i];
        int j = int(i) - 1;
        [loop] while (j >= 0) { if (v[j] <= x) break; v[j + 1] = v[j]; j--; }
        v[j + 1] = x;
    }
    return .5 * (v[7] + v[8]);
}
float lppDet3(float3 r0, float3 r1, float3 r2) {   // determinante de la matriz de filas r0 r1 r2
    return r0.x * (r1.y * r2.z - r1.z * r2.y) - r0.y * (r1.x * r2.z - r1.z * r2.x) + r0.z * (r1.x * r2.y - r1.y * r2.x);
}
float3 lppSolve3(float3 r0, float3 r1, float3 r2, float3 b) {   // filas * x = b (regla de Cramer)
    float d = lppDet3(r0, r1, r2);
    float d0 = lppDet3(float3(b.x, r0.y, r0.z), float3(b.y, r1.y, r1.z), float3(b.z, r2.y, r2.z));
    float d1 = lppDet3(float3(r0.x, b.x, r0.z), float3(r1.x, b.y, r1.z), float3(r2.x, b.z, r2.z));
    float d2 = lppDet3(float3(r0.x, r0.y, b.x), float3(r1.x, r1.y, b.y), float3(r2.x, r2.y, b.z));
    return float3(d0, d1, d2) / d;
}
[numthreads(1, 1, 1)]
void shClear(uint3 id : SV_DispatchThreadID) {
    float m[16], z[16];
    [unroll] for (uint i = 0; i < 16; i++) {
        float2 a = float2((i % 4) + .5, (i / 4) + .5) * .25;
        m[i] = length(motionLinear(a * float2(size)));
        z[i] = closeness(currDepth, float2(.3 + .4 * a.x, .9 + .1 * a.y) * float2(size));
    }
    // FG16: factor de sombra medio de la imagen anterior (sus sumas siguen aqui) para clasificar con KABS
    uint cnt0 = shL[uint2(3, 0)];
    if (reset || shL[uint2(12, 0)] != 0xDE170002u) cnt0 = 0;   // FG17: reset o sumas sin inicializar -> no hay historia
    if (cnt0 > 100) {
        float3 lk = float3(asint(shL[uint2(0, 0)]), asint(shL[uint2(1, 0)]), asint(shL[uint2(2, 0)])) / (LPP_ACCS * float(cnt0));
        shL[uint2(6, 0)] = asuint(mean3(lk));
        shL[uint2(11, 0)] = 0xDE170001u;
    } else shL[uint2(11, 0)] = 0u;   // FG17: pocas pruebas en la anterior: no se usa (antes se quedaba el valor viejo)
    shL[uint2(12, 0)] = reset ? 0u : 0xDE170002u;   // las sumas de esta imagen valen como historia de la siguiente
    // FG16: plano de profundidad del suelo de abajo: 48 puntos, RANSAC determinista de 64 trios, reajuste
    float3 pa[48];
    float pzv[48];
    bool pok[48];
    [loop] for (uint i2 = 0; i2 < 48; i2++) {
        float2 u = float2(.2 + .6 * ((i2 % 8) + .5) / 8, .55 + .4 * ((i2 / 8) + .5) / 6);
        pa[i2] = float3(u, 1);
        pzv[i2] = closeness(currDepth, u * float2(size));   // FG17: cercania, no el valor tal cual
        pok[i2] = pzv[i2] > 1e-6 && pzv[i2] < 1 - 1e-6;
    }
    int best = -1;
    float3 co = 0;
    [loop] for (uint it = 0; it < 64; it++) {
        uint i0 = it % 48, i1 = (it * 7 + 16) % 48, i3 = (it * 13 + 32) % 48;
        if (i0 == i1 || i0 == i3 || i1 == i3 || !pok[i0] || !pok[i1] || !pok[i3]) continue;
        if (abs(lppDet3(pa[i0], pa[i1], pa[i3])) < 1e-9) continue;
        float3 c3 = lppSolve3(pa[i0], pa[i1], pa[i3], float3(pzv[i0], pzv[i1], pzv[i3]));
        int nin = 0;
        [loop] for (uint j = 0; j < 48; j++) if (pok[j] && abs(dot(pa[j], c3) - pzv[j]) < LPP_PTOL * abs(pzv[j])) nin++;
        if (nin > best) { best = nin; co = c3; }
    }
    uint pv = 0u;
    if (best >= 12) {
        float3 n0 = 0, n1 = 0, n2 = 0, bz = 0;   // ecuaciones normales (filas)
        [loop] for (uint j2 = 0; j2 < 48; j2++)
            if (pok[j2] && abs(dot(pa[j2], co) - pzv[j2]) < LPP_PTOL * abs(pzv[j2])) { n0 += pa[j2] * pa[j2].x; n1 += pa[j2] * pa[j2].y; n2 += pa[j2] * pa[j2].z; bz += pa[j2] * pzv[j2]; }
        if (abs(lppDet3(n0, n1, n2)) > 1e-12) { co = lppSolve3(n0, n1, n2, bz); pv = 1u; }
    }
    shL[uint2(7, 0)] = pv;
    shL[uint2(8, 0)] = asuint(co.x);
    shL[uint2(9, 0)] = asuint(co.y);
    shL[uint2(10, 0)] = asuint(co.z);
    [unroll] for (uint k = 0; k < 4; k++) shL[uint2(k, 0)] = 0;
    shL[uint2(4, 0)] = asuint(lppMedian16(m));
    shL[uint2(5, 0)] = asuint(lppMedian16(z));
}
groupshared int lppSum[4];
[numthreads(8, 8, 1)]
void shEvid(uint3 id : SV_DispatchThreadID, uint3 gid : SV_GroupID, uint3 lid : SV_GroupThreadID, uint lane : SV_GroupIndex) {
    if (lane < 4) lppSum[lane] = 0;
    GroupMemoryBarrierWithGroupSync();
    uint2 hd = hdims();
    bool ok = all(id.xy < hd);
    int3 acc = 0;
    int cnt = 0;
    if (ok) {
        float medM = asfloat(shL[uint2(4, 0)]), zb = asfloat(shL[uint2(5, 0)]);
        float2 hsz = 2 * float2(hd);
        float2 xf = float2(id.xy) * 2 + 1;   // centro en la pantalla completa
        bool fol = lppFol(xf, medM, zb);
        if (fol) { if (iter == 0) shK[id.xy] = 0x0010ffffu; }   // OPT S1: con fol el resultado ya se sabe (sin estados, sin sumas, marca fol)
        else {
        float2 m = motionLinear(xf);
        float3 hc = halfC.Load(int3(id.xy, 0)).rgb, hp = halfP.Load(int3(id.xy, 0)).rgb;
        // el trozo de suelo de este sitio en C, visto en P (x + M)
        float2 s = xf + m;
        bool vC = inside(s) && !fol && !lppFol(s, medM, zb) && length(prevMotionAt(s) - m) < .75 * length(m) + 2;
        float3 rC = float3(0, 0, 0);   // OPT S5: con vC falso no se usa (lppK y lppKabs dan -1)
        if (vC) rC = lgp(hc) - lgp(halfP.SampleLevel(linearClamp, s / hsz, 0).rgb);
        // el trozo de suelo de este sitio en P, visto en C (q con q + M(q) = x)
        float2 q = xf - m;
        [loop] for (uint it = 0; it < LPP_QIT; it++) q = xf - motionLinear(q);
        bool vP = inside(q) && !fol && !lppFol(q, medM, zb) && length(q + motionLinear(q) - xf) < 1.5 + .03 * length(m);
        float3 rP = float3(0, 0, 0);   // OPT S5
        if (vP) rP = lgp(hp) - lgp(halfC.SampleLevel(linearClamp, q / hsz, 0).rgb);
        int k0P = lppK(rP, vP), k0C = lppK(rC, vC);
        // factor de sombra tipico (para re-iluminar): cambios claros, con su signo
        if (k0C >= 0) { acc += int3(round((k0C == 1 ? rC : -rC) * LPP_ACCS)); cnt++; }
        if (k0P >= 0) { acc += int3(round((k0P == 1 ? rP : -rP) * LPP_ACCS)); cnt++; }
        // FG16: los estados (sol/sombra) solo con el salto de una sombra entera; penumbra o sombra contra sombra: no se sabe
        if (iter == 0) {
        float Lk = lppLprev();
        int kP = FON(14u) ? lppKabs(rP, vP, Lk) : k0P, kC = FON(14u) ? lppKabs(rC, vC, Lk) : k0C;   // OPT S3: k0 ya es lppK
        // estado de cada imagen: lo suyo; si no, lo de la otra en el mismo sitio de la pantalla; si no, el tono claro
        float sP = kP >= 0 ? float(kP) : float(kC), sC = kC >= 0 ? float(kC) : float(kP);
        if (sP < 0) {   // OPT S2: el tono solo si falta el estado (fol ya es falso aqui)
            float3 bp = box3(halfP, int2(id.xy));
            if (lppNeutral(bp) && lppNeutral(lpP.Load(int3(id.xy, 0)).rgb)) sP = lppChr(bp) > LPP_TS ? 1.0 : (lppChr(bp) < LPP_TL ? 0.0 : -1.0);
        }
        if (sC < 0) {
            float3 bc = box3(halfC, int2(id.xy));
            if (lppNeutral(bc) && lppNeutral(lpC.Load(int3(id.xy, 0)).rgb)) sC = lppChr(bc) > LPP_TS ? 1.0 : (lppChr(bc) < LPP_TL ? 0.0 : -1.0);
        }
        shK[id.xy] = lppPack(sP) | (lppPack(sC) << 8) | (uint(kP + 1) << 16) | (uint(kC + 1) << 18);
        }
        }
    }
    if (cnt != 0) {   // OPT S3: sumar ceros no cambia los acumuladores
        InterlockedAdd(lppSum[0], acc.x);
        InterlockedAdd(lppSum[1], acc.y);
        InterlockedAdd(lppSum[2], acc.z);
        InterlockedAdd(lppSum[3], cnt);
    }
    GroupMemoryBarrierWithGroupSync();
    if (lane < 4) InterlockedAdd(shL[uint2(lane, 0)], uint(lppSum[lane]));
}
uint lppLogC(float3 c) {   // color en log, 10 bits por canal entre -3.6 y .4
    uint3 q = uint3(saturate((lgp(c) + 3.6) / 4.0) * 1023 + .5);
    return q.x | (q.y << 10) | (q.z << 20);
}
float3 lppUnLogC(uint u) { return float3(u & 1023u, (u >> 10) & 1023u, (u >> 20) & 1023u) / 1023.0 * 4.0 - 3.6; }
[numthreads(8, 8, 1)]
void shQuad(uint3 id : SV_DispatchThreadID) {
    uint2 qd = qdims(), hd = hdims();
    if (any(id.xy >= qd)) return;
    float a = 0, d = 0, sp = 0, sc = 0;
    uint np = 0, nc = 0, fo = 0;
    [unroll] for (uint k = 0; k < 4; k++) {
        uint2 h = min(id.xy * 2 + uint2(k % 2, k / 2), hd - 1);
        uint v = shK[h];
        int kP = int((v >> 16) & 3u) - 1, kC = int((v >> 18) & 3u) - 1;
        if (kP >= 0 && kC >= 0) { if (kP == kC) a += .25; else d += .25; }
        float vp = lppUnpack(v & 255u), vc = lppUnpack((v >> 8) & 255u);
        if (vp >= 0) { sp += vp; np++; }
        if (vc >= 0) { sc += vc; nc++; }
        fo |= (v >> 20) & 1u;
    }
    shQa[id.xy] = lppPack(np == 4 ? sp / 4 : -1) | (lppPack(nc == 4 ? sc / 4 : -1) << 8) | (fo << 16);
    shQb[id.xy] = uint(a * 255 + .5) | (uint(d * 255 + .5) << 8);
    float2 uv = (float2(id.xy) * 2 + 1) / float2(hd);
    shQc[id.xy] = lppLogC(halfP.SampleLevel(linearClamp, uv, 0).rgb);
    shQd[id.xy] = lppLogC(halfC.SampleLevel(linearClamp, uv, 0).rgb);
}
int lppRad() { return max(1, int(round(15.0 * lppScale() / 2))); }
[numthreads(8, 8, 1)]
void shBlurH(uint3 id : SV_DispatchThreadID) {   // caja horizontal de acuerdo y desacuerdo (a shF de paso)
    uint2 qd = qdims();
    if (any(id.xy >= qd)) return;
    int R = lppRad();
    float a = 0, d = 0;
    for (int dx = -R; dx <= R; dx++) {
        uint v = shQb[uint2(clamp(int(id.x) + dx, 0, int(qd.x) - 1), id.y)];
        a += float(v & 255u); d += float((v >> 8) & 255u);
    }
    a /= 255.0 * (2 * R + 1); d /= 255.0 * (2 * R + 1);
    shF[id.xy] = uint(a * 65535 + .5) | (uint(d * 65535 + .5) << 16);
}
[numthreads(8, 8, 1)]
void shBlurV(uint3 id : SV_DispatchThreadID) {
    uint2 qd = qdims();
    if (any(id.xy >= qd)) return;
    int R = lppRad();
    float a = 0, d = 0;
    for (int dy = -R; dy <= R; dy++) {
        uint v = shF[uint2(id.x, clamp(int(id.y) + dy, 0, int(qd.y) - 1))];
        a += float(v & 65535u); d += float(v >> 16);
    }
    a /= 65535.0 * (2 * R + 1); d /= 65535.0 * (2 * R + 1);
    float sc = a / max(a + d, 1e-6), ne = a + d;
    shZ[id.xy] = uint(saturate(sc) * 65535 + .5) | (uint(saturate(ne * 16) * 65535 + .5) << 16);   // cantidad x16
}
[numthreads(8, 8, 1)]
void shNear0(uint3 id : SV_DispatchThreadID) {   // 1/32: hay objeto seguido (bloques de 16x16 de media resolucion)
    uint2 nd = dimsOf(shN0), hd = hdims();
    if (any(id.xy >= nd)) return;
    uint n = 0;
    [loop] for (uint y = 0; y < 16 && n <= 25; y++)
        [loop] for (uint x = 0; x < 16 && n <= 25; x++) n += (shK[min(id.xy * 16 + uint2(x, y), hd - 1)] >> 20) & 1u;
    shN0[id.xy] = n > 25 ? 1u : 0u;
}
[numthreads(8, 8, 1)]
void shNear1(uint3 id : SV_DispatchThreadID) {
    uint2 nd = dimsOf(shN0);
    if (any(id.xy >= nd)) return;
    int R = max(1, int(LPP_NEARF * float(size.x) / 32));
    uint n = 0;
    [loop] for (int dy = -R; dy <= R && n == 0u; dy++)
        [loop] for (int dx = -R; dx <= R && n == 0u; dx++)
            if (dx * dx + dy * dy <= R * R) n |= shN0[uint2(clamp(int2(id.xy) + int2(dx, dy), int2(0, 0), int2(nd) - 1))];
    shN1[id.xy] = n;
}
[numthreads(8, 8, 1)]
void shFill(uint3 id : SV_DispatchThreadID) {   // estados que no se saben: los vecinos sabidos de color parecido (por imagen)
    uint2 qd = qdims();
    if (any(id.xy >= qd)) return;
    uint me = shQa[id.xy];
    uint objd = 0;
    int ro = max(1, int(LPP_OBJD * lppScale() / 4));
    [loop] for (int oy = -ro; oy <= ro && objd == 0u; oy++)
        [loop] for (int ox = -ro; ox <= ro && objd == 0u; ox++)
            objd |= (shQa[uint2(clamp(int2(id.xy) + int2(ox, oy), int2(0, 0), int2(qd) - 1))] >> 16) & 1u;
    float fp = lppUnpack(me & 255u), fc = lppUnpack((me >> 8) & 255u);
    if (fp < 0 || fc < 0) {   // solo donde falta: busca alrededor
        float3 cp = lppUnLogC(shQc[id.xy]), cc = lppUnLogC(shQd[id.xy]);
        float nP = 0, dP = 0, nC = 0, dC = 0;
        for (int dy = -LPP_GF; dy <= LPP_GF; dy++)
            for (int dx = -LPP_GF; dx <= LPP_GF; dx++) {
                uint2 n = uint2(clamp(int2(id.xy) + int2(dx, dy), int2(0, 0), int2(qd) - 1));
                uint v = shQa[n];
                uint vp = v & 255u, vc = (v >> 8) & 255u;
                if (fp < 0 && vp != 255u) { float3 e = lppUnLogC(shQc[n]) - cp; float w = exp(-dot(e, e) / (2 * LPP_GFS * LPP_GFS)); nP += w * float(vp) / 254.0; dP += w; }
                if (fc < 0 && vc != 255u) { float3 e = lppUnLogC(shQd[n]) - cc; float w = exp(-dot(e, e) / (2 * LPP_GFS * LPP_GFS)); nC += w * float(vc) / 254.0; dC += w; }
            }
        if (fp < 0) fp = dP > .5 ? nP / dP : -1;
        if (fc < 0) fc = dC > .5 ? nC / dC : -1;
    }
    uint z = shZ[id.xy];
    uint2 nd = dimsOf(shN1);
    bool near = shN1[min(uint2((float2(id.xy) * 4 + 2) / 32), nd - 1)] != 0;
    bool zone = near && float(z & 65535u) / 65535.0 > LPP_ZT && float(z >> 16) / 65535.0 / 16 > LPP_MINE;
    shF[id.xy] = lppPack(fp) | (lppPack(fc) << 8) | (objd << 16) | ((zone ? 1u : 0u) << 17);
}
float lppMaskAt(float2 z, bool forC) {   // estado de sombra (0..1) de P o de C en el sitio z de la pantalla; -1 no se sabe
    uint2 hd = hdims(), qd = qdims();
    uint k = shK[uint2(clamp(int2(z * .5), int2(0, 0), int2(hd) - 1))];
    if ((k >> 20) & 1u) return -1;
    float v = lppUnpack(forC ? (k >> 8) & 255u : k & 255u);
    if (v >= 0) return v;
    uint f = shF[uint2(clamp(int2(z * .25), int2(0, 0), int2(qd) - 1))];
    return lppUnpack(forC ? (f >> 8) & 255u : f & 255u);
}
bool lppFolAt(float2 z) { uint2 hd = hdims(); return ((shK[uint2(clamp(int2(z * .5), int2(0, 0), int2(hd) - 1))] >> 20) & 1u) != 0; }
float3 lppBoxAt(Texture2D<float4> T, float2 z) {
    float3 a = 0;
    [unroll] for (int dy = -1; dy <= 1; dy++)
        [unroll] for (int dx = -1; dx <= 1; dx++) a += T.SampleLevel(linearClamp, (z + float2(dx, dy)) / float2(size), 0).rgb;
    return a / 9;
}
// DeltaFG17Debug: provenance instrumentation ONLY. Compiled as separate PSOs.
// rec[3]: 0..2 original; 3..7 bypass; 8..15 final class; 16 GEOPLT; 17 SST;
// 18/19 geo P/C valid; 20/21 LPP candidate; 22/23 optical P/C valid; 24..27 LPP reason;
// 28 filled geometry; 29 missing geometry; 30 exit-hole; 31 optical agreement.
#define DBG_GEO 1u
#define DBG_RELIT 2u
#define DBG_OPT 3u
#define DBG_MIX 4u
#define DBG_SXD 5u
#define DBG_LPP_DONOR 6u
#define DBG_LPP_RELIT 7u
#define DBG_SIL 8u
#define DBG_GEOPLT 9u
#define DBG_SST 10u
#define DBG_FRANJA 11u   // FG17Debug3: textura de la geometria con la luz de la busqueda (FRANJA)
#define DBG_GEO_FLAG (1u << 16)
#define DBG_SST_FLAG (1u << 17)
#define DBG_LPP_SHIFT 20u
#define DBG_GP (1u << 18)
#define DBG_GC (1u << 19)
#define DBG_OP (1u << 22)
#define DBG_OC (1u << 23)
#define DBG_REASON_SHIFT 24u
#define DBG_FILLED (1u << 28)
#define DBG_MISSING (1u << 29)
#define DBG_EXIT (1u << 30)
#define DBG_BOTHS (1u << 31)
#define DBG_BYPASS_SHIFT 3u
uint debugRGB(float3 c) {
    uint r = uint(saturate(c.x)*1023 + .5), g = uint(saturate(c.y)*1023 + .5), b = uint(saturate(c.z)*1023 + .5);
    return r | (g << 10) | (b << 20);
}
float3 debugUnRGB(uint c) { return float3(c & 1023u, (c >> 10) & 1023u, (c >> 20) & 1023u) / 1023.0; }
uint debugWeightPack(float wg, float wr, float wo, float ws) {
    return uint(saturate(wg)*255+.5) | (uint(saturate(wr)*255+.5)<<8) | (uint(saturate(wo)*255+.5)<<16) | (uint(saturate(ws)*255+.5)<<24);
}
uint debugWeights(float U, float A, float inner, uint fl, float inc, float silBlend) {
    float wg=(1-U)*(1-STEX*A), wr=U*(1-inner), wo=(1-U)*STEX*A+U*inner;
    if (fl & 1u) { wg=0; wr=0; wo=1; }
    if (fl & 4u) { wg*=1-inc; wr*=1-inc; wo=lerp(wo,1.0f,inc); }
    wg*=1-silBlend; wr*=1-silBlend; wo*=1-silBlend;
    return debugWeightPack(wg,wr,wo,silBlend);
}
uint debugTag(uint meta, uint cls) { return (meta & ~0xff00u) | (cls << 8); }
uint debugDominant(float U, float A, float inner, uint fl, float inc, float silBlend) {
    // Exact coefficients of the nested lerps in composeB, before output format quantization.
    float wg = (1.0 - U) * (1.0 - STEX * A);
    float wr = U * (1.0 - inner);
    float wo = (1.0 - U) * STEX * A + U * inner;
    if (fl & 1u) { wg = 0; wr = 0; wo = 1; }
    if (fl & 4u) { wg *= 1.0 - inc; wr *= 1.0 - inc; wo = lerp(wo, 1.0f, inc); }
    wg *= 1.0 - silBlend; wr *= 1.0 - silBlend; wo *= 1.0 - silBlend;
    // Do not present an extrapolative or evenly mixed pixel as a pure source.
    if (min(wg, min(wr, wo)) < -0.0001) return DBG_MIX;
    if (silBlend > 0.5) return DBG_SIL;
    if (wg > 0.5) return (fl & DBG_GEO_FLAG) ? DBG_GEOPLT : DBG_GEO;
    if (wr > 0.5) return (fl & DBG_SST_FLAG) ? DBG_SST : DBG_RELIT;
    if (wo > 0.5) return DBG_OPT;
    return DBG_MIX;
}

// decision por pixel (en composeA, despues de todo): devuelve true si pinta
bool lppApply(uint2 px, float2 x, float t, float4 gP, float4 gC, bool okP, bool okC, float2 p, float2 c, out float4 o, out uint debugLppKind, out uint debugReason) {
    o = 0;
    debugLppKind = 0u; debugReason = 0u;
    if (transfer == 0) { debugReason = 1u; return false; }   // umbrales del tono pensados para la imagen codificada (no HDR lineal)
    uint2 qd = qdims();
    uint f = shF[uint2(clamp(int2(x * .25), int2(0, 0), int2(qd) - 1))];
    if (((f >> 17) & 1u) == 0) { debugReason = 2u; return false; }
    if (((f >> 16) & 1u) != 0) { debugReason = 3u; return false; }            // fuera de la zona o junto al objeto
    if (length(motionLinear(x)) <= LPP_MMIN * lppScale()) { debugReason = 4u; return false; }           // el suelo apenas resbala: la geometria vale
    if (FON(16u) && (!lppPlane3(x) || !lppPlane3(c))) { debugReason = 5u; return false; }                             // FG16: solo sobre el plano del suelo
    float sp = lppMaskAt(x, false), sc = lppMaskAt(x, true);
    bool kp = sp >= 0, kc = sc >= 0;
    float st = (kp && kc) ? ((sp > .5) == (sc > .5) ? .5 * (sp + sc) : (t < .5 ? sp : sc)) : (kp ? sp : (kc ? sc : -1));
    if (FON(13u) && kp && kc && (sp > .5) != (sc > .5)) { debugReason = 6u; return false; }   // FG17 (AGREE): P y C no coinciden aqui: la luz no va quieta en pantalla
    if (st < 0 || (st > LPP_DEC && st < 1 - LPP_DEC)) { debugReason = 7u; return false; }
    float a = lppMaskAt(p, false), b = lppMaskAt(c, true);
    bool ka = okP && a >= 0 && !lppFolAt(p), kb = okC && b >= 0 && !lppFolAt(c);
    if (!ka && !kb) { debugReason = 8u; return false; }
    bool mA = ka && abs(st - a) < .5, mB = kb && abs(st - b) < .5;
    if ((mA || !ka) && (mB || !kb)) { debugReason = 9u; return false; }                                // las muestras ya tienen la luz de aqui
    if (kp && kc && (sp > .5) != (sc > .5) && ka && kb && (a > .5) == (b > .5)) { debugReason = 10u; return false; }   // aqui la luz va con el suelo
    uint cntS = shL[uint2(3, 0)];
    float3 logk = cntS > 100 ? float3(asint(shL[uint2(0, 0)]), asint(shL[uint2(1, 0)]), asint(shL[uint2(2, 0)])) / (LPP_ACCS * float(cntS)) : float3(-.75, -.7, -.55);
    bool both = ka && kb;
    if (both) {   // la diferencia real de las dos muestras tiene que cuadrar con sus estados
        float dd = mean3(lgp(lppBoxAt(currClean, c)) - lgp(lppBoxAt(prevClean, p)));
        if (abs(dd - (b - a) * mean3(logk)) > LPP_CONS) { debugReason = 11u; return false; }
    }
    if (mA && !mB) { o = gP; debugLppKind = 1u; debugReason = 12u; return true; }
    if (mB && !mA) { o = gC; debugLppKind = 1u; debugReason = 12u; return true; }
    float wc = both ? t : (kb ? 1.0 : 0.0);
    float3 eP = exp(clamp(st - a, -1, 1) * logk), eC = exp(clamp(st - b, -1, 1) * logk);
    o = float4((1 - wc) * gP.rgb * eP + wc * gC.rgb * eC, lerp(gP.a, gC.a, wc));
    debugLppKind = 2u; debugReason = 13u;
    return true;
}
// FG24 (LUZ24): un cambio de luz con forma de sombra (o nada): los tres canales en el mismo sentido y en proporcion
bool luzForma(float3 v) {
    float3 av = abs(v);
    float mx = max(av.r, max(av.g, av.b));
    float L = dot(v, LUMW);
    // y con el tinte de la sombra de NTE (cielo azul: el rojo cambia mas que el azul; medido 0,4-0,5 de la luminancia en
    // 24229/23908/32254): el borde de una raya blanca (sin tinte) o amarilla no es luz
    return (max(v.r, max(v.g, v.b)) <= 0 || min(v.r, min(v.g, v.b)) >= 0) && min(av.r, min(av.g, av.b)) > .35 * mx &&
           (v.r - v.b) * (L < 0 ? -1.0 : 1.0) >= .2 * abs(L);
}
// El desplazamiento de una superficie rapida no transporta lo que permanece fijo en pantalla.
bool contourProbe() { return transfer != 0 && (flags & 0x20000u) != 0; }

bool crossedFixedContour(float2 x, float2 tap, float2 nativeMotion, float2 sceneMotion,
                         float3 anchor, bool previous) {
    if (!inside(tap) || length(tap - x) <= 3.0 * float(size.x) / 2560.0) return false;
    if (dot(nativeMotion, sceneMotion) < .45 * dot(sceneMotion, sceneMotion)) return true;

    // El estado del donante se queda en su lugar en las dos imagenes reales.
    float3 lp = lpAtP(tap), lc = lpAtC(tap);
    float contrast = dot(abs((previous ? lp : lc) - anchor), float3(1,1,1)) / 3;
    return contrast > .01075 && peak(abs(lp - lc)) < .0274 + .65 * contrast;
}

uint contourSources(float2 x, bool useHUD, float2 p, float2 c, bool okP, bool okC,
                    float2 sp, float2 sc, float2 f) {
    float2 mp = prevMotionAt(x), mc = motionLinear(x);
    float mpLen = length(mp), mcLen = length(mc);
    if (min(mpLen, mcLen) <= .0242 * float(size.x) || dot(mp, mc) <= .7 * mpLen * mcLen) return 0;

    float zp = closeness(prevDepth, x), zc = closeness(currDepth, x);
    if (min(zp, zc) <= 1e-6 || max(zp, zc) >= 1.14 * min(zp, zc)) return 0;

    float3 lp = lpAtP(x), lc = lpAtC(x);
    if (peak(abs(lp - lc)) >= .045) return 0;
    if (peak(abs(loadP(useHUD, int2(x)).rgb - loadC(useHUD, int2(x)).rgb)) >= .151) return 0;
    float2 v = .5 * (mp + mc);
    float3 anchor = .5 * (lp + lc);
    bool geo = (okP && crossedFixedContour(x, p, prevMotionAt(p), v, anchor, true)) ||
               (okC && crossedFixedContour(x, c, motionLinear(c), v, anchor, false));
    bool opt = dot(f, v) < .55 * dot(v, v) || length(f - v) > .72 * length(v) ||
               crossedFixedContour(x, sp, prevMotionAt(sp), v, anchor, true) ||
               crossedFixedContour(x, sc, motionLinear(sc), v, anchor, false);
    return 4u | (geo ? 1u : 0u) | (opt ? 2u : 0u);
}

[numthreads(8, 8, 1)]
void composeA(uint3 id : SV_DispatchThreadID, uint lane : SV_GroupIndex) {
    bool useHUD = hudDecision(lane);
    bool cut = cutDecision(lane);
    // FG17: un corte detectado aqui (despues de shClear/shEvid) invalida las sumas de esta pareja como historia de KABS
    if (cut && all(id.xy == uint2(0, 0))) shL[uint2(12, 0)] = 0u;
    if (any(id.xy >= size)) return;
    if (contourProbe()) col[1][id.xy] = 0;
    lppC[id.xy] = float4(0, 0, 0, -1);
    if (transfer != 0 && FON(19u) && FON(1u) && !(FON(29u) && FON(23u))) { col[3][id.xy] = 0u; col[5][id.xy] = 0u; }   // FG17Debug4 (SXDSUAVE): SXD pendiente de fundir en composeB
    lppD[id.xy] = 0u;
    float4 original = currColor.Load(int3(id.xy, 0));
    rec[0][id.xy] = 0;
    rec[1][id.xy] = 0;
    rec[2][id.xy] = 0;
    rec[3][id.xy] = 2u;   // ya pintado (no tocar en los pases B)
    donR[id.xy] = 0u;   // FG22: siempre (bypass sin registro valido; la captura lo lee tambien con BIDIR.off)
    [unroll] for (uint j=0;j<5;j++) dbg[j][id.xy] = 0u;
    if (reset) { rec[3][id.xy] |= 1u << DBG_BYPASS_SHIFT; result[id.xy] = original; return; }
    if (FON(10u)) {   // CUT_ON (interruptor)
    // Nova14: corte de camara que el juego no avisa (giro de 90 grados de una imagen a otra, cambio de plano en una
    // cinematica): no hay nada que interpolar -> la imagen real (antes salia una mezcla rota de las dos)
    if (cut) { rec[3][id.xy] |= 2u << DBG_BYPASS_SHIFT; result[id.xy] = original; return; }
    }
    if (FON(6u)) {   // MENU_ON (interruptor)
    // Nova14: menu o pantalla completa encima del juego (la imagen limpia no coincide con la que se ve casi en ningun
    // punto de prueba): la imagen real. Las listas que se desplazan a saltos con filas iguales no se pueden interpolar
    // (la busqueda encaja la fila de al lado: manchas blancas, texto que falta)
    if (cleanPair && hudMatches <= 1) { rec[3][id.xy] |= 3u << DBG_BYPASS_SHIFT; result[id.xy] = original; return; }
    }
    bool hud24 = false; float hk24 = 0;   // FG24 (HUD24)
    if (useHUD) {
        float3 scene = currClean.Load(int3(id.xy, 0)).rgb;
        bool hC = peak(abs(original.rgb - scene)) > .003 + .004 * peak(abs(scene)), hP = false;
        bool h24 = bidir() && (flags & 4u) == 0;
        if (!hC && h24) {   // FG24 (HUD24): el HUD esta quieto: si se ve en P tambien esta aqui (texto blanco sobre raya blanca en C)
            float3 sP = prevClean.Load(int3(id.xy, 0)).rgb;
            hP = peak(abs(prevColor.Load(int3(id.xy, 0)).rgb - sP)) > .003 + .004 * peak(abs(sP));
        }
        if (hC || hP) {
            if (h24) {   // FG24: sigue por la ruta completa (el fondo de t) y composeB pone el HUD encima con su transparencia
                hud24 = true;
                float3 hbP = prevClean.Load(int3(id.xy, 0)).rgb, hdb = scene - hbP, hdO = original.rgb - prevColor.Load(int3(id.xy, 0)).rgb;
                float hden = dot(hdb, hdb);
                if (hden > .0025) {
                    hk24 = saturate(dot(hdO, hdb) / hden);
                    if (peak(abs(hdO - hk24 * hdb)) > .03 + .1 * peak(abs(hdb))) hk24 = 0;
                }
            }
            else { rec[3][id.xy] |= 4u << DBG_BYPASS_SHIFT; result[id.xy] = original; return; }
        }
    }
    float t = phaseTime();
    float2 x = float2(id.xy) + .5;
    // --- busqueda: vector de media resolucion, muestras a resolucion completa (como LS15)
    float2 f = fAt(x);
    float2 sp = x + t * f, sc = x - (1 - t) * f;
    float4 a = srcP(useHUD, sp), b = srcC(useHUD, sc);
    bool pin = all(sp >= 0) && all(sp <= float2(size)), cin = all(sc >= 0) && all(sc <= float2(size));
    float err = peak(abs(a.rgb - b.rgb));
    // OPT A5: la ventana 3x3 solo si alguna de sus dos estadisticas tiene consumidor (mismas sumas en el mismo orden)
    float wst = saturate((err - .1) / .1);
    bool needStill = dot(f, f) < 4, needLum = pin == cin && wst != 0;
    float still = 0, stillLum = 0;
    if (needStill || needLum) {
        [unroll] for (int sy = -1; sy <= 1; sy++)
            [unroll] for (int sx = -1; sx <= 1; sx++) {
                int2 q = int2(id.xy) + int2(sx, sy);
                float3 pq = loadP(useHUD, q).rgb, cq = loadC(useHUD, q).rgb;
                if (needStill) still = max(still, peak(abs(pq - cq)));
                if (needLum) stillLum += dot(lerp(pq, cq, t), LUMW) / 9;
            }
    }
    float wc = t;
    if (pin != cin) wc = cin ? 1.0 : 0.0;
    else if (needLum) {
        float alone = abs(dot(b.rgb, LUMW) - stillLum) < abs(dot(a.rgb, LUMW) - stillLum) ? 1.0 : 0.0;
        wc = lerp(t, alone, wst);
    }
    float4 o15 = lerp(a, b, wc);
    if (needStill && still < .02) o15 = lerp(loadP(useHUD, int2(id.xy)), loadC(useHUD, int2(id.xy)), t);
    if ((flags & 1u) == 0) { result[id.xy] = o15; rec[3][id.xy] = debugTag(2u | (5u << DBG_BYPASS_SHIFT), DBG_OPT); dbg[0][id.xy]=debugWeightPack(0,0,1,0); return; }   // sin profundidad: solo la busqueda
    if (FON(6u)) {   // MENU_ON (interruptor)
    // menu o pantalla completa encima del juego: la imagen que se ve no coincide con la limpia casi en ningun punto de
    // prueba -> la profundidad y el movimiento del juego son de la escena tapada, no de lo que se ve: solo la busqueda
    // (como DeltaLS, que no usaba la geometria)
    // (Nova14: el menu ya salio arriba con la imagen real)
    }
    // --- geometria
    float4 gC, gP, og;
    bool okC, okP;
    float D;
    uint key;
    float2 c, p;
    bool exitHole;
    bool exitOk;   // FG20: la salida por el borde se resolvio con la muestra EXH certificada
    uint donor;   // FG21: 1 C directo, 2 P directo, 3 relleno, 0 nada
    bool occO;   // FG26 (UNILAT)
    geoResolve(x, t, useHUD, gC, gP, og, okC, okP, D, key, c, p, exitHole, exitOk, donor, occO);
    if (contourProbe()) col[1][id.xy] = contourSources(x, useHUD, p, c, okP, okC, sp, sc, f);
    dbg[1][id.xy] = debugRGB(gP.rgb); dbg[2][id.xy] = debugRGB(gC.rgb);
    dbg[3][id.xy] = packFlow(p-x); dbg[4][id.xy] = packFlow(c-x);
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
    // --- geometria: textura (normalizada por su luz) y luz de sus dos muestras
    float3 LgC = lpAtC(c), LgP = lpAtP(p);
    // luz quieta en pantalla (sombra de algo que va con la camara: la moto), comprobada en tres sitios: en este pixel y en
    // los sitios de las muestras del juego, P y C tienen la misma luz en el mismo sitio de la pantalla (una raya pintada
    // que se mueve con el suelo no lo cumple en sus fuentes). Con una sola muestra del juego basta su sitio. Esa es la luz
    // en t (la busqueda puede seguir el grano del asfalto dentro de la sombra y traer suelo iluminado)
    bool useS = false;
    float difS = 0;
    float3 sstP = float3(0, 0, 0), sstC = float3(0, 0, 0);
    bool sstX = false;
    if (FON(23u) && (okP || okC)) {   // OPT A2: sin SST, sin donante o sin cX no hay luz quieta posible
        sstP = lpAtP(x); sstC = lpAtC(x);
        sstX = peak(abs(lg3(sstP) - lg3(sstC))) < SST_T;
    }
    if (sstX) {
        float3 lsP = sstP, lsC = sstC;
        float3 Ls = lerp(lsP, lsC, t);
        bool cX = sstX;
        bool cP = okP && peak(abs(lg3(LgP) - lg3(lpAtC(p)))) < SST_T;
        bool cC = okC && peak(abs(lg3(lpAtP(c)) - lg3(LgC))) < SST_T;
        float dP = okP ? peak(abs(lg3(Ls) - lg3(LgP))) : 0, dC = okC ? peak(abs(lg3(Ls) - lg3(LgC))) : 0;
        float dG = peak(abs(lg3(Ls) - lg3(lerp(LgP, LgC, t))));
        useS = cX && ((okC && okP && cP && cC && dG > .06) || (okC && !okP && cC && dC > .06) || (okP && !okC && cP && dP > .06));
        {   // y la diferencia de luz va en el mismo sentido en los tres colores (una sombra oscurece todo; una raya amarilla
            // o roja larga que pasa por aqui no: el azul o el verde no bajan)
            float3 Lref = (okC && okP) ? lerp(LgP, LgC, t) : (okC ? LgC : LgP);
            float3 dd = lg3(Ls) - lg3(Lref);
            useS = useS && (max(dd.r, max(dd.g, dd.b)) < -SSTP_T || min(dd.r, min(dd.g, dd.b)) > SSTP_T);
    if (FON(0u)) {   // SSTQ_ON (interruptor)
            // y en proporcion de sombra: el color que menos cambia, al menos un 35 % del que mas; el azul no mas de 1.3
            // veces el rojo (una raya amarilla que pasa: el azul casi no cambia; una blanca sobre rojo: el rojo casi no)
            float3 ad = abs(dd);
            useS = useS && min(ad.r, min(ad.g, ad.b)) > SSTQ_A * max(ad.r, max(ad.g, ad.b)) && ad.b <= SSTQ_B * ad.r;
    }
        }
    if (useS && FON(2u)) {   // OPT P4 (FG23d): veto puro. SSTS_ON (interruptor)
        // la busqueda (valida y de acuerdo consigo misma) dice otra luz: las rayas repetidas de un paso de cebra con la camara
        // girando enganan a la prueba de los tres sitios (en el mismo sitio de la pantalla una raya cae donde estaba otra),
        // pero la busqueda sigue a las rayas y ve que la luz no esta quieta
        if (bothS && peak(abs(lg3(Ls) - lg3(lerp(LsP, LsC, t)))) > SSTS_T) useS = false;
    }
        bool att = false;
    if (FON(3u)) {   // SSTA_ON (interruptor)
        {   // la luz del pixel va pegada al suelo: lo que habia aqui en C venia de x+M en P con la misma luz, y lo que habia
            // aqui en P va a C con la misma luz -> es textura (pintura que se repite), no una sombra quieta ni una que se mueve
            float2 ma = motionLinear(x);
            if (dot(ma, ma) > SSTA_MV * SSTA_MV) {   // OPT A3: sin movimiento att es falso
                bool aC = peak(abs(lg3(lsC) - lg3(lpAtP(x + ma)))) < SST_T;
                if (aC) {   // OPT P5 (FG23d): sin aC, att = falso sin invertir el movimiento
                    float2 qa = x - ma;
                    [unroll] for (uint ia = 0; ia < SSTA_IT; ia++) qa = x - motionLinear(qa);
                    att = peak(abs(lg3(lsP) - lg3(lpAtC(qa)))) < SST_T;
                }
            }
            if (att) useS = false;
        }
    }
        // sombra que se mueve o cambia de forma (la moto gira): las fuentes del juego no estan quietas, pero en el pixel P y C
        // tienen la misma luz, la busqueda (comprobada) dice lo mismo, y el cambio respecto a las muestras del juego tiene el
        // color de una sombra (todo mas oscuro y mas azulado, o al reves al salir de ella). Una raya blanca (gris, sin tinte)
        // o amarilla (el azul no baja) no lo cumple
        if (!useS && !att && cX && okC && okP && vC && vP && peak(abs(lg3(LsP) - lg3(LsC))) < SST_T &&
            peak(abs(lg3(lerp(LsP, LsC, t)) - lg3(Ls))) < SST_T) {
            float3 dl = lg3(Ls) - lg3(lerp(LgP, LgC, t));
            bool dk = max(dl.r, max(dl.g, dl.b)) < -SSTB_A && dl.b - dl.r > SSTB_B;
            bool br = min(dl.r, min(dl.g, dl.b)) > SSTB_A && dl.r - dl.b > SSTB_B;
            useS = dk || br;
    if (FON(0u)) {   // SSTQ_ON (interruptor)
            float3 adl = abs(dl);   // y con forma de sombra (una raya amarilla: el azul casi no cambia)
            useS = useS && min(adl.r, min(adl.g, adl.b)) > SSTQ_A * max(adl.r, max(adl.g, adl.b));
    }
        }
        difS = max(dP, dC);
        if (!FON(23u)) useS = false;   // FG17Debug5 (SST.off): sin sustitucion por la luz quieta
        if (useS) { Lt = Ls; hasL = true; }
    }
    float3 nC = (gC.rgb + .03) / (LgC + .03), nP = (gP.rgb + .03) / (LgP + .03);
    float texRaw = peak(abs(nC - nP));
    float both = (okC && okP) ? 1.0 : 0.0, oneC = (okC && !okP) ? 1.0 : 0.0, oneP = (okP && !okC) ? 1.0 : 0.0;
    float lt = dot(Lt, LUMW), lP = dot(LgP, LUMW), lC = dot(LgC, LUMW), den = lC - lP;
    float wl = saturate((lt - lP) / (abs(den) < 1e-4 ? 1e-4 : den));
    float lightChg = ramp(peak(abs(lg3(LgC) - lg3(LgP))), .06, .12);
    float wb = both * (t + (FON(22u) ? lightChg : 0.0) * (wl - t)) + oneC;   // FG17Debug5 (WB.off): sin eleccion por la luz
    float4 gbase = lerp(gP, gC, wb);
    float3 Lb = lerp(LgP, LgC, wb);
    float3 gain = 1;   // OPT A6: la ganancia solo si la usa el relit
    if (FON(20u) && FON(21u) && (FON(24u) || useS)) gain = clamp((Lt + .03) / (Lb + .03), 1 / GMAX, GMAX);   // FG17Debug5 (GAIN.off; LTOPT.off: la luz optica no re-ilumina)
    float4 relit = float4(gbase.rgb * gain, gbase.a);
    if (!FON(20u)) relit = og;   // FG17Debug5 (RELIT.off): geometria pura
    // --- confianza: la zona que cubre el pixel, y la de donde salen las muestras geometricas
    float trust = trustAt(x);
    float trC = okC ? trustCAt(c) : 0.0, trP = okP ? trustPAt(p) : 0.0;   // OPT P3 (FG23d)
    float trS = max(trust, max((okC ? 1.0 : 0.0) * trC * wb, (okP ? 1.0 : 0.0) * trP * (1 - wb)));
    bool nvC = vC && !nearer(zsc, D), nvP = vP && !nearer(zsp, D);
    float sv1 = ((nvP && (nvC || !inC)) || (nvC && (nvP || !inP))) ? 1.0 : 0.0;
    bool nada = !okC && !okP;
    float Uraw = trS * (hasL ? 1.0 : 0.0) * (nada ? 0.0 : 1.0);
    // lo que sale (o entra) por el borde: la otra imagen no puede tenerlo y la busqueda no se puede comprobar -> geometria
    bool cOut = any(c < 0) || any(c >= float2(size)), pOut = any(p < 0) || any(p >= float2(size));
    bool vetoU = false;   // FG21: Uraw anulado por un veto (composeB no puede devolverle peso)
    if ((okP && !okC && cOut) || (okC && !okP && pOut)) { Uraw = 0; vetoU = true; }
    // las dos muestras del juego tienen el mismo color: el punto va pegado y con la misma luz en P y en C; no hay nada que
    // re-iluminar ni que buscar (rayas pintadas que se acercan: la luz en grande engana por el cambio de tamano)
    float gm = both * (1 - ramp(peak(abs(gC.rgb - gP.rgb)), GEOC_A, GEOC_B)) * (useS ? 0.0 : 1.0);
    Uraw *= 1 - gm;
    if (useS && difS > SSTD_T) Uraw = 1;   // la luz quieta comprobada (y fuerte) manda aunque la zona parezca pegada
    if (FON(4u)) {   // GSH_ON (interruptor)
    // con una sola muestra del juego (franja junto a lo que se mueve: el fondo que aparece al lado del personaje), la luz
    // de la busqueda solo vale si el cambio tiene forma de sombra (los tres colores juntos y en proporcion parecida). Si
    // no, la busqueda esta leyendo otro material (el asfalto gris que sigue al personaje sobre una raya amarilla del fondo)
    // y re-iluminar con eso deja la raya medio borrada (mancha amarilla transparente)
    if (oneC + oneP > 0) {   // OPT A3: GSH solo veta con una sola muestra
        float3 dg = lg3(Lt) - lg3(Lb), ag = abs(dg);
        bool shp = (max(dg.r, max(dg.g, dg.b)) < 0 || min(dg.r, min(dg.g, dg.b)) > 0) &&
                   min(ag.r, min(ag.g, ag.b)) > GSH_K * max(ag.r, max(ag.g, ag.b));
        if (oneC + oneP > 0 && max(ag.r, max(ag.g, ag.b)) > .06 && !shp) { Uraw = 0; vetoU = true; }
    }
    }
    float singleTerm = (oneC + oneP) * (oneC * trC + oneP * trP) * sv1;
    if (FON(8u)) {   // EXW_ON (interruptor)
    // lo que sale por el borde de C: la muestra de P sola no se puede comprobar; la busqueda (comprobada en las dos
    // imagenes) manda dentro de la zona (probado lo contrario, que la muestra de P mande: algo peor)
    if (exitHole && okP) singleTerm = 1;
    }
    // FG24 (LUZ24; FG25: decidido antes de GEOLUZ fina, que donde manda LUZ24 ya no corre): luz del suelo por razones de la misma porcion de suelo (ver aplicar_fg24_luz.py)
    bool luz24 = false;
    if (bidir() && (flags & 2u) == 0 && FON(20u) && FON(21u) && (okP || okC) && donor != 5u && (donor != 3u || (flags & 128u) != 0) && lppOnPlane(x)) {   // FG26 (A3): no en el relleno   // en el suelo
        float cCx = closeness(currDepth, x), cPx = closeness(prevDepth, x);
        float2 mx = motionLinear(x), x3 = x + mx;
        float2 y = x - mx;
        [unroll] for (uint iy = 0; iy < 4; iy++) y = x - motionLinear(y);
        float2 my = motionLinear(y);
        float lm = length(mx);
        bool mov24 = lm > 3;   // el suelo resbala bajo la sombra (la moto y lo que va con la camara, no)
        // d1: lo que hay en x en C (la misma superficie que en t) y de donde venia en P (no tapado: ni mas cerca, ni otro
        // movimiento en P)
        bool v1 = abs(cCx - D) <= ZSEP * D && inside(x3) && mov24;
        if (v1) {
            float cPu = closeness(prevDepth, x3);
            float2 pm = prevMotionAt(x3);
            v1 = cPu <= cCx * (1 + 2 * ZSEP) + 1e-6 && cPu >= cCx * .5 && length(pm - mx) <= .35 * lm + 3;
        }
        // d2: lo que hay en x en P y a donde va en C (punto fijo comprobado)
        bool v2 = abs(cPx - D) <= ZSEP * D && inside(y) && mov24 && length(y + my - x) <= max(2.0, .05 * lm);
        if (v2) {
            float cCy = closeness(currDepth, y);
            v2 = cCy >= cPx * (1 - 2 * ZSEP) - 1e-6 && cCy <= cPx * 2.0;
        }
        float3 d1 = 0, d2 = 0, q = 0;
        // razones de la media en cruz (5 tomas, el mismo trozo de suelo en las dos imagenes): menos ruido de textura,
        // DLSS y desenfoque de movimiento; el borde de la sombra se ablanda 1 px
        const float2 o5[5] = {float2(0, 0), float2(1, 0), float2(-1, 0), float2(0, 1), float2(0, -1)};
        if (v1) {
            [unroll] for (uint k5 = 0; k5 < 5; k5++) d1 += lg3(srcC(useHUD, x + o5[k5]).rgb) - lg3(srcP(useHUD, x3 + o5[k5]).rgb);
            d1 *= .2; d1 *= ramp(abs(dot(d1, LUMW)), .10, .25);
        }
        if (v2) {
            [unroll] for (uint k5 = 0; k5 < 5; k5++) d2 += lg3(srcP(useHUD, x + o5[k5]).rgb) - lg3(srcC(useHUD, y + o5[k5]).rgb);
            d2 *= .2; d2 *= ramp(abs(dot(d2, LUMW)), .10, .25);
        }
        if (okP && okC) {
            [unroll] for (uint k5 = 0; k5 < 5; k5++) q += lg3(srcC(useHUD, c + o5[k5]).rgb) - lg3(srcP(useHUD, p + o5[k5]).rgb);
            q *= .2; q *= ramp(abs(dot(q, LUMW)), .10, .25);
        }
        // con forma de sombra (los tres colores en el mismo sentido, en proporcion y con el tinte de la sombra): petalos,
        // reflejos o el borde de una raya pintada no son luz. Un cambio pequeno sin esa forma es ruido (se anula); uno
        // grande, la ruta anterior
        bool f1 = luzForma(d1), f2 = luzForma(d2), fq = luzForma(q);
        bool shp24 = (f1 || abs(dot(d1, LUMW)) < .25) && (f2 || abs(dot(d2, LUMW)) < .25) && (fq || abs(dot(q, LUMW)) < .25);
        if (!f1) d1 = 0;
        if (!f2) d2 = 0;
        if (!fq) q = 0;
        bool sig = max(abs(dot(d1, LUMW)), max(abs(dot(d2, LUMW)), abs(dot(q, LUMW)))) > 0;
        float3 a24 = 0, b24 = 0;
        bool got24 = false;
        if (sig && shp24) {   // FG25 (neutral): sin cambio de luz o sin forma de sombra got24 acaba en falso: sin desempate
        // desempate por la apariencia en x (P y C en x, si son la misma superficie): no da el valor (la textura en x es
        // otra), solo elige entre candidatos exactos
        float3 lx = 0; float nx = 0;
        bool eCx = abs(cCx - D) <= ZSEP * D, ePx = abs(cPx - D) <= ZSEP * D;
        if (eCx || ePx) {   // media 3x3 (menos ruido de textura; la luz no cambia en 3 px salvo en el borde)
            [unroll] for (int ey = -1; ey <= 1; ey++)
                [unroll] for (int ex = -1; ex <= 1; ex++) {
                    int2 qe = int2(id.xy) + int2(ex, ey);
                    if (eCx) { lx += lg3(loadC(useHUD, qe).rgb); nx += 1; }
                    if (ePx) { lx += lg3(loadP(useHUD, qe).rgb); nx += 1; }
                }
        }
        lx /= max(nx, 1.0);
        float eP = dot(lx - lg3(gP.rgb), LUMW), eC = dot(lx - lg3(gC.rgb), LUMW);
        if (okP && okC) {
            float3 ca[4], cb[4]; float cs[4]; uint nc = 0;
            if (v1) { ca[nc] = d1; cb[nc] = d1 - q; cs[nc] = 0; nc++; }
            if (v2) { ca[nc] = d2 + q; cb[nc] = d2; cs[nc] = 0; nc++; }
            ca[nc] = 0; cb[nc] = -q; cs[nc] = .15; nc++;   // x con la luz de p
            ca[nc] = q; cb[nc] = 0; cs[nc] = .15; nc++;    // x con la luz de c
            float best = 1e9; uint bi = 0;
            [unroll] for (uint k = 0; k < 4; k++) if (k < nc) {
                float s = nx > 0 ? abs(dot(ca[k], LUMW) - eP) + abs(dot(cb[k], LUMW) - eC) + cs[k]
                                 : abs(dot(ca[k], LUMW)) + abs(dot(cb[k], LUMW)) + cs[k];
                if (s < best) { best = s; bi = k; }
            }
            a24 = ca[0]; b24 = cb[0];
            [unroll] for (uint k2 = 1; k2 < 4; k2++) if (k2 == bi) { a24 = ca[k2]; b24 = cb[k2]; }
            if ((flags & 32u) == 0 && nx > 0) {   // FG25 (LUZSUAVE): mezcla ponderada (e^(-(s - mejor)/0,05)): continua
                float3 sa = 0, sb = 0; float sw = 0;
                [unroll] for (uint k3 = 0; k3 < 4; k3++) if (k3 < nc) {
                    float s3 = abs(dot(ca[k3], LUMW) - eP) + abs(dot(cb[k3], LUMW) - eC) + cs[k3];
                    float w3 = exp(-(s3 - best) / .05);
                    sa += w3 * ca[k3]; sb += w3 * cb[k3]; sw += w3;
                }
                a24 = sa / sw; b24 = sb / sw;
                // FG26 (A1): la mezcla en t de las dos razones, con peso continuo (masa de los candidatos 1 y 2 en la mezcla
                // y acuerdo entre ellas) en lugar de la rama dura por el ganador discreto: sin salto. a - b = q se conserva.
                // Interruptor: flags bit 9 (LUZT.off: la rama dura de FG25)
                if (v1 && v2 && (flags & 512u) == 0) {
                    float w12 = 0;
                    [unroll] for (uint k4 = 0; k4 < 2; k4++) {
                        float s4 = abs(dot(ca[k4], LUMW) - eP) + abs(dot(cb[k4], LUMW) - eC) + cs[k4];
                        w12 += exp(-(s4 - best) / .05);
                    }
                    float wT = (w12 / sw) * (1 - ramp(abs(dot(d1 - (d2 + q), LUMW)), .15, .25));
                    a24 = lerp(a24, lerp(d2 + q, d1, t), wT); b24 = lerp(b24, lerp(d2, d1 - q, t), wT);
                }
            }
            // las dos razones de acuerdo: mezcla en t (sombra que se mueve un poco: medio camino)
            if (!((flags & 32u) == 0 && nx > 0 && (flags & 512u) == 0))   // FG26: con A1 activa ya esta mezclada
            if (v1 && v2 && (bi == 0 || bi == 1) && abs(dot(d1 - (d2 + q), LUMW)) < .2) { a24 = lerp(d2 + q, d1, t); b24 = lerp(d2, d1 - q, t); }
            got24 = v1 || v2 || (nx > 0 && abs(dot(q, LUMW)) > 0);   // sin ninguna razon en x y sin cambio en los donantes: la ruta anterior
        } else if (okC && !okP) {
            float sd = v2 ? abs(dot(d2, LUMW) - eC) : 1e9, s0 = abs(eC) + .15;
            b24 = (v2 && (nx == 0 || sd <= s0)) ? d2 : 0; got24 = nx > 0 || (v2 && abs(dot(d2, LUMW)) < .02);
        } else if (okP && !okC) {
            float sd = v1 ? abs(dot(d1, LUMW) - eP) : 1e9, s0 = abs(eP) + .15;
            a24 = (v1 && (nx == 0 || sd <= s0)) ? d1 : 0; got24 = nx > 0 || (v1 && abs(dot(d1, LUMW)) < .02);
        }
        }
        // solo donde hay un cambio de luz cerca (si no, la ruta de siempre) y con forma de sombra (ver arriba)
        got24 = got24 && sig && shp24;
        if (got24) {
            float wq = (okP && okC) ? t : (okC ? 1.0 : 0.0);
            float3 lP = gP.rgb * exp(clamp(a24, -1.5, 1.5)), lC = gC.rgb * exp(clamp(b24, -1.5, 1.5));
            float4 l24 = float4(lerp(lP, lC, wq), lerp(gP.a, gC.a, wq));
            og = l24; relit = l24; luz24 = true;
        }
    }
    bool fineSh = false;
    float fineW = 0;
    if (bidir() && FON2(15u) && okP && okC && sstX && donor != 5u && !luz24) {   // FG22b (GEOLUZ fina); FG25: no donde manda LUZ24
        float zpx = closeness(prevDepth, x), zcx = closeness(currDepth, x);
        if (abs(zpx - D) <= ZSEP * D && abs(zcx - D) <= ZSEP * D) {
        float zpd = closeness(prevDepth, p), zcd = closeness(currDepth, c);
        float3 mPx = float3(0, 0, 0), mCx = float3(0, 0, 0), mPd = float3(0, 0, 0), mCd = float3(0, 0, 0);
        float nPx = 0, nCx = 0, nPd = 0, nCd = 0;
        [unroll] for (int fy = -1; fy <= 1; fy++)
            [unroll] for (int fx = -1; fx <= 1; fx++) {
                float2 o = float2(fx, fy) * 2, a2 = x + o, bp = p + o, bc = c + o;
                if (abs(((fx == 0 && fy == 0) ? zpx : closeness(prevDepth, a2)) - zpx) <= ZSEP * zpx) { mPx += loadP(useHUD, int2(a2)).rgb; nPx += 1; }
                if (abs(((fx == 0 && fy == 0) ? zcx : closeness(currDepth, a2)) - zcx) <= ZSEP * zcx) { mCx += loadC(useHUD, int2(a2)).rgb; nCx += 1; }
                if (abs(((fx == 0 && fy == 0) ? zpd : closeness(prevDepth, bp)) - zpd) <= ZSEP * zpd) { mPd += loadP(useHUD, int2(bp)).rgb; nPd += 1; }
                if (abs(((fx == 0 && fy == 0) ? zcd : closeness(currDepth, bc)) - zcd) <= ZSEP * zcd) { mCd += loadC(useHUD, int2(bc)).rgb; nCd += 1; }
            }
        if (nPx > 0 && nCx > 0 && nPd > 0 && nCd > 0) {
            mPx /= nPx; mCx /= nCx; mPd /= nPd; mCd /= nCd;
            bool stX = peak(abs(lg3(mPx) - lg3(mCx))) < SST_T, stD = peak(abs(lg3(mPd) - lg3(mCd))) < SST_T;
            if (stX && stD) {
            float3 Lx = lerp(mPx, mCx, t), Ld = lerp(mPd, mCd, wb), dl = lg3(Lx) - lg3(Ld);
            // con color de sombra (como SSTB): todo mas oscuro y el azul baja menos que el rojo, o al reves al salir de ella. Las
            // rayas de un paso de cebra (blanco sobre gris: cambio sin tinte) o una raya amarilla no lo cumplen
            // solo oscurecer (sombra quieta), con peso continuo (sin motas: la regla no se enciende y apaga pixel a pixel)
            float wF = saturate((-max(dl.r, max(dl.g, dl.b)) - SSTB_A) / .1) * saturate((dl.b - dl.r - SSTB_B) / .1);
            if (wF > 0) {
                og = float4(lerp(og.rgb, og.rgb * clamp((Lx + .03) / (Ld + .03), 1 / GMAX, GMAX), wF), og.a);
                fineW = wF; Uraw *= 1 - wF; fineSh = wF > .5; vetoU = vetoU || fineSh;
            }
            }
        }
        }
    }
    storeColor(0, id.xy, og);
    storeColor(1, id.xy, relit);
    storeColor(2, id.xy, o15);
    // FG17: identidad de la superficie: en el suelo, con las dos muestras de acuerdo y sin cambio de luz seguro, la textura y la
    // forma son las de la geometria del juego (sin reiluminar ni busqueda; la luz la pone la sombra nueva). Pesos a cero ANTES
    // del suavizado de composeB, como el prototipo; texRaw no se toca (lo usan los vecinos)
    bool geoOnly = FON(12u) && okP && okC && peak(abs(gP.rgb - gC.rgb)) < GEO_A && trS < GEO_T && geoPlane(x);
    if (bidir() && FON2(15u)) geoOnly = geoOnly && !useS;   // FG22b (GEOLUZ): la sombra quieta comprobada se reilumina
    if (geoOnly) Uraw = 0;
    if (luz24) { Uraw = 0; vetoU = true; }   // FG24: og = relit = la luz nueva; ni optica ni suavizado que la deshaga
    // FG26 (UNILAT): donante geometrico certificado de un solo lado (C directo o P directo; la otra imagen no ve ese punto
    // de la superficie). La busqueda necesita ver el punto en las dos imagenes: alli solo puede encajar por casualidad (el
    // fondo que pasa deprisa junto a la rueda: rayas de la cebra) y su color o su luz devolverian lo que la geometria
    // rechazo. Sin la busqueda (A, inner y la ruta fl&4 a cero, sin que el suavizado les devuelva peso); la re-iluminacion
    // solo con la luz quieta comprobada en pantalla (useS), que es otra evidencia. Interruptor: flags bit 8 (UNILAT.off).
    bool unil = bidir() && (flags & 256u) == 0 && (okC != okP) && (donor == 1u || donor == 2u) && occO && !luz24;
    if (unil && !useS) { Uraw = 0; vetoU = true; }
    rec[0][id.xy] = pack2(texRaw, Uraw);
    rec[1][id.xy] = (geoOnly || luz24 || unil) ? pack2(0, 0) : pack2(both * (bothS ? 1.0 : 0.0) * (1 - gm) * (1 - fineW), singleTerm);
    // para los pases B: donde la geometria lo explica todo (dos muestras, misma luz, y la textura se mira alli) no se
    // re-ilumina; y cuanto difieren las dos muestras del juego (una tapada sin que la profundidad lo vea)
    uint rec2w = pack2(both * (1 - lightChg) * (useS ? 0.0 : 1.0), luz24 ? 0.0 : both * ramp(peak(abs(gC.rgb - gP.rgb)), .15, .3));   // OPT A9
    rec[2][id.xy] = rec2w;
    // hueco de la geometria (trayectoria sin comprobar) y la busqueda comprobada en las dos imagenes: la busqueda
    bool holeS = key != 0 && (key & 1u) != 0 && donor != 2u && donor != 5u && inC && inP && vC && vP && sCons && err < .06 && trS > HOLE_TR && FON(25u);   // FG17Debug6 (HOLES)
    // FG17Debug7: holeS solo donde el hueco de la geometria NO tiene muestra de P comprobada (HOLESGEO) / no es la salida
    // por el borde que ya resuelve EXH (HOLESEXIT). Antes imponia la busqueda aunque la geometria ya tuviera la buena
    holeS = holeS && (!FON(28u) || !(exitHole && exitOk));   // FG20: solo donde EXH certifico la muestra (antes: toda salida detectada)
    holeS = holeS && (!FON(30u) || (nvC && nvP));   // FG20 (OPTID): la busqueda impuesta tiene que ser de la misma superficie
    // OPT G2: los dos vetos antes de buscar oclusores (misma conjuncion)
    if (holeS && FON(27u) && okP) {   // HOLESGEO: la muestra de P del relleno vale lejos de un objeto mas cercano (oclusor)
        bool occNear = false;
        float rr = 24.0 * float(size.x) / 2560.0;
        [loop] for (int oi = 0; oi < 8 && !occNear; oi++) {
            float2 dir = float2(cos(oi * 0.785398), sin(oi * 0.785398));
            [loop] for (int oj = 1; oj <= 2 && !occNear; oj++) {
                float2 q = clamp(x + dir * rr * oj, float2(0, 0), float2(size) - 1);
                if (closeness(currDepth, q) > D * (1 + ZSEP) + 1e-6) occNear = true;   // algo mas cercano alrededor (oclusor)
            }
        }
        if (!occNear) holeS = false;
    }
    rec[3][id.xy] = (((nada && (vC || vP)) || holeS) ? 1u : 0u) | ((vC && vP && err < SILHS_T && !luz24 && !unil) ? 4u : 0u) |
                       (geoOnly ? DBG_GEO_FLAG : 0u) | (useS ? DBG_SST_FLAG : 0u) |
                       (okP ? DBG_GP : 0u) | (okC ? DBG_GC : 0u) | (vP ? DBG_OP : 0u) | (vC ? DBG_OC : 0u) |
                       ((key & 1u) ? DBG_FILLED : 0u) | ((key == 0) ? DBG_MISSING : 0u) | (exitHole ? DBG_EXIT : 0u) | (bothS ? DBG_BOTHS : 0u);
    if (bidir()) {   // FG21: registro de donante para composeB (clase 4 = optica impuesta en el hueco)
        uint dcl = ((nada && (vC || vP)) || holeS) ? 4u : (nada ? 0u : donor);
        bool vetoO = (both > 0 && !bothS) || luz24 || unil;   // FG26 (UNILAT)   // FG22: dos donantes y la busqueda no vale en los dos (otra superficie)
        donR[id.xy] = dcl | (vetoU ? 8u : 0u) | (vetoO ? 16u : 0u) | 32u | (hud24 ? 64u | (uint(hk24 * 255 + .5) << 8) : 0u) | (f32tof16(D) << 16);   // 32: registro valido
    }
    float4 aPaint = 0;   // FG16: lo que la 14 pinta ya aqui (para comparar con la sombra nueva)
    bool aPainted = false;
    if (FON(1u) && !luz24) {   // SXD_ON (interruptor); FG24: con LUZ24 la luz ya esta puesta
    // la porcion de suelo de este pixel cambia de luz entre P y C (entra en una sombra o sale de ella; comparando la MISMA
    // porcion de suelo en las dos imagenes, la pintura se anula). Si la sombra va con la pantalla (la camara sigue a la
    // moto y el suelo resbala por debajo), en t esta en el estado de C si el suelo que hay en ESTE sitio de la pantalla en C
    // hizo el mismo cambio, y si no, en el de P. Solo decisiones claras, confirmadas desde P (el suelo que hay aqui en P).
    // Se toma la muestra del juego de ese estado tal cual: su textura y su luz son las buenas (sin mezclar dos sombras
    // pixel a pixel, que rompia el borde de la sombra sobre las rayas pintadas)
    if (okC && okP) {
        float dGs = mean3(lg3(LgC) - lg3(LgP));
        bool ent = dGs < -SXD_G, sal = dGs > SXD_G;
        if (ent || sal) {
            float2 mS = motionLinear(x);
            float dCx = mean3(lg3(lpAtC(x)) - lg3(lpAtP(x + mS)));   // el suelo que esta aqui en C (respecto a P)
            bool sxC = ent ? (dCx < -SXD_X) : (dCx > SXD_X);
            bool clr = sxC ? abs(dCx) > SXD_K * SXD_X : abs(dCx) < .5 * SXD_X;
            bool confP = false, agree = false;   // OPT A8: las pruebas de P y de la busqueda solo si clr (y confP)
            if (clr) {
                float dPx = mean3(lg3(lpAtP(x)) - lg3(lpAtC(x - mS)));   // el suelo que esta aqui en P (respecto a C)
                confP = sxC ? abs(dPx) < SXD_X : abs(dPx) > .5 * SXD_X;
                if (confP) {
                    // y la luz de la busqueda (si vale en las dos imagenes) no lleva la contraria
                    agree = true;
                    if (bothS) {
                        float3 Lsb = lerp(LsP, LsC, t);
                        float dCh = mean3(abs(lg3(Lsb) - lg3(LgC))), dPh = mean3(abs(lg3(Lsb) - lg3(LgP)));
                        agree = sxC ? dCh <= dPh : dPh <= dCh;
                    }
                }
            }
            if (clr && confP && agree && FON(29u) && FON(23u)) {   // FG20: SST.off apaga tambien esta luz quieta   // FG17Debug7 (SXDLUZ): SXD replanteado como LUZ, no como color de un extremo
                // la decision de SXD (la sombra va con la pantalla aqui) no dice si en t ya llego: en vez de copiar P o C
                // entero, la textura de la geometria (gbase) con la luz quieta de este sitio de la pantalla en P y C mezclada
                // en t; el relit pasa a mandar aqui (sin optica) y composeB lo suaviza con los vecinos (sin costuras)
                float3 Lsx = lerp(lpAtP(x), lpAtC(x), t);
                float3 gx = clamp((Lsx + .03) / (Lb + .03), 1 / GMAX, GMAX);
                if (!FON(21u)) gx = 1;   // FG20: GAIN.off
                storeColor(1, id.xy, FON(20u) ? float4(gbase.rgb * gx, gbase.a) : og);   // FG20: RELIT.off
                rec[0][id.xy] = pack2(texRaw, 1.0);
                rec[1][id.xy] = pack2(0.0, 0.0);
                rec[2][id.xy] = pack2(0.0, unpack2(rec2w).y);   // OPT A9: la palabra que este hilo acaba de escribir
            } else if (clr && confP && agree) {
                if (FON(19u) && transfer != 0) {   // FG17Debug4 (SXDSUAVE): la decision se guarda y se funde en composeB
                    col[3][id.xy] = packC10(gP.rgb) | (1u << 30) | (sxC ? (1u << 31) : 0u);
                    col[5][id.xy] = packC10(gC.rgb);
                } else if (!hud24) { result[id.xy] = sxC ? gC : gP; rec[3][id.xy] = debugTag((rec[3][id.xy] & ~7u) | 2u, DBG_SXD); }
                aPaint = sxC ? gC : gP; aPainted = true;
            }
        }
    }
    }
    if (FON(11u) && !hud24) {   // LPP_ON (interruptor); FG24: no en el HUD
    {
        float4 lo;
        uint debugLppKind, debugReason;
        bool debugLppOK = lppApply(id.xy, x, t, gP, gC, okP, okC, p, c, lo, debugLppKind, debugReason);
        rec[3][id.xy] |= debugReason << DBG_REASON_SHIFT;
        if (debugLppOK) {   // FG16: se guarda; se decide al final (shMin)
            lo.a = saturate(lo.a);
            lppC[id.xy] = lo;
            rec[3][id.xy] = rec[3][id.xy] | (debugLppKind << DBG_LPP_SHIFT);
            if (aPainted) lppD[id.xy] = asuint(peak(abs(lo.rgb - aPaint.rgb)));
        }
    }
    }
}
// pase B: textura comparada en 5x5 -> peso de la busqueda donde la geometria no explica lo que se ve; pesos suavizados
// 3x3 y mezcla final. Todo en memoria compartida (bloque 8x8 con 3 pixeles de margen).
// FG17Debug4 (SXDSUAVE): fundido de SXD. Donante por mayoria 9x9 entre los pixeles que SXD pinta; peso por la fraccion
// pintada alrededor (1 dentro, ~.5 en el borde, 0 en motas sueltas).
float sxdSoft(uint2 id, out float3 sc) {
    sc = 0;
    if (transfer == 0 || !FON(19u) || !FON(1u) || (FON(29u) && FON(23u))) return 0;   // OPT B6: sin SXD no hay productor
    uint s0 = col[3][id];
    if ((s0 & (1u << 30)) == 0) return 0;
    float nS = 0, nC = 0;
    [loop] for (int sy = -4; sy <= 4; sy++)
        [loop] for (int sx = -4; sx <= 4; sx++) {
            uint s = col[3][uint2(clamp(int2(id) + int2(sx, sy), int2(0, 0), int2(size) - 1))];
            if (s & (1u << 30)) { nS += 1; if (s & (1u << 31)) nC += 1; }
        }
    sc = lerp(unpackC10(s0), unpackC10(col[5][id]), smoothstep(.3, .7, nC / nS));
    return smoothstep(.2, 1.0, nS / 81.0);
}
groupshared uint bRec0[14 * 14], bTex[14 * 14];   // OPT B1: texRaw ya decodificado (en lugar de rec[1] del halo)
groupshared float bA[10 * 10], bI[10 * 10], bU[10 * 10];
groupshared uint bDon[10 * 10];   // FG21
[numthreads(8, 8, 1)]
void composeB(uint3 id : SV_DispatchThreadID, uint3 gid : SV_GroupID, uint3 lid : SV_GroupThreadID, uint lane : SV_GroupIndex) {
    bool useHUD = hudDecision(lane);
    int2 base = int2(gid.xy) * 8 - 3;
    uint li = lid.y * 8 + lid.x;
    for (uint k = li; k < 14 * 14; k += 64) {
        uint2 q = uint2(clamp(base + int2(k % 14, k / 14), int2(0, 0), int2(size) - 1));
        uint r0 = rec[0][q];
        bRec0[k] = r0;
        bTex[k] = asuint(f16tof32(r0));
    }
    GroupMemoryBarrierWithGroupSync();
    for (uint k2 = li; k2 < 10 * 10; k2 += 64) {
        int2 p = int2(k2 % 10, k2 / 10) + 2;   // en el bloque de 14
        uint2 q2 = uint2(clamp(base + p, int2(0, 0), int2(size) - 1));
        float2 r1 = unpack2(rec[1][q2]);   // OPT B1: rec[1] solo en el nucleo 10x10 (misma coordenada que el halo)
        float u0 = unpack2(bRec0[p.y * 14 + p.x]).y, g0 = unpack2(rec[2][q2]).x;
        float sameTex = 0;
        if (!(r1.x == 0 && (u0 == 0 || g0 == 0))) {   // OPT B7: si no, A, I y U no dependen del filtro
            float tex = 0;
            [unroll] for (int dy = -2; dy <= 2; dy++)
                [unroll] for (int dx = -2; dx <= 2; dx++) tex += asfloat(bTex[(p.y + dy) * 14 + p.x + dx]);
            tex *= 1.0 / 25.0;
            sameTex = 1 - ramp(tex, .06, .12);
        }
        float Araw = r1.x * (1 - sameTex);
        bA[k2] = Araw;
        bI[k2] = Araw + r1.y;
        bU[k2] = u0 * (1 - g0 * sameTex);
        bDon[k2] = (bidir() && FON2(3u)) ? donR[q2] : 0u;   // FG21
    }
    GroupMemoryBarrierWithGroupSync();
    if (any(id.xy >= size)) return;
    uint fl = rec[3][id.xy];
    if (fl & 2u) return;
    float U = 0, A = 0, inner = 0;
    if (bidir() && FON2(3u)) {   // FG21 (COMPB2): solo vecinos de la misma SUPERFICIE (clase de donante y profundidad en t),
        // no del mismo escritor (eso cambiaria el nucleo de un pixel a otro: shimmering); un pixel vetado no recupera peso
        uint kc = (lid.y + 1) * 10 + lid.x + 1, d0 = bDon[kc];
        float D0 = f16tof32(d0 >> 16), su = 0, sa = 0, si = 0, sn = 0;
        [unroll] for (int fy = 0; fy <= 2; fy++)
            [unroll] for (int fx = 0; fx <= 2; fx++) {
                uint kk = (lid.y + fy) * 10 + lid.x + fx, dn = bDon[kk];
                if ((dn & 7u) == (d0 & 7u) && abs(f16tof32(dn >> 16) - D0) <= ZSEP * max(D0, 1e-4) &&
                    (!FON2(11u) || (dn & 32u) != 0 || kk == kc)) {   // FG22 (VALOPT): sin registro valido no es vecino
                    su += bU[kk]; sa += bA[kk]; si += bI[kk]; sn += 1;
                }
            }
        U = su / sn; A = sa / sn; inner = si / sn;
        if ((d0 & 8u) != 0) U = min(U, bU[kc]);   // vetado: el suavizado solo puede bajar su peso
        if (FON2(11u) && (d0 & 16u) != 0) { A = min(A, bA[kc]); if ((flags & 16u) == 0) inner = min(inner, bI[kc]); }   // FG25 (C1): inner tampoco   // FG22 (VALOPT): veto optico, tampoco sube A
    } else {
        [unroll] for (int ey = 0; ey <= 2; ey++)
            [unroll] for (int ex = 0; ex <= 2; ex++) {
                uint kk = (lid.y + ey) * 10 + lid.x + ex;
                U += bU[kk];
                A += bA[kk];
                inner += bI[kk];
            }
        U *= 1.0 / 9.0; A *= 1.0 / 9.0; inner *= 1.0 / 9.0;
    }
    float4 og = loadColor(0, id.xy), relit = loadColor(1, id.xy), o15 = loadColor(2, id.xy);
    float4 innerC = lerp(relit, o15, inner);
    float4 outer = lerp(og, o15, STEX * A);
    float4 outc = lerp(outer, innerC, U);
    if (fl & 1u) outc = o15;
    float inc = unpack2(rec[2][id.xy]).y;
    float debugSilBlend = 0;
    // las dos muestras del juego no son lo mismo (una tapada sin que la profundidad lo vea: rueda que gira y se mueve en
    // pantalla) y la busqueda se comprueba a resolucion completa en las dos imagenes: la busqueda
    if (fl & 4u) outc = lerp(outc, o15, inc);
    // silueta quieta: las dos muestras del juego no son lo mismo (p.ej. el suelo bajo una rueda: misma profundidad, la
    // superficie gira pero la silueta no se mueve) y en este pixel P y C muestran lo mismo, distinto de lo que queda ->
    // eso quieto lo tapa tambien en t
    if (inc > 0) {
        float4 Px = loadP(useHUD, int2(id.xy)), Cx = loadC(useHUD, int2(id.xy));
        float dS = 0;
        [unroll] for (int sy = -1; sy <= 1; sy++)
            [unroll] for (int sx = -1; sx <= 1; sx++) {
                int2 q = clamp(int2(id.xy) + int2(sx, sy), int2(0, 0), int2(size) - 1);
                dS = max(dS, peak(abs(loadP(useHUD, q).rgb - loadC(useHUD, q).rgb)));
            }
        float dO = min(peak(abs(outc.rgb - Px.rgb)), peak(abs(outc.rgb - Cx.rgb)));
        if (dS < SILH_K * dO && dO > .15) {
            outc = lerp(outc, lerp(Px, Cx, phaseTime()), inc);
            debugSilBlend = inc;
        }
    }
    float3 sxc; float sxw = sxdSoft(id.xy, sxc); outc = float4(lerp(outc.rgb, sxc, sxw), outc.a);   // FG17Debug4 (SXDSUAVE)
    if (bidir() && (flags & 4u) == 0) {   // FG24 (HUD24): el HUD de C encima del fondo de t, con su transparencia
        uint dh = donR[id.xy];
        if ((dh & 64u) != 0) {
            float hk = float((dh >> 8) & 255u) / 255.0;
            float4 hoC = currColor.Load(int3(id.xy, 0));
            outc = float4(saturate(hoC.rgb + hk * (outc.rgb - currClean.Load(int3(id.xy, 0)).rgb)), hoC.a);
        }
    }
    if (contourProbe()) {
        uint guard = col[1][id.xy];   // col[1] queda libre cuando el color usa RGB10A2
        if (guard & 4u) {
            float geoWeight = (1-U)*(1-STEX*A), relitWeight = U*(1-inner);
            float optWeight = (1-U)*STEX*A+U*inner;
            if (fl & 1u) { geoWeight = 0; relitWeight = 0; optWeight = 1; }
            if (fl & 4u) { geoWeight *= 1-inc; relitWeight *= 1-inc; optWeight = lerp(optWeight,1.0f,inc); }
            // El borde de un donante bilineal afecta tambien a su vecino inmediato.
            int2 center = int2(id.xy);
            uint suspects = guard;
            [unroll] for (int axis = 0; axis < 2; ++axis) {
                int2 step = axis == 0 ? int2(2,0) : int2(0,2);
                suspects |= col[1][uint2(clamp(center-step,int2(0,0),int2(size)-1))];
                suspects |= col[1][uint2(clamp(center+step,int2(0,0),int2(size)-1))];
            }
            if (((suspects & 1u) && geoWeight + relitWeight > .14) ||
                ((suspects & 2u) && optWeight > .14)) {
                outc = lerp(loadP(useHUD, center), loadC(useHUD, center), phaseTime());
                if (FON(11u)) lppC[id.xy] = float4(0, 0, 0, -1);  // conserva la silueta validada al aplicar la sombra
                debugSilBlend = 1;
            }
        }
    }
    result[id.xy] = outc;
    rec[3][id.xy] = debugTag(fl, sxw > .5 ? DBG_SXD : debugDominant(U, A, inner, fl, inc, debugSilBlend));   // FG27: sin FRANJA
    dbg[0][id.xy] = debugWeights(U,A,inner,fl,inc,debugSilBlend);
    if (FON(11u) && transfer != 0) {
        float4 lc = lppC[id.xy];
        if (lc.a >= 0) lppD[id.xy] = asuint(peak(abs(lc.rgb - outc.rgb)));
    }
}
// FG16: la sombra nueva solo donde cambia como una sombra entera (media 5x5 del cambio respecto a la 14 >= LPP_MINCH)
[numthreads(8, 8, 1)]
void shMin(uint3 id : SV_DispatchThreadID) {
    if (any(id.xy >= size)) return;
    float4 lc = lppC[id.xy];
    if (lc.a < 0) return;
    float s = 0;
    if (FON(15u)) { // MINCH.off: la condicion de aceptacion ya es verdadera
        [unroll] for (int dy = -2; dy <= 2; dy++)
            [unroll] for (int dx = -2; dx <= 2; dx++)
                s += asfloat(lppD[uint2(clamp(int2(id.xy) + int2(dx, dy), int2(0, 0), int2(size) - 1))]);
    }
    if (s / 25 >= LPP_MINCH || !FON(15u)) {
        result[id.xy] = lc;
        uint meta = rec[3][id.xy];
        uint kind = (meta >> DBG_LPP_SHIFT) & 3u;
        rec[3][id.xy] = debugTag(meta, kind == 1u ? DBG_LPP_DONOR : DBG_LPP_RELIT);
    }
}

// Only the diagnostic display is painted, after the normal generated frame has been captured.
// Read the real current image for a little context; do not require typed UAV load of result.
float3 debugPalette(uint cls, uint2 px) {
    if (cls == DBG_GEO)       return float3(.08, 1, .12);
    if (cls == DBG_GEOPLT)    return float3(0, 1, 1);
    if (cls == DBG_RELIT)     return float3(1, .48, 0);
    if (cls == DBG_SST)       return float3(1, .06, .06);
    if (cls == DBG_FRANJA)    return float3(.55, 1, .75);
    if (cls == DBG_OPT)       return float3(.10, .28, 1);
    if (cls == DBG_SXD)       return float3(1, 1, 0);
    if (cls == DBG_LPP_DONOR) return float3(.55, .13, 1);
    if (cls == DBG_LPP_RELIT) return float3(1, 0, .85);
    if (cls == DBG_SIL)       return float3(1, 1, 1);
    // Mixed: high-contrast charcoal/gray stripes, not a fake single winner.
    float v = (((px.x + px.y) / 4u) & 1u) ? .32 : .08;
    return float3(v, v, v);
}
// Debug view helpers; color values are illustrative and never feed back into reconstruction.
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
float3 debugShadow(float v, uint2 px) {
    if (v<0) return debugInvalid(px);
    return lerp(float3(1,.92,.05), float3(.10,.20,1), saturate(v)); // yellow light, blue shadow
}
float3 debugReasonColor(uint r, uint cls, uint2 px) {
    if (cls==DBG_LPP_DONOR) return float3(.55,.13,1);
    if (cls==DBG_LPP_RELIT) return float3(1,0,.85);
    if (r>=12u) return float3(1,.48,0); // proposal rejected by MINCH (or not executed)
    if (r==1u) return float3(.6,.6,.6);
    if (r==2u) return float3(.10,.18,.38); // outside zone
    if (r==3u) return float3(1,.05,.05);  // near object
    if (r==4u) return float3(.12,.70,.70);
    if (r==5u) return float3(.95,.9,.08); // plane
    if (r==6u) return float3(.12,.9,.15); // AGREE
    if (r==7u) return float3(.55,.35,.12); // unknown or intermediate
    if (r==8u) return float3(.28,.55,1); // no donor state
    if (r==9u) return float3(.95,.95,.95); // already correct according to LPP
    if (r==10u) return float3(.45,.15,.1);
    if (r==11u) return float3(.92,.2,.55); // CONS
    return debugInvalid(px);
}
// Small two-digit view number in the upper left, no texture or font dependency.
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
[numthreads(8,8,1)]
void debugPaint(uint3 id : SV_DispatchThreadID) {
    if (any(id.xy >= size)) return;
    uint meta=rec[3][id.xy], cls=(meta>>8)&255u, mode=level;
    uint bypass=(meta>>DBG_BYPASS_SHIFT)&31u;
    bool geo=(flags&1u)!=0 && reset==0u;
    bool validGeo=geo && cls!=0u; // no stale per-pixel data on HUD, reset, menu or cut
    float2 x=float2(id.xy)+.5;
    float4 context=currColor.Load(int3(id.xy,0));
    float3 rgb=debugInvalid(id.xy);
    bool shade=false, displayColor=false;
    if (mode==1u) {
        if (cls==0u) return;
        rgb=debugPalette(cls,id.xy); shade=true;
        if ((meta&DBG_GEO_FLAG) && cls!=DBG_GEOPLT && ((id.x+id.y)%12u<2u)) rgb=float3(0,1,1);
    } else if (mode==2u || mode==3u) {
        if (geo) rgb=debugDepth(mode==2u ? closeness(currDepth,x) : closeness(prevDepth,x),id.xy);
    } else if (mode==4u || mode==5u || mode==9u || mode==23u) {
        if (geo && bypass!=2u && bypass!=3u) {
            uint2 q=gridCell(x,grid()); uint k=lvZ[0][q];
            if(mode==4u && k!=0u) rgb=debugDepth(asfloat(k&~1u)-1.0,id.xy);
            if(mode==5u) rgb=k==0u ? float3(1,.05,.05) : ((k&1u)!=0 ? float3(1,.62,0) : float3(.1,1,.2));
            if(mode==9u && k!=0u) rgb=debugMotion(unpackFlow(lvV[0][q]),id.xy);
            if(mode==23u) { uint o=occ[q]; rgb=o==0u ? float3(1,.05,.05) : debugDepth(asfloat(o&~1u)-1.0,id.xy); }
        }
    } else if(mode==6u || mode==7u || mode==8u) {
        if(!reset && bypass!=2u && bypass!=3u) rgb=debugMotion(mode==6u ? qmotion(x) : (mode==7u ? prevMotionAt(x) : fAt(x)),id.xy);
    } else if(mode==10u && validGeo) { rgb=debugPair((meta&DBG_GP)!=0,(meta&DBG_GC)!=0); shade=true;
    } else if(mode==11u && validGeo) { rgb=debugPair((meta&DBG_OP)!=0,(meta&DBG_OC)!=0); shade=true;
    } else if(mode==12u && validGeo) {
        rgb=(meta&DBG_GEO_FLAG)!=0 ? float3(0,1,1) : (geoPlane(x) ? float3(.10,1,.20) : (lppOnPlane(x) ? float3(1,.65,0) : float3(1,.05,.05))); shade=true;
    } else if((mode==13u || mode==14u || mode==15u || mode==25u || mode==26u) && validGeo) {
        uint2 qd=qdims(); uint sf=shF[uint2(clamp(int2(x*.25),int2(0,0),int2(qd)-1))];
        if(mode==13u || mode==14u) rgb=lppFolAt(x) ? float3(1,0,1) : debugShadow(lppMaskAt(x,mode==14u),id.xy);
        if(mode==15u) rgb=(sf&(1u<<16))!=0 ? float3(1,.05,.05) : ((sf&(1u<<17))!=0 ? float3(.1,1,.15) : float3(.10,.18,.38));
        if(mode==25u || mode==26u) {
            uint2 hd=hdims(); uint k=shK[uint2(clamp(int2(x*.5),int2(0,0),int2(hd)-1))];
            if(mode==25u) { int e=int((k>>16)&3u)-1; rgb=debugShadow(float(e),id.xy); }
            else { int e=int((k>>18)&3u)-1; rgb=debugShadow(float(e),id.xy); }
            if(k&(1u<<20)) rgb=float3(1,0,1);
        }
        shade=true;
    } else if(mode==16u && validGeo) { rgb=debugReasonColor((meta>>DBG_REASON_SHIFT)&15u,cls,id.xy); shade=true;
    } else if(mode==17u && validGeo) { rgb=lerp(float3(.05,.15,.95),float3(1,.10,.03),saturate(trustAt(x))); shade=true;
    } else if(mode==18u && validGeo) {
        uint w=dbg[0][id.xy]; // R=geometry, G=relit, B=optical; white adds silhouette
        rgb=float3(w&255u,(w>>8)&255u,(w>>16)&255u)/255.0;
        rgb=lerp(rgb,float3(1,1,1),float(w>>24)/255.0); shade=true;
        if(cls==DBG_SXD) rgb=float3(1,1,0);
        if(cls==DBG_LPP_DONOR || cls==DBG_LPP_RELIT) rgb=debugPalette(cls,id.xy);
        if(cls==DBG_MIX && ((id.x+id.y)%12u<2u)) rgb=float3(.08,.08,.08);
    } else if(mode>=19u && mode<=21u && validGeo) { rgb=loadColor(mode-19u,id.xy).rgb; displayColor=true;
    } else if(mode==22u && validGeo) { float4 lc=lppC[id.xy]; if(lc.a>=0) {rgb=lc.rgb; displayColor=true;} }
    else if(mode==24u) {
        rgb=bypass==1u ? float3(1,.05,.05) : (bypass==2u ? float3(1,.65,0) : (bypass==3u ? float3(.8,0,1) : (bypass==4u ? float3(1,1,0) : (bypass==5u ? float3(.1,.3,1) : float3(.1,.8,.1))))); shade=true;
    } else if((mode==27u || mode==28u) && validGeo) {
        bool ok=(meta&(mode==27u?DBG_GP:DBG_GC))!=0;
        if(ok) { rgb=debugUnRGB(dbg[mode==27u?1:2][id.xy]); displayColor=true; }
        else rgb=float3(1,.05,.05);
    } else if((mode==29u || mode==30u) && validGeo) {
        bool ok=(meta&(mode==29u?DBG_GP:DBG_GC))!=0;
        if(ok) rgb=debugMotion(unpackFlow(dbg[mode==29u?3:4][id.xy]),id.xy); else rgb=float3(1,.05,.05);
    } else if(mode==31u && validGeo) {
        float v=saturate(asfloat(lppD[id.xy])/.25f);
        rgb=lerp(float3(.08,.08,.08),float3(1,.1,.8),v); shade=true;
    } else if(mode==32u && validGeo) {
        // Compare final visibility bookkeeping to the original key, including exit-hole path.
        rgb=(meta&DBG_MISSING)!=0?float3(1,0,0):((meta&DBG_EXIT)!=0?float3(1,0,1):((meta&DBG_FILLED)!=0?float3(1,.6,0):float3(.1,1,.1))); shade=true;
    }
    if(shade) rgb*=.76+.24*saturate(dot(context.rgb,LUMW));
    // Do not scale actual candidate colors; palettes are capped in PQ to avoid peak display luminance.
    if(!displayColor && transfer==2u) rgb*=.58;
    if(id.x<34u && id.y<25u) {
        bool ink=false;
        if(id.y>=3u && id.y<22u && id.x>=3u && id.x<15u) ink=debugDigitPixel(mode/10u,id.x-3u,id.y-3u);
        if(id.y>=3u && id.y<22u && id.x>=18u && id.x<30u) ink=debugDigitPixel(mode%10u,id.x-18u,id.y-3u);
        rgb=ink ? float3(1,1,1)*(transfer==2u?.58f:1.0f) : float3(.035,.035,.035);
    }
    result[id.xy]=float4(rgb,context.a);
}
