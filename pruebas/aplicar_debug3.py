"""FG17Debug3 = FG17Debug2 + dos cambios de calidad comprobados (Bloque 3), cada uno con su interruptor:
  FRANJA   (bit 17): en la franja del borde de una sombra que se movio sobre el suelo, la luz de la busqueda (vista 21)
           sobre la textura de la geometria (vista 19): mediana 5x5 del cociente de luminancia + tono medio 5x5.
           Solo con imagen codificada (transfer != 0; usa col[1], libre en ese modo, para pasar el cambio de luz a composeB).
  FOLPLANO (bit 18): el suelo (plano de profundidad) nunca es 'lo que va con la camara' (vistas 25/26, exclusion 15/16).
Con FRANJA.off y FOLPLANO.off la salida es FG17Debug2 exacta (comprobado en CPU bit a bit).
Uso: python3 -I aplicar_debug3.py <carpeta src>"""
import sys, os
src = sys.argv[1]


def patch(fn, reps):
    p = os.path.join(src, fn); s = open(p).read()
    for a, b in reps:
        assert s.count(a) == 1, (fn, a[:70], s.count(a))
        s = s.replace(a, b)
    open(p, 'w').write(s)


FOL_OLD = """bool lppFol(float2 xf, float medM, float zb) {   // lo que va con la camara: poco movimiento y cerca
    return inside(xf) && length(motionLinear(xf)) < LPP_FR * max(medM, 1.0) && closeness(currDepth, xf) > LPP_ZF * zb;
}
"""
FOL_NEW = """bool lppFol(float2 xf, float medM, float zb) {   // lo que va con la camara: poco movimiento y cerca
    bool f = inside(xf) && length(motionLinear(xf)) < LPP_FR * max(medM, 1.0) && closeness(currDepth, xf) > LPP_ZF * zb;
    // FG17Debug3 (FOLPLANO): moverse poco cerca del punto de fuga o al girar no es ir con la camara: el suelo nunca lo es
    if (f && FON(18u)) f = !lppOnPlane(xf);
    return f;
}
"""
PLANE3_END = """bool lppPlane3(float2 xf) {   // y alrededor (+-8 px a 1920)
    float g = LPP_G3 * lppScale();
    [unroll] for (int dy = -1; dy <= 1; dy++)
        [unroll] for (int dx = -1; dx <= 1; dx++)
            if (!lppOnPlane(xf + float2(dx, dy) * g)) return false;
    return true;
}
"""
A_INIT = """    lppC[id.xy] = float4(0, 0, 0, -1);"""
A_INIT_NEW = """    lppC[id.xy] = float4(0, 0, 0, -1);
    if (transfer != 0) col[1][id.xy] = 0u;   // FG17Debug3 (FRANJA): cambio de luz sobre la superficie (libre con imagen codificada)"""
A_LC = """    float lightChg = ramp(peak(abs(lg3(LgC) - lg3(LgP))), .06, .12);"""
A_LC_NEW = """    float lightChg = ramp(peak(abs(lg3(LgC) - lg3(LgP))), .06, .12);
    // FG17Debug3 (FRANJA): la luz cambio sobre la superficie (P y C de la geometria validos) y el donante de C esta en el
    // plano del suelo (la superficie que ocupa x en el instante t; no la profundidad de C en x)
    if (transfer != 0) col[1][id.xy] = f32tof16((okP && okC) ? lightChg : 0.0) | ((okC && lppPlane3(c)) ? 0x10000u : 0u);"""
