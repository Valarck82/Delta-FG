"""FG21 (transporte bidireccional, DISENO_FG21_transporte_bidireccional.md) sobre los shaders de FG20.
Se aplica igual a deltanova.hlsl y debug_provenance.hlsl. Todo lo nuevo va bajo bidir() (banco 2, bit 0 = BIDIR) y bajo
#if FG21_I64 (SM 6.6: atomicos de 64 bits); con BIDIR apagado (o el camino 6.0) el codigo de FG20 se ejecuta tal cual.
Uso: python3 -I aplicar_fg21.py <shader.hlsl> (modifica el archivo en su sitio)"""
import sys
path = sys.argv[1]
s = open(path).read()


def rep(old, new, count=1):
    global s
    n = s.count(old)
    if n != count:
        sys.exit(f'{path}: se esperaban {count} apariciones y hay {n}:\n{old}')
    s = s.replace(old, new)


# ---------------------------------------------------------------- recursos nuevos (space2) y segundo banco
rep('''RWTexture2D<uint>  lppD     : register(u102, space1);  // cuanto cambia el candidato respecto a la 14 (asuint)
''', '''RWTexture2D<uint>  lppD     : register(u102, space1);  // cuanto cambia el candidato respecto a la 14 (asuint)
// FG21 (BIDIR): transporte de P hacia t con propietario unico (SM 6.6: atomicos de 64 bits). Camino 6.0: FG21_I64 = 0.
#ifndef FG21_I64
#define FG21_I64 1
#endif
#if FG21_I64
RWStructuredBuffer<uint64_t> ownC : register(u0, space2);   // propietario de la capa C en t: clave en t | indice de origen
RWStructuredBuffer<uint64_t> ownP : register(u1, space2);   // propietario de la capa P en t: clave en t | clase | indice
RWStructuredBuffer<uint64_t> covP : register(u2, space2);   // cobertura en P: escritor de C (cercania en C | indice)
#endif
RWTexture2D<uint>  donR     : register(u3, space2);   // registro de donante por pixel: clase (0-2), veto (3), D f16 (16-31)
''')
rep('''bool FON(uint b) { return ((featOff >> b) & 1u) == 0; }   // FG17Debug2: funcion encendida
''', '''bool FON(uint b) { return ((featOff >> b) & 1u) == 0; }   // FG17Debug2: funcion encendida
// FG21: segundo banco de 16 interruptores en options bits 16..31 (0 = encendido; capturas antiguas = todo encendido)
// 0 BIDIR, 1 PROPC, 2 OKMV2, 3 COMPB2, 4 PDELANTE, 5 PBORDE, 6 PCAJA, 7 PHUECO, 8 PACEL
bool FON2(uint b) { return ((options >> (16u + b)) & 1u) == 0; }
bool bidir() { return FG21_I64 != 0 && FON2(0u) && (flags & 1u) != 0; }
// dt(P->C) / dt(P-1->P) en options bits 0..7 (codigo/64); 0 = intervalos no validos (reset, tiron, historia): sin transporte
float kRatio() { return float(options & 255u) / 64.0; }
''')

# ---------------------------------------------------------------- D: cPp de sourceT con identidad comprobada
rep('''    float t = phaseTime();
    float cPp = closeness(prevDepth, sC + v);
    al = alphaOf(t, best, cPp, asfloat(selB[uint2(r)]));
    key = keyAtT(best, cPp, t);''', '''    float t = phaseTime();
    float cPp = closeness(prevDepth, sC + v);
    // FG21 (CPPID): la profundidad leida en P solo vale si es de la misma superficie (algo mas cercano en P, como la
    // furgoneta delante del fondo, daba una razon falsa); si no se comprueba, sin cambio de perspectiva
    // probado con la cota 1.5 y con PERSPMAX: rompe bordes de objetos cercanos que se acercan (poste de 6003); pendiente
#if CPPID_ON
    if (bidir() && !(cPp >= best / PERSPMAX && cPp <= best * PERSPMAX)) cPp = best;   // fuera del modelo de la clave
#endif
    al = alphaOf(t, best, cPp, asfloat(selB[uint2(r)]));
    key = keyAtT(best, cPp, t);''')
