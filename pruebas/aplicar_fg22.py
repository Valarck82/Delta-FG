"""FG22 sobre FG21b + lote 2 (auditorias de ChatGPT de FG21 y FG21b, contrastadas en el banco). Todo bajo bidir() y
un interruptor del banco 2 (nombres 41..45): con BIDIR.off sigue siendo FG20; con los cinco apagados, FG21b + lote 2.
  9 IDHUECO  (Q1) PHUECO no veta a P si P es claramente mas cercano que los escritores de C del hueco
 10 IDC      (Q2) C fuera de [D/PERSPMAX, ...] ya no entra por el OR; P de got necesita identidad en P; el relleno
             generico necesita identidad en P y no recupera lo que EXH veto por identidad (F)
 11 VALOPT   (Q4) registro de donante con bit de validez (los vecinos sin registro valido no cuentan en COMPB2) y veto
             optico (dos donantes y la busqueda no vale en los dos): el suavizado no le sube A
 12 BORDEID  (Q5) en las discontinuidades, el bilineal del donante solo con los taps de su superficie
 13 COVP     (Q7) la cobertura en P compara profundidades de P (mismo instante), no la razon C/P
Ademas (sin interruptor, no cambian la imagen): donR = 0 siempre al empezar composeA (la captura lo lee tambien con
BIDIR.off) y transportP no actua si la rejilla pasa de 2^23 celdas (indice de 23 bits del propietario de P).
Uso: python3 -I aplicar_fg22.py <shader.hlsl>"""
import sys
path = sys.argv[1]
s = open(path).read()


def rep(old, new, count=1):
    global s
    n = s.count(old)
    if n != count:
        sys.exit(f'{path}: {n} apariciones (se esperaban {count}) de:\n{old}')
    s = s.replace(old, new)


rep('''    if (bidir()) donR[id.xy] = 0u;   // FG21: los pixeles que salen antes (HUD, reset...) no dejan el registro de la pareja anterior''',
    '''    donR[id.xy] = 0u;   // FG22: siempre (bypass sin registro valido; la captura lo lee tambien con BIDIR.off)''')
rep('''void transportP(int2 q, uint2 R) {
    float kr = kRatio();
    if (kr <= 0) return;''', '''void transportP(int2 q, uint2 R) {
    float kr = kRatio();
    if (kr <= 0 || R.x * R.y > 8388608u) return;   // FG22: el indice del propietario de P tiene 23 bits''')
# ---- Q1 IDHUECO
rep('''                    bool g = za > 0 && zb > 0 && abs(za - zb) <= ZSEP * max(za, zb);''',
    '''                    bool g = za > 0 && zb > 0 && abs(za - zb) <= ZSEP * max(za, zb);
                    if (FON2(9u) && DPd > max(za, zb) * (1 + 2 * ZSEP) + 1e-6) g = false;   // FG22 (IDHUECO): P delante''')
# ---- Q2 IDC
rep('''    okC = key != 0 && cin && (gotOk || sC <= D * (1 + ZSEP) + 1e-6);''',
    '''    bool idc = bidir() && FON2(10u);   // FG22 (IDC): la alternativa del OR tambien con el limite del modelo de la clave
    okC = key != 0 && cin && (gotOk || (sC <= D * (1 + ZSEP) + 1e-6 && (!idc || sC >= D / PERSPMAX - 1e-6)));''')
rep('''        okP = pin && kp != 0 && Dp <= D * (1 + ZSEP) + 1e-6;''',
    '''        okP = pin && kp != 0 && Dp <= D * (1 + ZSEP) + 1e-6 && (!idc || (sP >= D / PERSPMAX - 1e-6 && sP <= D * PERSPMAX + 1e-6));''')
rep('''    bool pWin = false, ocUsed = false;''', '''    bool pWin = false, ocUsed = false, exVeto = false;   // FG22: EXH veto por identidad (no se reabre)''')
rep('''            if (ex0 && ok1 && pine && mvok && exhId) {''', '''            exVeto = ex0 && ok1 && pine && mvok && !exhId;
            if (ex0 && ok1 && pine && mvok && exhId) {''')
