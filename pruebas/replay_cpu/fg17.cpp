#include "hlslgpu.h"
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
Texture2D<float4> prevColor ;
Texture2D<float4> currColor ;
Texture2D<float2> vectors   ;
Texture2D<float4> prevClean ;
Texture2D<float4> currClean ;
Texture2D<float>  lumCs[7]  ;
Texture2D<float>  lumPs[7]  ;
Texture2D<float>  prevDepth ;
Texture2D<float>  currDepth ;
Texture2D<float2> prevVectors ;
Texture2D<float4> halfP     ;   // media resolucion de la anterior
Texture2D<float4> halfC     ;   // media resolucion de la actual
Texture2D<float4> lpP       ;   // paso bajo de la anterior (media resolucion)
Texture2D<float4> lpC       ;   // paso bajo de la actual
RWTexture2D<float4> result  ;
RWTexture2D<float> lumC[7]  ;
RWTexture2D<uint>  cenC[7]  ;
RWTexture2D<uint>  cenP[7]  ;
RWTexture2D<uint>  flowA[7] ;
RWTexture2D<uint>  flowB[7] ;
RWTexture2D<uint>  hint     ;
RWTexture2D<uint>  flowT    ;
RWTexture2D<uint>  hintT    ;
RWTexture2D<uint>  flowR[3] ;
RWTexture2D<uint>  flowRB[3];
RWTexture2D<uint>  lvZ[8]   ;   // clave de profundidad (asuint(cercania+1), bit 0 = relleno)
RWTexture2D<uint>  lvV[8]   ;   // movimiento (px de pantalla, dos half)
RWTexture2D<uint>  lvA[8]   ;   // alfa de perspectiva (asuint)
RWTexture2D<uint>  occ      ;   // ocupacion de P (rejilla del render)
RWTexture2D<uint>  selA     ;   // decision de perspectiva (rejilla), asuint
RWTexture2D<uint>  selB     ;
RWTexture2D<uint>  vecH     ;   // vector de la busqueda (media resolucion, px de pantalla)
RWTexture2D<float4> halfW   ;   // escritura de halfC
RWTexture2D<float4> lpW     ;   // escritura de lpC
RWTexture2D<uint>  ev[4]    ;   // 1/8: pruebas sueltas, pruebas pegadas, vector medio x, y
RWTexture2D<uint>  trT      ;   // 1/8: confianza de la zona (asuint)
RWTexture2D<uint>  trCm     ;   // 1/8: confianza llevada a C (0..65535)
RWTexture2D<uint>  trPm     ;   // 1/8: confianza llevada a P
RWTexture2D<uint>  col[6]   ;   // geometria, re-iluminada, busqueda (4 half cada una)
RWTexture2D<uint>  rec[4]   ;   // registros por pixel para los pases B
// Nova15: luz pegada a la pantalla (sombra de lo que sigue la camara: la moto, el personaje)
RWTexture2D<uint>  shK      ;   // 1/2: estado de sombra de P y de C (8+8 bits, 255 = no se sabe), pruebas, objeto seguido
RWTexture2D<uint>  shQa     ;   // 1/4: estado sabido en las 4 celdas (P, C), objeto
RWTexture2D<uint>  shQb     ;   // 1/4: P y C coinciden / no coinciden en el mismo sitio de la pantalla
RWTexture2D<uint>  shQc     ;   // 1/4: color (log) de P
RWTexture2D<uint>  shQd     ;   // 1/4: color (log) de C
RWTexture2D<uint>  shZ      ;   // 1/4: zona (acuerdo medio, cantidad de pruebas)
RWTexture2D<uint>  shF      ;   // 1/4: estados rellenos, junto al objeto, zona
RWTexture2D<uint>  shN0     ;   // 1/32: hay objeto seguido
RWTexture2D<uint>  shN1     ;   // 1/32: cerca del objeto seguido
RWTexture2D<uint>  shL      ;  // 16x1: factor de sombra (sumas, cuenta), movimiento tipico, cercania del suelo,
                                                        // 6: factor de la imagen anterior, 7: plano valido, 8-10: plano de profundidad
// Delta FG 16: la sombra nueva se guarda aparte y se decide al final, comparando con la imagen de la 14
RWTexture2D<float4> lppC    ;  // candidato (a < 0 = no hay)
RWTexture2D<uint>  lppD     ;  // cuanto cambia el candidato respecto a la 14 (asuint)
// FG21 (BIDIR): transporte de P hacia t con propietario unico (SM 6.6f: atomicos de 64 bits). FG27: sin camino SM 6.0.
RWStructuredBuffer<uint64_t> ownC ;   // propietario de la capa C en t: clave en t | indice de origen
RWStructuredBuffer<uint64_t> ownP ;   // propietario de la capa P en t: clave en t | clase | indice
RWStructuredBuffer<uint64_t> covP ;   // cobertura en P: escritor de C (cercania en C | indice)
RWTexture2D<uint>   corrS[2] ;    // FG28 (CORR): donante observado mas cercano (JFA; indice de celda de P)
RWTexture2D<float4> corrZ    ;    // FG28 (CORR): razon compleja observada en las celdas de P que C ve
RWTexture2D<float4> corrF    ;    // FG28 (CORR): campo final (re, im, valido, distancia al donante)
RWTexture2D<uint>  donR     ;   // registro de donante por pixel: clase (0-2), veto (3), D f16 (16-31)
SamplerState linearClamp ;
SamplerState pointClamp  ;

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


    uint level;
    uint iter;
    uint radius;
    uint lastLevel;

#define LEVELS 7
#define CENSUS_EPS 0.004f
#define BETA 2.0f
#ifndef SOLO_IMAGEN
#define SOLO_IMAGEN 0
#endif
#define TIE_HINT 0.04f

bool FON(uint b) { return ((featOff >> b) & 1u) == 0; }   // FG17Debug2: funcion encendida
// FG21: segundo banco de 16 interruptores en options bits 16..31 (0 = encendido; capturas antiguas = todo encendido)
// 0 BIDIR, 1 PROPC, 2 OKMV2, 3 COMPB2, 4 PDELANTE, 5 PBORDE, 6 PCAJA, 7 PHUECO, 8 PACEL
bool FON2(uint b) { return ((options >> (16u + b)) & 1u) == 0; }
bool bidir() { return FON2(0u) && (flags & 1u) != 0; }
// dt(P->C) / dt(P-1->P) en options bits 0..7 (codigo/64); 0 = intervalos no validos (reset, tiron, historia): sin transporte
float kRatio() { return float(options & 255u) / 64.0f; }
float peak(float3 v) { return max(v.x, max(v.y, v.z)); }
float ramp(float x, float a, float b) { return saturate((x - a) / (b - a)); }
float phaseTime() {
    uint count = (options >> 12) & 7u;
    return count <= 1u ? .5f : float((options >> 8) & 7u) / float(count + 1u);
}
bool midPhase() { return habs(phaseTime() - .5f) < 1e-4f; }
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
    float2 f = p - hfloor(p);
    int2 i = int2(hfloor(p));
    int2 last = int2(d) - 1;
    int2 i0 = clamp(i, int2(0, 0), last), i1 = clamp(i + 1, int2(0, 0), last);
    float2 a = unpackFlow(t[uint2(i0.x, i0.y)]), b = unpackFlow(t[uint2(i1.x, i0.y)]);
    float2 c = unpackFlow(t[uint2(i0.x, i1.y)]), e = unpackFlow(t[uint2(i1.x, i1.y)]);
    return lerp(lerp(a, b, f.x), lerp(c, e, f.x), f.y);
}
float floatBilinear(RWTexture2D<uint> t, float2 p, float scale) {   // textura de uint con valores asuint (scale 0) o 0..65535
    uint2 d = dimsOf(t);
    float2 f = p - hfloor(p);
    int2 i = int2(hfloor(p));
    int2 last = int2(d) - 1;
    int2 i0 = clamp(i, int2(0, 0), last), i1 = clamp(i + 1, int2(0, 0), last);
    uint ua = t[uint2(i0.x, i0.y)], ub = t[uint2(i1.x, i0.y)], uc = t[uint2(i0.x, i1.y)], ue = t[uint2(i1.x, i1.y)];
    float a = scale > 0 ? float(ua) * scale : asfloat(ua), b = scale > 0 ? float(ub) * scale : asfloat(ub);
    float c = scale > 0 ? float(uc) * scale : asfloat(uc), e = scale > 0 ? float(ue) * scale : asfloat(ue);
    return lerp(lerp(a, b, f.x), lerp(c, e, f.x), f.y);
}

// ===============================================================================================================
// Media resolucion y paso bajo (una vez por pareja)
static uint hdMatch[8];

void halfDown(uint3 id , uint lane ) {
    // Nova13: la busqueda se hace sobre lo que se VE. Con imagen sin HUD, se usa la limpia solo si esta imagen la
    // cumple (los mismos 8 puntos de prueba que el pintado, que entonces usara las limpias); si no (menu, lista de
    // recompensas, pantalla de inicio: todo lo que se mueve esta en el HUD), la que se ve. Antes la busqueda miraba el
    // fondo quieto del menu y daba vectores 0: el menu salia mezclado (texto doble, rayas arriba y abajo de las cajas)
    bool clean = false;
    if (cleanCurr) {
        if (lane < 8) {
            uint2 loc = uint2((float2((lane % 4) + .5f, (lane / 4) + .5f) * float2(.25f, .5f)) * float2(size));
            float3 c = currColor.Load(int3(loc, 0)).sw_xyz();
            hdMatch[lane] = peak(habs(c - currClean.Load(int3(loc, 0)).sw_xyz())) <= .007f + .012f * peak(habs(c)) ? 1u : 0u;
        }
        GroupMemoryBarrierWithGroupSync();
        uint n = 0;
         for (uint i = 0; i < 8; i++) n += hdMatch[i];
        clean = n >= 6;
    }
    uint2 hs = hsize();
    if (any(id.sw_xy() >= hs)) return;
    float4 acc = float4(0, 0, 0, 0);
     for (uint j = 0; j < 4; j++) {
        int2 q = min(int2(id.sw_xy() * 2 + uint2(j & 1u, j >> 1)), int2(size) - 1);
        acc += clean ? currClean.Load(int3(q, 0)) : currColor.Load(int3(q, 0));
    }
    halfW[id.sw_xy()] = acc * .25f;
}

void lpBox(uint3 id ) {
    uint2 hs = hsize();
    if (any(id.sw_xy() >= hs)) return;
    float4 acc = float4(0, 0, 0, 0);
     for (int dy = -2; dy <= 2; dy++)
         for (int dx = -2; dx <= 2; dx++)
            acc += halfC.Load(int3(clamp(int2(id.sw_xy()) + int2(dx, dy), int2(0, 0), int2(hs) - 1), 0));
    lpW[id.sw_xy()] = acc * (1.0f / 25.0f);
}

// ===============================================================================================================
// Busqueda en la imagen (la de DeltaLS15/LS24, ahora sobre la media resolucion)

void lumaLevel0(uint3 id ) {
    uint2 d = dimsOf(cenC[0]);
    if (any(id.sw_xy() >= d)) return;
    uint2 hs = hsize();
    float acc = 0;
     for (uint y = 0; y < 4; y++)
         for (uint x = 0; x < 4; x++) {
            int3 at = int3(min(id.sw_xy() * 4 + uint2(x, y), hs - 1), 0);
            float3 c = halfC.Load(at).sw_xyz();
            float l = dot(max(c, float3(0, 0, 0)), float3(.2126f, .7152f, .0722f));
            acc += transfer == 0 ? l / (1 + l) : l;
        }
    lumC[0][id.sw_xy()] = acc / 16;
#if !SOLO_IMAGEN
    float2 xm = (float2(id.sw_xy()) + .5f) * 4;
    float2 xc = xm;
     for (uint k = 0; k < 3; k++) xc = xm - .5f * qmotionH(xc);
    hint[id.sw_xy()] = packFlow(qmotionH(xc) / 8);
#endif
}

void pyrDown(uint3 id ) {
    uint w, h; lumC[level].GetDimensions(w, h);
    if (any(id.sw_xy() >= uint2(w, h))) return;
    uint pw, ph; lumC[level - 1].GetDimensions(pw, ph);
    uint2 a = min(id.sw_xy() * 2, uint2(pw, ph) - 1), b = min(id.sw_xy() * 2 + 1, uint2(pw, ph) - 1);
    lumC[level][id.sw_xy()] = .25f * (lumC[level - 1][a] + lumC[level - 1][uint2(b.x, a.y)] +
                                lumC[level - 1][uint2(a.x, b.y)] + lumC[level - 1][b]);
}

void censusPass(uint3 id ) {
    uint w, h; lumC[level].GetDimensions(w, h);
    if (any(id.sw_xy() >= uint2(w, h))) return;
    float c = lumC[level][id.sw_xy()] + CENSUS_EPS;
    uint code = 0, bit = 0;
     for (int dy = -2; dy <= 2; dy++)
         for (int dx = -2; dx <= 2; dx++) {
            if (dx == 0 && dy == 0) continue;
            int2 q = clamp(int2(id.sw_xy()) + int2(dx, dy), int2(0, 0), int2(w, h) - 1);
            code |= (lumC[level][uint2(q)] > c ? 1u : 0u) << bit;
            bit++;
        }
    cenC[level][id.sw_xy()] = code;
}
float2 baseAt(int2 p, uint2 d) {
    p = clamp(p, int2(0, 0), int2(d) - 1);
    if (iter > 0) return unpackFlow(flowA[level][uint2(p)]);
    if (level == lastLevel) return float2(0, 0);
    uint2 pd = dimsOf(flowA[level + 1]);
    return 2 * flowBilinear(flowA[level + 1], (float2(p) + .5f) * .5f - .5f, pd);
}
float cost(float2 x, float2 u, uint2 d) {
    float2 inv = 1.0f / float2(d);
    int2 last = int2(d) - 1;
    float total = 0;
     for (int ty = -2; ty <= 2; ty += 2)
         for (int tx = -2; tx <= 2; tx += 2) {
            float2 a = x + float2(tx, ty) + u, b = x + float2(tx, ty) - u;
            uint ca = cenP[level][uint2(clamp(int2(hfloor(a + .5f)), int2(0, 0), last))];
            uint cb = cenC[level][uint2(clamp(int2(hfloor(b + .5f)), int2(0, 0), last))];
            float la = lumPs[level].SampleLevel(linearClamp, (a + .5f) * inv, 0);
            float lb = lumCs[level].SampleLevel(linearClamp, (b + .5f) * inv, 0);
            total += float(countbits(ca ^ cb)) * (1.0f / 24.0f) + BETA * habs(la - lb);
        }
    return total * (1.0f / 9.0f);
}

void search(uint3 id ) {
    uint2 d = dimsOf(cenC[level]);
    if (any(id.sw_xy() >= d)) return;
    float2 x = float2(id.sw_xy());
    float2 base = baseAt(int2(id.sw_xy()), d);
    float2 bestU = base;
    float best = cost(x, base, d);
    int r = int(radius);
    for (int dy = -r; dy <= r; dy++)
        for (int dx = -r; dx <= r; dx++) {
            if (dx == 0 && dy == 0) continue;
            float2 u = base + float2(dx, dy);
            float c = cost(x, u, d);
            if (c < best - 1e-4f) { best = c; bestU = u; }
        }
    const int2 nb[4] = {int2(3, 0), int2(-3, 0), int2(0, 3), int2(0, -3)};
     for (uint k = 0; k < 4; k++) {
        float2 u = baseAt(int2(id.sw_xy()) + nb[k], d);
        float c = cost(x, u, d);
        if (c < best - 1e-4f) { best = c; bestU = u; }
    }
#if !SOLO_IMAGEN
    uint2 h0 = dimsOf(hint);
    uint2 at = min(uint2((x + .5f) * float(1u << level)), h0 - 1);
    float2 hu = unpackFlow(hint[at]) / float(1u << level);
    float ch = cost(x, hu, d);
    if (ch <= best + TIE_HINT) { best = min(best, ch); bestU = hu; }
#endif
    flowB[level][id.sw_xy()] = packFlow(bestU);
}
float med3(float a, float b, float c) { return max(min(a, b), min(max(a, b), c)); }
float med9(float v[9]) {
    float a = med3(v[0], v[1], v[2]), b = med3(v[3], v[4], v[5]), c = med3(v[6], v[7], v[8]);
    float lo = max(max(min(v[0], min(v[1], v[2])), min(v[3], min(v[4], v[5]))), min(v[6], min(v[7], v[8])));
    float hi = min(min(max(v[0], max(v[1], v[2])), max(v[3], max(v[4], v[5]))), max(v[6], max(v[7], v[8])));
    return med3(lo, med3(a, b, c), hi);
}

void median(uint3 id ) {
    uint2 d = dimsOf(flowB[level]);
    if (any(id.sw_xy() >= d)) return;
    float vx[9], vy[9];
    uint n = 0;
     for (int dy = -1; dy <= 1; dy++)
         for (int dx = -1; dx <= 1; dx++) {
            int2 q = clamp(int2(id.sw_xy()) + int2(dx, dy), int2(0, 0), int2(d) - 1);
            float2 v = unpackFlow(flowB[level][uint2(q)]);
            vx[n] = v.x; vy[n] = v.y; n++;
        }
    flowA[level][id.sw_xy()] = packFlow(float2(med9(vx), med9(vy)));
}
// multi frame: el campo del instante 0.5f llevado al instante t y afinado en los niveles 2, 1 y 0

void transport(uint3 id ) {
    uint2 d = dimsOf(flowA[0]);
    if (any(id.sw_xy() >= d)) return;
    float t = phaseTime();
    float2 x = float2(id.sw_xy());
    float2 v = 2 * unpackFlow(flowA[0][id.sw_xy()]);
     for (uint k = 0; k < 2; k++) v = 2 * flowBilinear(flowA[0], x + (t - .5f) * v, d);
    flowT[id.sw_xy()] = packFlow(v);
#if !SOLO_IMAGEN
    float2 xm = (x + .5f) * 4;
    float2 xc = xm;
     for (uint j = 0; j < 3; j++) xc = xm - (1 - t) * qmotionH(xc);
    hintT[id.sw_xy()] = packFlow(qmotionH(xc) / 4);
#endif
}
float costT(float2 x, float2 v, uint2 d, float t) {
    float2 inv = 1.0f / float2(d);
    int2 last = int2(d) - 1;
    float total = 0;
     for (int ty = -2; ty <= 2; ty += 2)
         for (int tx = -2; tx <= 2; tx += 2) {
            float2 a = x + float2(tx, ty) + t * v, b = x + float2(tx, ty) - (1 - t) * v;
            uint ca = cenP[level][uint2(clamp(int2(hfloor(a + .5f)), int2(0, 0), last))];
            uint cb = cenC[level][uint2(clamp(int2(hfloor(b + .5f)), int2(0, 0), last))];
            float la = lumPs[level].SampleLevel(linearClamp, (a + .5f) * inv, 0);
            float lb = lumCs[level].SampleLevel(linearClamp, (b + .5f) * inv, 0);
            total += float(countbits(ca ^ cb)) * (1.0f / 24.0f) + BETA * habs(la - lb);
        }
    return total * (1.0f / 9.0f);
}
float2 baseR(int2 p, uint2 d) {
    p = clamp(p, int2(0, 0), int2(d) - 1);
    if (level == lastLevel) {
        uint2 d0 = dimsOf(flowT);
        return flowBilinear(flowT, (float2(p) + .5f) * float(1u << level) - .5f, d0) / float(1u << level);
    }
    uint2 pd = dimsOf(flowR[level + 1]);
    return 2 * flowBilinear(flowR[level + 1], (float2(p) + .5f) * .5f - .5f, pd);
}