rep('''#define SELW 15        // decision de perspectiva por zonas: caja de 31 celdas
''', '''#define SELW 15        // decision de perspectiva por zonas: caja de 31 celdas
#ifndef CPPID_ON
#define CPPID_ON 0     // FG21 (D, cPp de sourceT por identidad): desactivado, ver sourceT
#endif
#define BD_IDR 1.5     // FG21: misma superficie entre P y C si la razon de cercanias esta en [1/1.5, 1.5]
#define BD_SUP 0.10    // FG21: apoyo de la velocidad de P: vecinos de la misma superficie con |m_n - m| < 1 + 10 % |m|
''')

# ---------------------------------------------------------------- splatZ: propietario de C y cobertura en P
rep('''    sourceT(int2(id.xy), R, v, key, tp, al);
    int2 b = int2(floor(tp));
    [unroll] for (int j = 0; j < 4; j++) {
        int2 q = b + int2(j & 1, j >> 1);
        if (all(q >= 0) && all(q < int2(R))) InterlockedMax(lvZ[0][uint2(q)], key);
    }
}''', '''    sourceT(int2(id.xy), R, v, key, tp, al);
    int2 b = int2(floor(tp));
#if FG21_I64
    bool bd = bidir();
    uint64_t me = (uint64_t(key) << 32) | uint64_t(id.y * R.x + id.x);
#endif
    [unroll] for (int j = 0; j < 4; j++) {
        int2 q = b + int2(j & 1, j >> 1);
        if (all(q >= 0) && all(q < int2(R))) {
            InterlockedMax(lvZ[0][uint2(q)], key);
#if FG21_I64
            if (bd) InterlockedMax(ownC[uint(q.y) * R.x + uint(q.x)], me);   // FG21: propietario unico (clave | indice)
#endif
        }
    }
#if FG21_I64
    if (bd) {   // FG21 (A): mapa de cobertura EN P: cada escritor de C marca su punto de P (gana el mas cercano en C)
        float2 vv, sC;
        uint kk;
        float best;
        source(int2(id.xy), R, vv, kk, best, sC);
        float2 toScreen = float2(size) / float2(R);
        int2 bp = int2(floor((sC + vv) / toScreen - .5));
        uint64_t mc = (uint64_t(asuint(best)) << 32) | uint64_t(id.y * R.x + id.x);
        [unroll] for (int j2 = 0; j2 < 4; j2++) {
            int2 q = bp + int2(j2 & 1, j2 >> 1);
            if (all(q >= 0) && all(q < int2(R))) InterlockedMax(covP[uint(q.y) * R.x + uint(q.x)], mc);
        }
    }
#endif
}''')

# ---------------------------------------------------------------- splatV: solo el propietario escribe; transporte de P
rep('''        if (all(q >= 0) && all(q < int2(R)) && lvZ[0][uint2(q)] == key) {
            lvV[0][uint2(q)] = packFlow(v);
            lvA[0][uint2(q)] = asuint(al);
        }
    }
}''', '''        if (all(q >= 0) && all(q < int2(R)) && lvZ[0][uint2(q)] == key) {
#if FG21_I64
            if (own1 && ownC[uint(q.y) * R.x + uint(q.x)] != me) continue;   // FG21 (PROPC): solo el propietario (carrera lvV/lvA)
#endif
            lvV[0][uint2(q)] = packFlow(v);
            lvA[0][uint2(q)] = asuint(al);
        }
    }
#if FG21_I64
    if (bidir()) transportP(int2(id.xy), R);   // FG21: la celda id de P hacia t (si C no la representa)
#endif
}''')
rep('''    sourceT(int2(id.xy), R, v, key, tp, al);
    int2 b = int2(floor(tp));
    [unroll] for (int j = 0; j < 4; j++) {
        int2 q = b + int2(j & 1, j >> 1);
        if (all(q >= 0) && all(q < int2(R)) && lvZ[0][uint2(q)] == key) {''', '''    sourceT(int2(id.xy), R, v, key, tp, al);
    int2 b = int2(floor(tp));
#if FG21_I64
    bool own1 = bidir() && FON2(1u);
    uint64_t me = (uint64_t(key) << 32) | uint64_t(id.y * R.x + id.x);
#endif
    [unroll] for (int j = 0; j < 4; j++) {
        int2 q = b + int2(j & 1, j >> 1);
        if (all(q >= 0) && all(q < int2(R)) && lvZ[0][uint2(q)] == key) {''')