rep('''        bool pin2 = all(p2 >= 0) && all(p2 <= float2(size));
        if (pin2 && conv) {''', '''        bool pin2 = all(p2 >= 0) && all(p2 <= float2(size));
        if (idc && (exVeto || !(closeness(prevDepth, p2) >= D / PERSPMAX - 1e-6 && closeness(prevDepth, p2) <= D * PERSPMAX + 1e-6)))
            conv = false;   // FG22 (IDC): converger no prueba identidad; lo que EXH veto no vuelve por aqui
        if (pin2 && conv) {''')
# ---- Q4 VALOPT
rep('''        donR[id.xy] = dcl | (vetoU ? 8u : 0u) | (f32tof16(D) << 16);''',
    '''        bool vetoO = both > 0 && !bothS;   // FG22: dos donantes y la busqueda no vale en los dos (otra superficie)
        donR[id.xy] = dcl | (vetoU ? 8u : 0u) | (vetoO ? 16u : 0u) | 32u | (f32tof16(D) << 16);   // 32: registro valido''')
rep('''                if ((dn & 7u) == (d0 & 7u) && abs(f16tof32(dn >> 16) - D0) <= ZSEP * max(D0, 1e-4)) {''',
    '''                if ((dn & 7u) == (d0 & 7u) && abs(f16tof32(dn >> 16) - D0) <= ZSEP * max(D0, 1e-4) &&
                    (!FON2(11u) || (dn & 32u) != 0 || kk == kc)) {   // FG22 (VALOPT): sin registro valido no es vecino''')
rep('''        if ((d0 & 8u) != 0) U = min(U, bU[kc]);   // vetado: el suavizado solo puede bajar su peso''',
    '''        if ((d0 & 8u) != 0) U = min(U, bU[kc]);   // vetado: el suavizado solo puede bajar su peso
        if (FON2(11u) && (d0 & 16u) != 0) A = min(A, bA[kc]);   // FG22 (VALOPT): veto optico, tampoco sube A''')
# ---- Q5 BORDEID
rep('''void geoResolve(''',
    '''// FG22 (BORDEID): en una discontinuidad, el bilineal del donante solo con los taps de su superficie (cercania de su
// punto) y pesos renormalizados; en el interior (los cuatro taps de la misma superficie) el bilineal de siempre
float4 srcId(bool useHUD, bool isC, float2 s) {
    float z0 = isC ? closeness(currDepth, s) : closeness(prevDepth, s);
    float2 u = s - .5;
    int2 i0 = int2(floor(u));
    float2 f = u - float2(i0);
    float4 acc = float4(0, 0, 0, 0);
    float W = 0;
    bool all4 = true;
    [unroll] for (uint j = 0; j < 4; j++) {
        int2 o = int2(j & 1, j >> 1);
        int2 tp = clamp(i0 + o, int2(0, 0), int2(size) - 1);
        float zt = isC ? closeness(currDepth, float2(tp) + .5) : closeness(prevDepth, float2(tp) + .5);
        float w = (o.x != 0 ? f.x : 1 - f.x) * (o.y != 0 ? f.y : 1 - f.y);
        if (abs(zt - z0) <= ZSEP * max(z0, 1e-7)) { acc += w * (isC ? loadC(useHUD, tp) : loadP(useHUD, tp)); W += w; }
        else all4 = false;
    }
    if (all4 || !(W > 0)) return isC ? srcC(useHUD, s) : srcP(useHUD, s);
    return acc / W;
}
void geoResolve(''')
rep('''    } else {
        gC = srcC(useHUD, c);
        gP = srcP(useHUD, p);
    }''', '''    } else if (bidir() && FON2(12u)) {   // FG22 (BORDEID)
        gC = okC ? srcId(useHUD, true, c) : srcC(useHUD, c);
        gP = okP ? srcId(useHUD, false, p) : srcP(useHUD, p);
    } else {
        gC = srcC(useHUD, c);
        gP = srcP(useHUD, p);
    }''')
