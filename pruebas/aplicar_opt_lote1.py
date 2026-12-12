"""Optimizaciones exactas, lote 1 (auditoria de rendimiento de ChatGPT, DeltaFG_Optimizaciones_Bloque3.pdf), sobre FG21.
Se aplica DESPUES de aplicar_fg21.py. Cada ficha se aplica entera o no se aplica (si algun fragmento no esta en ese
shader, por ejemplo en debug_provenance.hlsl, la ficha se salta en ese archivo y se informa).
Fichas: A1 A2 A3 A5 A6 A8 A9 B1 B4 B6 B7 C1 C2 G1 G2 G3 O1 S1 S2 S3 S5.
Uso: python3 -I aplicar_opt_lote1.py <shader.hlsl>"""
import sys
path = sys.argv[1]
s = open(path).read()
hechas, saltadas = [], []


def ficha(nombre, pares):
    global s
    t = s
    for old, new in pares:
        if t.count(old) != 1:
            saltadas.append(f'{nombre} ({t.count(old)}x: {old.strip().splitlines()[0][:60]})')
            return
        t = t.replace(old, new)
    s = t
    hechas.append(nombre)


ficha('A1', [('''    if (transfer != 0) col[1][id.xy] = f32tof16((okP && okC) ? lightChg : 0.0) | ((okC && lppPlane3(c)) ? 0x10000u : 0u);''',
              '''    if (transfer != 0 && FON(17u)) col[1][id.xy] = f32tof16((okP && okC) ? lightChg : 0.0) | ((okC && lppPlane3(c)) ? 0x10000u : 0u);   // OPT A1: solo FRANJA lo lee''')])
ficha('A2', [('''    bool useS = false;
    float difS = 0;
    {
        float3 lsP = lpAtP(x), lsC = lpAtC(x);
        float3 Ls = lerp(lsP, lsC, t);
        bool cX = peak(abs(lg3(lsP) - lg3(lsC))) < SST_T;''', '''    bool useS = false;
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
        bool cX = sstX;''')])
ficha('A3', [('''            float2 ma = motionLinear(x), qa = x - ma;
            [unroll] for (uint ia = 0; ia < SSTA_IT; ia++) qa = x - motionLinear(qa);
            bool aC = peak(abs(lg3(lsC) - lg3(lpAtP(x + ma)))) < SST_T;
            bool aP = peak(abs(lg3(lsP) - lg3(lpAtC(qa)))) < SST_T;
            att = aC && aP && dot(ma, ma) > SSTA_MV * SSTA_MV;''', '''            float2 ma = motionLinear(x);
            if (dot(ma, ma) > SSTA_MV * SSTA_MV) {   // OPT A3: sin movimiento att es falso
                float2 qa = x - ma;
                [unroll] for (uint ia = 0; ia < SSTA_IT; ia++) qa = x - motionLinear(qa);
                bool aC = peak(abs(lg3(lsC) - lg3(lpAtP(x + ma)))) < SST_T;
                bool aP = peak(abs(lg3(lsP) - lg3(lpAtC(qa)))) < SST_T;
                att = aC && aP;
            }'''), ('''    {
        float3 dg = lg3(Lt) - lg3(Lb), ag = abs(dg);''', '''    if (oneC + oneP > 0) {   // OPT A3: GSH solo veta con una sola muestra
        float3 dg = lg3(Lt) - lg3(Lb), ag = abs(dg);''')])
ficha('A5', [('''    float2 f = fAt(x);
    float still = 0, stillLum = 0;
    [unroll] for (int sy = -1; sy <= 1; sy++)
        [unroll] for (int sx = -1; sx <= 1; sx++) {
            int2 q = int2(id.xy) + int2(sx, sy);
            float3 pq = loadP(useHUD, q).rgb, cq = loadC(useHUD, q).rgb;
            still = max(still, peak(abs(pq - cq)));
            stillLum += dot(lerp(pq, cq, t), LUMW) / 9;
        }
    float2 sp = x + t * f, sc = x - (1 - t) * f;
    float4 a = srcP(useHUD, sp), b = srcC(useHUD, sc);
    bool pin = all(sp >= 0) && all(sp <= float2(size)), cin = all(sc >= 0) && all(sc <= float2(size));
    float err = peak(abs(a.rgb - b.rgb));
    float wc = t;
    if (pin != cin) wc = cin ? 1.0 : 0.0;
    else {
        float alone = abs(dot(b.rgb, LUMW) - stillLum) < abs(dot(a.rgb, LUMW) - stillLum) ? 1.0 : 0.0;
        wc = lerp(t, alone, saturate((err - .1) / .1));
    }
    float4 o15 = lerp(a, b, wc);
    if (still < .02 && dot(f, f) < 4) o15 = lerp(loadP(useHUD, int2(id.xy)), loadC(useHUD, int2(id.xy)), t);''',
              '''    float2 f = fAt(x);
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
    if (needStill && still < .02) o15 = lerp(loadP(useHUD, int2(id.xy)), loadC(useHUD, int2(id.xy)), t);''')])