B_HOOK = """    if (fl & 1u) outc = o15;
"""
B_FUNC = """// FG17Debug3 (FRANJA): borde de una sombra que se movio sobre el suelo. La geometria (vista 19) lo deja donde estaba la
// superficie y el relit (vista 20) lo deja blando; la busqueda (vista 21) lo pone bien pero su textura puede traer motas.
// Aqui: textura de la geometria x luz de la busqueda (mediana 5x5 del cociente de luminancia en log: quita motas y grano,
// conserva el borde; tono de la sombra = media 5x5 por canal, limitado). Solo sobre el suelo (donante de C en el plano),
// con cambio de luz en la superficie (dilatado solo sobre vecinos del suelo) y diferencia con forma de sombra.
float franjaWeight(uint2 id, float4 og, out float4 ogl) {
    ogl = og;
    if (transfer == 0 || !FON(17u)) return 0;
    uint vx = col[1][id];
    if ((vx & 0x10000u) == 0) return 0;
    int RB = max(1, int(round(6.0 * float(size.x) / 2560.0)));
    float lcB = 0;
    [loop] for (int by = -RB; by <= RB; by++)
        [loop] for (int bx = -RB; bx <= RB; bx++) {
            uint v = col[1][uint2(clamp(int2(id) + int2(bx, by), int2(0, 0), int2(size) - 1))];
            if (v & 0x10000u) lcB = max(lcB, f16tof32(v & 0xffffu));
        }
    if (lcB <= 0) return 0;
    float d[25];
    float3 lrC = 0;
    [unroll] for (int my = -2; my <= 2; my++)
        [unroll] for (int mx = -2; mx <= 2; mx++) {
            uint2 q = uint2(clamp(int2(id) + int2(mx, my), int2(0, 0), int2(size) - 1));
            float3 a = max(loadColor(2, q).rgb, 0), b = max(loadColor(0, q).rgb, 0);
            d[(my + 2) * 5 + mx + 2] = log(dot(a, LUMW) + .03) - log(dot(b, LUMW) + .03);
            lrC += log(a + .03) - log(b + .03);
        }
    [loop] for (int i = 1; i < 25; i++) {
        float k = d[i]; int j = i - 1;
        [loop] while (j >= 0 && d[j] > k) { d[j + 1] = d[j]; j--; }
        d[j + 1] = k;
    }
    float lrY = d[12];
    lrC /= 25;
    float3 a3 = abs(lrC);
    bool shp = (max3(lrC) <= 0 || min3(lrC) >= 0) && min3(a3) >= .35 * max3(a3);
    if (!shp) return 0;
    float3 tint = clamp(lrC - (lrC.x + lrC.y + lrC.z) / 3, -.3, .3);
    ogl = float4(og.rgb * exp(lrY + tint), og.a);
    return lcB * ramp(abs(lrY), .03, .08);
}
"""
B_NEW = """    float4 franjaC; float franjaW = (fl & 1u) ? 0.0 : franjaWeight(id.xy, og, franjaC);   // FG17Debug3 (FRANJA)
    outc = lerp(outc, franjaC, franjaW);
    if (fl & 1u) outc = o15;
"""
for fn in ('deltanova.hlsl', 'debug_provenance.hlsl'):
    s = open(os.path.join(src, fn)).read()
    reps = [(FOL_OLD, ''), (PLANE3_END, PLANE3_END + FOL_NEW), (A_INIT, A_INIT_NEW), (A_LC, A_LC_NEW), (B_HOOK, B_NEW)]
    # la funcion de la franja va justo antes de composeB (despues de todo lo que usa)
    reps.append(("""groupshared uint bRec0[14 * 14], bRec1[14 * 14];""", B_FUNC + """groupshared uint bRec0[14 * 14], bRec1[14 * 14];"""))
    patch(fn, reps)
# vista de procedencia: clase propia para la franja
patch('debug_provenance.hlsl', [
    ("""#define DBG_SST 10u""", """#define DBG_SST 10u
#define DBG_FRANJA 11u   // FG17Debug3: textura de la geometria con la luz de la busqueda (FRANJA)"""),
    ("""    rec[3][id.xy] = debugTag(fl, debugDominant(U, A, inner, fl, inc, debugSilBlend));""",
     """    rec[3][id.xy] = debugTag(fl, franjaW > .5 && debugSilBlend < .5 ? DBG_FRANJA : debugDominant(U, A, inner, fl, inc, debugSilBlend));"""),
    ("""    if (cls == DBG_SST)       return float3(1, .06, .06);""", """    if (cls == DBG_SST)       return float3(1, .06, .06);
    if (cls == DBG_FRANJA)    return float3(.55, 1, .75);"""),
])
patch('provider.cpp', [
    ('#define LS_NAME "DeltaFG17Debug2"', '#define LS_NAME "DeltaFG17Debug3"'),
    ('"KABS", "MINCH", "LPPPLANO"};', '"KABS", "MINCH", "LPPPLANO", "FRANJA", "FOLPLANO"};   // FG17Debug3: + FRANJA (17), FOLPLANO (18)'),
])
print('Debug3 aplicado')