# ---- Q7 COVP: cobertura con la cercania de P en el punto de P del escritor (si es de su trayectoria)
rep('''        uint64_t mc = (uint64_t(asuint(best)) << 32) | uint64_t(id.y * R.x + id.x);
        [unroll] for (int j2 = 0; j2 < 4; j2++) {''', '''        uint64_t mc = (uint64_t(asuint(best)) << 32) | uint64_t(id.y * R.x + id.x);
        if (FON2(13u)) {   // FG22 (COVP): la cercania que P ve en el punto de P del escritor, si es de su superficie (banda de identidad)
            float cPw = closeness(prevDepth, sC + v);
            mc = (cPw >= best / BD_IDR && cPw <= best * BD_IDR) ? ((uint64_t(asuint(cPw)) << 32) | uint64_t(id.y * R.x + id.x)) : 0;
        }
        [unroll] for (int j2 = 0; j2 < 4; j2++) {''')
rep('''        if (cPq >= cO / BD_IDR && cPq <= cO * BD_IDR) return;   // representado por C''',
    '''        if (FON2(13u) ? abs(cPq - cO) <= ZSEP * cPq : (cPq >= cO / BD_IDR && cPq <= cO * BD_IDR)) return;   // representado por C''')
rep('''            if (!(cn >= cOn / BD_IDR && cn <= cOn * BD_IDR)) continue;''',
    '''            if (FON2(13u) ? !(abs(cn - cOn) <= ZSEP * cn) : !(cn >= cOn / BD_IDR && cn <= cOn * BD_IDR)) continue;''')
rep('''            rsum += cOn / max(cn, 1e-7);''', '''            rsum += (FON2(13u) ? br : cOn) / max(cn, 1e-7);   // razon C/P (con COVP, cOn ya es de P)''')
# ---- FG22b GEOLUZ (bit 15): geoOnly ("la luz la pone la sombra nueva", es decir LPP) no anula una luz quieta comprobada.
# Con LPP apagado nadie volvia a poner la sombra: suelo que pasa de iluminado a la sombra quieta de la moto -> parpadeo.
rep('''    if (geoOnly) Uraw = 0;''', '''    if (bidir() && FON2(15u)) geoOnly = geoOnly && !useS;   // FG22b (GEOLUZ): la sombra quieta comprobada se reilumina
    if (geoOnly) Uraw = 0;''')
# ---- FG22b OCUPA (bit 14): si P y C muestran en x el mismo objeto cercano (misma profundidad en los dos instantes) y la
# geometria dio un hueco, nada, P directo o algo claramente mas lejano, en t ese objeto tambien ocupa x. Rueda que gira: la
# silueta no se mueve pero sus vectores (rotacion) abren huecos dentro de la propia rueda y el relleno trae el suelo
# (transparencia de la parte delantera de la moto vista de lado). Solo donde la geometria es debil.
rep('''    float tn = t >= .5 ? 1.0 : 0.0;
    float wC = (okC && okP) ? t : (okC ? 1.0 : (okP ? 0.0 : tn));''', '''    if (bidir() && FON2(14u)) {   // FG22b (OCUPA)
        float zPx = closeness(prevDepth, x), zCx = closeness(currDepth, x), zm = min(zPx, zCx);
        bool same = zm > 1e-6 && abs(zPx - zCx) <= ZSEP * max(zPx, zCx) &&
                    peak(abs(loadP(useHUD, int2(x)).rgb - loadC(useHUD, int2(x)).rgb)) < .2;   // y del mismo color (contacto rueda/suelo: misma profundidad, otro material)
        bool weak = (!got || !(okC || okP)) && !pWin;   // P directo ya esta validado (media luna de 23357)
        bool behind = key != 0 && D * (1 + 2 * ZSEP) < zm;   // un donante claramente detras (sin clave: salida, no)
        if (same && weak && behind && !exitHole) { c = x; p = x; okC = true; okP = true; D = lerp(zPx, zCx, t); donor = 5u; }   // salidas: EXH
    }
    float tn = t >= .5 ? 1.0 : 0.0;
    float wC = (okC && okP) ? t : (okC ? 1.0 : (okP ? 0.0 : tn));''')