ficha('A6', [('''    float3 gain = clamp((Lt + .03) / (Lb + .03), 1 / GMAX, GMAX);
    if (!FON(21u) || (!FON(24u) && !useS)) gain = 1;''', '''    float3 gain = 1;   // OPT A6: la ganancia solo si la usa el relit
    if (FON(21u) && (FON(24u) || useS)) gain = clamp((Lt + .03) / (Lb + .03), 1 / GMAX, GMAX);''')])
ficha('A8', [('''            float dPx = mean3(lg3(lpAtP(x)) - lg3(lpAtC(x - mS)));   // el suelo que esta aqui en P (respecto a C)
            bool sxC = ent ? (dCx < -SXD_X) : (dCx > SXD_X);
            bool clr = sxC ? abs(dCx) > SXD_K * SXD_X : abs(dCx) < .5 * SXD_X;
            bool confP = sxC ? abs(dPx) < SXD_X : abs(dPx) > .5 * SXD_X;
            // y la luz de la busqueda (si vale en las dos imagenes) no lleva la contraria: esta al menos tan cerca de la del
            // estado elegido como de la del otro (con la camara girando alrededor de la moto la sombra no va con la pantalla)
            float3 Lsb = lerp(LsP, LsC, t);
            float dCh = mean3(abs(lg3(Lsb) - lg3(LgC))), dPh = mean3(abs(lg3(Lsb) - lg3(LgP)));
            bool agree = !bothS || (sxC ? dCh <= dPh : dPh <= dCh);''', '''            bool sxC = ent ? (dCx < -SXD_X) : (dCx > SXD_X);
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
            }''')])
ficha('A9', [('''    rec[2][id.xy] = pack2(both * (1 - lightChg) * (useS ? 0.0 : 1.0), both * ramp(peak(abs(gC.rgb - gP.rgb)), .15, .3));''',
              '''    uint rec2w = pack2(both * (1 - lightChg) * (useS ? 0.0 : 1.0), both * ramp(peak(abs(gC.rgb - gP.rgb)), .15, .3));   // OPT A9
    rec[2][id.xy] = rec2w;'''),
             ('''                rec[2][id.xy] = pack2(0.0, unpack2(rec[2][id.xy]).y);''', '''                rec[2][id.xy] = pack2(0.0, unpack2(rec2w).y);   // OPT A9: la palabra que este hilo acaba de escribir''')])
ficha('B4', [('''    if (inc > 0) {
        float4 Px = loadP(useHUD, int2(id.xy)), Cx = loadC(useHUD, int2(id.xy));
        float dS = 0;
        [unroll] for (int sy = -1; sy <= 1; sy++)
            [unroll] for (int sx = -1; sx <= 1; sx++) {
                int2 q = clamp(int2(id.xy) + int2(sx, sy), int2(0, 0), int2(size) - 1);
                dS = max(dS, peak(abs(loadP(useHUD, q).rgb - loadC(useHUD, q).rgb)));
            }
        float dO = min(peak(abs(outc.rgb - Px.rgb)), peak(abs(outc.rgb - Cx.rgb)));
        if (dS < SILH_K * dO && dO > .15) outc = lerp(outc, lerp(Px, Cx, phaseTime()), inc);
    }''', '''    if (inc > 0) {
        float4 Px = loadP(useHUD, int2(id.xy)), Cx = loadC(useHUD, int2(id.xy));
        float dO = min(peak(abs(outc.rgb - Px.rgb)), peak(abs(outc.rgb - Cx.rgb)));
        if (dO > .15) {   // OPT B4: la ventana 3x3 solo si dO permite mezclar
            float dS = 0;
            [unroll] for (int sy = -1; sy <= 1; sy++)
                [unroll] for (int sx = -1; sx <= 1; sx++) {
                    int2 q = clamp(int2(id.xy) + int2(sx, sy), int2(0, 0), int2(size) - 1);
                    dS = max(dS, peak(abs(loadP(useHUD, q).rgb - loadC(useHUD, q).rgb)));
                }
            if (dS < SILH_K * dO) outc = lerp(outc, lerp(Px, Cx, phaseTime()), inc);
        }
    }''')])