TRANSPORT = '''#if FG21_I64
// FG21: transporte de una celda q de P hacia el instante t con su movimiento propio (P->P-1), velocidad constante.
// Solo si C no la representa (mapa de cobertura en P, identidad por la razon de cercanias). La velocidad es una hipotesis:
// necesita apoyo de vecinos de la misma superficie, y los vecinos que C si representa (su movimiento real P->C) no pueden
// contradecir la recta (frenada, giro, cambio de sentido). Clase: 2 = en C sale de la pantalla, 1 = dentro (se valida al
// leer con C). Propietario: clave en t (64 bits: 32 de cercania | clase, velocidad comprobada, indice).
void transportP(int2 q, uint2 R) {
    float kr = kRatio();
    if (kr <= 0) return;
    float2 toScreen = float2(size) / float2(R);
    float2 sq = (float2(q) + .5) * toScreen;
    float cPq = closeness(prevDepth, sq);
    if (!(cPq > 1e-6)) return;   // sin profundidad (cielo): no se transporta
    uint64_t cv = covP[uint(q.y) * R.x + uint(q.x)];
    if (cv != 0) {
        float cO = asfloat(uint(cv >> 32));
        if (cPq >= cO / BD_IDR && cPq <= cO * BD_IDR) return;   // representado por C
    }
    float2 m = prevMotionAt(sq);
    float lm = length(m);
    uint nS = 0, nA = 0, nGood = 0, nBad = 0, nR = 0;
    float rsum = 0;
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
            if (!(cn >= cOn / BD_IDR && cn <= cOn * BD_IDR)) continue;
            uint ri = uint(c2 & 0xffffffffu);   // vecino certificado: su escritor de C
            float2 vr, sCr;
            uint kr2;
            float br;
            source(int2(ri % R.x, ri / R.x), R, vr, kr2, br, sCr);
            if (length(vr - kr * mn) < 2 + .25 * kr * length(mn)) nGood++; else nBad++;
            rsum += cOn / max(cn, 1e-7);
            nR++;
        }
    if (nS < 3 || nA * 2 < nS) return;   // (B) velocidad sin apoyo de la misma superficie
    if (nBad > nGood) return;            // (B) casos negativos: los vecinos que C ve no siguen la recta
    float rho = nR > 0 ? clamp(rsum / float(nR), 1 / PERSPMAX, PERSPMAX) : 1.0;   // (D) razon C/P de los vecinos
    float t = phaseTime();
    // donde lo deja la recta en C: fuera de la pantalla (clase 2) o tapado alli por algo de C (clase 1). Si C muestra
    // alli otra cosa visible (mas lejana y sin tapar), la recta no vale: el objeto que se acerca acelera en la pantalla
    // (furgoneta que sale). PACEL: la menor aceleracion s (1.1..3 veces) con la que sale o queda tapado; si no, nada.
    float cCe = rho * cPq;
    uint cls = 0u, sc = 0u;
    [loop] for (uint is = 0; is <= 8; is++) {
        if (is > 0 && !FON2(8u)) break;
        float sk = is == 0 ? 1.0 : 1.0 + .25 * float(is);   // 1, 1.25 .. 3
        float2 xs = sq - sk * kr * m;
        if (any(xs < 0) || any(xs >= float2(size))) { cls = 2u; sc = uint(round((sk - 1) * 16)); break; }
        float zc = closeness(currDepth, xs);
        bool other = length(xs + motionLinear(xs) - sq) > 2 + .25 * sk * kr * lm;   // lo que C muestra alli venia de otro sitio de P
        if (zc > cCe * (1 + ZSEP) + 1e-6 || (other && zc >= cCe * (1 - ZSEP) - 1e-6)) { cls = 1u; sc = uint(round((sk - 1) * 16)); break; }
    }
    if (cls == 0u) return;
    float kt = t * kr * (1 + float(sc) / 16);
    float2 xt = sq - kt * m;
    uint key = keyAtT(rho * cPq, cPq, t);
    uint lo = (cls << 30) | ((nGood > 0 ? 1u : 0u) << 29) | (sc << 23) | uint(q.y * int(R.x) + q.x);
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
            float2 xn = sn - kt * prevMotionAt(sn);
            lo2 = min(lo2, xn); hi2 = max(hi2, xn);
        }
    }
    int2 b0 = int2(floor(lo2 / toScreen - .5)), b1 = int2(floor(hi2 / toScreen - .5)) + 1;
    if (any(b1 - b0 > int2(6, 6))) { b0 = int2(floor(xt / toScreen - .5)); b1 = b0 + 1; }
    [loop] for (int oy = b0.y; oy <= b1.y; oy++)
        [loop] for (int ox = b0.x; ox <= b1.x; ox++)
            if (ox >= 0 && oy >= 0 && ox < int(R.x) && oy < int(R.y)) InterlockedMax(ownP[uint(oy) * R.x + uint(ox)], me);
}
#endif
[numthreads(8, 8, 1)]
void splatV('''
rep('''[numthreads(8, 8, 1)]
void splatV(''', TRANSPORT)