rep('''    bool holeS = key != 0 && (key & 1u) != 0 && donor != 2u && inC && inP''',
    '''    bool holeS = key != 0 && (key & 1u) != 0 && donor != 2u && donor != 5u && inC && inP''')
# ---- FG22b GEOLUZ fina: la luz quieta a resolucion completa (medias locales de la misma superficie) donde lp (grande y
# difuminada) no ve la sombra fina (franja bajo el neumatico, radios): la geometria se reilumina con la razon fina y no se
# mezcla la luz gruesa ni la busqueda (que trae el suelo iluminado).
rep('''    storeColor(0, id.xy, og);''', '''    bool fineSh = false;
    float fineW = 0;
    bool supX = abs(closeness(prevDepth, x) - D) <= ZSEP * D && abs(closeness(currDepth, x) - D) <= ZSEP * D;   // en x, P y C muestran la superficie del donante
    if (bidir() && FON2(15u) && okP && okC && sstX && donor != 5u && supX) {   // FG22b (GEOLUZ fina)
        float zcx = closeness(currDepth, x), zpx = closeness(prevDepth, x), zpd = closeness(prevDepth, p), zcd = closeness(currDepth, c);
        float3 mPx = float3(0, 0, 0), mCx = float3(0, 0, 0), mPd = float3(0, 0, 0), mCd = float3(0, 0, 0);
        float nPx = 0, nCx = 0, nPd = 0, nCd = 0;
        [unroll] for (int fy = -1; fy <= 1; fy++)
            [unroll] for (int fx = -1; fx <= 1; fx++) {
                float2 o = float2(fx, fy) * 2, a2 = x + o, bp = p + o, bc = c + o;
                if (abs(closeness(prevDepth, a2) - zpx) <= ZSEP * zpx) { mPx += loadP(useHUD, int2(a2)).rgb; nPx += 1; }
                if (abs(closeness(currDepth, a2) - zcx) <= ZSEP * zcx) { mCx += loadC(useHUD, int2(a2)).rgb; nCx += 1; }
                if (abs(closeness(prevDepth, bp) - zpd) <= ZSEP * zpd) { mPd += loadP(useHUD, int2(bp)).rgb; nPd += 1; }
                if (abs(closeness(currDepth, bc) - zcd) <= ZSEP * zcd) { mCd += loadC(useHUD, int2(bc)).rgb; nCd += 1; }
            }
        if (nPx > 0 && nCx > 0 && nPd > 0 && nCd > 0) {
            mPx /= nPx; mCx /= nCx; mPd /= nPd; mCd /= nCd;
            float3 Lx = lerp(mPx, mCx, t), Ld = lerp(mPd, mCd, wb), dl = lg3(Lx) - lg3(Ld);
            bool stX = peak(abs(lg3(mPx) - lg3(mCx))) < SST_T, stD = peak(abs(lg3(mPd) - lg3(mCd))) < SST_T;
            // con color de sombra (como SSTB): todo mas oscuro y el azul baja menos que el rojo, o al reves al salir de ella. Las
            // rayas de un paso de cebra (blanco sobre gris: cambio sin tinte) o una raya amarilla no lo cumplen
            // solo oscurecer (sombra quieta), con peso continuo (sin motas: la regla no se enciende y apaga pixel a pixel)
            float wF = saturate((-max(dl.r, max(dl.g, dl.b)) - SSTB_A) / .1) * saturate((dl.b - dl.r - SSTB_B) / .1);
            if (stX && stD && wF > 0) {
                og = float4(lerp(og.rgb, og.rgb * clamp((Lx + .03) / (Ld + .03), 1 / GMAX, GMAX), wF), og.a);
                fineW = wF; Uraw *= 1 - wF; fineSh = wF > .5; vetoU = vetoU || fineSh;
            }
        }
    }
    storeColor(0, id.xy, og);''')
rep('''pack2(both * (bothS ? 1.0 : 0.0) * (1 - gm), singleTerm);''', '''pack2(both * (bothS ? 1.0 : 0.0) * (1 - gm) * (1 - fineW), singleTerm);''')
open(path, 'w').write(s)
print(path, 'FG22 aplicado')
