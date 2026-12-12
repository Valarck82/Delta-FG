#!/usr/bin/env python3
# FG23c: lote 3 de rendimiento sobre FG23b (solo cambios exactos o de orden de ejecucion sin dependencia).
#  A4  composeA: rec[0..3] se inicializan solo en las salidas tempranas (la ruta completa los escribe todos en 2091-2116
#      sin leerlos antes; solo composeB los lee). Ahorra 4 escrituras de 32 bits por pixel en la ruta normal.
#  S6  shClear: RANSAC sale del recuento de un trio que ya no puede superar al mejor (cota entera, empates no ganan).
#  P1  proveedor: ClearOcc+ClearZ y SplatOcc+SplatZ sin barrera entre ellos (occ / lvZ,covP,ownC,ownP: recursos
#      distintos; occ solo lo leen Evid y composeA). Interruptor AGRUPAR.off: orden anterior.
#  SOURCECACHE.off (proveedor): bit 11 de options -> source sin cache (ruta original).
# Uso: aplicar_lote3.py <raiz_del_arbol>
import sys
from pathlib import Path

root = Path(sys.argv[1])


def sub(s, a, b, n=1, name=''):
    c = s.count(a)
    assert c == n, (name, a[:90], c)
    return s.replace(a, b)


# --- shader normal
p = root / 'src/deltanova.hlsl'
s = p.read_text()
s = sub(s, '''    rec[0][id.xy] = 0;
    rec[1][id.xy] = 0;
    rec[2][id.xy] = 0;
    rec[3][id.xy] = 2u;   // ya pintado (no tocar en los pases B)
''', '', name='A4 init')
s = sub(s, '[numthreads(8, 8, 1)]\nvoid composeA(', '''void initBypassRec(uint2 xy) {   // OPT A4: solo las salidas tempranas necesitan el registro inicial
    rec[0][xy] = 0;
    rec[1][xy] = 0;
    rec[2][xy] = 0;
    rec[3][xy] = 2u;   // ya pintado (no tocar en los pases B)
}
[numthreads(8, 8, 1)]
void composeA(''', name='A4 func')
s = sub(s, '{ result[id.xy] = original; return; }', '{ initBypassRec(id.xy); result[id.xy] = original; return; }', n=4, name='A4 bypass')
s = sub(s, 'if ((flags & 1u) == 0) { result[id.xy] = o15; return; }',
        'if ((flags & 1u) == 0) { initBypassRec(id.xy); result[id.xy] = o15; return; }', name='A4 sin prof')
s = sub(s, '''        [loop] for (uint j = 0; j < 48; j++) if (pok[j] && abs(dot(pa[j], c3) - pzv[j]) < LPP_PTOL * abs(pzv[j])) nin++;
''', '''        [loop] for (uint j = 0; j < 48; j++) {
            if (pok[j] && abs(dot(pa[j], c3) - pzv[j]) < LPP_PTOL * abs(pzv[j])) nin++;
            if (nin + int(47u - j) <= best) break;   // OPT S6: ni con todos los que quedan supera al mejor (empate no gana)
        }
''', name='S6')
p.write_text(s)

# --- proveedor
p = root / 'src/provider.cpp'
s = p.read_text()
s = sub(s, 'static bool gInter = false;',
        'static bool gAgrupar = true, gSrcCache = true;   // FG23c: AGRUPAR.off / SOURCECACHE.off (solo proveedor)\nstatic bool gInter = false;',
        name='globals')
s = sub(s, '    gFeatOff = off; gFeatOff2 = off2 & 0xffffu; gInter = inter;\n', '''    gFeatOff = off; gFeatOff2 = off2 & 0xffffu; gInter = inter;
    bool agr = !(sidePath("DeltaFG_interruptores\\\\AGRUPAR.off", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES);
    bool sca = !(sidePath("DeltaFG_interruptores\\\\SOURCECACHE.off", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES);
    if (agr != gAgrupar || sca != gSrcCache || tick == 1)
        logmsg("FG23c: agrupar ClearOcc+ClearZ y SplatOcc+SplatZ: %s; cache de source: %s", agr ? "si" : "no (AGRUPAR.off)", sca ? "si" : "no (SOURCECACHE.off)");
    gAgrupar = agr; gSrcCache = sca;
''', name='poll')
s = sub(s, 'k.options = (k.options & 0x7f00u) | 0x8000u | h->kcodeGroup |',
        'k.options = (k.options & 0x7700u) | (gSrcCache ? 0u : 0x800u) | 0x8000u | h->kcodeGroup |', name='options')
s = sub(s, '''            run(ClearOcc, a.zw[0], a.zh[0]);   // ocupacion de P con la distancia en el instante t
            run(SplatOcc, a.zw[0], a.zh[0]);
            TS(7);
            cmd->SetPipelineState(h->pso[ClearZ]);
            dispatchZ(cmd, a, 0);
            uavBarrier(cmd);
            cmd->SetPipelineState(h->pso[SplatZ]);
            dispatchZ(cmd, a, 0);
            uavBarrier(cmd);
''', '''            if (gAgrupar) {   // FG23c (P1): occ y lvZ/covP/ownC/ownP son recursos distintos; occ solo lo leen Evid y composeA
                cmd->SetPipelineState(h->pso[ClearOcc]);
                dispatchSize(cmd, a.zw[0], a.zh[0]);
                cmd->SetPipelineState(h->pso[ClearZ]);
                dispatchZ(cmd, a, 0);
                uavBarrier(cmd);
                TS(7);   // con AGRUPAR: TS6-TS7 = los dos borrados, TS7-TS15 = SplatOcc + SplatZ
                cmd->SetPipelineState(h->pso[SplatOcc]);
                dispatchSize(cmd, a.zw[0], a.zh[0]);
                cmd->SetPipelineState(h->pso[SplatZ]);
                dispatchZ(cmd, a, 0);
                uavBarrier(cmd);
            } else {
            run(ClearOcc, a.zw[0], a.zh[0]);   // ocupacion de P con la distancia en el instante t
            run(SplatOcc, a.zw[0], a.zh[0]);
            TS(7);
            cmd->SetPipelineState(h->pso[ClearZ]);
            dispatchZ(cmd, a, 0);
            uavBarrier(cmd);
            cmd->SetPipelineState(h->pso[SplatZ]);
            dispatchZ(cmd, a, 0);
            uavBarrier(cmd);
            }
''', name='P1')
p.write_text(s)

# --- build.sh: archivos de los dos interruptores nuevos
p = root / 'build.sh'
s = p.read_text()
s = sub(s, '    for f in LPP IDC BORDEID; do : > "$here/$name/dlssg/Interruptores_disponibles/$f.on"; done',
        '    for f in LPP IDC BORDEID; do : > "$here/$name/dlssg/Interruptores_disponibles/$f.on"; done\n'
        '    for f in AGRUPAR SOURCECACHE; do : > "$here/$name/dlssg/Interruptores_disponibles/$f.off"; done   # FG23c: solo proveedor',
        name='build')
p.write_text(s)
print('lote 3 aplicado en', root)