# clearZ: borra tambien los propietarios y la cobertura
rep('''    if (any(id.xy >= dimsZ(0))) return;
    lvZ[0][id.xy] = 0;
}''', '''    if (any(id.xy >= dimsZ(0))) return;
    lvZ[0][id.xy] = 0;
#if FG21_I64
    uint2 R = grid();
    if (bidir() && all(id.xy < R)) {   // FG21
        uint ix = id.y * R.x + id.x;
        ownC[ix] = 0; ownP[ix] = 0; covP[ix] = 0;
    }
#endif
}''')

# ---------------------------------------------------------------- geoResolve: resolucion unica {C directo, P directo, relleno}
rep('''                out float D, out uint key, out float2 c, out float2 p, out bool exitHole, out bool exitOk) {''',
    '''                out float D, out uint key, out float2 c, out float2 p, out bool exitHole, out bool exitOk, out uint donor) {''')
rep('''    gC = srcC(useHUD, c);
    gP = srcP(useHUD, p);
#if EXH_ON''', '''    gC = srcC(useHUD, c);
    gP = srcP(useHUD, p);
    donor = got ? 1u : (key != 0 ? 3u : 0u);   // FG21: 1 C directo, 2 P directo, 3 relleno (hueco), 0 nada
    bool pWin = false, ocUsed = false;
    float DPd = 0;
    float2 pPd = float2(0, 0);
#if FG21_I64
    if (bidir()) {   // FG21: candidato P directo (propietario de la capa P en esta celda)
        uint64_t op = ownP[r.y * R.x + r.x];
        if (op != 0) {
            uint kP = uint(op >> 32), lo = uint(op & 0xffffffffu), qi = lo & 0x7fffffu, cls = lo >> 30;
            float2 toScreen = float2(size) / float2(R);
            float2 sq = (float2(int2(qi % R.x, qi / R.x)) + .5) * toScreen;
            float2 m = prevMotionAt(sq);
            float kr = kRatio();
            float2 pp = x + t * kr * (1 + float((lo >> 23) & 63u) / 16) * m;   // el punto de P que el propietario lleva a x
            float cPq = closeness(prevDepth, sq);
            DPd = keyZ(kP);
            bool ok = all(pp >= 0) && all(pp <= float2(size)) && abs(closeness(prevDepth, pp) - cPq) <= ZSEP * cPq;   // identidad en P
            if (ok) {   // validacion en el destino (C en t, no la trayectoria que lo eligio): no lo tapa algo de C quieto
                float zx = closeness(currDepth, x);
                float2 mx = motionLinear(x);
                ok = !(zx > DPd * (1 + 2 * ZSEP) + 1e-6 && dot(mx, mx) < 16.0);
            }
            if (ok && !got) {   // hueco de muestreo (a menos de 2 celdas por los dos lados hay escritores de C de la misma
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
                    if (ax == 0) gapH = g; else gapV = g;
                }
                if (FON2(7u) && (gapH || gapV)) ok = false;
            }
            pPd = pp;
            if (ok && !got) pWin = true;   // hueco o sin clave: el relleno solo si no hay candidato directo
            else if (ok && FON2(4u) && DPd > D * (1 + 2 * ZSEP) + 1e-6) pWin = true;   // PDELANTE: P claramente mas cercano en t
        }
    }
#endif
#if EXH_ON''')
rep('''    if (key != 0 && !got && !exUsed) {   // hueco: el punto de P cuyo propio movimiento lo trae aqui''',
    '''    if (key != 0 && !got && !exUsed && !pWin) {   // hueco: el punto de P cuyo propio movimiento lo trae aqui''')