void refine(uint3 id ) {
    uint2 d = dimsOf(cenC[level]);
    if (any(id.sw_xy() >= d)) return;
    float t = phaseTime();
    float2 x = float2(id.sw_xy());
    float2 base = baseR(int2(id.sw_xy()), d);
    float2 bestV = base;
    float best = costT(x, base, d, t);
     for (int dy = -1; dy <= 1; dy++)
         for (int dx = -1; dx <= 1; dx++) {
            if (dx == 0 && dy == 0) continue;
            float2 v = base + float2(dx, dy);
            float c = costT(x, v, d, t);
            if (c < best - 1e-4f) { best = c; bestV = v; }
        }
    const int2 nb[4] = {int2(3, 0), int2(-3, 0), int2(0, 3), int2(0, -3)};
     for (uint k = 0; k < 4; k++) {
        float2 v = baseR(int2(id.sw_xy()) + nb[k], d);
        float c = costT(x, v, d, t);
        if (c < best - 1e-4f) { best = c; bestV = v; }
    }
#if !SOLO_IMAGEN
    uint2 h0 = dimsOf(hintT);
    uint2 at = min(uint2((x + .5f) * float(1u << level)), h0 - 1);
    float2 hv = unpackFlow(hintT[at]) / float(1u << level);
    float ch = costT(x, hv, d, t);
    if (ch <= best + TIE_HINT) bestV = hv;
#endif
    flowRB[level][id.sw_xy()] = packFlow(bestV);
}

void medianR(uint3 id ) {
    uint2 d = dimsOf(flowRB[level]);
    if (any(id.sw_xy() >= d)) return;
    float vx[9], vy[9];
    uint n = 0;
     for (int dy = -1; dy <= 1; dy++)
         for (int dx = -1; dx <= 1; dx++) {
            int2 q = clamp(int2(id.sw_xy()) + int2(dx, dy), int2(0, 0), int2(d) - 1);
            float2 v = unpackFlow(flowRB[level][uint2(q)]);
            vx[n] = v.x; vy[n] = v.y; n++;
        }
    flowR[level][id.sw_xy()] = packFlow(float2(med9(vx), med9(vy)));
}
// vector completo (px de media resolucion) para el instante de esta fase
float2 fieldH(float2 p) {
    if (midPhase()) return 8 * flowBilinear(flowA[0], p * .25f - .5f, dimsOf(flowA[0]));
    return 4 * flowBilinear(flowR[0], p * .25f - .5f, dimsOf(flowR[0]));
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
     for (int dy = -1; dy <= 1; dy++)
         for (int dx = -1; dx <= 1; dx++) {
            float2 q = x + float2(dx, dy);
            total += peak(habs(sampleHP(q + t * v).sw_xyz() - sampleHC(q - (1 - t) * v).sw_xyz()));
        }
    return total * (1.0f / 9.0f);
}
#define THIN_START 0.05f
// LS24 generate (eleccion del vector por pixel + pase fino), a media resolucion; solo el vector

void genVec(uint3 id ) {
    uint2 hs = hsize();
    if (any(id.sw_xy() >= hs)) return;
    if (reset) { vecH[id.sw_xy()] = 0; return; }
    float t = phaseTime();
    float2 x = float2(id.sw_xy()) + .5f;
    int2 q0 = int2(hfloor(x * .25f - .5f));
    float2 cand[5] = {fieldH(x), texelH(q0), texelH(q0 + int2(1, 0)), texelH(q0 + int2(0, 1)), texelH(q0 + int2(1, 1))};
    float bestErr = 1e9f;
    bool bpin = true, bcin = true;
    uint bestN = 0;
     for (uint n = 0; n < 5; n++) {
        float2 pu = (x + t * cand[n]) / float2(hs), cu = (x - (1 - t) * cand[n]) / float2(hs);
        bool pin = all(pu >= 0) && all(pu <= 1), cin = all(cu >= 0) && all(cu <= 1);
        float err = .5f;
        if (pin && cin) {   // OPT O1: fuera de dominio el error es .5f sin muestrear
            float3 p = halfP.SampleLevel(linearClamp, pu, 0).sw_xyz();
            float3 c = halfC.SampleLevel(linearClamp, cu, 0).sw_xyz();
            err = peak(habs(p - c));
        }
        if (n == 0 || err < bestErr - .01f) { bestErr = err; bpin = pin; bcin = cin; bestN = n; }
    }
    float2 finalV = cand[bestN];
    if (bestErr > THIN_START && bpin && bcin) {
        float2 bv = cand[bestN];
        float bestWin = windowCostH(x, bv, t);
        float2 fv = bv;
        const float2 offs[12] = {float2(1, 0), float2(-1, 0), float2(0, 1), float2(0, -1), float2(2, 0), float2(-2, 0),
                                 float2(0, 2), float2(0, -2), float2(4, 0), float2(-4, 0), float2(0, 4), float2(0, -4)};
        float c1 = 1e9f, c2 = 1e9f;
        uint o1 = 0, o2 = 0;
         for (uint o = 0; o < 12; o++) {
            float2 v = bv + offs[o];
            float e = peak(habs(sampleHP(x + t * v).sw_xyz() - sampleHC(x - (1 - t) * v).sw_xyz()));
            if (e < c1) { c2 = c1; o2 = o1; c1 = e; o1 = o; }
            else if (e < c2) { c2 = e; o2 = o; }
        }
        float w1 = windowCostH(x, bv + offs[o1], t);
        if (w1 < bestWin - .005f) { bestWin = w1; fv = bv + offs[o1]; }
        float w2 = windowCostH(x, bv + offs[o2], t);
        if (w2 < bestWin - .005f) { bestWin = w2; fv = bv + offs[o2]; }
        finalV = fv;
    }
    vecH[id.sw_xy()] = packFlow(finalV * hscale());
}
float2 fAt(float2 x) {   // vector de la busqueda (px de pantalla) en el punto x de la pantalla
    uint2 d = dimsOf(vecH);
    return flowBilinear(vecH, x * float2(d) / float2(size) - .5f, d);
}

