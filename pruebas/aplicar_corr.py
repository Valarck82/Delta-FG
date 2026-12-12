"""aplicar_corr.py shader.hlsl : FG28 (CORR) modelo unico de correspondencia P->C (prototipo con interruptores).
z = razon compleja (escala y giro) entre el desplazamiento P->C y el movimiento propio de P (P-1->P), medida donde C ve
el punto (covP + su escritor de C), llevada por JFA (donante observado mas cercano en espacio + profundidad) y reunida
(mediana de 25 donantes de su superficie a +-r, +-r/2). Sin donante a menos de 192 celdas: sin autoridad (FG27).
flags bit 11 = CORRT.on (transporte de P), bit 12 = CORRR.on (relleno). Apagados: FG27 exacto."""
import sys
from pathlib import Path
p = Path(sys.argv[1]); s = p.read_text()
def sub(a, b):
    global s
    assert s.count(a) == 1, a[:80]
    s = s.replace(a, b)
sub('RWStructuredBuffer<uint64_t> covP : register(u2, space2);   // cobertura en P: escritor de C (cercania en C | indice)\n',
'''RWStructuredBuffer<uint64_t> covP : register(u2, space2);   // cobertura en P: escritor de C (cercania en C | indice)
RWTexture2D<uint>   corrS[2] : register(u4, space2);    // FG28 (CORR): donante observado mas cercano (JFA; indice de celda de P)
RWTexture2D<float4> corrZ    : register(u6, space2);    // FG28 (CORR): razon compleja observada en las celdas de P que C ve
RWTexture2D<float4> corrF    : register(u7, space2);    // FG28 (CORR): campo final (re, im, valido, distancia al donante)
''')
sub('''// FG26 (VELP): la velocidad con la que se lleva P hacia t es la de SU superficie entre P y C, medida en los puntos de esa''',
'''// FG28 (CORR): modelo unico de correspondencia P->C. El desplazamiento P->C de un punto de P es -z * m (m: su movimiento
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
// FG26 (VELP): la velocidad con la que se lleva P hacia t es la de SU superficie entre P y C, medida en los puntos de esa''')
# transporte: con campo, z*m sustituye a kr*lambda*m (sin VELP, TRAY ni PACEL)
sub('''    if (nS < 3 || nA * 2 < nS) return;   // (B) velocidad sin apoyo de la misma superficie
    bool cal = false;   // FG26 (VELP)
    float lamQ = 1;
    uint lcode = 0u;
    if (velp && kr * lm >= 8) {''', '''    if (nS < 3 || nA * 2 < nS) return;   // (B) velocidad sin apoyo de la misma superficie
    bool cal = false;   // FG26 (VELP)
    float lamQ = 1;
    uint lcode = 0u;
    float4 cz = corrF[uint2(q)];
    bool corr = corrOnT() && cz.z > 0;   // FG28 (CORRT): con campo manda la correspondencia
    float2 mE = corr ? cmul(cz.xy, m) / kr : m;   // movimiento equivalente: kr * mE = z * m
    if (corr) { cal = true; lcode = 73u; lamQ = 1; }
    if (velp && !corr && kr * lm >= 8) {''')
sub('''    if (velp && !cal && (flags & 1024u) == 0 && kr * lm >= 32) {''', '''    if (velp && !corr && !cal && (flags & 1024u) == 0 && kr * lm >= 32) {''')
sub('''        float2 xs = sq - sk * kr * m;
        if (any(xs < 0) || any(xs >= float2(size))) { cls = 2u; sc = cal ? lcode : uint(round((sk - 1) * 16)); break; }''',
'''        float2 xs = sq - sk * kr * mE;
        if (any(xs < 0) || any(xs >= float2(size))) { cls = 2u; sc = cal ? lcode : uint(round((sk - 1) * 16)); break; }''')
sub('''    float2 xt = sq - kt * m;''', '''    float2 xt = sq - kt * mE;''')
sub('''            float2 xn = sn - kt * prevMotionAt(sn);''', '''            float4 czn = corrF[uint2(n)];
            float2 xn = sn - kt * (corr ? cmul(czn.z > 0 ? czn.xy : cz.xy, prevMotionAt(sn)) / kr : prevMotionAt(sn));''')
# geoResolve: el punto de P que el propietario lleva a x, con el mismo modelo
sub('''            float2 pp = x + t * kr * velpF(lo) * m;   // FG26 (VELP)
            xsP = pp - kr * velpF(lo) * m;''', '''            float4 czo = corrF[uint2(qi % R.x, qi / R.x)];
            float2 wo = (corrOnT() && czo.z > 0) ? cmul(czo.xy, m) : kr * velpF(lo) * m;   // FG28 (CORRT)
            float2 pp = x + t * wo;   // FG26 (VELP)
            xsP = pp - wo;''')
# relleno: el movimiento de P llevado a P->C
sub('''        [unroll] for (uint k = 0; k < 3; k++) vh = prevMotionAt(x + A * vh);
        float2 p2 = x + A * vh;
        bool conv = length(prevMotionAt(p2) - vh) < 1.5 + .05 * length(vh);''', '''        [unroll] for (uint k = 0; k < 3; k++) vh = corrMotionAt(x + A * vh);   // FG28 (CORRR)
        float2 p2 = x + A * vh;
        bool conv = length(corrMotionAt(p2) - vh) < 1.5 + .05 * length(vh);''')
p.write_text(s)
print('ok')