ficha('B6', [('''    if (transfer == 0 || !FON(19u)) return 0;''', '''    if (transfer == 0 || !FON(19u) || !FON(1u)) return 0;   // OPT B6: sin SXD no hay productor''')])
ficha('B1B7', [('''groupshared uint bRec0[14 * 14], bRec1[14 * 14];''', '''groupshared uint bRec0[14 * 14], bTex[14 * 14];   // OPT B1: texRaw ya decodificado (en lugar de rec[1] del halo)'''),
               ('''        bRec0[k] = rec[0][q];
        bRec1[k] = rec[1][q];''', '''        uint r0 = rec[0][q];
        bRec0[k] = r0;
        bTex[k] = asuint(f16tof32(r0));'''),
               ('''        float tex = 0;
        [unroll] for (int dy = -2; dy <= 2; dy++)
            [unroll] for (int dx = -2; dx <= 2; dx++) tex += unpack2(bRec0[(p.y + dy) * 14 + p.x + dx]).x;
        tex *= 1.0 / 25.0;
        float sameTex = 1 - ramp(tex, .06, .12);
        float2 r1 = unpack2(bRec1[p.y * 14 + p.x]);
        float Araw = r1.x * (1 - sameTex);
        bA[k2] = Araw;
        bI[k2] = Araw + r1.y;
        uint2 q2 = uint2(clamp(base + p, int2(0, 0), int2(size) - 1));
        bU[k2] = unpack2(bRec0[p.y * 14 + p.x]).y * (1 - unpack2(rec[2][q2]).x * sameTex);''',
                '''        uint2 q2 = uint2(clamp(base + p, int2(0, 0), int2(size) - 1));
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
        bU[k2] = u0 * (1 - g0 * sameTex);''')])
ficha('C1', [('''void evidence(float2 x, float t, out float un, out float at) {
    float2 f = fAt(x);''', '''void evidence(float2 x, float t, out float un, out float at, out float2 f) {   // OPT C1: devuelve tambien fAt(x)
    f = fAt(x);'''), ('''            evidence(x, t, un, at);''', '''            float2 fx;
            evidence(x, t, un, at, fx);'''), ('''            fs += fAt(x);''', '''            fs += fx;'''),
             ('''    uint q16 = uint(saturate(asfloat(trT[id.xy])) * 65535 + .5);
''', '''    uint q16 = uint(saturate(asfloat(trT[id.xy])) * 65535 + .5);
    if (q16 == 0u) return;   // OPT C1: max con cero no cambia nada
''')])
ficha('C2', [('''            if (length(n.zw - v) < tol) { su += n.x; sa += n.y; }''', '''            if (n.x == 0 && n.y == 0) continue;   // OPT C2: sin pruebas no suma
            if (length(n.zw - v) < tol) { su += n.x; sa += n.y; }''')])
ficha('G1', [('''    [unroll] for (uint it = 0; it < 2; it++) {   // re-anclar: el movimiento del juego en el propio sitio de C''',
              '''    if (got)   // OPT G1: sin escritor directo el re-anclaje no cambia nada (same exige got)
    [unroll] for (uint it = 0; it < 2; it++) {   // re-anclar: el movimiento del juego en el propio sitio de C''')])
ficha('G2', [('''    if (holeS && FON(27u) && okP) {''', '''    holeS = holeS && (!FON(28u) || !(exitHole && exitOk));   // FG20: solo donde EXH certifico la muestra (antes: toda salida detectada)
    holeS = holeS && (!FON(30u) || (nvC && nvP));   // FG20 (OPTID): la busqueda impuesta tiene que ser de la misma superficie
    // OPT G2: los dos vetos antes de buscar oclusores (misma conjuncion)
    if (holeS && FON(27u) && okP) {'''),
             ('''    holeS = holeS && (!FON(28u) || !(exitHole && exitOk));   // FG20: solo donde EXH certifico la muestra (antes: toda salida detectada)
    holeS = holeS && (!FON(30u) || (nvC && nvP));   // FG20 (OPTID): la busqueda impuesta tiene que ser de la misma superficie
    rec[3]''', '''    rec[3]''')])
ficha('G3', [('''    uint bestK = 0, bestV = 0, bestA = 0;
    [unroll] for (int j = 0; j < 4; j++) {
        uint2 c = min(id.xy * 2 + uint2(j & 1, j >> 1), dc - 1);
        uint k = lvZ[level - 1][c];
        if (k != 0 && (bestK == 0 || k < bestK)) { bestK = k; bestV = lvV[level - 1][c]; bestA = lvA[level - 1][c]; }
    }''', '''    uint bestK = 0, bestV = 0, bestA = 0;
    uint2 bestC = uint2(0, 0);
    [unroll] for (int j = 0; j < 4; j++) {
        uint2 c = min(id.xy * 2 + uint2(j & 1, j >> 1), dc - 1);
        uint k = lvZ[level - 1][c];
        if (k != 0 && (bestK == 0 || k < bestK)) { bestK = k; bestC = c; }
    }
    if (bestK != 0) { bestV = lvV[level - 1][bestC]; bestA = lvA[level - 1][bestC]; }   // OPT G3: solo el ganador''')])
