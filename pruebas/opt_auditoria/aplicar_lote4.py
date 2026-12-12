#!/usr/bin/env python3
# FG23d: lote 4 de rendimiento (auditoria ChatGPT de FG23b, P1-P6) sobre FG23c. Todo exacto.
#  P1  occ fusionado: clearZ borra occ y splatZ escribe occ con la misma clave, destino y 4 InterlockedMax que splatOcc
#      (CPPID_ON=0: la clave de sourceT es keyAtT(best, rawP, t), la misma). Sustituye a la agrupacion de FG23c
#      (AGRUPAR desaparece): 2 despachos menos y una evaluacion de source + profundidad de P menos por celda.
#  P2  donR tambien solo en las salidas tempranas (la ruta completa lo escribe siempre: registro o 0 sin BIDIR).
#  P3  trustCAt/trustPAt solo con donante valido (sus consumidores ya multiplican por la validez; datos uint finitos).
#  P4  SSTS solo si useS (es un veto: nunca pone useS a verdadero).
#  P5  SSTA: aC antes de invertir el movimiento; si aC es falso att sigue en falso.
#  P6  ganancia solo si RELIT esta encendido (si no, relit = og).
# Uso: aplicar_lote4.py <raiz_del_arbol>   (arbol FG23c)
import sys
from pathlib import Path

root = Path(sys.argv[1])


def sub(s, a, b, n=1, name=''):
    c = s.count(a)
    assert c == n, (name, a[:90], c)
    return s.replace(a, b)


for fn in ('deltanova.hlsl', 'debug_provenance.hlsl'):
    p = root / 'src' / fn
    s = p.read_text()
    normal = fn == 'deltanova.hlsl'
    if normal:   # P2 (el shader de depuracion conserva su inicializacion y sus etiquetas)
        s = sub(s, '    rec[3][xy] = 2u;   // ya pintado (no tocar en los pases B)\n}',
                '    rec[3][xy] = 2u;   // ya pintado (no tocar en los pases B)\n    donR[xy] = 0u;   // OPT P2 (FG23d)\n}', name='P2 func')
        s = sub(s, '    donR[id.xy] = 0u;   // FG22: siempre (bypass sin registro valido; la captura lo lee tambien con BIDIR.off)\n',
                '', name='P2 init')
        s = sub(s, '''        donR[id.xy] = dcl | (vetoU ? 8u : 0u) | (vetoO ? 16u : 0u) | 32u | (f32tof16(D) << 16);   // 32: registro valido
    }''', '''        donR[id.xy] = dcl | (vetoU ? 8u : 0u) | (vetoO ? 16u : 0u) | 32u | (f32tof16(D) << 16);   // 32: registro valido
    } else donR[id.xy] = 0u;   // OPT P2 (FG23d): sin BIDIR, registro vacio (antes lo ponia el inicio)''', name='P2 else')
    s = sub(s, 'float trC = trustCAt(c), trP = trustPAt(p);',
            'float trC = okC ? trustCAt(c) : 0.0, trP = okP ? trustPAt(p) : 0.0;   // OPT P3 (FG23d)', name='P3')
    s = sub(s, 'if (FON(2u)) {   // SSTS_ON', 'if (useS && FON(2u)) {   // OPT P4 (FG23d): veto puro. SSTS_ON', name='P4')
    s = sub(s, '''                float2 qa = x - ma;
                [unroll] for (uint ia = 0; ia < SSTA_IT; ia++) qa = x - motionLinear(qa);
                bool aC = peak(abs(lg3(lsC) - lg3(lpAtP(x + ma)))) < SST_T;
                bool aP = peak(abs(lg3(lsP) - lg3(lpAtC(qa)))) < SST_T;
                att = aC && aP;''', '''                bool aC = peak(abs(lg3(lsC) - lg3(lpAtP(x + ma)))) < SST_T;
                if (aC) {   // OPT P5 (FG23d): sin aC, att = falso sin invertir el movimiento
                    float2 qa = x - ma;
                    [unroll] for (uint ia = 0; ia < SSTA_IT; ia++) qa = x - motionLinear(qa);
                    att = peak(abs(lg3(lsP) - lg3(lpAtC(qa)))) < SST_T;
                }''', name='P5')
    s = sub(s, 'if (FON(21u) && (FON(24u) || useS)) gain =', 'if (FON(20u) && FON(21u) && (FON(24u) || useS)) gain =', name='P6')
    # P1: occ dentro de clearZ / splatZ (los dos shaders: la depuracion solo sustituye composeA/B/shMin/paint, pero el
    # replay de depuracion compila el archivo entero)
    s = sub(s, '''    lvZ[0][id.xy] = 0;
#if FG21_I64
    uint2 R = grid();''', '''    lvZ[0][id.xy] = 0;
    uint2 R = grid();
    if (all(id.xy < R)) occ[id.xy] = 0;   // OPT P1 (FG23d): antes clearOcc (mismo dominio: despacho zw0 x zh0, id < R)
#if FG21_I64''', name='P1 clear')
    s = sub(s, '''    sourceT(int2(id.xy), R, v, key, tp, al, best, sC, rawP);
    int2 b = int2(floor(tp));
#if FG21_I64
    bool bd = bidir();''', '''    sourceT(int2(id.xy), R, v, key, tp, al, best, sC, rawP);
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
#if FG21_I64
    bool bd = bidir();''', name='P1 splat')
    p.write_text(s)