// ===============================================================================================================
// Geometria del juego
#define ZSEP 0.10f
#define LIGHT 0.04f
#define PERSPMAX 2.0f
#define SELW 15        // decision de perspectiva por zonas: caja de 31 celdas
#ifndef CPPID_ON
#define CPPID_ON 0     // FG21 (D, cPp de sourceT por identidad): desactivado, ver sourceT
#endif
#define BD_IDR 1.5f     // FG21: misma superficie entre P y C si la razon de cercanias esta en [1/1.5f, 1.5f]
#define BD_SUP 0.10f    // FG21: apoyo de la velocidad de P: vecinos de la misma superficie con |m_n - m| < 1 + 10 % |m|
float keyZ(uint k) { return asfloat(k & ~1u) - 1; }
uint2 dimsZ(uint l) { uint w, h; lvZ[l].GetDimensions(w, h); return uint2(w, h); }
uint2 grid() {
    uint w, h;
    vectors.GetDimensions(w, h);
    return max(uint2(hround(float2(w, h) * motionExtent)), uint2(1, 1));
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
void sourceRaw(int2 r, uint2 R, float2 &v, uint &key, float &best, float2 &sC, int2 &chosen) {
    float2 toScreen = float2(size) / float2(R);
    best = -1;
    int2 bestN = r;
     for (int dy = -1; dy <= 1; dy++)
         for (int dx = -1; dx <= 1; dx++) {
            int2 n = clamp(r + int2(dx, dy), int2(0, 0), int2(R) - 1);
            float z = closeness(currDepth, (float2(n) + .5f) * toScreen);
            if (z > best) { best = z; bestN = n; }
        }
    chosen = bestN;
    v = motionAt(bestN);
    key = asuint(saturate(best) + 1.0f) & ~1u;
    sC = (float2(bestN) + .5f) * toScreen;
}
void source(int2 r, uint2 R, float2 &v, uint &key, float &best, float2 &sC) {
    // Only first generated phase (and ordinary 2x) until provider certifies group depth metadata.
    uint ph = (options >> 8) & 7u;
    if ((options & 0x800u) != 0 || ph > 1u) { int2 chosen; sourceRaw(r, R, v, key, best, sC, chosen); return; }
    uint code = selA[uint2(r)] >> 6;
    int2 bestN = code < 9u ? r + int2(int(code % 3u) - 1, int(code / 3u) - 1) : r;
    float2 toScreen = float2(size) / float2(R);
    sC = (float2(bestN) + .5f) * toScreen;
    best = code < 9u ? closeness(currDepth, sC) : -1.0f;
    v = motionAt(bestN);
    key = asuint(saturate(best) + 1.0f) & ~1u;
}
// visibilidad en el instante t: distancia lineal en el tiempo entre P y C (no la de C: el suelo de abajo, muy cerca en C,
// estaba lejos y debajo de la moto poco antes)
uint keyAtT(float best, float cPp, float t) {
    float cPu = clamp(cPp, best / PERSPMAX, best * PERSPMAX);
    float Zt = (1 - t) / max(cPu, 1e-7f) + t / max(best, 1e-7f);
    float clt = best > 1e-6f ? 1 / Zt : best;
    return asuint(saturate(clt) + 1.0f) & ~1u;
}

void clearOcc(uint3 id ) {
    if (any(id.sw_xy() >= grid())) return;
    occ[id.sw_xy()] = 0;
}

void splatOcc(uint3 id ) {
    uint2 R = grid();
    if (any(id.sw_xy() >= R)) return;
    float2 v, sC;
    uint key;
    float best;
    source(int2(id.sw_xy()), R, v, key, best, sC);
    key = keyAtT(best, closeness(prevDepth, sC + v), phaseTime());
    float2 toScreen = float2(size) / float2(R);
    float2 tp = ((float2(id.sw_xy()) + .5f) * toScreen + v) / toScreen - .5f;
    int2 b = int2(hfloor(tp));
     for (int j = 0; j < 4; j++) {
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
    float zC = 1 / max(cC, 1e-7f), zP = 1 / max(cP, 1e-7f), zQ = 2 * zP - zC;
    if (!(cC > 1e-6f && cP > 1e-6f && zQ > .2f * zP)) return 0;
    float2 e0 = float2(size) * .5f;
    float2 q = e0 + (2 * (sP - e0) * zP - (sCp - e0) * zC) / zQ;
    return length(q - sQ) < el ? 1.0f : 0.0f;
}

void selU(uint3 id ) {
    uint2 R = grid();
    if (any(id.sw_xy() >= R)) return;
    float2 v, sC;
    uint key;
    float best;
    int2 chosen;
    sourceRaw(int2(id.sw_xy()), R, v, key, best, sC, chosen);
    float cPp = closeness(prevDepth, sC + v);
    int2 delta = chosen - int2(id.sw_xy());
    uint code = best > -1.0f ? uint((delta.y + 1) * 3 + delta.x + 1) : 9u;
    selB[id.sw_xy()] = uint(selRaw(sC, v, best, cPp)) | (code << 1);
}
static float selTile[64 + 2 * SELW];

void selBlurH(uint3 id , uint3 gid , uint3 lid ) {
    uint2 R = grid();
    int x0 = int(gid.x) * 64 - SELW, y = min(int(gid.y), int(R.y) - 1);
    for (uint k = lid.x; k < 64 + 2 * SELW; k += 64)
        selTile[k] = float(selB[uint2(clamp(x0 + int(k), 0, int(R.x) - 1), y)] & 1u);
    GroupMemoryBarrierWithGroupSync();
    if (any(id.sw_xy() >= R)) return;
    float acc = 0;
    for (int d = 0; d <= 2 * SELW; d++) acc += selTile[lid.x + d];
    selA[id.sw_xy()] = uint(acc) | ((selB[id.sw_xy()] >> 1) << 6);
}

void selBlurV(uint3 id , uint3 gid , uint3 lid ) {
    uint2 R = grid();
    int y0 = int(gid.y) * 64 - SELW, x = min(int(gid.x), int(R.x) - 1);
    for (uint k = lid.y; k < 64 + 2 * SELW; k += 64)
        selTile[k] = float(selA[uint2(x, clamp(y0 + int(k), 0, int(R.y) - 1))] & 63u) / (2 * SELW + 1);
    GroupMemoryBarrierWithGroupSync();
    if (any(id.sw_xy() >= R)) return;
    float acc = 0;
    for (int d = 0; d <= 2 * SELW; d++) acc += selTile[lid.y + d];
    selB[id.sw_xy()] = asuint(acc / (2 * SELW + 1));   // decision final en selB
}
float selAt(float2 screen) { return asfloat(selB[gridCell(screen, grid())]); }
// alfa de perspectiva: lo que se acerca va mas rapido al final; el punto esta en P + alfa*(C-P)
float alphaOf(float t, float cC, float cP, float u) {
    float rho = clamp(cP / max(cC, 1e-7f), 1 / PERSPMAX, PERSPMAX);
    float ap = t * rho / ((1 - t) + t * rho);
    return t + u * (ap - t);
}

void clearZ(uint3 id ) {
    if (any(id.sw_xy() >= dimsZ(0))) return;
    lvZ[0][id.sw_xy()] = 0;
    uint2 R = grid();
    if (all(id.sw_xy() < R)) occ[id.sw_xy()] = 0;   // OPT P1 (FG23d): antes clearOcc (mismo dominio: despacho zw0 x zh0, id < R)
    if (bidir() && all(id.sw_xy() < R)) {   // FG21
        uint ix = id.y * R.x + id.x;
        ownC[ix] = 0; ownP[ix] = 0; covP[ix] = 0;
    }
}
void sourceT(int2 r, uint2 R, float2 &v, uint &key, float2 &target, float &al, float &best, float2 &sC, float &rawP) {
    source(r, R, v, key, best, sC);
    float t = phaseTime();
    rawP = closeness(prevDepth, sC + v);
    float cPp = rawP;
    // FG21 (CPPID): la profundidad leida en P solo vale si es de la misma superficie (algo mas cercano en P, como la
    // furgoneta delante del fondo, daba una razon falsa); si no se comprueba, sin cambio de perspectiva
    // probado con la cota 1.5f y con PERSPMAX: rompe bordes de objetos cercanos que se acercan (poste de 6003); pendiente
#if CPPID_ON
    if (bidir() && !(cPp >= best / PERSPMAX && cPp <= best * PERSPMAX)) cPp = best;   // fuera del modelo de la clave
#endif
    al = alphaOf(t, best, cPp, asfloat(selB[uint2(r)]));
    key = keyAtT(best, cPp, t);
    float2 toScreen = float2(size) / float2(R);
    target = ((float2(r) + .5f) * toScreen + (1 - al) * v) / toScreen - .5f;
}

void splatZ(uint3 id ) {
    uint2 R = grid();
    if (any(id.sw_xy() >= R)) return;
    float2 v, tp;
    uint key;
    float al;
    float best; float2 sC; float rawP;
    sourceT(int2(id.sw_xy()), R, v, key, tp, al, best, sC, rawP);
    {   // OPT P1 (FG23d): el escritor de splatOcc (misma fuente, misma P cruda y clave; splatZ no lee occ)
#if CPPID_ON
        uint occKey = keyAtT(best, rawP, phaseTime());
#else
        uint occKey = key;
#endif
        float2 toScreenOcc = float2(size) / float2(R);
        float2 tpOcc = ((float2(id.sw_xy()) + .5f) * toScreenOcc + v) / toScreenOcc - .5f;
        int2 bo = int2(hfloor(tpOcc));
         for (int jo = 0; jo < 4; jo++) {
            int2 qo = bo + int2(jo & 1, jo >> 1);
            if (all(qo >= 0) && all(qo < int2(R))) InterlockedMax(occ[uint2(qo)], occKey);
        }
    }
    int2 b = int2(hfloor(tp));
    bool bd = bidir();
    uint64_t me = (uint64_t(key) << 32) | uint64_t(id.y * R.x + id.x);
     for (int j = 0; j < 4; j++) {
        int2 q = b + int2(j & 1, j >> 1);
        if (all(q >= 0) && all(q < int2(R))) {
            InterlockedMax(lvZ[0][uint2(q)], key);
            if (bd) InterlockedMax(ownC[uint(q.y) * R.x + uint(q.x)], me);   // FG21: propietario unico (clave | indice)
        }
    }
    if (bd) {   // FG21 (A): mapa de cobertura EN P: cada escritor de C marca su punto de P (gana el mas cercano en C)
        float2 toScreen = float2(size) / float2(R);
        int2 bp = int2(hfloor((sC + v) / toScreen - .5f));
        uint64_t mc = (uint64_t(asuint(best)) << 32) | uint64_t(id.y * R.x + id.x);
        if (FON2(13u)) {   // FG22 (COVP): la cercania que P ve en el punto de P del escritor, si es de su superficie (banda de identidad)
            float cPw = rawP;
            mc = (cPw >= best / BD_IDR && cPw <= best * BD_IDR) ? ((uint64_t(asuint(cPw)) << 32) | uint64_t(id.y * R.x + id.x)) : 0;
        }
        if (mc != 0)
         for (int j2 = 0; j2 < 4; j2++) {
            int2 q = bp + int2(j2 & 1, j2 >> 1);
            if (all(q >= 0) && all(q < int2(R))) InterlockedMax(covP[uint(q.y) * R.x + uint(q.x)], mc);
        }
    }
}
// FG28 (CORR): modelo unico de correspondencia P->C. El desplazamiento P->C de un punto de P es -z * m (m: su movimiento
// P-1->P; z: numero complejo, escala y giro). z se mide donde C ve el punto (su escritor de C: z = vC / m) y se lleva a
// lo que solo ve P desde los donantes observados de su misma superficie mas cercanos. Sustituye a la razon de tiempos
// del juego (transporte) y a la razon 1 (relleno), que en las 14 capturas fallaban hasta un factor 2.f
#define CORR_S 320.0f      // en la distancia del JFA, 10 % de cercania = 32 celdas
#define CORR_MAXD 192.0f   // sin donante de su superficie a menos de esto (celdas): sin autoridad
float2 cmul(float2 a, float2 b) { return float2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }
float2 cdivz(float2 a, float2 b) { float d = max(dot(b, b), 1e-12f); return float2(a.x * b.x + a.y * b.y, a.y * b.x - a.x * b.y) / d; }
bool corrOnT() { return bidir() && (flags & 2048u) != 0; }
bool corrOnR() { return bidir() && (flags & 4096u) != 0; }
bool corrAny() { return bidir() && (flags & 6144u) != 0; }
float corrLogZ(uint2 c, uint2 R) {
    float2 toScreen = float2(size) / float2(R);
    return hlog(max(closeness(prevDepth, (float2(c) + .5f) * toScreen), 1e-12f));
}
float corrDist(uint2 p, float lzp, uint s, uint2 R) {
    if (s == 0xffffffffu) return 1e30f;
    uint2 c = uint2(s % R.x, s / R.x);
    float2 d = float2(c) - float2(p);
    float dz = CORR_S * (corrLogZ(c, R) - lzp);
    return dot(d, d) + dz * dz;
}

void corrSeed(uint3 id ) {   // z observada (despues de splatZ: covP completo)
    uint2 R = grid();
    if (any(id.sw_xy() >= R)) return;
    corrZ[id.sw_xy()] = float4(0, 0, 0, 0);
    corrS[0][id.sw_xy()] = 0xffffffffu;
    if (!corrAny()) return;
    float2 toScreen = float2(size) / float2(R);
    float2 sq = (float2(id.sw_xy()) + .5f) * toScreen;
    float cPq = closeness(prevDepth, sq);
    if (!(cPq > 1e-6f)) return;
    uint64_t cv = covP[id.y * R.x + id.x];
    if (cv == 0) return;
    float cO = asfloat(uint(cv >> 32));
    if (!(FON2(13u) ? habs(cPq - cO) <= ZSEP * cPq : (cPq >= cO / BD_IDR && cPq <= cO * BD_IDR))) return;   // como transportP
    float2 m = prevMotionAt(sq);
    if (length(m) < 8 * toScreen.x) return;   // sin movimiento propio la razon no se define
    uint ri = uint(cv & 0xffffffffu);
    float2 vr, sCr;
    uint kr2;
    float br;
    source(int2(ri % R.x, ri / R.x), R, vr, kr2, br, sCr);
    float2 z = cdivz(vr, m);
    float a = length(z);
    if (!(a > .125f && a < 8)) return;
    corrZ[id.sw_xy()] = float4(z.x, z.y, 1, 0);
    corrS[0][id.sw_xy()] = id.y * R.x + id.x;
}

void corrJfa(uint3 id ) {   // radius = paso (celdas); iter = numero de pase (origen = iter & 1)
    uint2 R = grid();
    if (any(id.sw_xy() >= R)) return;
    uint src = iter & 1u;
    float lzp = corrLogZ(id.sw_xy(), R);
    uint best = corrS[src][id.sw_xy()];
    float bd = corrDist(id.sw_xy(), lzp, best, R);
    int st = int(radius);
     for (int dy = -1; dy <= 1; dy++)
         for (int dx = -1; dx <= 1; dx++) {
            if (dx == 0 && dy == 0) continue;
            int2 n = int2(id.sw_xy()) + int2(dx, dy) * st;
            if (any(n < 0) || any(n >= int2(R))) continue;
            uint sn = corrS[src][uint2(n)];
            float d = corrDist(id.sw_xy(), lzp, sn, R);
            if (d < bd) { bd = d; best = sn; }
        }
    corrS[1 - src][id.sw_xy()] = best;
}

void corrGather(uint3 id ) {   // iter = numero de pases del JFA (donde quedo)
    uint2 R = grid();
    if (any(id.sw_xy() >= R)) return;
    float4 own = corrZ[id.sw_xy()];
    if (own.z > 0) { corrF[id.sw_xy()] = float4(own.x, own.y, 1, 0); return; }
    corrF[id.sw_xy()] = float4(0, 0, 0, 0);
    if (!corrAny()) return;
    uint fin = iter & 1u;
    uint s0 = corrS[fin][id.sw_xy()];
    if (s0 == 0xffffffffu) return;
    float lzp = corrLogZ(id.sw_xy(), R);
    if (lzp < -20) return;
    float r = max(4.0f, length(float2(uint2(s0 % R.x, s0 / R.x)) - float2(id.sw_xy())));
    if (r > CORR_MAXD) return;
    float lm[25], an[25];
    uint n = 0;
     for (int j = 0; j < 25; j++) {
        float2 o = float2(float(j % 5) - 2, float(j / 5) - 2) * (.5f * r);
        int2 g = clamp(int2(hround(float2(id.sw_xy()) + o)), int2(0, 0), int2(R) - 1);
        uint sj = corrS[fin][uint2(g)];
        if (sj == 0xffffffffu) continue;
        uint2 c = uint2(sj % R.x, sj / R.x);
        if (habs(corrLogZ(c, R) - lzp) >= .1f) continue;   // otra superficie
        float2 z = corrZ[c].sw_xy();
        lm[n] = hlog(length(z)); an[n] = atan2(z.y, z.x); n++;
    }
    if (n == 0) return;
     for (uint a = 1; a < n; a++) {
        float v1 = lm[a], v2 = an[a];
        int b = int(a) - 1;
         while (b >= 0 && lm[b] > v1) { lm[b + 1] = lm[b]; b--; }
        lm[b + 1] = v1;
        b = int(a) - 1;
         while (b >= 0 && an[b] > v2) { an[b + 1] = an[b]; b--; }
        an[b + 1] = v2;
    }
    float L = (n & 1u) != 0 ? lm[n / 2] : .5f * (lm[n / 2 - 1] + lm[n / 2]);
    float G = (n & 1u) != 0 ? an[n / 2] : .5f * (an[n / 2 - 1] + an[n / 2]);
    corrF[id.sw_xy()] = float4(hexp(L) * cos(G), hexp(L) * sin(G), 1, r);
}
float2 corrMotionAt(float2 pos) {   // FG28 (CORRR): movimiento de P llevado a P->C (si hay campo); si no, el de FG27
    float2 mp = prevMotionAt(pos);
    if (!corrOnR()) return mp;
    float4 f = corrF[gridCell(pos, grid())];
    return f.z > 0 ? cmul(f.sw_xy(), mp) : mp;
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
#define VELP_ST 10.0f    // px de pantalla por paso (hasta 480 px)
float velpWalk(float2 sq, float cPq, float2 m, float lm, float kr, uint2 R, bool &found) {
    float2 u = m / lm;
    float wsum = 0, lw = 0;
     for (int sd = 0; sd < 2; sd++) {
        float2 du = sd == 0 ? u : -u;
         for (uint i = 1; i <= VELP_N; i++) {
            float2 sn = sq + du * (float(i) * VELP_ST);
            if (any(sn < 0) || any(sn >= float2(size))) break;
            float cn = closeness(prevDepth, sn);
            if (habs(cn - cPq) > 2 * ZSEP * cPq) break;   // otra superficie en medio: no se mira a traves
            uint2 n = gridCell(sn, R);
            uint64_t c2 = covP[n.y * R.x + n.x];
            if (c2 == 0) continue;
            float cOn = asfloat(uint(c2 >> 32));
            if (FON2(13u) ? !(habs(cn - cOn) <= ZSEP * cn) : !(cn >= cOn / BD_IDR && cn <= cOn * BD_IDR)) continue;
            float2 mn = prevMotionAt(sn);
            if (length(mn - m) >= 2 + .25f * lm) break;   // otro modelo de movimiento: no calibra
            uint ri = uint(c2 & 0xffffffffu);
            float2 vr, sCr;
            uint k2;
            float br;
            source(int2(ri % R.x, ri / R.x), R, vr, k2, br, sCr);
            float2 km = kr * mn;
            float kk = dot(km, km);
            if (kk < 64.0f) break;
            float ln = dot(vr, km) / kk;
            if (length(vr - ln * km) < 2 + .15f * length(vr)) { float w = 1 / (float(i) * VELP_ST); lw += w * ln; wsum += w; }
            break;
        }
    }
    found = wsum > 0;
    return found ? lw / wsum : 1.0f;
}
// factor de velocidad del propietario de P. Con VELP, bits 23-29: 0..8 sin calibrar (aceleracion PACEL 1 + n/4);
// 9..127 calibrado: lambda = 2^((n - 73) / 32), de 1/4 a 3,2 (paso 2,2 %)
float velpF(uint lo) {
    if ((flags & 64u) != 0) return 1 + float((lo >> 23) & 63u) / 16;
    uint n = (lo >> 23) & 127u;
    return n < 9u ? 1 + float(n) / 4 : hexp(float(int(n) - 73) * (0.693147181f / 32));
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
    float2 sq = (float2(q) + .5f) * toScreen;
    float cPq = closeness(prevDepth, sq);
    if (!(cPq > 1e-6f)) return;   // sin profundidad (cielo): no se transporta
    uint64_t cv = covP[uint(q.y) * R.x + uint(q.x)];
    if (cv != 0) {
        float cO = asfloat(uint(cv >> 32));
        if (FON2(13u) ? habs(cPq - cO) <= ZSEP * cPq : (cPq >= cO / BD_IDR && cPq <= cO * BD_IDR)) return;   // representado por C
    }
    float2 m = prevMotionAt(sq);
    float lm = length(m);
    uint nS = 0, nA = 0, nGood = 0, nBad = 0, nR = 0;
    float rsum = 0;
    bool velp = (flags & 64u) == 0;   // FG26 (VELP)
    float lsum = 0;
    uint nL = 0, nLb = 0;
     for (int dy = -2; dy <= 2; dy++)
         for (int dx = -2; dx <= 2; dx++) {
            if (dx == 0 && dy == 0) continue;
            int2 n = clamp(q + int2(dx, dy), int2(0, 0), int2(R) - 1);
            float2 sn = (float2(n) + .5f) * toScreen;
            float cn = closeness(prevDepth, sn);
            if (habs(cn - cPq) > ZSEP * cPq) continue;   // otra superficie
            float2 mn = prevMotionAt(sn);
            if (habs(dx) <= 1 && habs(dy) <= 1) { nS++; if (length(mn - m) < 1 + BD_SUP * lm) nA++; }
            uint64_t c2 = covP[uint(n.y) * R.x + uint(n.x)];
            if (c2 == 0) continue;
            float cOn = asfloat(uint(c2 >> 32));
            if (FON2(13u) ? !(habs(cn - cOn) <= ZSEP * cn) : !(cn >= cOn / BD_IDR && cn <= cOn * BD_IDR)) continue;
            uint ri = uint(c2 & 0xffffffffu);   // vecino certificado: su escritor de C
            float2 vr, sCr;
            uint kr2;
            float br;
            source(int2(ri % R.x, ri / R.x), R, vr, kr2, br, sCr);
            if (length(vr - kr * mn) < 2 + .25f * kr * length(mn)) nGood++; else nBad++;
            if (velp && length(mn - m) < 2 + .25f * lm) {   // FG26 (VELP): mismo modelo de movimiento: calibra
                float2 km = kr * mn;
                float kk = dot(km, km);
                if (kk >= 64.0f) {
                    float ln = dot(vr, km) / kk;
                    if (length(vr - ln * km) < 2 + .15f * length(vr)) { lsum += ln; nL++; } else nLb++;
                }
            }
            rsum += (FON2(13u) ? br : cOn) / max(cn, 1e-7f);   // razon C/P (con COVP, cOn ya es de P)
            nR++;
        }
    if (nS < 3 || nA * 2 < nS) return;   // (B) velocidad sin apoyo de la misma superficie
    bool cal = false;   // FG26 (VELP)
    float lamQ = 1;
    uint lcode = 0u;
    float4 cz = corrF[uint2(q)];
    bool corr = corrOnT() && cz.z > 0;   // FG28 (CORRT): con campo manda la correspondencia
    float2 mE = corr ? cmul(cz.sw_xy(), m) / kr : m;   // movimiento equivalente: kr * mE = z * m
    if (corr) { cal = true; lcode = 73u; lamQ = 1; }
    if (velp && !corr && kr * lm >= 8) {
        float lam = 1;
        if (nL > 0) { lam = lsum / float(nL); cal = true; if (nLb > nL) return; }   // no siguen ni la recta calibrada
        else if (nLb > 0) return;
        else lam = velpWalk(sq, cPq, m, lm, kr, R, cal);
        if (cal) {
            if (lam < .25f || lam > 3.2f) return;   // fuera del modelo: P no sabe donde esta en t
            lcode = uint(clamp(hround(hlog(lam) * (32 / 0.693147181f)) + 73, 9.0f, 127.0f));
            lamQ = hexp(float(int(lcode) - 73) * (0.693147181f / 32));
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
         for (uint k = 0; k < 24 && tau < kr; k++) {
            float sp = length(vel);
            if (sp < 1e-3f) break;
            float dt = min(kr - tau, 48 / sp);
            float2 st = -vel * dt;
            pos += st; acc += st; tau += dt;
            if (!on) continue;
            if (any(pos < 0) || any(pos >= float2(size))) { on = false; continue; }
            float zn = closeness(prevDepth, pos);
            float2 mn = prevMotionAt(pos);
            if (habs(zn - zprev) > ZSEP * zprev || dot(mn, m) <= 0) { on = false; continue; }   // deja su superficie
            vel = mn; zprev = zn; moved = true;
        }
        if (tau < kr) acc += -vel * (kr - tau);
        float2 km = kr * m;
        float lamT = dot(acc, -km) / max(dot(km, km), 1e-6f);
        if (moved && habs(lamT - 1) > .05f) {
            if (lamT < .25f || lamT > 3.2f) return;   // la perspectiva la frena o acelera fuera del modelo: P no sabe donde esta
            cal = true;
            lcode = uint(clamp(hround(hlog(lamT) * (32 / 0.693147181f)) + 73, 9.0f, 127.0f));
            lamQ = hexp(float(int(lcode) - 73) * (0.693147181f / 32));
        }
    }
    if (!cal && nBad > nGood) return;    // (B) casos negativos: los vecinos que C ve no siguen la recta
    float rho = nR > 0 ? clamp(rsum / float(nR), 1 / PERSPMAX, PERSPMAX) : 1.0f;   // (D) razon C/P de los vecinos
    float t = phaseTime();
    // donde lo deja la recta en C: fuera de la pantalla (clase 2) o tapado alli por algo de C (clase 1). Si C muestra
    // alli otra cosa visible (mas lejana y sin tapar), la recta no vale: el objeto que se acerca acelera en la pantalla
    // (furgoneta que sale). PACEL: la menor aceleracion s (1.1..3 veces) con la que sale o queda tapado; si no, nada.
    float cCe = rho * cPq;
    uint cls = 0u, sc = 0u;
     for (uint is = 0; is <= 8; is++) {
        if (is > 0 && (!FON2(8u) || cal)) break;   // FG26 (VELP): calibrada, sin busqueda de aceleracion
        float sk = cal ? lamQ : (is == 0 ? 1.0f : 1.0f + .25f * float(is));   // 1, 1.25f .. 3
        float2 xs = sq - sk * kr * mE;
        if (any(xs < 0) || any(xs >= float2(size))) { cls = 2u; sc = cal ? lcode : uint(hround((sk - 1) * 16)); break; }
        float zc = closeness(currDepth, xs);
        bool accepted = zc > cCe * (1 + ZSEP) + 1e-6f;
        if (!accepted && zc >= cCe * (1 - ZSEP) - 1e-6f)
            accepted = length(xs + motionLinear(xs) - sq) > 2 + .25f * sk * kr * lm;
        if (accepted) { cls = 1u; sc = cal ? lcode : uint(hround((sk - 1) * 16)); break; }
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
         for (uint jn = 1; jn < 4; jn++) {
            int2 n = q + int2(jn & 1, jn >> 1);
            if (any(n >= int2(R))) continue;
            float2 sn = (float2(n) + .5f) * toScreen;
            if (habs(closeness(prevDepth, sn) - cPq) > ZSEP * cPq) continue;
            float4 czn = corrF[uint2(n)];
            float2 xn = sn - kt * (corr ? cmul(czn.z > 0 ? czn.sw_xy() : cz.sw_xy(), prevMotionAt(sn)) / kr : prevMotionAt(sn));
            lo2 = min(lo2, xn); hi2 = max(hi2, xn);
        }
    }
    int2 b0 = int2(hfloor(lo2 / toScreen - .5f)), b1 = int2(hfloor(hi2 / toScreen - .5f)) + 1;
    if (any(b1 - b0 > int2(6, 6))) { b0 = int2(hfloor(xt / toScreen - .5f)); b1 = b0 + 1; }
    b0 = max(b0, int2(0, 0)); b1 = min(b1, int2(R) - 1);
     for (int oy = b0.y; oy <= b1.y; oy++)
         for (int ox = b0.x; ox <= b1.x; ox++)
            InterlockedMax(ownP[uint(oy) * R.x + uint(ox)], me);
}

void splatV(uint3 id ) {
    uint2 R = grid();
    if (any(id.sw_xy() >= R)) return;
    float2 v, tp;
    uint key;
    float al;
    float best; float2 sC; float rawP;
    sourceT(int2(id.sw_xy()), R, v, key, tp, al, best, sC, rawP);
    int2 b = int2(hfloor(tp));
    bool own1 = bidir() && FON2(1u);
    uint64_t me = (uint64_t(key) << 32) | uint64_t(id.y * R.x + id.x);
     for (int j = 0; j < 4; j++) {
        int2 q = b + int2(j & 1, j >> 1);
        if (g_splatJ >= 0 && j != g_splatJ) continue;
        if (all(q >= 0) && all(q < int2(R))) {
            if (own1) { if (ownC[uint(q.y) * R.x + uint(q.x)] != me) continue; }
            else
            { if (lvZ[0][uint2(q)] != key) continue; }
            lvV[0][uint2(q)] = packFlow(v);
            lvA[0][uint2(q)] = asuint(al);
        }
    }
    if (bidir()) transportP(int2(id.sw_xy()), R);   // FG21: la celda id de P hacia t (si C no la representa)
}

void pullDown(uint3 id ) {
    uint2 d = dimsZ(level), dc = level == 1 ? grid() : dimsZ(level - 1);
    if (any(id.sw_xy() >= d)) return;
    uint bestK = 0, bestV = 0, bestA = 0;
    uint2 bestC = uint2(0, 0);
     for (int j = 0; j < 4; j++) {
        uint2 c = min(id.sw_xy() * 2 + uint2(j & 1, j >> 1), dc - 1);
        uint k = lvZ[level - 1][c];
        if (k != 0 && (bestK == 0 || k < bestK)) { bestK = k; bestC = c; }
    }
    if (bestK != 0) { bestV = lvV[level - 1][bestC]; bestA = lvA[level - 1][bestC]; }   // OPT G3: solo el ganador
    lvZ[level][id.sw_xy()] = bestK;
    lvV[level][id.sw_xy()] = bestV;
    lvA[level][id.sw_xy()] = bestA;
}

void pushUp(uint3 id ) {
    uint2 d = level == 0 ? grid() : dimsZ(level);
    if (any(id.sw_xy() >= d)) return;
    if (lvZ[level][id.sw_xy()] != 0) return;
    uint2 dp = dimsZ(level + 1);
    float2 pc = (float2(id.sw_xy()) + .5f) * .5f - .5f;
    uint ks[17], vs[17], as_[17];
    float ws[17];
    uint n = 0, kmin = 0xffffffffu;
     for (int dy = -1; dy <= 1; dy++)
         for (int dx = -1; dx <= 1; dx++) {
            int2 q = clamp(int2(id.sw_xy() / 2) + int2(dx, dy), int2(0, 0), int2(dp) - 1);
            uint k = lvZ[level + 1][uint2(q)];
            float2 w2 = max(float2(0, 0), 1.5f - habs(pc - float2(q)));
            ks[n] = k; vs[n] = lvV[level + 1][uint2(q)]; as_[n] = lvA[level + 1][uint2(q)]; ws[n] = w2.x * w2.y; n++;
            if (k != 0) kmin = min(kmin, k);
            if (dx == 0 && dy == 0) continue;
            int2 s2 = clamp(int2(id.sw_xy()) + int2(dx, dy), int2(0, 0), int2(d) - 1);
            uint k2 = lvZ[level][uint2(s2)];
            k2 = (k2 & 1u) == 0 ? k2 : 0;
            ks[n] = k2; vs[n] = lvV[level][uint2(s2)]; as_[n] = lvA[level][uint2(s2)]; ws[n] = 2; n++;
            if (k2 != 0) kmin = min(kmin, k2);
        }
    if (kmin == 0xffffffffu) return;
    float zmin = keyZ(kmin);
    float2 acc = float2(0, 0);
    float accA = 0, sw = 0;
     for (uint j = 0; j < 17; j++)
        if (ks[j] != 0 && keyZ(ks[j]) <= zmin * (1 + ZSEP) + 1e-4f) {
            acc += ws[j] * unpackFlow(vs[j]);
            accA += ws[j] * asfloat(as_[j]);
            sw += ws[j];
        }
    lvZ[level][id.sw_xy()] = kmin | 1u;
    lvV[level][id.sw_xy()] = packFlow(acc / max(sw, 1e-6f));
    lvA[level][id.sw_xy()] = asuint(accA / max(sw, 1e-6f));
}

// ===============================================================================================================
// Pruebas de "pegado" y confianza por zonas (1/8 de la pantalla)
#define AGG_R 12
#define EPS_T 10.0f
#define FAR 0.60f       // la busqueda pinta fondo sobre lo de delante si lee algo un 60 % mas lejos
#define NEAR 0.60f      // o lo de delante sobre el fondo
#define SC_T 0.12f      // la busqueda coincide consigo misma en grande (log)
#define SCF_T 0.08f     // o a resolucion completa
#define SSTB_A 0.10f     // sombra con tinte: todo al menos un 10 % mas oscuro (log)
#define SSTB_B 0.20f     // y el azul baja al menos un 20 % menos que el rojo (log)
#define SSTP_T 0.03f     // luz quieta: la diferencia de luz en el mismo sentido en los tres colores (log)
#define FMAX_K 2.5f      // vector de la busqueda valido hasta 2.5f veces el movimiento del juego + 48 px
#define FMAX_B 48.0f
#define GEOC_A 0.04f     // muestras del juego del mismo color
#define GEOC_B 0.08f
#define SILHS_T 0.04f   // busqueda comprobada a resolucion completa (para cuando las muestras del juego no coinciden)
#define GMAX 4.0f
#define STEX 0.5f
#define SST_T 0.16f     // luz quieta en pantalla: P y C con la misma luz en el mismo sitio (log)
#define SSTD_T 0.35f    // y tan distinta de la de las muestras del juego que manda aunque la zona parezca pegada (log)
#ifndef SSTQ_ON
#define SSTQ_ON 1      // luz quieta solo con forma de sombra en los tres colores
#endif
#define SSTQ_A 0.35f
#define SSTQ_B 1.3f
#ifndef SXD_ON
#define SXD_ON 1       // la porcion de suelo entra o sale de una sombra que va con la pantalla (moto girando sobre rayas):
#endif                 // se toma la muestra del juego del estado que toca (P o C), sin re-iluminar
#define SXD_G 0.30f     // cambio de luz minimo (log, media de los tres colores) de la porcion de suelo entre P y C
#define SXD_X 0.20f     // cambio del suelo que esta en este sitio de la pantalla
#define SXD_K 1.5f      // decision clara: |cambio| > K*SXD_X (o < SXD_X/2 para "sin cambio")
#ifndef SSTS_ON
#define SSTS_ON 1      // luz quieta: si la busqueda vale en las dos imagenes, tiene que estar de acuerdo con ella
#endif
#define SSTS_T 0.10f
#ifndef SSTA_ON
#define SSTA_ON 1      // luz quieta: no si la luz del pixel va pegada al suelo (textura que se repite: paso de cebra)
#endif
#define SSTA_MV 4.0f    // solo con movimiento (px)
#define SSTA_IT 2      // pasos para encontrar a donde va en C lo que P tenia en el pixel
#ifndef GSH_ON
#define GSH_ON 1       // re-iluminar con una sola muestra solo con forma de sombra
#endif
#define GSH_K 0.2f
#ifndef OKMV_ON
#define OKMV_ON 1      // P no vale si lo que muestra no se movia como el punto (rueda delante del suelo)
#endif
#define OKMV_LO 0.3f
#define OKMV_HI 3.0f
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
#define EXH_ST 8.0f     // pasos de la busqueda del primer punto valido (px)
#define EXH_N 48       // hasta 48 pasos (384 px)
#define EXH_B 4.0f      // el punto de C del vecino sale por el borde (a menos de 4 px)
#define EXH_DS 48.0f    // segundo vecino, 48 px mas alla, para la pendiente de la prolongacion (8 px: ruidosa)
#define EXH_LO 0.3f     // movimiento propio de P en la direccion del suelo: entre 0.3f y 3 veces
#define EXH_HI 3.0f
#define HOLE_TR 0.3f    // un hueco solo pasa a la busqueda en zona que no va pegada
#define SILH_K 0.25f    // silueta quieta: P y C iguales en el pixel (frente a lo que pone la geometria)
float3 lpAtP(float2 s) { return lpP.SampleLevel(linearClamp, s / float2(size), 0).sw_xyz(); }
float3 lpAtC(float2 s) { return lpC.SampleLevel(linearClamp, s / float2(size), 0).sw_xyz(); }
float3 lg3(float3 a) { return hlog(a + .03f); }
float mean3(float3 a) { return (a.x + a.y + a.z) * (1.0f / 3.0f); }
bool inside(float2 s) { return all(s >= 0) && all(s < float2(size)); }
uint2 edims() { return dimsOf(trT); }
void evidence(float2 x, float t, float &un, float &at, float2 &f) {   // OPT C1: devuelve tambien fAt(x)
    f = fAt(x);
    float2 sc = x - (1 - t) * f, sp = x + t * f;
    bool inC = inside(sc), inP = inside(sp);
    float2 gp = sc + motionLinear(sc);   // hipotesis del juego: de donde viene en P lo que la busqueda lee en C
    float Dcs = closeness(currDepth, sc);
    uint kp = occ[gridCell(gp, grid())];
    float Dp = kp != 0 ? keyZ(kp) : 0;
    bool visP = kp != 0 && Dp <= Dcs * 1.1f + 1e-6f && inside(gp);
    if (transfer != 0 && !(visP && inC && inP)) { un = 0; at = 0; return; }
    float3 lCs = lg3(lpAtC(sc)), lPs = lg3(lpAtP(sp));
    float3 lPg = lg3(lpAtP(gp));
    float info = ramp(peak(habs(lPg - lPs)), .04f, .12f) * ((visP && inC && inP) ? 1.0f : 0.0f);
    float eg = peak(habs(lCs - lPg)), es = peak(habs(lCs - lPs));
    float s = ramp(eg - es, -.03f, .03f);
    un = info * s;
    at = info * (1 - s);
}

void evid(uint3 id ) {
    uint2 E = edims();
    if (any(id.sw_xy() >= E)) return;
    trCm[id.sw_xy()] = 0;
    trPm[id.sw_xy()] = 0;
    float t = phaseTime();
    float U = 0, A = 0, n = 0;
    float2 fs = float2(0, 0);
    for (uint sy = 0; sy < 8; sy += 2)
        for (uint sx = 0; sx < 8; sx += 2) {
            uint2 pix = id.sw_xy() * 8 + uint2(sx, sy);
            if (any(pix >= size)) continue;
            float2 x = float2(pix) + .5f;
            float un, at;
            float2 fx;
            evidence(x, t, un, at, fx);
            U += 4 * un;
            A += 4 * at;
            fs += fx;
            n += 1;
        }
    fs /= max(n, 1.0f);
    ev[0][id.sw_xy()] = asuint(U);
    ev[1][id.sw_xy()] = asuint(A);
    ev[2][id.sw_xy()] = asuint(fs.x);
    ev[3][id.sw_xy()] = asuint(fs.y);
}
#define AGG_T (8 + 2 * AGG_R)
static float4 aggTile[AGG_T * AGG_T];   // pruebas sueltas, pegadas, vector medio

void aggT(uint3 id , uint3 gid , uint3 lid ) {
    uint2 E = edims();
    int2 base = int2(gid.sw_xy()) * 8 - AGG_R;
    for (uint k = lid.y * 8 + lid.x; k < AGG_T * AGG_T; k += 64) {
        int2 q = base + int2(k % AGG_T, k / AGG_T);
        float4 v = float4(0, 0, 1e9f, 1e9f);   // fuera: sin pruebas
        if (all(q >= 0) && all(q < int2(E))) {
            uint2 u = uint2(q);
            v = float4(asfloat(ev[0][u]), asfloat(ev[1][u]), asfloat(ev[2][u]), asfloat(ev[3][u]));
        }
        aggTile[k] = v;
    }
    GroupMemoryBarrierWithGroupSync();
    if (any(id.sw_xy() >= E)) return;
    float2 v = aggTile[(lid.y + AGG_R) * AGG_T + lid.x + AGG_R].sw_zw();
    float tol = 2 + .1f * length(v);
    float su = 0, sa = 0;
    for (int dy = 0; dy <= 2 * AGG_R; dy++)
        for (int dx = 0; dx <= 2 * AGG_R; dx++) {
            float4 n = aggTile[(lid.y + dy) * AGG_T + lid.x + dx];
            if (n.x == 0 && n.y == 0) continue;   // OPT C2: sin pruebas no suma
            if (length(n.sw_zw() - v) < tol) { su += n.x; sa += n.y; }
        }
    trT[id.sw_xy()] = asuint(su / (su + sa + EPS_T));
}

void splatT(uint3 id ) {
    uint2 E = edims();
    if (any(id.sw_xy() >= E)) return;
    float t = phaseTime();
    uint q16 = uint(saturate(asfloat(trT[id.sw_xy()])) * 65535 + .5f);
    if (q16 == 0u) return;   // OPT C1: max con cero no cambia nada
    float2 v = float2(asfloat(ev[2][id.sw_xy()]), asfloat(ev[3][id.sw_xy()]));
    float2 tc = float2(id.sw_xy()) - (1 - t) * v / 8, tp = float2(id.sw_xy()) + t * v / 8;
    int2 bc = int2(hfloor(tc)), bp = int2(hfloor(tp));
     for (int j = 0; j < 4; j++) {
        int2 o = int2(j & 1, j >> 1);
        int2 qc = bc + o, qp = bp + o;
        if (all(qc >= 0) && all(qc < int2(E))) InterlockedMax(trCm[uint2(qc)], q16);
        if (all(qp >= 0) && all(qp < int2(E))) InterlockedMax(trPm[uint2(qp)], q16);
    }
}
float trustAt(float2 s) { return floatBilinear(trT, s / 8 - .5f, 0); }
float trustCAt(float2 s) { return floatBilinear(trCm, s / 8 - .5f, 1.0f / 65535); }
float trustPAt(float2 s) { return floatBilinear(trPm, s / 8 - .5f, 1.0f / 65535); }

// ===============================================================================================================
// Pintado final
#ifndef CUT_ON
#define CUT_ON 1       // corte de camara sin aviso del juego (vectores enormes en casi toda la pantalla): la imagen real
#endif
#define CUT_K 0.35f     // |movimiento| > CUT_K * ancho de pantalla en al menos 8 de 16 puntos de prueba
static uint cutVotes[16];
bool cutDecision(uint lane) {
    if (lane < 16) {
        float2 loc = float2((lane % 4) + .5f, (lane / 4) + .5f) * .25f * float2(size);
        cutVotes[lane] = length(motionLinear(loc)) > CUT_K * float(size.x) ? 1u : 0u;
    }
    GroupMemoryBarrierWithGroupSync();
    uint n = 0;
     for (uint i = 0; i < 16; i++) n += cutVotes[i];
    return n >= 8;
}
static uint matches[8];
static uint hudMatches = 8;   // puntos de prueba donde la imagen con HUD coincide con la limpia (8 = todos)
bool hudDecision(uint lane) {
    bool useHUD = false;
    if (cleanPair && !reset) {
        if (lane < 8) {
            uint2 loc = uint2((float2((lane % 4) + .5f, (lane / 4) + .5f) * float2(.25f, .5f)) * float2(size));
            int3 s = int3(loc, 0);
            float3 c = currColor.Load(s).sw_xyz(), p = prevColor.Load(s).sw_xyz();
            float ce = peak(habs(c - currClean.Load(s).sw_xyz()));
            float pe = peak(habs(p - prevClean.Load(s).sw_xyz()));
            matches[lane] = (ce <= .007f + .012f * peak(habs(c)) && pe <= .007f + .012f * peak(habs(p))) ? 1u : 0u;
        }
        GroupMemoryBarrierWithGroupSync();
        uint count = 0;
         for (uint i = 0; i < 8; i++) count += matches[i];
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
        uint3 q = uint3(saturate(c.sw_xyz()) * 1023 + .5f);
        col[slot * 2][id] = q.x | (q.y << 10) | (q.z << 20) | (uint(saturate(c.w) * 3 + .5f) << 30);
        return;
    }
    col[slot * 2][id] = f32tof16(c.x) | (f32tof16(c.y) << 16);
    col[slot * 2 + 1][id] = f32tof16(c.z) | (f32tof16(c.w) << 16);
}
float4 loadColor(uint slot, uint2 id) {
    uint a = col[slot * 2][id];
    if (transfer != 0)
        return float4(float(a & 1023u), float((a >> 10) & 1023u), float((a >> 20) & 1023u), float(a >> 30) * (1023.0f / 3.0f)) / 1023.0f;
    uint b = col[slot * 2 + 1][id];
    return float4(f16tof32(a), f16tof32(a >> 16), f16tof32(b), f16tof32(b >> 16));
}
uint pack2(float a, float b) { return f32tof16(a) | (f32tof16(b) << 16); }
uint packC10(float3 c) { uint3 q = uint3(saturate(c) * 1023 + .5f); return q.x | (q.y << 10) | (q.z << 20); }   // FG17Debug4
float3 unpackC10(uint a) { return float3(float(a & 1023u), float((a >> 10) & 1023u), float((a >> 20) & 1023u)) / 1023.0f; }
float2 unpack2(uint u) { return float2(f16tof32(u), f16tof32(u >> 16)); }
bool farther(float a, float D) { return max(a, 1e-7f) * (1 + FAR) < max(D, 1e-7f); }
bool nearer(float a, float D) { return max(D, 1e-7f) * (1 + NEAR) < max(a, 1e-7f); }
#define LUMW float3(.3f, .59f, .11f)
// geometria del juego en el pixel x (como DeltaLS20/LS25: perspectiva, re-anclaje, ocupacion, huecos con el movimiento
// propio de P)
void geoResolve(float2 x, float t, bool useHUD, float4 &gC, float4 &gP, float4 &og, bool &okC, bool &okP,
                float &D, uint &key, float2 &c, float2 &p, bool &exitHole, bool &exitOk, uint &donor,
                bool &occO) {   // FG26 (UNILAT): la otra imagen no ve el punto porque otra superficie lo tapa alli (o sale)
    uint2 R = grid();
    uint2 r = gridCell(x, R);
    key = lvZ[0][r];
    float2 v = unpackFlow(lvV[0][r]);
    bool got = key != 0 && (key & 1u) == 0;
    float A = key != 0 ? asfloat(lvA[0][r]) : t;
    D = key != 0 ? keyZ(key) : 0;
    c = x - (1 - A) * v;
    if (got)   // OPT G1: sin escritor directo el re-anclaje no cambia nada (same exige got)
     for (uint it = 0; it < 2; it++) {   // re-anclar: el movimiento del juego en el propio sitio de C
        float2 m = motionLinear(c);
        float c1 = closeness(currDepth, c), c2 = closeness(prevDepth, c + m);
        float rh = (c1 < 1e-6f || c2 < 1e-6f) ? 1.0f : clamp(c2 / c1, 1 / PERSPMAX, PERSPMAX);
        float a2 = t * rh / ((1 - t) + t * rh);
        a2 = t + selAt(c) * (a2 - t);
        float2 nc = x - (1 - a2) * m;
        bool same = got && habs(closeness(currDepth, nc) - D) <= ZSEP * max(D, 1e-7f) && length(m - v) < 4 + .1f * length(v);
        if (same) { c = nc; A = a2; v = m; }
    }
    p = c + v;
    bool cin = all(c >= 0) && all(c <= float2(size)), pin = all(p >= 0) && all(p <= float2(size));
    float sC = closeness(currDepth, c), sP = closeness(prevDepth, p);
    // FG20 (ZIDENT): un escritor directo (got) no certifica la lectura de C si su cercania alli es imposible para la
    // trayectoria de la clave (keyAtT limita la razon a [1/PERSPMAX, PERSPMAX]); antes got aprobaba C aunque el
    // re-anclaje fallara y c cayera en otra superficie (estructuras finas, vegetacion)
    bool gotOk = got && (!FON(31u) || (sC >= D / PERSPMAX && sC <= D * PERSPMAX));
    okC = key != 0 && cin && (gotOk || sC <= D * (1 + ZSEP) + 1e-6f);
    okP = key != 0 && pin && sP <= D * (1 + ZSEP) + 1e-6f && sP >= D * (1 - ZSEP) - 1e-6f;
    if (got) {   // ocupacion: en P ese sitio no lo tapa algo de C mas cercano
        uint kp = occ[gridCell(p, R)];
        float Dp = kp != 0 ? keyZ(kp) : 0;
        okP = pin && kp != 0 && Dp <= D * (1 + ZSEP) + 1e-6f;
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
            float2 sq = (float2(int2(qi % R.x, qi / R.x)) + .5f) * toScreen;
            float2 m = prevMotionAt(sq);
            float kr = kRatio();
            float4 czo = corrF[uint2(qi % R.x, qi / R.x)];
            float2 wo = (corrOnT() && czo.z > 0) ? cmul(czo.sw_xy(), m) : kr * velpF(lo) * m;   // FG28 (CORRT)
            float2 pp = x + t * wo;   // FG26 (VELP)
            xsP = pp - wo;   // FG26 (UNILAT): donde esta ese punto en C   // el punto de P que el propietario lleva a x
            float cPq = closeness(prevDepth, sq);
            DPd = keyZ(kP);
            bool ok = all(pp >= 0) && all(pp <= float2(size)) && habs(closeness(prevDepth, pp) - cPq) <= ZSEP * cPq;   // identidad en P
            if (ok) {   // validacion en el destino (C en t, no la trayectoria que lo eligio): no lo tapa algo de C quieto
                float zx = closeness(currDepth, x);
                float2 mx = motionLinear(x);
                ok = !(zx > DPd * (1 + 2 * ZSEP) + 1e-6f && dot(mx, mx) < 16.0f);
            }
            if (ok && !got && FON2(7u)) {   // hueco de muestreo (a menos de 2 celdas por los dos lados hay escritores de C de la misma
                // superficie): el relleno de C es el bueno; P solo en huecos de verdad (desoclusion, salida)
                bool gapH = false, gapV = false;
                 for (uint ax = 0; ax < 2; ax++) {
                    float za = -1, zb = -1;
                     for (int st = 1; st <= 2; st++) {
                        int2 o = ax == 0 ? int2(st, 0) : int2(0, st);
                        uint ka = lvZ[0][uint2(clamp(int2(r) - o, int2(0, 0), int2(R) - 1))];
                        uint kb = lvZ[0][uint2(clamp(int2(r) + o, int2(0, 0), int2(R) - 1))];
                        if (za < 0 && ka != 0 && (ka & 1u) == 0) za = keyZ(ka);
                        if (zb < 0 && kb != 0 && (kb & 1u) == 0) zb = keyZ(kb);
                    }
                    bool g = za > 0 && zb > 0 && habs(za - zb) <= ZSEP * max(za, zb);
                    if (FON2(9u) && DPd > max(za, zb) * (1 + 2 * ZSEP) + 1e-6f) g = false;   // FG22 (IDHUECO): P delante
                    if (ax == 0) gapH = g; else gapV = g;
                }
                if (FON2(7u) && (gapH || gapV)) ok = false;
            }
            pPd = pp;
            if (ok && !got) pWin = true;   // hueco o sin clave: el relleno solo si no hay candidato directo
            else if (ok && FON2(4u) && DPd > D * (1 + 2 * ZSEP) + 1e-6f) pWin = true;   // PDELANTE: P claramente mas cercano en t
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
         for (uint i = 1; i <= EXH_N; i++) {
            float2 q = x + u * (i * EXH_ST);
            if (any(q < 0) || any(q >= float2(size))) break;
            uint kq = lvZ[0][gridCell(q, R)];
            if (kq != 0 && (kq & 1u) == 0) { dd = i * EXH_ST; break; }
        }
        if (dd > 0) {
            float h = EXH_ST * .5f;
             for (uint s = 0; s < 3; s++) {   // afinar a 1 px (4, 2, 1): el primer punto valido
                float2 q = x + u * (dd - h);
                uint kq = lvZ[0][gridCell(q, R)];
                if (all(q >= 0) && all(q < float2(size)) && kq != 0 && (kq & 1u) == 0) dd -= h;
                h *= .5f;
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
            float pr = dot(prevMotionAt(pe), v0) / max(dot(v0, v0), 1.0f);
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
         for (uint k = 0; k < 3; k++) vh = corrMotionAt(x + A * vh);   // FG28 (CORRR)
        float2 p2 = x + A * vh;
        bool conv = length(corrMotionAt(p2) - vh) < 1.5f + .05f * length(vh);
        bool pin2 = all(p2 >= 0) && all(p2 <= float2(size));
        if (pin2 && conv) {

            okP = true;
            okC = false;
            p = p2;
        }   // si no converge: el vector del relleno (vecinos de C) con su prueba de profundidad (giros: campo suave)
        else if (FON(26u)) {   // FG17Debug7 (OCLU): no converge (el campo salta en el borde de un objeto): el fondo
            // la primera celda valida en 8 direcciones; de ellas la MAS LEJANA (el fondo, no el objeto que tapa); su
            // desplazamiento a P lleva al suelo que P ve aqui
            float bz = 1e9f; float2 ob = 0; float2 vb = 0; bool fnd = false;
             for (int od = 0; od < 8; od++) {
                float2 du = float2(cos(od * 0.785398f), sin(od * 0.785398f));
                 for (int oi = 1; oi <= 24; oi++) {
                    float2 q = x + du * (oi * 8.0f);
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
            float pr = dot(prevMotionAt(pe), vb) / max(dot(vb, vb), 1.0f);
            bool mvok = dot(vb, vb) < 64 || (pr > EXH_LO && pr < EXH_HI);
            if (fnd && pine && mvok && zp <= bz * (1 + 2 * ZSEP) + 1e-6f && zp >= bz * (1 - 2 * ZSEP) - 1e-6f) {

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
                    float pr = dot(prevMotionAt(pO), v0) / max(dot(v0, v0), 1.0f);
                    float zO = closeness(prevDepth, pO), zp = closeness(prevDepth, p);
                    if (!(pr > OKMV_LO && pr < OKMV_HI) || habs(zp - zO) > 2 * ZSEP * max(zO, 1e-7f)) okP = false;
                }
            }
        }
        if (!got && !pWin && okP) {   // relleno (P por su movimiento): C en el destino; el generico mantiene su prueba de FG20
            float zx = closeness(currDepth, x);
            float2 mx = motionLinear(x);
            if (zx > D * (1 + 2 * ZSEP) + 1e-6f && dot(mx, mx) < 16.0f) okP = false;
#if EXH_ON
            bool generic = !exUsed && !ocUsed;
#else
            bool generic = !ocUsed;
#endif
            float2 vv = p - c;
            if (generic && dot(vv, vv) >= 64 * 64) {
                float pr = dot(prevMotionAt(p), vv) / max(dot(vv, vv), 1.0f);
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
            float pr = dot(prevMotionAt(p), vv) / max(dot(vv, vv), 1.0f);
            if (!(pr > OKMV_LO && pr < OKMV_HI)) okP = false;
        }
    }
    }
    if (bidir() && FON2(14u) && (!got || !(okC || okP)) && !pWin && key != 0 && !exitHole) {   // FG22b (OCUPA)
        float zPx = closeness(prevDepth, x), zCx = closeness(currDepth, x), zm = min(zPx, zCx);
        bool same = D * (1 + 2 * ZSEP) < zm && zm > 1e-6f && habs(zPx - zCx) <= ZSEP * max(zPx, zCx) &&
                    peak(habs(loadP(useHUD, int2(x)).sw_xyz() - loadC(useHUD, int2(x)).sw_xyz())) < .2f;   // y del mismo color (contacto rueda/suelo: misma profundidad, otro material)
        if (same) { c = x; p = x; okC = true; okP = true; D = lerp(zPx, zCx, t); donor = 5u; }   // salidas: EXH
    }
    // FG26 (UNILAT): certificado de un solo lado = en la otra imagen, donde estaria el punto, hay OTRA superficie DELANTE
    // (mas cercana que el punto, con margen) o el punto esta fuera. Si alli esta la misma superficie (neumatico que gira
    // visto de atras: el punto girado sigue en el neumatico), una mas lejana (el fondo por el borde: el punto tenia que
    // verse; error de trayectoria, no oclusion), o el movimiento no cuadra sin que la profundidad lo pruebe (en una
    // superficie que gira el movimiento cambia de un sitio a otro), un solo lado no esta probado y no hay autoridad
    occO = false;
    if (okC && !okP && donor == 1u) occO = any(p < 0) || any(p >= float2(size)) || closeness(prevDepth, p) > D * (1 + ZSEP) + 1e-6f;
    else if (okP && !okC && donor == 2u) occO = any(xsP < 0) || any(xsP >= float2(size)) || closeness(currDepth, xsP) > D * (1 + ZSEP) + 1e-6f;
    float tn = t >= .5f ? 1.0f : 0.0f;
    float wC = (okC && okP) ? t : (okC ? 1.0f : (okP ? 0.0f : tn));
    if (!okC && !okP) {
        gC = loadC(useHUD, int2(x));
        gP = loadP(useHUD, int2(x));
    } else {
        gC = srcC(useHUD, c);
        gP = srcP(useHUD, p);
    }
    if (okC && okP) wC = lerp(wC, tn, saturate((peak(habs(gC.sw_xyz() - gP.sw_xyz())) - LIGHT) / LIGHT));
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
#define LPP_T 0.30f       // cambio de luz claro (log)
#define LPP_FR 0.35f      // objeto seguido: se mueve menos que esta fraccion del movimiento tipico
#define LPP_ZF 0.30f      // y esta cerca de la camara (fraccion de la cercania del suelo de abajo)
#define LPP_TL 0.10f      // tono: claramente al sol (log azul/rojo)
#define LPP_TS 0.17f      // tono: claramente en sombra
#define LPP_ZT 0.65f      // zona: P y C coinciden en la pantalla al menos en esta fraccion
#define LPP_MINE 0.003f   // zona: pruebas minimas alrededor
#define LPP_NEARF 0.13f   // cerca del objeto seguido: fraccion del ancho
#define LPP_GF 5         // relleno por vecinos de color parecido: radio (celdas de 1/4)
#define LPP_GFS 0.12f     // parecido de color (log)
#define LPP_MMIN 24.0f    // el suelo tiene que resbalar al menos esto bajo la sombra (px a 1920 de ancho)
#define LPP_DEC 0.25f     // estado en t claro
#define LPP_CONS 0.25f    // las mascaras cuadran con la diferencia real de las dos muestras
#define LPP_OBJD 16.0f    // lejos del objeto seguido (px a 1920)
#define LPP_QIT 6
#define LPP_KABS 0.25f    // FG16: sol/sombra solo si el salto es el de una sombra entera (|r - L| < KABS |L|)
#define LPP_MINCH 0.10f   // FG16: no tocar si el cambio (media 5x5) es menor que esto: casi nunca es la sombra que falta
#define LPP_G3 8.0f       // FG16: solo sobre el plano del suelo (profundidad), comprobado a +-8 px (a 1920) en x y en la muestra
#define LPP_PTOL 0.03f    // FG16: tolerancia relativa de la profundidad al plano
#define GEO_T 0.90f       // FG17: geometria pura en el suelo solo si la 14 no esta casi segura de que la luz cambio (trS < esto)
#define GEO_A 0.10f       // FG17: y las dos muestras del juego dicen lo mismo (diferencia maxima)
#define GEO_R 16.0f       // FG17: y alrededor (+-16 px) todo es el plano del suelo
#define LPP_ACCS 32.0f    // FG17: escala de las sumas del factor de sombra (antes 1024: con 1.8f M pruebas se desbordaba el entero de 32 bits y cambiaba de signo)
float3 lgp(float3 a) { return hlog(max(a, 0) + .03f); }
float max3(float3 a) { return max(a.x, max(a.y, a.z)); }
float min3(float3 a) { return min(a.x, min(a.y, a.z)); }
float lppScale() { return float(size.x) / 1920.0f; }
uint2 hdims() { uint w, h; halfC.GetDimensions(w, h); return uint2(w, h); }
uint2 qdims() { return dimsOf(shQa); }
int lppK(float3 r, bool v) {   // 1 sombra, 0 luz, -1 no se sabe (cambio con forma de sombra: todo en el mismo sentido)
    float3 a = habs(r);
    bool shp = (max3(r) < 0 || min3(r) > 0) && min3(a) > .35f * max3(a);
    float m = mean3(r);
    return (v && shp && m < -LPP_T) ? 1 : ((v && shp && m > LPP_T) ? 0 : -1);
}
int lppKabs(float3 r, bool v, float L) {   // FG16: relativo -> absoluto solo con el salto de una sombra entera
    float3 a = habs(r);
    bool shp = (max3(r) < 0 || min3(r) > 0) && min3(a) > .35f * max3(a);
    float m = mean3(r), tol = LPP_KABS * habs(L);
    return (v && shp && habs(m - L) < tol) ? 1 : ((v && shp && habs(m + L) < tol) ? 0 : -1);
}
float lppLprev() {   // factor de sombra medio de la imagen anterior (si no hay, uno tipico)
    if (shL[uint2(11, 0)] != 0xDE170001u) return -.667f;   // FG17: sin historia valida (arranque, reset, pocas pruebas)
    float L = asfloat(shL[uint2(6, 0)]);
    return (L < -.1f && L > -3.0f) ? L : -.667f;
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
    if (!(d > 1e-6f && d < 1 - 1e-6f)) return false;
    float2 u = xf / float2(size);
    float pz = asfloat(shL[uint2(8, 0)]) * u.x + asfloat(shL[uint2(9, 0)]) * u.y + asfloat(shL[uint2(10, 0)]);
    return habs(pz - d) < LPP_PTOL * habs(d);
}
bool lppPlane3(float2 xf) {   // y alrededor (+-8 px a 1920)
    float g = LPP_G3 * lppScale();
     for (int dy = -1; dy <= 1; dy++)
         for (int dx = -1; dx <= 1; dx++)
            if (!lppOnPlane(xf + float2(dx, dy) * g)) return false;
    return true;
}
bool lppFol(float2 xf, float medM, float zb) {   // lo que va con la camara: poco movimiento y cerca
    bool f = inside(xf) && length(motionLinear(xf)) < LPP_FR * max(medM, 1.0f) && closeness(currDepth, xf) > LPP_ZF * zb;
    // FG17Debug3 (FOLPLANO): moverse poco cerca del punto de fuga o al girar no es ir con la camara: el suelo nunca lo es
    if (f && FON(18u)) f = !lppOnPlane(xf);
    return f;
}
bool geoPlane(float2 xf) {   // FG17: suelo (plano de profundidad) en x y a +-GEO_R px
     for (int dy = -1; dy <= 1; dy++)
         for (int dx = -1; dx <= 1; dx++)
            if (!lppOnPlane(xf + float2(dx, dy) * GEO_R)) return false;
    return true;
}
bool lppNeutral(float3 c) {
    float chr = hlog((c.z + .02f) / (c.x + .02f)), rg = habs(hlog((c.x + .02f) / (c.y + .02f)));
    return rg < .15f && chr > -.2f && chr < .6f;
}
float lppChr(float3 c) { return hlog((c.z + .02f) / (c.x + .02f)); }
float3 box3(Texture2D<float4> T, int2 p) {
    uint2 d; T.GetDimensions(d.x, d.y);
    float3 a = 0;
     for (int dy = -1; dy <= 1; dy++)
         for (int dx = -1; dx <= 1; dx++) a += T.Load(int3(clamp(p + int2(dx, dy), int2(0, 0), int2(d) - 1), 0)).sw_xyz();
    return a / 9;
}
uint lppPack(float v) { return v < 0 ? 255u : uint(saturate(v) * 254 + .5f); }
float lppUnpack(uint u) { return u == 255u ? -1.0f : float(u) / 254.0f; }
float lppMedian16(float v[16]) {
     for (uint i = 1; i < 16; i++) {
        float x = v[i];
        int j = int(i) - 1;
         while (j >= 0) { if (v[j] <= x) break; v[j + 1] = v[j]; j--; }
        v[j + 1] = x;
    }
    return .5f * (v[7] + v[8]);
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

void shClear(uint3 id ) {
    float m[16], z[16];
     for (uint i = 0; i < 16; i++) {
        float2 a = float2((i % 4) + .5f, (i / 4) + .5f) * .25f;
        m[i] = length(motionLinear(a * float2(size)));
        z[i] = closeness(currDepth, float2(.3f + .4f * a.x, .9f + .1f * a.y) * float2(size));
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
     for (uint i2 = 0; i2 < 48; i2++) {
        float2 u = float2(.2f + .6f * ((i2 % 8) + .5f) / 8, .55f + .4f * ((i2 / 8) + .5f) / 6);
        pa[i2] = float3(u, 1);
        pzv[i2] = closeness(currDepth, u * float2(size));   // FG17: cercania, no el valor tal cual
        pok[i2] = pzv[i2] > 1e-6f && pzv[i2] < 1 - 1e-6f;
    }
    int best = -1;
    float3 co = 0;
     for (uint it = 0; it < 64; it++) {
        uint i0 = it % 48, i1 = (it * 7 + 16) % 48, i3 = (it * 13 + 32) % 48;
        if (i0 == i1 || i0 == i3 || i1 == i3 || !pok[i0] || !pok[i1] || !pok[i3]) continue;
        if (habs(lppDet3(pa[i0], pa[i1], pa[i3])) < 1e-9f) continue;
        float3 c3 = lppSolve3(pa[i0], pa[i1], pa[i3], float3(pzv[i0], pzv[i1], pzv[i3]));
        int nin = 0;
         for (uint j = 0; j < 48; j++) {
            if (pok[j] && habs(dot(pa[j], c3) - pzv[j]) < LPP_PTOL * habs(pzv[j])) nin++;
            if (nin + int(47u - j) <= best) break;   // OPT S6: ni con todos los que quedan supera al mejor (empate no gana)
        }
        if (nin > best) { best = nin; co = c3; }
    }
    uint pv = 0u;
    if (best >= 12) {
        float3 n0 = 0, n1 = 0, n2 = 0, bz = 0;   // ecuaciones normales (filas)
         for (uint j2 = 0; j2 < 48; j2++)
            if (pok[j2] && habs(dot(pa[j2], co) - pzv[j2]) < LPP_PTOL * habs(pzv[j2])) { n0 += pa[j2] * pa[j2].x; n1 += pa[j2] * pa[j2].y; n2 += pa[j2] * pa[j2].z; bz += pa[j2] * pzv[j2]; }
        if (habs(lppDet3(n0, n1, n2)) > 1e-12f) { co = lppSolve3(n0, n1, n2, bz); pv = 1u; }
    }
    shL[uint2(7, 0)] = pv;
    shL[uint2(8, 0)] = asuint(co.x);
    shL[uint2(9, 0)] = asuint(co.y);
    shL[uint2(10, 0)] = asuint(co.z);
     for (uint k = 0; k < 4; k++) shL[uint2(k, 0)] = 0;
    shL[uint2(4, 0)] = asuint(lppMedian16(m));
    shL[uint2(5, 0)] = asuint(lppMedian16(z));
}
static int lppSum[4];

void shEvid(uint3 id , uint3 gid , uint3 lid , uint lane ) {
    if (lane < 4) lppSum[lane] = 0;
    GroupMemoryBarrierWithGroupSync();
    uint2 hd = hdims();
    bool ok = all(id.sw_xy() < hd);
    int3 acc = 0;
    int cnt = 0;
    if (ok) {
        float medM = asfloat(shL[uint2(4, 0)]), zb = asfloat(shL[uint2(5, 0)]);
        float2 hsz = 2 * float2(hd);
        float2 xf = float2(id.sw_xy()) * 2 + 1;   // centro en la pantalla completa
        bool fol = lppFol(xf, medM, zb);
        if (fol) { if (iter == 0) shK[id.sw_xy()] = 0x0010ffffu; }   // OPT S1: con fol el resultado ya se sabe (sin estados, sin sumas, marca fol)
        else {
        float2 m = motionLinear(xf);
        float3 hc = halfC.Load(int3(id.sw_xy(), 0)).sw_xyz(), hp = halfP.Load(int3(id.sw_xy(), 0)).sw_xyz();
        // el trozo de suelo de este sitio en C, visto en P (x + M)
        float2 s = xf + m;
        bool vC = inside(s) && !fol && !lppFol(s, medM, zb) && length(prevMotionAt(s) - m) < .75f * length(m) + 2;
        float3 rC = float3(0, 0, 0);   // OPT S5: con vC falso no se usa (lppK y lppKabs dan -1)
        if (vC) rC = lgp(hc) - lgp(halfP.SampleLevel(linearClamp, s / hsz, 0).sw_xyz());
        // el trozo de suelo de este sitio en P, visto en C (q con q + M(q) = x)
        float2 q = xf - m;
         for (uint it = 0; it < LPP_QIT; it++) q = xf - motionLinear(q);
        bool vP = inside(q) && !fol && !lppFol(q, medM, zb) && length(q + motionLinear(q) - xf) < 1.5f + .03f * length(m);
        float3 rP = float3(0, 0, 0);   // OPT S5
        if (vP) rP = lgp(hp) - lgp(halfC.SampleLevel(linearClamp, q / hsz, 0).sw_xyz());
        int k0P = lppK(rP, vP), k0C = lppK(rC, vC);
        // factor de sombra tipico (para re-iluminar): cambios claros, con su signo
        if (k0C >= 0) { acc += int3(hround((k0C == 1 ? rC : -rC) * LPP_ACCS)); cnt++; }
        if (k0P >= 0) { acc += int3(hround((k0P == 1 ? rP : -rP) * LPP_ACCS)); cnt++; }
        // FG16: los estados (sol/sombra) solo con el salto de una sombra entera; penumbra o sombra contra sombra: no se sabe
        if (iter == 0) {
        float Lk = lppLprev();
        int kP = FON(14u) ? lppKabs(rP, vP, Lk) : k0P, kC = FON(14u) ? lppKabs(rC, vC, Lk) : k0C;   // OPT S3: k0 ya es lppK
        // estado de cada imagen: lo suyo; si no, lo de la otra en el mismo sitio de la pantalla; si no, el tono claro
        float sP = kP >= 0 ? float(kP) : float(kC), sC = kC >= 0 ? float(kC) : float(kP);
        if (sP < 0) {   // OPT S2: el tono solo si falta el estado (fol ya es falso aqui)
            float3 bp = box3(halfP, int2(id.sw_xy()));
            if (lppNeutral(bp) && lppNeutral(lpP.Load(int3(id.sw_xy(), 0)).sw_xyz())) sP = lppChr(bp) > LPP_TS ? 1.0f : (lppChr(bp) < LPP_TL ? 0.0f : -1.0f);
        }
        if (sC < 0) {
            float3 bc = box3(halfC, int2(id.sw_xy()));
            if (lppNeutral(bc) && lppNeutral(lpC.Load(int3(id.sw_xy(), 0)).sw_xyz())) sC = lppChr(bc) > LPP_TS ? 1.0f : (lppChr(bc) < LPP_TL ? 0.0f : -1.0f);
        }
        shK[id.sw_xy()] = lppPack(sP) | (lppPack(sC) << 8) | (uint(kP + 1) << 16) | (uint(kC + 1) << 18);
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
uint lppLogC(float3 c) {   // color en log, 10 bits por canal entre -3.6f y .4f
    uint3 q = uint3(saturate((lgp(c) + 3.6f) / 4.0f) * 1023 + .5f);
    return q.x | (q.y << 10) | (q.z << 20);
}
float3 lppUnLogC(uint u) { return float3(u & 1023u, (u >> 10) & 1023u, (u >> 20) & 1023u) / 1023.0f * 4.0f - 3.6f; }

void shQuad(uint3 id ) {
    uint2 qd = qdims(), hd = hdims();
    if (any(id.sw_xy() >= qd)) return;
    float a = 0, d = 0, sp = 0, sc = 0;
    uint np = 0, nc = 0, fo = 0;
     for (uint k = 0; k < 4; k++) {
        uint2 h = min(id.sw_xy() * 2 + uint2(k % 2, k / 2), hd - 1);
        uint v = shK[h];
        int kP = int((v >> 16) & 3u) - 1, kC = int((v >> 18) & 3u) - 1;
        if (kP >= 0 && kC >= 0) { if (kP == kC) a += .25f; else d += .25f; }
        float vp = lppUnpack(v & 255u), vc = lppUnpack((v >> 8) & 255u);
        if (vp >= 0) { sp += vp; np++; }
        if (vc >= 0) { sc += vc; nc++; }
        fo |= (v >> 20) & 1u;
    }
    shQa[id.sw_xy()] = lppPack(np == 4 ? sp / 4 : -1) | (lppPack(nc == 4 ? sc / 4 : -1) << 8) | (fo << 16);
    shQb[id.sw_xy()] = uint(a * 255 + .5f) | (uint(d * 255 + .5f) << 8);
    float2 uv = (float2(id.sw_xy()) * 2 + 1) / float2(hd);
    shQc[id.sw_xy()] = lppLogC(halfP.SampleLevel(linearClamp, uv, 0).sw_xyz());
    shQd[id.sw_xy()] = lppLogC(halfC.SampleLevel(linearClamp, uv, 0).sw_xyz());
}
int lppRad() { return max(1, int(hround(15.0f * lppScale() / 2))); }

void shBlurH(uint3 id ) {   // caja horizontal de acuerdo y desacuerdo (a shF de paso)
    uint2 qd = qdims();
    if (any(id.sw_xy() >= qd)) return;
    int R = lppRad();
    float a = 0, d = 0;
    for (int dx = -R; dx <= R; dx++) {
        uint v = shQb[uint2(clamp(int(id.x) + dx, 0, int(qd.x) - 1), id.y)];
        a += float(v & 255u); d += float((v >> 8) & 255u);
    }
    a /= 255.0f * (2 * R + 1); d /= 255.0f * (2 * R + 1);
    shF[id.sw_xy()] = uint(a * 65535 + .5f) | (uint(d * 65535 + .5f) << 16);
}

void shBlurV(uint3 id ) {
    uint2 qd = qdims();
    if (any(id.sw_xy() >= qd)) return;
    int R = lppRad();
    float a = 0, d = 0;
    for (int dy = -R; dy <= R; dy++) {
        uint v = shF[uint2(id.x, clamp(int(id.y) + dy, 0, int(qd.y) - 1))];
        a += float(v & 65535u); d += float(v >> 16);
    }
    a /= 65535.0f * (2 * R + 1); d /= 65535.0f * (2 * R + 1);
    float sc = a / max(a + d, 1e-6f), ne = a + d;
    shZ[id.sw_xy()] = uint(saturate(sc) * 65535 + .5f) | (uint(saturate(ne * 16) * 65535 + .5f) << 16);   // cantidad x16
}

void shNear0(uint3 id ) {   // 1/32: hay objeto seguido (bloques de 16x16 de media resolucion)
    uint2 nd = dimsOf(shN0), hd = hdims();
    if (any(id.sw_xy() >= nd)) return;
    uint n = 0;
     for (uint y = 0; y < 16 && n <= 25; y++)
         for (uint x = 0; x < 16 && n <= 25; x++) n += (shK[min(id.sw_xy() * 16 + uint2(x, y), hd - 1)] >> 20) & 1u;
    shN0[id.sw_xy()] = n > 25 ? 1u : 0u;
}

void shNear1(uint3 id ) {
    uint2 nd = dimsOf(shN0);
    if (any(id.sw_xy() >= nd)) return;
    int R = max(1, int(LPP_NEARF * float(size.x) / 32));
    uint n = 0;
     for (int dy = -R; dy <= R && n == 0u; dy++)
         for (int dx = -R; dx <= R && n == 0u; dx++)
            if (dx * dx + dy * dy <= R * R) n |= shN0[uint2(clamp(int2(id.sw_xy()) + int2(dx, dy), int2(0, 0), int2(nd) - 1))];
    shN1[id.sw_xy()] = n;
}

void shFill(uint3 id ) {   // estados que no se saben: los vecinos sabidos de color parecido (por imagen)
    uint2 qd = qdims();
    if (any(id.sw_xy() >= qd)) return;
    uint me = shQa[id.sw_xy()];
    uint objd = 0;
    int ro = max(1, int(LPP_OBJD * lppScale() / 4));
     for (int oy = -ro; oy <= ro && objd == 0u; oy++)
         for (int ox = -ro; ox <= ro && objd == 0u; ox++)
            objd |= (shQa[uint2(clamp(int2(id.sw_xy()) + int2(ox, oy), int2(0, 0), int2(qd) - 1))] >> 16) & 1u;
    float fp = lppUnpack(me & 255u), fc = lppUnpack((me >> 8) & 255u);
    if (fp < 0 || fc < 0) {   // solo donde falta: busca alrededor
        float3 cp = lppUnLogC(shQc[id.sw_xy()]), cc = lppUnLogC(shQd[id.sw_xy()]);
        float nP = 0, dP = 0, nC = 0, dC = 0;
        for (int dy = -LPP_GF; dy <= LPP_GF; dy++)
            for (int dx = -LPP_GF; dx <= LPP_GF; dx++) {
                uint2 n = uint2(clamp(int2(id.sw_xy()) + int2(dx, dy), int2(0, 0), int2(qd) - 1));
                uint v = shQa[n];
                uint vp = v & 255u, vc = (v >> 8) & 255u;
                if (fp < 0 && vp != 255u) { float3 e = lppUnLogC(shQc[n]) - cp; float w = hexp(-dot(e, e) / (2 * LPP_GFS * LPP_GFS)); nP += w * float(vp) / 254.0f; dP += w; }
                if (fc < 0 && vc != 255u) { float3 e = lppUnLogC(shQd[n]) - cc; float w = hexp(-dot(e, e) / (2 * LPP_GFS * LPP_GFS)); nC += w * float(vc) / 254.0f; dC += w; }
            }
        if (fp < 0) fp = dP > .5f ? nP / dP : -1;
        if (fc < 0) fc = dC > .5f ? nC / dC : -1;
    }
    uint z = shZ[id.sw_xy()];
    uint2 nd = dimsOf(shN1);
    bool near = shN1[min(uint2((float2(id.sw_xy()) * 4 + 2) / 32), nd - 1)] != 0;
    bool zone = near && float(z & 65535u) / 65535.0f > LPP_ZT && float(z >> 16) / 65535.0f / 16 > LPP_MINE;
    shF[id.sw_xy()] = lppPack(fp) | (lppPack(fc) << 8) | (objd << 16) | ((zone ? 1u : 0u) << 17);
}
float lppMaskAt(float2 z, bool forC) {   // estado de sombra (0..1) de P o de C en el sitio z de la pantalla; -1 no se sabe
    uint2 hd = hdims(), qd = qdims();
    uint k = shK[uint2(clamp(int2(z * .5f), int2(0, 0), int2(hd) - 1))];
    if ((k >> 20) & 1u) return -1;
    float v = lppUnpack(forC ? (k >> 8) & 255u : k & 255u);
    if (v >= 0) return v;
    uint f = shF[uint2(clamp(int2(z * .25f), int2(0, 0), int2(qd) - 1))];
    return lppUnpack(forC ? (f >> 8) & 255u : f & 255u);
}
bool lppFolAt(float2 z) { uint2 hd = hdims(); return ((shK[uint2(clamp(int2(z * .5f), int2(0, 0), int2(hd) - 1))] >> 20) & 1u) != 0; }
float3 lppBoxAt(Texture2D<float4> T, float2 z) {
    float3 a = 0;
     for (int dy = -1; dy <= 1; dy++)
         for (int dx = -1; dx <= 1; dx++) a += T.SampleLevel(linearClamp, (z + float2(dx, dy)) / float2(size), 0).sw_xyz();
    return a / 9;
}
// decision por pixel (en composeA, despues de todo): devuelve true si pinta
bool lppApply(uint2 px, float2 x, float t, float4 gP, float4 gC, bool okP, bool okC, float2 p, float2 c, float4 &o) {
    o = 0;
    if (transfer == 0) return false;   // umbrales del tono pensados para la imagen codificada (no HDR lineal)
    uint2 qd = qdims();
    uint f = shF[uint2(clamp(int2(x * .25f), int2(0, 0), int2(qd) - 1))];
    if (((f >> 17) & 1u) == 0 || ((f >> 16) & 1u) != 0) return false;            // fuera de la zona o junto al objeto
    if (length(motionLinear(x)) <= LPP_MMIN * lppScale()) return false;           // el suelo apenas resbala: la geometria vale
    if (FON(16u) && (!lppPlane3(x) || !lppPlane3(c))) return false;                             // FG16: solo sobre el plano del suelo
    float sp = lppMaskAt(x, false), sc = lppMaskAt(x, true);
    bool kp = sp >= 0, kc = sc >= 0;
    float st = (kp && kc) ? ((sp > .5f) == (sc > .5f) ? .5f * (sp + sc) : (t < .5f ? sp : sc)) : (kp ? sp : (kc ? sc : -1));
    if (FON(13u) && kp && kc && (sp > .5f) != (sc > .5f)) return false;   // FG17 (AGREE): P y C no coinciden aqui: la luz no va quieta en pantalla
    if (st < 0 || (st > LPP_DEC && st < 1 - LPP_DEC)) return false;
    float a = lppMaskAt(p, false), b = lppMaskAt(c, true);
    bool ka = okP && a >= 0 && !lppFolAt(p), kb = okC && b >= 0 && !lppFolAt(c);
    if (!ka && !kb) return false;
    bool mA = ka && habs(st - a) < .5f, mB = kb && habs(st - b) < .5f;
    if ((mA || !ka) && (mB || !kb)) return false;                                // las muestras ya tienen la luz de aqui
    if (kp && kc && (sp > .5f) != (sc > .5f) && ka && kb && (a > .5f) == (b > .5f)) return false;   // aqui la luz va con el suelo
    uint cntS = shL[uint2(3, 0)];
    float3 logk = cntS > 100 ? float3(asint(shL[uint2(0, 0)]), asint(shL[uint2(1, 0)]), asint(shL[uint2(2, 0)])) / (LPP_ACCS * float(cntS)) : float3(-.75f, -.7f, -.55f);
    bool both = ka && kb;
    if (both) {   // la diferencia real de las dos muestras tiene que cuadrar con sus estados
        float dd = mean3(lgp(lppBoxAt(currClean, c)) - lgp(lppBoxAt(prevClean, p)));
        if (habs(dd - (b - a) * mean3(logk)) > LPP_CONS) return false;
    }
    if (mA && !mB) { o = gP; return true; }
    if (mB && !mA) { o = gC; return true; }
    float wc = both ? t : (kb ? 1.0f : 0.0f);
    float3 eP = hexp(clamp(st - a, -1, 1) * logk), eC = hexp(clamp(st - b, -1, 1) * logk);
    o = float4((1 - wc) * gP.sw_xyz() * eP + wc * gC.sw_xyz() * eC, lerp(gP.w, gC.w, wc));
    return true;
}
// FG24 (LUZ24): un cambio de luz con forma de sombra (o nada): los tres canales en el mismo sentido y en proporcion
bool luzForma(float3 v) {
    float3 av = habs(v);
    float mx = max(av.x, max(av.y, av.z));
    float L = dot(v, LUMW);
    // y con el tinte de la sombra de NTE (cielo azul: el rojo cambia mas que el azul; medido 0,4-0,5 de la luminancia en
    // 24229/23908/32254): el borde de una raya blanca (sin tinte) o amarilla no es luz
    return (max(v.x, max(v.y, v.z)) <= 0 || min(v.x, min(v.y, v.z)) >= 0) && min(av.x, min(av.y, av.z)) > .35f * mx &&
           (v.x - v.z) * (L < 0 ? -1.0f : 1.0f) >= .2f * habs(L);
}
void initBypassRec(uint2 xy) {   // OPT A4: solo las salidas tempranas necesitan el registro inicial
    rec[0][xy] = 0;
    rec[1][xy] = 0;
    rec[2][xy] = 0;
    rec[3][xy] = 2u;   // ya pintado (no tocar en los pases B)
    donR[xy] = 0u;   // OPT P2 (FG23d)
}

void composeA(uint3 id , uint lane ) {
    bool useHUD = hudDecision(lane);
    bool cut = cutDecision(lane);
    // FG17: un corte detectado aqui (despues de shClear/shEvid) invalida las sumas de esta pareja como historia de KABS
    if (cut && all(id.sw_xy() == uint2(0, 0))) shL[uint2(12, 0)] = 0u;
    if (any(id.sw_xy() >= size)) return;
    if (FON(11u) && transfer != 0) lppC[id.sw_xy()] = float4(0, 0, 0, -1);
    if (transfer != 0 && FON(19u) && FON(1u) && !(FON(29u) && FON(23u))) { col[3][id.sw_xy()] = 0u; col[5][id.sw_xy()] = 0u; }   // FG17Debug4 (SXDSUAVE): SXD pendiente de fundir en composeB
    if (FON(11u) && transfer != 0) lppD[id.sw_xy()] = 0u;
    float4 original = currColor.Load(int3(id.sw_xy(), 0));
    if (reset) { initBypassRec(id.sw_xy()); result[id.sw_xy()] = original; return; }
    if (FON(10u)) {   // CUT_ON (interruptor)
    // Nova14: corte de camara que el juego no avisa (giro de 90 grados de una imagen a otra, cambio de plano en una
    // cinematica): no hay nada que interpolar -> la imagen real (antes salia una mezcla rota de las dos)
    if (cut) { initBypassRec(id.sw_xy()); result[id.sw_xy()] = original; return; }
    }
    if (FON(6u)) {   // MENU_ON (interruptor)
    // Nova14: menu o pantalla completa encima del juego (la imagen limpia no coincide con la que se ve casi en ningun
    // punto de prueba): la imagen real. Las listas que se desplazan a saltos con filas iguales no se pueden interpolar
    // (la busqueda encaja la fila de al lado: manchas blancas, texto que falta)
    if (cleanPair && hudMatches <= 1) { initBypassRec(id.sw_xy()); result[id.sw_xy()] = original; return; }
    }
    bool hud24 = false; float hk24 = 0;   // FG24 (HUD24)
    if (useHUD) {
        float3 scene = currClean.Load(int3(id.sw_xy(), 0)).sw_xyz();
        bool hC = peak(habs(original.sw_xyz() - scene)) > .003f + .004f * peak(habs(scene)), hP = false;
        bool h24 = bidir() && (flags & 4u) == 0;
        if (!hC && h24) {   // FG24 (HUD24): el HUD esta quieto: si se ve en P tambien esta aqui (texto blanco sobre raya blanca en C)
            float3 sP = prevClean.Load(int3(id.sw_xy(), 0)).sw_xyz();
            hP = peak(habs(prevColor.Load(int3(id.sw_xy(), 0)).sw_xyz() - sP)) > .003f + .004f * peak(habs(sP));
        }
        if (hC || hP) {
            if (h24) {   // FG24: sigue por la ruta completa (el fondo de t) y composeB pone el HUD encima con su transparencia:
                // o = fondo*k + h; con el HUD quieto, k = (oC-oP).(bC-bP)/|bC-bP|^2 (k = 0 si el HUD cambia o el fondo no)
                hud24 = true;
                float3 hbP = prevClean.Load(int3(id.sw_xy(), 0)).sw_xyz(), hdb = scene - hbP, hdO = original.sw_xyz() - prevColor.Load(int3(id.sw_xy(), 0)).sw_xyz();
                float hden = dot(hdb, hdb);
                if (hden > .0025f) {
                    hk24 = saturate(dot(hdO, hdb) / hden);
                    if (peak(habs(hdO - hk24 * hdb)) > .03f + .1f * peak(habs(hdb))) hk24 = 0;
                }
            }
            else { initBypassRec(id.sw_xy()); result[id.sw_xy()] = original; return; }
        }
    }
    float t = phaseTime();
    float2 x = float2(id.sw_xy()) + .5f;
    // --- busqueda: vector de media resolucion, muestras a resolucion completa (como LS15)
    float2 f = fAt(x);
    float2 sp = x + t * f, sc = x - (1 - t) * f;
    float4 a = srcP(useHUD, sp), b = srcC(useHUD, sc);
    bool pin = all(sp >= 0) && all(sp <= float2(size)), cin = all(sc >= 0) && all(sc <= float2(size));
    float err = peak(habs(a.sw_xyz() - b.sw_xyz()));
    // OPT A5: la ventana 3x3 solo si alguna de sus dos estadisticas tiene consumidor (mismas sumas en el mismo orden)
    float wst = saturate((err - .1f) / .1f);
    bool needStill = dot(f, f) < 4, needLum = pin == cin && wst != 0;
    float still = 0, stillLum = 0;
    if (needStill || needLum) {
         for (int sy = -1; sy <= 1; sy++)
             for (int sx = -1; sx <= 1; sx++) {
                int2 q = int2(id.sw_xy()) + int2(sx, sy);
                float3 pq = loadP(useHUD, q).sw_xyz(), cq = loadC(useHUD, q).sw_xyz();
                if (needStill) still = max(still, peak(habs(pq - cq)));
                if (needLum) stillLum += dot(lerp(pq, cq, t), LUMW) / 9;
            }
    }
    float wc = t;
    if (pin != cin) wc = cin ? 1.0f : 0.0f;
    else if (needLum) {
        float alone = habs(dot(b.sw_xyz(), LUMW) - stillLum) < habs(dot(a.sw_xyz(), LUMW) - stillLum) ? 1.0f : 0.0f;
        wc = lerp(t, alone, wst);
    }
    float4 o15 = lerp(a, b, wc);
    if (needStill && still < .02f) o15 = lerp(loadP(useHUD, int2(id.sw_xy())), loadC(useHUD, int2(id.sw_xy())), t);
    if ((flags & 1u) == 0) { initBypassRec(id.sw_xy()); result[id.sw_xy()] = o15; return; }   // sin profundidad: solo la busqueda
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
    bool sCons = peak(habs(lg3(LsP) - lg3(LsC))) < SC_T || err < SCF_T;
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
        sstX = peak(habs(lg3(sstP) - lg3(sstC))) < SST_T;
    }
    if (sstX) {
        float3 lsP = sstP, lsC = sstC;
        float3 Ls = lerp(lsP, lsC, t);
        bool cX = sstX;
        bool cP = okP && peak(habs(lg3(LgP) - lg3(lpAtC(p)))) < SST_T;
        bool cC = okC && peak(habs(lg3(lpAtP(c)) - lg3(LgC))) < SST_T;
        float dP = okP ? peak(habs(lg3(Ls) - lg3(LgP))) : 0, dC = okC ? peak(habs(lg3(Ls) - lg3(LgC))) : 0;
        float dG = peak(habs(lg3(Ls) - lg3(lerp(LgP, LgC, t))));
        useS = cX && ((okC && okP && cP && cC && dG > .06f) || (okC && !okP && cC && dC > .06f) || (okP && !okC && cP && dP > .06f));
        {   // y la diferencia de luz va en el mismo sentido en los tres colores (una sombra oscurece todo; una raya amarilla
            // o roja larga que pasa por aqui no: el azul o el verde no bajan)
            float3 Lref = (okC && okP) ? lerp(LgP, LgC, t) : (okC ? LgC : LgP);
            float3 dd = lg3(Ls) - lg3(Lref);
            useS = useS && (max(dd.x, max(dd.y, dd.z)) < -SSTP_T || min(dd.x, min(dd.y, dd.z)) > SSTP_T);
    if (FON(0u)) {   // SSTQ_ON (interruptor)
            // y en proporcion de sombra: el color que menos cambia, al menos un 35 % del que mas; el azul no mas de 1.3f
            // veces el rojo (una raya amarilla que pasa: el azul casi no cambia; una blanca sobre rojo: el rojo casi no)
            float3 ad = habs(dd);
            useS = useS && min(ad.x, min(ad.y, ad.z)) > SSTQ_A * max(ad.x, max(ad.y, ad.z)) && ad.z <= SSTQ_B * ad.x;
    }
        }
    if (useS && FON(2u)) {   // OPT P4 (FG23d): veto puro. SSTS_ON (interruptor)
        // la busqueda (valida y de acuerdo consigo misma) dice otra luz: las rayas repetidas de un paso de cebra con la camara
        // girando enganan a la prueba de los tres sitios (en el mismo sitio de la pantalla una raya cae donde estaba otra),
        // pero la busqueda sigue a las rayas y ve que la luz no esta quieta
        if (bothS && peak(habs(lg3(Ls) - lg3(lerp(LsP, LsC, t)))) > SSTS_T) useS = false;
    }
        bool att = false;
    if (FON(3u) && (useS || (okC && okP && vC && vP))) {   // SSTA_ON (interruptor)
        {   // la luz del pixel va pegada al suelo: lo que habia aqui en C venia de x+M en P con la misma luz, y lo que habia
            // aqui en P va a C con la misma luz -> es textura (pintura que se repite), no una sombra quieta ni una que se mueve
            float2 ma = motionLinear(x);
            if (dot(ma, ma) > SSTA_MV * SSTA_MV) {   // OPT A3: sin movimiento att es falso
                bool aC = peak(habs(lg3(lsC) - lg3(lpAtP(x + ma)))) < SST_T;
                if (aC) {   // OPT P5 (FG23d): sin aC, att = falso sin invertir el movimiento
                    float2 qa = x - ma;
                     for (uint ia = 0; ia < SSTA_IT; ia++) qa = x - motionLinear(qa);
                    att = peak(habs(lg3(lsP) - lg3(lpAtC(qa)))) < SST_T;
                }
            }
            if (att) useS = false;
        }
    }
        // sombra que se mueve o cambia de forma (la moto gira): las fuentes del juego no estan quietas, pero en el pixel P y C
        // tienen la misma luz, la busqueda (comprobada) dice lo mismo, y el cambio respecto a las muestras del juego tiene el
        // color de una sombra (todo mas oscuro y mas azulado, o al reves al salir de ella). Una raya blanca (gris, sin tinte)
        // o amarilla (el azul no baja) no lo cumple
        if (!useS && !att && cX && okC && okP && vC && vP && peak(habs(lg3(LsP) - lg3(LsC))) < SST_T &&
            peak(habs(lg3(lerp(LsP, LsC, t)) - lg3(Ls))) < SST_T) {
            float3 dl = lg3(Ls) - lg3(lerp(LgP, LgC, t));
            bool dk = max(dl.x, max(dl.y, dl.z)) < -SSTB_A && dl.z - dl.x > SSTB_B;
            bool br = min(dl.x, min(dl.y, dl.z)) > SSTB_A && dl.x - dl.z > SSTB_B;
            useS = dk || br;
    if (FON(0u)) {   // SSTQ_ON (interruptor)
            float3 adl = habs(dl);   // y con forma de sombra (una raya amarilla: el azul casi no cambia)
            useS = useS && min(adl.x, min(adl.y, adl.z)) > SSTQ_A * max(adl.x, max(adl.y, adl.z));
    }
        }
        difS = max(dP, dC);
        if (!FON(23u)) useS = false;   // FG17Debug5 (SST.off): sin sustitucion por la luz quieta
        if (useS) { Lt = Ls; hasL = true; }
    }
    float3 nC = (gC.sw_xyz() + .03f) / (LgC + .03f), nP = (gP.sw_xyz() + .03f) / (LgP + .03f);
    float texRaw = peak(habs(nC - nP));
    float both = (okC && okP) ? 1.0f : 0.0f, oneC = (okC && !okP) ? 1.0f : 0.0f, oneP = (okP && !okC) ? 1.0f : 0.0f;
    float lt = dot(Lt, LUMW), lP = dot(LgP, LUMW), lC = dot(LgC, LUMW), den = lC - lP;
    float wl = saturate((lt - lP) / (habs(den) < 1e-4f ? 1e-4f : den));
    float lightChg = ramp(peak(habs(lg3(LgC) - lg3(LgP))), .06f, .12f);
    float wb = both * (t + (FON(22u) ? lightChg : 0.0f) * (wl - t)) + oneC;   // FG17Debug5 (WB.off): sin eleccion por la luz
    float4 gbase = lerp(gP, gC, wb);
    float3 Lb = lerp(LgP, LgC, wb);
    float3 gain = 1;   // OPT A6: la ganancia solo si la usa el relit
    if (FON(20u) && FON(21u) && (FON(24u) || useS)) gain = clamp((Lt + .03f) / (Lb + .03f), 1 / GMAX, GMAX);   // FG17Debug5 (GAIN.off; LTOPT.off: la luz optica no re-ilumina)
    float4 relit = float4(gbase.sw_xyz() * gain, gbase.w);
    if (!FON(20u)) relit = og;   // FG17Debug5 (RELIT.off): geometria pura
    // --- confianza: la zona que cubre el pixel, y la de donde salen las muestras geometricas
    float trust = trustAt(x);
    float trC = okC ? trustCAt(c) : 0.0f, trP = okP ? trustPAt(p) : 0.0f;   // OPT P3 (FG23d)
    float trS = max(trust, max((okC ? 1.0f : 0.0f) * trC * wb, (okP ? 1.0f : 0.0f) * trP * (1 - wb)));
    bool nvC = vC && !nearer(zsc, D), nvP = vP && !nearer(zsp, D);
    float sv1 = ((nvP && (nvC || !inC)) || (nvC && (nvP || !inP))) ? 1.0f : 0.0f;
    bool nada = !okC && !okP;
    float Uraw = trS * (hasL ? 1.0f : 0.0f) * (nada ? 0.0f : 1.0f);
    // lo que sale (o entra) por el borde: la otra imagen no puede tenerlo y la busqueda no se puede comprobar -> geometria
    bool cOut = any(c < 0) || any(c >= float2(size)), pOut = any(p < 0) || any(p >= float2(size));
    bool vetoU = false;   // FG21: Uraw anulado por un veto (composeB no puede devolverle peso)
    if ((okP && !okC && cOut) || (okC && !okP && pOut)) { Uraw = 0; vetoU = true; }
    // las dos muestras del juego tienen el mismo color: el punto va pegado y con la misma luz en P y en C; no hay nada que
    // re-iluminar ni que buscar (rayas pintadas que se acercan: la luz en grande engana por el cambio de tamano)
    float gm = both * (1 - ramp(peak(habs(gC.sw_xyz() - gP.sw_xyz())), GEOC_A, GEOC_B)) * (useS ? 0.0f : 1.0f);
    Uraw *= 1 - gm;
    if (useS && difS > SSTD_T) Uraw = 1;   // la luz quieta comprobada (y fuerte) manda aunque la zona parezca pegada
    if (FON(4u)) {   // GSH_ON (interruptor)
    // con una sola muestra del juego (franja junto a lo que se mueve: el fondo que aparece al lado del personaje), la luz
    // de la busqueda solo vale si el cambio tiene forma de sombra (los tres colores juntos y en proporcion parecida). Si
    // no, la busqueda esta leyendo otro material (el asfalto gris que sigue al personaje sobre una raya amarilla del fondo)
    // y re-iluminar con eso deja la raya medio borrada (mancha amarilla transparente)
    if (oneC + oneP > 0) {   // OPT A3: GSH solo veta con una sola muestra
        float3 dg = lg3(Lt) - lg3(Lb), ag = habs(dg);
        bool shp = (max(dg.x, max(dg.y, dg.z)) < 0 || min(dg.x, min(dg.y, dg.z)) > 0) &&
                   min(ag.x, min(ag.y, ag.z)) > GSH_K * max(ag.x, max(ag.y, ag.z));
        if (oneC + oneP > 0 && max(ag.x, max(ag.y, ag.z)) > .06f && !shp) { Uraw = 0; vetoU = true; }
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
         for (uint iy = 0; iy < 4; iy++) y = x - motionLinear(y);
        float2 my = motionLinear(y);
        float lm = length(mx);
        bool mov24 = lm > 3;   // el suelo resbala bajo la sombra (la moto y lo que va con la camara, no)
        // d1: lo que hay en x en C (la misma superficie que en t) y de donde venia en P (no tapado: ni mas cerca, ni otro
        // movimiento en P)
        bool v1 = habs(cCx - D) <= ZSEP * D && inside(x3) && mov24;
        if (v1) {
            float cPu = closeness(prevDepth, x3);
            float2 pm = prevMotionAt(x3);
            v1 = cPu <= cCx * (1 + 2 * ZSEP) + 1e-6f && cPu >= cCx * .5f && length(pm - mx) <= .35f * lm + 3;
        }
        // d2: lo que hay en x en P y a donde va en C (punto fijo comprobado)
        bool v2 = habs(cPx - D) <= ZSEP * D && inside(y) && mov24 && length(y + my - x) <= max(2.0f, .05f * lm);
        if (v2) {
            float cCy = closeness(currDepth, y);
            v2 = cCy >= cPx * (1 - 2 * ZSEP) - 1e-6f && cCy <= cPx * 2.0f;
        }
        float3 d1 = 0, d2 = 0, q = 0;
        // razones de la media en cruz (5 tomas, el mismo trozo de suelo en las dos imagenes): menos ruido de textura,
        // DLSS y desenfoque de movimiento; el borde de la sombra se ablanda 1 px
        const float2 o5[5] = {float2(0, 0), float2(1, 0), float2(-1, 0), float2(0, 1), float2(0, -1)};
        if (v1) {
             for (uint k5 = 0; k5 < 5; k5++) d1 += lg3(srcC(useHUD, x + o5[k5]).sw_xyz()) - lg3(srcP(useHUD, x3 + o5[k5]).sw_xyz());
            d1 *= .2f; d1 *= ramp(habs(dot(d1, LUMW)), .10f, .25f);
        }
        if (v2) {
             for (uint k5 = 0; k5 < 5; k5++) d2 += lg3(srcP(useHUD, x + o5[k5]).sw_xyz()) - lg3(srcC(useHUD, y + o5[k5]).sw_xyz());
            d2 *= .2f; d2 *= ramp(habs(dot(d2, LUMW)), .10f, .25f);
        }
        if (okP && okC) {
             for (uint k5 = 0; k5 < 5; k5++) q += lg3(srcC(useHUD, c + o5[k5]).sw_xyz()) - lg3(srcP(useHUD, p + o5[k5]).sw_xyz());
            q *= .2f; q *= ramp(habs(dot(q, LUMW)), .10f, .25f);
        }
        // con forma de sombra (los tres colores en el mismo sentido, en proporcion y con el tinte de la sombra): petalos,
        // reflejos o el borde de una raya pintada no son luz. Un cambio pequeno sin esa forma es ruido (se anula); uno
        // grande, la ruta anterior
        bool f1 = luzForma(d1), f2 = luzForma(d2), fq = luzForma(q);
        bool shp24 = (f1 || habs(dot(d1, LUMW)) < .25f) && (f2 || habs(dot(d2, LUMW)) < .25f) && (fq || habs(dot(q, LUMW)) < .25f);
        if (!f1) d1 = 0;
        if (!f2) d2 = 0;
        if (!fq) q = 0;
        bool sig = max(habs(dot(d1, LUMW)), max(habs(dot(d2, LUMW)), habs(dot(q, LUMW)))) > 0;
        float3 a24 = 0, b24 = 0;
        bool got24 = false;
        if (sig && shp24) {   // FG25 (neutral): sin cambio de luz o sin forma de sombra got24 acaba en falso: sin desempate
        // desempate por la apariencia en x (P y C en x, si son la misma superficie): no da el valor (la textura en x es
        // otra), solo elige entre candidatos exactos
        float3 lx = 0; float nx = 0;
        bool eCx = habs(cCx - D) <= ZSEP * D, ePx = habs(cPx - D) <= ZSEP * D;
        if (eCx || ePx) {   // media 3x3 (menos ruido de textura; la luz no cambia en 3 px salvo en el borde)
             for (int ey = -1; ey <= 1; ey++)
                 for (int ex = -1; ex <= 1; ex++) {
                    int2 qe = int2(id.sw_xy()) + int2(ex, ey);
                    if (eCx) { lx += lg3(loadC(useHUD, qe).sw_xyz()); nx += 1; }
                    if (ePx) { lx += lg3(loadP(useHUD, qe).sw_xyz()); nx += 1; }
                }
        }
        lx /= max(nx, 1.0f);
        float eP = dot(lx - lg3(gP.sw_xyz()), LUMW), eC = dot(lx - lg3(gC.sw_xyz()), LUMW);
        if (okP && okC) {
            float3 ca[4], cb[4]; float cs[4]; uint nc = 0;
            if (v1) { ca[nc] = d1; cb[nc] = d1 - q; cs[nc] = 0; nc++; }
            if (v2) { ca[nc] = d2 + q; cb[nc] = d2; cs[nc] = 0; nc++; }
            ca[nc] = 0; cb[nc] = -q; cs[nc] = .15f; nc++;   // x con la luz de p
            ca[nc] = q; cb[nc] = 0; cs[nc] = .15f; nc++;    // x con la luz de c
            float best = 1e9f; uint bi = 0;
             for (uint k = 0; k < 4; k++) if (k < nc) {
                float s = nx > 0 ? habs(dot(ca[k], LUMW) - eP) + habs(dot(cb[k], LUMW) - eC) + cs[k]
                                 : habs(dot(ca[k], LUMW)) + habs(dot(cb[k], LUMW)) + cs[k];
                if (s < best) { best = s; bi = k; }
            }
            a24 = ca[0]; b24 = cb[0];
             for (uint k2 = 1; k2 < 4; k2++) if (k2 == bi) { a24 = ca[k2]; b24 = cb[k2]; }
            if ((flags & 32u) == 0 && nx > 0) {   // FG25 (LUZSUAVE): mezcla ponderada (e^(-(s - mejor)/0,05)): continua
                float3 sa = 0, sb = 0; float sw = 0;
                 for (uint k3 = 0; k3 < 4; k3++) if (k3 < nc) {
                    float s3 = habs(dot(ca[k3], LUMW) - eP) + habs(dot(cb[k3], LUMW) - eC) + cs[k3];
                    float w3 = hexp(-(s3 - best) / .05f);
                    sa += w3 * ca[k3]; sb += w3 * cb[k3]; sw += w3;
                }
                a24 = sa / sw; b24 = sb / sw;
                // FG26 (A1): la mezcla en t de las dos razones, con peso continuo (masa de los candidatos 1 y 2 en la mezcla
                // y acuerdo entre ellas) en lugar de la rama dura por el ganador discreto: sin salto. a - b = q se conserva.
                // Interruptor: flags bit 9 (LUZT.off: la rama dura de FG25)
                if (v1 && v2 && (flags & 512u) == 0) {
                    float w12 = 0;
                     for (uint k4 = 0; k4 < 2; k4++) {
                        float s4 = habs(dot(ca[k4], LUMW) - eP) + habs(dot(cb[k4], LUMW) - eC) + cs[k4];
                        w12 += hexp(-(s4 - best) / .05f);
                    }
                    float wT = (w12 / sw) * (1 - ramp(habs(dot(d1 - (d2 + q), LUMW)), .15f, .25f));
                    a24 = lerp(a24, lerp(d2 + q, d1, t), wT); b24 = lerp(b24, lerp(d2, d1 - q, t), wT);
                }
            }
            // las dos razones de acuerdo: mezcla en t (sombra que se mueve un poco: medio camino)
            if (!((flags & 32u) == 0 && nx > 0 && (flags & 512u) == 0))   // FG26: con A1 activa ya esta mezclada
            if (v1 && v2 && (bi == 0 || bi == 1) && habs(dot(d1 - (d2 + q), LUMW)) < .2f) { a24 = lerp(d2 + q, d1, t); b24 = lerp(d2, d1 - q, t); }
            got24 = v1 || v2 || (nx > 0 && habs(dot(q, LUMW)) > 0);   // sin ninguna razon en x y sin cambio en los donantes: la ruta anterior
        } else if (okC && !okP) {
            float sd = v2 ? habs(dot(d2, LUMW) - eC) : 1e9f, s0 = habs(eC) + .15f;
            b24 = (v2 && (nx == 0 || sd <= s0)) ? d2 : 0; got24 = nx > 0 || (v2 && habs(dot(d2, LUMW)) < .02f);
        } else if (okP && !okC) {
            float sd = v1 ? habs(dot(d1, LUMW) - eP) : 1e9f, s0 = habs(eP) + .15f;
            a24 = (v1 && (nx == 0 || sd <= s0)) ? d1 : 0; got24 = nx > 0 || (v1 && habs(dot(d1, LUMW)) < .02f);
        }
        }
        // solo donde hay un cambio de luz cerca (si no, la ruta de siempre) y con forma de sombra (ver arriba)
        got24 = got24 && sig && shp24;
        if (got24) {
            float wq = (okP && okC) ? t : (okC ? 1.0f : 0.0f);
            float3 lP = gP.sw_xyz() * hexp(clamp(a24, -1.5f, 1.5f)), lC = gC.sw_xyz() * hexp(clamp(b24, -1.5f, 1.5f));
            float4 l24 = float4(lerp(lP, lC, wq), lerp(gP.w, gC.w, wq));
            og = l24; relit = l24; luz24 = true;
        }
    }
    bool fineSh = false;
    float fineW = 0;
    if (bidir() && FON2(15u) && okP && okC && sstX && donor != 5u && !luz24) {   // FG22b (GEOLUZ fina); FG25: no donde manda LUZ24
        float zpx = closeness(prevDepth, x), zcx = closeness(currDepth, x);
        if (habs(zpx - D) <= ZSEP * D && habs(zcx - D) <= ZSEP * D) {
        float zpd = closeness(prevDepth, p), zcd = closeness(currDepth, c);
        float3 mPx = float3(0, 0, 0), mCx = float3(0, 0, 0), mPd = float3(0, 0, 0), mCd = float3(0, 0, 0);
        float nPx = 0, nCx = 0, nPd = 0, nCd = 0;
         for (int fy = -1; fy <= 1; fy++)
             for (int fx = -1; fx <= 1; fx++) {
                float2 o = float2(fx, fy) * 2, a2 = x + o, bp = p + o, bc = c + o;
                if (habs(((fx == 0 && fy == 0) ? zpx : closeness(prevDepth, a2)) - zpx) <= ZSEP * zpx) { mPx += loadP(useHUD, int2(a2)).sw_xyz(); nPx += 1; }
                if (habs(((fx == 0 && fy == 0) ? zcx : closeness(currDepth, a2)) - zcx) <= ZSEP * zcx) { mCx += loadC(useHUD, int2(a2)).sw_xyz(); nCx += 1; }
                if (habs(((fx == 0 && fy == 0) ? zpd : closeness(prevDepth, bp)) - zpd) <= ZSEP * zpd) { mPd += loadP(useHUD, int2(bp)).sw_xyz(); nPd += 1; }
                if (habs(((fx == 0 && fy == 0) ? zcd : closeness(currDepth, bc)) - zcd) <= ZSEP * zcd) { mCd += loadC(useHUD, int2(bc)).sw_xyz(); nCd += 1; }
            }
        if (nPx > 0 && nCx > 0 && nPd > 0 && nCd > 0) {
            mPx /= nPx; mCx /= nCx; mPd /= nPd; mCd /= nCd;
            bool stX = peak(habs(lg3(mPx) - lg3(mCx))) < SST_T, stD = peak(habs(lg3(mPd) - lg3(mCd))) < SST_T;
            if (stX && stD) {
            float3 Lx = lerp(mPx, mCx, t), Ld = lerp(mPd, mCd, wb), dl = lg3(Lx) - lg3(Ld);
            // con color de sombra (como SSTB): todo mas oscuro y el azul baja menos que el rojo, o al reves al salir de ella. Las
            // rayas de un paso de cebra (blanco sobre gris: cambio sin tinte) o una raya amarilla no lo cumplen
            // solo oscurecer (sombra quieta), con peso continuo (sin motas: la regla no se enciende y apaga pixel a pixel)
            float wF = saturate((-max(dl.x, max(dl.y, dl.z)) - SSTB_A) / .1f) * saturate((dl.z - dl.x - SSTB_B) / .1f);
            if (wF > 0) {
                og = float4(lerp(og.sw_xyz(), og.sw_xyz() * clamp((Lx + .03f) / (Ld + .03f), 1 / GMAX, GMAX), wF), og.w);
                fineW = wF; Uraw *= 1 - wF; fineSh = wF > .5f; vetoU = vetoU || fineSh;
            }
            }
        }
        }
    }
    storeColor(0, id.sw_xy(), og);
    storeColor(1, id.sw_xy(), relit);
    storeColor(2, id.sw_xy(), o15);
    // FG17: identidad de la superficie: en el suelo, con las dos muestras de acuerdo y sin cambio de luz seguro, la textura y la
    // forma son las de la geometria del juego (sin reiluminar ni busqueda; la luz la pone la sombra nueva). Pesos a cero ANTES
    // del suavizado de composeB, como el prototipo; texRaw no se toca (lo usan los vecinos)
    bool geoOnly = FON(12u) && okP && okC && peak(habs(gP.sw_xyz() - gC.sw_xyz())) < GEO_A && trS < GEO_T && geoPlane(x);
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
    rec[0][id.sw_xy()] = pack2(texRaw, Uraw);
    rec[1][id.sw_xy()] = (geoOnly || luz24 || unil) ? pack2(0, 0) : pack2(both * (bothS ? 1.0f : 0.0f) * (1 - gm) * (1 - fineW), singleTerm);
    // para los pases B: donde la geometria lo explica todo (dos muestras, misma luz, y la textura se mira alli) no se
    // re-ilumina; y cuanto difieren las dos muestras del juego (una tapada sin que la profundidad lo vea)
    uint rec2w = pack2(both * (1 - lightChg) * (useS ? 0.0f : 1.0f), luz24 ? 0.0f : both * ramp(peak(habs(gC.sw_xyz() - gP.sw_xyz())), .15f, .3f));   // OPT A9
    rec[2][id.sw_xy()] = rec2w;
    // hueco de la geometria (trayectoria sin comprobar) y la busqueda comprobada en las dos imagenes: la busqueda
    bool holeS = key != 0 && (key & 1u) != 0 && donor != 2u && donor != 5u && inC && inP && vC && vP && sCons && err < .06f && trS > HOLE_TR && FON(25u);   // FG17Debug6 (HOLES)
    // FG17Debug7: holeS solo donde el hueco de la geometria NO tiene muestra de P comprobada (HOLESGEO) / no es la salida
    // por el borde que ya resuelve EXH (HOLESEXIT). Antes imponia la busqueda aunque la geometria ya tuviera la buena
    holeS = holeS && (!FON(28u) || !(exitHole && exitOk));   // FG20: solo donde EXH certifico la muestra (antes: toda salida detectada)
    holeS = holeS && (!FON(30u) || (nvC && nvP));   // FG20 (OPTID): la busqueda impuesta tiene que ser de la misma superficie
    // OPT G2: los dos vetos antes de buscar oclusores (misma conjuncion)
    if (holeS && FON(27u) && okP) {   // HOLESGEO: la muestra de P del relleno vale lejos de un objeto mas cercano (oclusor)
        bool occNear = false;
        float rr = 24.0f * float(size.x) / 2560.0f;
         for (int oi = 0; oi < 8 && !occNear; oi++) {
            float2 dir = float2(cos(oi * 0.785398f), sin(oi * 0.785398f));
             for (int oj = 1; oj <= 2 && !occNear; oj++) {
                float2 q = clamp(x + dir * rr * oj, float2(0, 0), float2(size) - 1);
                if (closeness(currDepth, q) > D * (1 + ZSEP) + 1e-6f) occNear = true;   // algo mas cercano alrededor (oclusor)
            }
        }
        if (!occNear) holeS = false;
    }
    rec[3][id.sw_xy()] = (((nada && (vC || vP)) || holeS) ? 1u : 0u) | ((vC && vP && err < SILHS_T && !luz24 && !unil) ? 4u : 0u);
    if (bidir()) {   // FG21: registro de donante para composeB (clase 4 = optica impuesta en el hueco)
        uint dcl = ((nada && (vC || vP)) || holeS) ? 4u : (nada ? 0u : donor);
        bool vetoO = (both > 0 && !bothS) || luz24 || unil;   // FG26 (UNILAT)   // FG22: dos donantes y la busqueda no vale en los dos (otra superficie)
        donR[id.sw_xy()] = dcl | (vetoU ? 8u : 0u) | (vetoO ? 16u : 0u) | 32u | (hud24 ? 64u | (uint(hk24 * 255 + .5f) << 8) : 0u) | (f32tof16(D) << 16);   // 32: registro valido
    } else donR[id.sw_xy()] = 0u;   // OPT P2 (FG23d): sin BIDIR, registro vacio (antes lo ponia el inicio)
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
            bool clr = sxC ? habs(dCx) > SXD_K * SXD_X : habs(dCx) < .5f * SXD_X;
            bool confP = false, agree = false;   // OPT A8: las pruebas de P y de la busqueda solo si clr (y confP)
            if (clr) {
                float dPx = mean3(lg3(lpAtP(x)) - lg3(lpAtC(x - mS)));   // el suelo que esta aqui en P (respecto a C)
                confP = sxC ? habs(dPx) < SXD_X : habs(dPx) > .5f * SXD_X;
                if (confP) {
                    // y la luz de la busqueda (si vale en las dos imagenes) no lleva la contraria
                    agree = true;
                    if (bothS) {
                        float3 Lsb = lerp(LsP, LsC, t);
                        float dCh = mean3(habs(lg3(Lsb) - lg3(LgC))), dPh = mean3(habs(lg3(Lsb) - lg3(LgP)));
                        agree = sxC ? dCh <= dPh : dPh <= dCh;
                    }
                }
            }
            if (clr && confP && agree && FON(29u) && FON(23u)) {   // FG20: SST.off apaga tambien esta luz quieta   // FG17Debug7 (SXDLUZ): SXD replanteado como LUZ, no como color de un extremo
                // la decision de SXD (la sombra va con la pantalla aqui) no dice si en t ya llego: en vez de copiar P o C
                // entero, la textura de la geometria (gbase) con la luz quieta de este sitio de la pantalla en P y C mezclada
                // en t; el relit pasa a mandar aqui (sin optica) y composeB lo suaviza con los vecinos (sin costuras)
                float3 Lsx = lerp(lpAtP(x), lpAtC(x), t);
                float3 gx = clamp((Lsx + .03f) / (Lb + .03f), 1 / GMAX, GMAX);
                if (!FON(21u)) gx = 1;   // FG20: GAIN.off
                storeColor(1, id.sw_xy(), FON(20u) ? float4(gbase.sw_xyz() * gx, gbase.w) : og);   // FG20: RELIT.off
                rec[0][id.sw_xy()] = pack2(texRaw, 1.0f);
                rec[1][id.sw_xy()] = pack2(0.0f, 0.0f);
                rec[2][id.sw_xy()] = pack2(0.0f, unpack2(rec2w).y);   // OPT A9: la palabra que este hilo acaba de escribir
            } else if (clr && confP && agree) {
                if (FON(19u) && transfer != 0) {   // FG17Debug4 (SXDSUAVE): la decision se guarda y se funde en composeB
                    col[3][id.sw_xy()] = packC10(gP.sw_xyz()) | (1u << 30) | (sxC ? (1u << 31) : 0u);
                    col[5][id.sw_xy()] = packC10(gC.sw_xyz());
                } else if (!hud24) { result[id.sw_xy()] = sxC ? gC : gP; rec[3][id.sw_xy()] = 2u; }
                aPaint = sxC ? gC : gP; aPainted = true;
            }
        }
    }
    }
    if (FON(11u) && !hud24) {   // LPP_ON (interruptor); FG24: no en el HUD
    {
        float4 lo;
        if (lppApply(id.sw_xy(), x, t, gP, gC, okP, okC, p, c, lo)) {   // FG16: se guarda; se decide al final (shMin)
            lo.w = saturate(lo.w);
            lppC[id.sw_xy()] = lo;
            if (aPainted) lppD[id.sw_xy()] = asuint(peak(habs(lo.sw_xyz() - aPaint.sw_xyz())));
        }
    }
    }
}
// pase B: textura comparada en 5x5 -> peso de la busqueda donde la geometria no explica lo que se ve; pesos suavizados
// 3x3 y mezcla final. Todo en memoria compartida (bloque 8x8 con 3 pixeles de margen).
// FG17Debug4 (SXDSUAVE): fundido de SXD. Donante por mayoria 9x9 entre los pixeles que SXD pinta; peso por la fraccion
// pintada alrededor (1 dentro, ~.5f en el borde, 0 en motas sueltas).
float sxdSoft(uint2 id, float3 &sc) {
    sc = 0;
    if (transfer == 0 || !FON(19u) || !FON(1u) || (FON(29u) && FON(23u))) return 0;   // OPT B6: sin SXD no hay productor
    uint s0 = col[3][id];
    if ((s0 & (1u << 30)) == 0) return 0;
    float nS = 0, nC = 0;
     for (int sy = -4; sy <= 4; sy++)
         for (int sx = -4; sx <= 4; sx++) {
            uint s = col[3][uint2(clamp(int2(id) + int2(sx, sy), int2(0, 0), int2(size) - 1))];
            if (s & (1u << 30)) { nS += 1; if (s & (1u << 31)) nC += 1; }
        }
    sc = lerp(unpackC10(s0), unpackC10(col[5][id]), smoothstep(.3f, .7f, nC / nS));
    return smoothstep(.2f, 1.0f, nS / 81.0f);
}
static uint bRec0[14 * 14], bTex[14 * 14];   // OPT B1: texRaw ya decodificado (en lugar de rec[1] del halo)
static float bA[10 * 10], bI[10 * 10], bU[10 * 10];
static uint bDon[10 * 10];   // FG21

void composeB(uint3 id , uint3 gid , uint3 lid , uint lane ) {
    bool useHUD = hudDecision(lane);
    int2 base = int2(gid.sw_xy()) * 8 - 3;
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
             for (int dy = -2; dy <= 2; dy++)
                 for (int dx = -2; dx <= 2; dx++) tex += asfloat(bTex[(p.y + dy) * 14 + p.x + dx]);
            tex *= 1.0f / 25.0f;
            sameTex = 1 - ramp(tex, .06f, .12f);
        }
        float Araw = r1.x * (1 - sameTex);
        bA[k2] = Araw;
        bI[k2] = Araw + r1.y;
        bU[k2] = u0 * (1 - g0 * sameTex);
        bDon[k2] = (bidir() && FON2(3u)) ? donR[q2] : 0u;   // FG21
    }
    GroupMemoryBarrierWithGroupSync();
    if (any(id.sw_xy() >= size)) return;
    uint fl = rec[3][id.sw_xy()];
    if (fl & 2u) return;
    float U = 0, A = 0, inner = 0;
    if (bidir() && FON2(3u)) {   // FG21 (COMPB2): solo vecinos de la misma SUPERFICIE (clase de donante y profundidad en t),
        // no del mismo escritor (eso cambiaria el nucleo de un pixel a otro: shimmering); un pixel vetado no recupera peso
        uint kc = (lid.y + 1) * 10 + lid.x + 1, d0 = bDon[kc];
        float D0 = f16tof32(d0 >> 16), su = 0, sa = 0, si = 0, sn = 0;
         for (int fy = 0; fy <= 2; fy++)
             for (int fx = 0; fx <= 2; fx++) {
                uint kk = (lid.y + fy) * 10 + lid.x + fx, dn = bDon[kk];
                if ((dn & 7u) == (d0 & 7u) && habs(f16tof32(dn >> 16) - D0) <= ZSEP * max(D0, 1e-4f) &&
                    (!FON2(11u) || (dn & 32u) != 0 || kk == kc)) {   // FG22 (VALOPT): sin registro valido no es vecino
                    su += bU[kk]; sa += bA[kk]; si += bI[kk]; sn += 1;
                }
            }
        U = su / sn; A = sa / sn; inner = si / sn;
        if ((d0 & 8u) != 0) U = min(U, bU[kc]);   // vetado: el suavizado solo puede bajar su peso
        if (FON2(11u) && (d0 & 16u) != 0) { A = min(A, bA[kc]); if ((flags & 16u) == 0) inner = min(inner, bI[kc]); }   // FG25 (C1): inner tampoco   // FG22 (VALOPT): veto optico, tampoco sube A
    } else {
         for (int ey = 0; ey <= 2; ey++)
             for (int ex = 0; ex <= 2; ex++) {
                uint kk = (lid.y + ey) * 10 + lid.x + ex;
                U += bU[kk];
                A += bA[kk];
                inner += bI[kk];
            }
        U *= 1.0f / 9.0f; A *= 1.0f / 9.0f; inner *= 1.0f / 9.0f;
    }
    float4 og = loadColor(0, id.sw_xy()), relit = loadColor(1, id.sw_xy()), o15 = loadColor(2, id.sw_xy());
    float4 innerC = lerp(relit, o15, inner);
    float4 outer = lerp(og, o15, STEX * A);
    float4 outc = lerp(outer, innerC, U);
    if (fl & 1u) outc = o15;
    float inc = unpack2(rec[2][id.sw_xy()]).y;
    // las dos muestras del juego no son lo mismo (una tapada sin que la profundidad lo vea: rueda que gira y se mueve en
    // pantalla) y la busqueda se comprueba a resolucion completa en las dos imagenes: la busqueda
    if (fl & 4u) outc = lerp(outc, o15, inc);
    // silueta quieta: las dos muestras del juego no son lo mismo (p.ej. el suelo bajo una rueda: misma profundidad, la
    // superficie gira pero la silueta no se mueve) y en este pixel P y C muestran lo mismo, distinto de lo que queda ->
    // eso quieto lo tapa tambien en t
    if (inc > 0) {
        float4 Px = loadP(useHUD, int2(id.sw_xy())), Cx = loadC(useHUD, int2(id.sw_xy()));
        float dO = min(peak(habs(outc.sw_xyz() - Px.sw_xyz())), peak(habs(outc.sw_xyz() - Cx.sw_xyz())));
        if (dO > .15f) {   // OPT B4: la ventana 3x3 solo si dO permite mezclar
            float dS = 0;
             for (int sy = -1; sy <= 1; sy++)
                 for (int sx = -1; sx <= 1; sx++) {
                    int2 q = clamp(int2(id.sw_xy()) + int2(sx, sy), int2(0, 0), int2(size) - 1);
                    dS = max(dS, peak(habs(loadP(useHUD, q).sw_xyz() - loadC(useHUD, q).sw_xyz())));
                }
            if (dS < SILH_K * dO) outc = lerp(outc, lerp(Px, Cx, phaseTime()), inc);
        }
    }
    { float3 sxc; float sxw = sxdSoft(id.sw_xy(), sxc); outc = float4(lerp(outc.sw_xyz(), sxc, sxw), outc.w); }   // FG17Debug4 (SXDSUAVE)
    if (bidir() && (flags & 4u) == 0) {   // FG24 (HUD24): el HUD de C encima del fondo de t, con su transparencia
        uint dh = donR[id.sw_xy()];
        if ((dh & 64u) != 0) {
            float hk = float((dh >> 8) & 255u) / 255.0f;
            float4 hoC = currColor.Load(int3(id.sw_xy(), 0));
            outc = float4(saturate(hoC.sw_xyz() + hk * (outc.sw_xyz() - currClean.Load(int3(id.sw_xy(), 0)).sw_xyz())), hoC.w);
        }
    }
    result[id.sw_xy()] = outc;
    if (FON(11u) && transfer != 0) {
        float4 lc = lppC[id.sw_xy()];
        if (lc.w >= 0) lppD[id.sw_xy()] = asuint(peak(habs(lc.sw_xyz() - outc.sw_xyz())));
    }
}
// FG16: la sombra nueva solo donde cambia como una sombra entera (media 5x5 del cambio respecto a la 14 >= LPP_MINCH)

void shMin(uint3 id ) {
    if (!FON(11u) || transfer == 0 || any(id.sw_xy() >= size)) return;
    float4 lc = lppC[id.sw_xy()];
    if (lc.w < 0) return;
    float s = 0;
    if (FON(15u)) { // MINCH.off: la condicion de aceptacion ya es verdadera
         for (int dy = -2; dy <= 2; dy++)
             for (int dx = -2; dx <= 2; dx++)
                s += asfloat(lppD[uint2(clamp(int2(id.sw_xy()) + int2(dx, dy), int2(0, 0), int2(size) - 1))]);
    }
    if (s / 25 >= LPP_MINCH || !FON(15u)) result[id.sw_xy()] = lc;
}