ficha('O1', [('''        float3 p = halfP.SampleLevel(linearClamp, pu, 0).rgb;
        float3 c = halfC.SampleLevel(linearClamp, cu, 0).rgb;
        float err = (pin && cin) ? peak(abs(p - c)) : .5;''', '''        float err = .5;
        if (pin && cin) {   // OPT O1: fuera de dominio el error es .5 sin muestrear
            float3 p = halfP.SampleLevel(linearClamp, pu, 0).rgb;
            float3 c = halfC.SampleLevel(linearClamp, cu, 0).rgb;
            err = peak(abs(p - c));
        }''')])
ficha('S1S2S3S5', [('''        float2 xf = float2(id.xy) * 2 + 1;   // centro en la pantalla completa
        float2 m = motionLinear(xf);
        bool fol = lppFol(xf, medM, zb);
        float3 hc = halfC.Load(int3(id.xy, 0)).rgb, hp = halfP.Load(int3(id.xy, 0)).rgb;''', '''        float2 xf = float2(id.xy) * 2 + 1;   // centro en la pantalla completa
        bool fol = lppFol(xf, medM, zb);
        if (fol) shK[id.xy] = 0x0010ffffu;   // OPT S1: con fol el resultado ya se sabe (sin estados, sin sumas, marca fol)
        else {
        float2 m = motionLinear(xf);
        float3 hc = halfC.Load(int3(id.xy, 0)).rgb, hp = halfP.Load(int3(id.xy, 0)).rgb;'''),
                   ('''        float3 rC = lgp(hc) - lgp(halfP.SampleLevel(linearClamp, s / hsz, 0).rgb);''',
                    '''        float3 rC = float3(0, 0, 0);   // OPT S5: con vC falso no se usa (lppK y lppKabs dan -1)
        if (vC) rC = lgp(hc) - lgp(halfP.SampleLevel(linearClamp, s / hsz, 0).rgb);'''),
                   ('''        float3 rP = lgp(hp) - lgp(halfC.SampleLevel(linearClamp, q / hsz, 0).rgb);''',
                    '''        float3 rP = float3(0, 0, 0);   // OPT S5
        if (vP) rP = lgp(hp) - lgp(halfC.SampleLevel(linearClamp, q / hsz, 0).rgb);'''),
                   ('''        int kP = FON(14u) ? lppKabs(rP, vP, Lk) : lppK(rP, vP), kC = FON(14u) ? lppKabs(rC, vC, Lk) : lppK(rC, vC);''',
                    '''        int kP = FON(14u) ? lppKabs(rP, vP, Lk) : k0P, kC = FON(14u) ? lppKabs(rC, vC, Lk) : k0C;   // OPT S3: k0 ya es lppK'''),
                   ('''        float3 bp = box3(halfP, int2(id.xy)), bc = box3(halfC, int2(id.xy));
        bool nP = !fol && lppNeutral(bp) && lppNeutral(lpP.Load(int3(id.xy, 0)).rgb);
        bool nC = !fol && lppNeutral(bc) && lppNeutral(lpC.Load(int3(id.xy, 0)).rgb);
        if (sP < 0 && nP) sP = lppChr(bp) > LPP_TS ? 1.0 : (lppChr(bp) < LPP_TL ? 0.0 : -1.0);
        if (sC < 0 && nC) sC = lppChr(bc) > LPP_TS ? 1.0 : (lppChr(bc) < LPP_TL ? 0.0 : -1.0);
        if (fol) { sP = -1; sC = -1; }
        shK[id.xy] = lppPack(sP) | (lppPack(sC) << 8) | (uint(kP + 1) << 16) | (uint(kC + 1) << 18) | ((fol ? 1u : 0u) << 20);
    }
    InterlockedAdd(lppSum[0], acc.x);
    InterlockedAdd(lppSum[1], acc.y);
    InterlockedAdd(lppSum[2], acc.z);
    InterlockedAdd(lppSum[3], cnt);''', '''        if (sP < 0) {   // OPT S2: el tono solo si falta el estado (fol ya es falso aqui)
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
    if (cnt != 0) {   // OPT S3: sumar ceros no cambia los acumuladores
        InterlockedAdd(lppSum[0], acc.x);
        InterlockedAdd(lppSum[1], acc.y);
        InterlockedAdd(lppSum[2], acc.z);
        InterlockedAdd(lppSum[3], cnt);
    }''')])
open(path, 'w').write(s)
print(path, 'aplicadas:', ' '.join(hechas), '| saltadas:', '; '.join(saltadas) if saltadas else 'ninguna')