rep('''    if (key != 0 && !got) {   // hueco: el punto de P cuyo propio movimiento lo trae aqui''',
    '''    if (key != 0 && !got && !pWin) {   // hueco: el punto de P cuyo propio movimiento lo trae aqui''')
rep('''            if (fnd && pine && mvok && zp <= bz * (1 + 2 * ZSEP) + 1e-6 && zp >= bz * (1 - 2 * ZSEP) - 1e-6) {
                gP = srcP(useHUD, pe);
                okP = true;
                okC = false;
                p = pe;''', '''            if (fnd && pine && mvok && zp <= bz * (1 + 2 * ZSEP) + 1e-6 && zp >= bz * (1 - 2 * ZSEP) - 1e-6) {
                gP = srcP(useHUD, pe);
                okP = true;
                okC = false;
                p = pe;
                ocUsed = true;''')
rep('''    if (FON(5u)) {   // OKMV_ON (interruptor)''', '''#if FG21_I64
#if EXH_ON
    if (pWin && exUsed && FON2(5u)) pWin = false;   // PBORDE: en la salida por el borde, EXH certificado manda (respaldo)
#endif
    if (pWin) { gP = srcP(useHUD, pPd); p = pPd; okP = true; okC = false; D = DPd; donor = 2u; }
#endif
    bool okmv2 = bidir() && FON2(2u);
    if (okmv2 && FON(5u)) {   // FG21 (OKMV2): se valida con pruebas que no eligieron el donante
#if FG21_I64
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
#endif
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
    if (FON(5u) && !okmv2 && !pWin) {   // OKMV_ON (interruptor)''')

# ---------------------------------------------------------------- composeA: donante, holeS, registro de donante
rep('''    rec[3][id.xy] = 2u;   // ya pintado (no tocar en los pases B)
''', '''    rec[3][id.xy] = 2u;   // ya pintado (no tocar en los pases B)
    if (bidir()) donR[id.xy] = 0u;   // FG21: los pixeles que salen antes (HUD, reset...) no dejan el registro de la pareja anterior
''')
rep('''    geoResolve(x, t, useHUD, gC, gP, og, okC, okP, D, key, c, p, exitHole, exitOk);''',
    '''    uint donor;   // FG21: 1 C directo, 2 P directo, 3 relleno, 0 nada
    geoResolve(x, t, useHUD, gC, gP, og, okC, okP, D, key, c, p, exitHole, exitOk, donor);''')