# --- proveedor: fuera ClearOcc/SplatOcc y AGRUPAR; SOURCECACHE se queda
p = root / 'src/provider.cpp'
s = p.read_text()
i = s.index('            if (gAgrupar) {   // FG23c (P1)')
j = s.index('            TS(15);', i)
s = s[:i] + '''            TS(7);   // FG23d (P1): occ fusionado en ClearZ/SplatZ; su coste pasa al tramo splatZ
            cmd->SetPipelineState(h->pso[ClearZ]);
            dispatchZ(cmd, a, 0);
            uavBarrier(cmd);
            cmd->SetPipelineState(h->pso[SplatZ]);
            dispatchZ(cmd, a, 0);
            uavBarrier(cmd);
''' + s[j:]
s = sub(s, 'static bool gAgrupar = true, gSrcCache = true;   // FG23c: AGRUPAR.off / SOURCECACHE.off (solo proveedor)',
        'static bool gSrcCache = true;   // FG23c: SOURCECACHE.off (solo proveedor)', name='glob')
s = sub(s, '''    bool agr = !(sidePath("DeltaFG_interruptores\\\\AGRUPAR.off", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES);
''', '', name='poll1')
s = sub(s, '''    if (agr != gAgrupar || sca != gSrcCache || tick == 1)
        logmsg("FG23c: agrupar ClearOcc+ClearZ y SplatOcc+SplatZ: %s; cache de source: %s", agr ? "si" : "no (AGRUPAR.off)", sca ? "si" : "no (SOURCECACHE.off)");
    gAgrupar = agr; gSrcCache = sca;''', '''    if (sca != gSrcCache || tick == 1)
        logmsg("FG23d: occ fusionado en ClearZ/SplatZ; cache de source: %s", sca ? "si" : "no (SOURCECACHE.off)");
    gSrcCache = sca;''', name='poll2')
assert 'gAgrupar' not in s and 'ClearOcc, a.zw' not in s
p.write_text(s)

p = root / 'pruebas/replay_cpu/replay.cpp'
s = p.read_text()
s = sub(s, '        dispatchPlain(clearOcc, zw[0], zh[0]); dispatchPlain(splatOcc, zw[0], zh[0]);\n', '', name='replay')
p.write_text(s)

p = root / 'build.sh'
s = p.read_text()
s = sub(s, 'for f in AGRUPAR SOURCECACHE; do', 'for f in SOURCECACHE; do', name='build')
p.write_text(s)

p = root / 'DeltaFG_interruptores/LEEME.txt'
s = p.read_text()
s = sub(s, '  AGRUPAR.off      vuelve al orden anterior de pases (ClearOcc/SplatOcc y ClearZ/SplatZ con una barrera entre cada uno).\n',
        '', name='leeme')
s = s.replace('FG23c, solo rendimiento', 'FG23c/FG23d, solo rendimiento')
p.write_text(s)
print('lote 4 aplicado en', root)