rep('''    if ((okP && !okC && cOut) || (okC && !okP && pOut)) Uraw = 0;''',
    '''    bool vetoU = false;   // FG21: Uraw anulado por un veto (composeB no puede devolverle peso)
    if ((okP && !okC && cOut) || (okC && !okP && pOut)) { Uraw = 0; vetoU = true; }''')
rep('''        if (oneC + oneP > 0 && max(ag.r, max(ag.g, ag.b)) > .06 && !shp) Uraw = 0;''',
    '''        if (oneC + oneP > 0 && max(ag.r, max(ag.g, ag.b)) > .06 && !shp) { Uraw = 0; vetoU = true; }''')
rep('''    bool holeS = key != 0 && (key & 1u) != 0 && inC && inP''',
    '''    bool holeS = key != 0 && (key & 1u) != 0 && donor != 2u && inC && inP''')
s = s.replace('''    rec[3][id.xy] = (((nada && (vC || vP)) || holeS) ? 1u : 0u) | ((vC && vP && err < SILHS_T) ? 4u : 0u)''',
              '''    rec[3][id.xy] = (((nada && (vC || vP)) || holeS) ? 1u : 0u) | ((vC && vP && err < SILHS_T) ? 4u : 0u)''')
anchor = s.index('    rec[3][id.xy] = (((nada && (vC || vP)) || holeS) ? 1u : 0u)')
end = s.index(';', anchor) + 1
s = s[:end] + '''
    if (bidir()) {   // FG21: registro de donante para composeB (clase 4 = optica impuesta en el hueco)
        uint dcl = ((nada && (vC || vP)) || holeS) ? 4u : (nada ? 0u : donor);
        donR[id.xy] = dcl | (vetoU ? 8u : 0u) | (f32tof16(D) << 16);
    }''' + s[end:]

# ---------------------------------------------------------------- composeB: suavizado por superficie, sin resucitar vetos
rep('''groupshared float bA[10 * 10], bI[10 * 10], bU[10 * 10];''',
    '''groupshared float bA[10 * 10], bI[10 * 10], bU[10 * 10];
groupshared uint bDon[10 * 10];   // FG21''')
rep('''        bU[k2] = unpack2(bRec0[p.y * 14 + p.x]).y * (1 - unpack2(rec[2][q2]).x * sameTex);''',
    '''        bU[k2] = unpack2(bRec0[p.y * 14 + p.x]).y * (1 - unpack2(rec[2][q2]).x * sameTex);
        bDon[k2] = bidir() ? donR[q2] : 0u;   // FG21''')
rep('''    U *= 1.0 / 9.0; A *= 1.0 / 9.0; inner *= 1.0 / 9.0;''', '''    U *= 1.0 / 9.0; A *= 1.0 / 9.0; inner *= 1.0 / 9.0;
    if (bidir() && FON2(3u)) {   // FG21 (COMPB2): solo vecinos de la misma SUPERFICIE (clase de donante y profundidad en t),
        // no del mismo escritor (eso cambiaria el nucleo de un pixel a otro: shimmering); un pixel vetado no recupera peso
        uint kc = (lid.y + 1) * 10 + lid.x + 1, d0 = bDon[kc];
        float D0 = f16tof32(d0 >> 16), su = 0, sa = 0, si = 0, sn = 0;
        [unroll] for (int fy = 0; fy <= 2; fy++)
            [unroll] for (int fx = 0; fx <= 2; fx++) {
                uint kk = (lid.y + fy) * 10 + lid.x + fx, dn = bDon[kk];
                if ((dn & 7u) == (d0 & 7u) && abs(f16tof32(dn >> 16) - D0) <= ZSEP * max(D0, 1e-4)) {
                    su += bU[kk]; sa += bA[kk]; si += bI[kk]; sn += 1;
                }
            }
        U = su / sn; A = sa / sn; inner = si / sn;
        if ((d0 & 8u) != 0) U = min(U, bU[kc]);   // vetado: el suavizado solo puede bajar su peso
    }''')
open(path, 'w').write(s)
print(path, 'FG21 aplicado')
