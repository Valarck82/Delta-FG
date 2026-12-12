#!/usr/bin/env python3
# Bloque 1 (neutral): copia instrumentada del shader normal y del replay. Solo anade escrituras a ins[0..1] (recurso nuevo,
# solo en la copia); la imagen de salida tiene que ser la misma bit a bit.
#  ins[0] (composeA): bit0 LUZ24, bit1 HUD24, bit2 holeS, bit3 vetoO, bit4 vetoU, bit5 geoOnly, bit6 fineW>0, bit7 useS,
#                     bit8 SXDLUZ, bit9 SXD antiguo pinto result, bit10 okP, bit11 okC, bits12-14 donante, bit31 salida temprana
#  ins[1] (composeB): bits0-3 ultima ruta que cambio el RGB (1 mezcla, 2 FRANJA, 3 HOLES fl&1, 4 fl&4, 5 silueta quieta,
#                     6 SXDSUAVE, 7 HUD24, 8 shMin/LPP), bits8-15 peso optico efectivo de la mezcla ((1-U)STEX A + U inner),
#                     bits16-23 U, bits24-31 inner (0..255)
# Uso: instrumentar.py <shader_normal> <replay.cpp> <shader_salida> <replay_salida>
import sys
from pathlib import Path
src, rep, out_s, out_r = map(Path, sys.argv[1:5])


def sub(s, a, b, n=1, name=''):
    c = s.count(a)
    assert c == n, (name, a[:80], c)
    return s.replace(a, b)


s = src.read_text()
s = sub(s, 'RWTexture2D<uint>  rec[4]', 'RWTexture2D<uint>  ins[2]   : register(u121, space1);   // INSTRUMENTACION\nRWTexture2D<uint>  rec[4]', name='decl')
# composeA: inicio (salida temprana por defecto) y final
s = sub(s, '    if (FON(11u) && transfer != 0) lppC[id.xy] = float4(0, 0, 0, -1);\n',
        '    ins[0][id.xy] = 1u << 31; ins[1][id.xy] = 0u;   // INSTRUMENTACION\n    if (FON(11u) && transfer != 0) lppC[id.xy] = float4(0, 0, 0, -1);\n', name='init')
s = sub(s, '    float4 aPaint = 0;   // FG16: lo que la 14 pinta ya aqui (para comparar con la sombra nueva)\n',
        '''    uint insA = (luz24 ? 1u : 0u) | (hud24 ? 2u : 0u) | (holeS ? 4u : 0u) | ((both > 0 && !bothS) || luz24 ? 8u : 0u) |
                (vetoU ? 16u : 0u) | (geoOnly ? 32u : 0u) | (fineW > 0 ? 64u : 0u) | (useS ? 128u : 0u) |
                (okP ? 1024u : 0u) | (okC ? 2048u : 0u) | ((donor & 7u) << 12);   // INSTRUMENTACION
    ins[0][id.xy] = insA;
    float4 aPaint = 0;   // FG16: lo que la 14 pinta ya aqui (para comparar con la sombra nueva)\n''', name='insA')
s = sub(s, '                rec[2][id.xy] = pack2(0.0, unpack2(rec2w).y);   // OPT A9: la palabra que este hilo acaba de escribir\n',
        '                rec[2][id.xy] = pack2(0.0, unpack2(rec2w).y);   // OPT A9: la palabra que este hilo acaba de escribir\n                ins[0][id.xy] = insA | 256u;   // INSTRUMENTACION\n', name='sxdluz')
s = sub(s, '                } else if (!hud24) { result[id.xy] = sxC ? gC : gP; rec[3][id.xy] = 2u; }',
        '                } else if (!hud24) { result[id.xy] = sxC ? gC : gP; rec[3][id.xy] = 2u; ins[0][id.xy] = insA | 512u; }', name='sxdold')
# composeB: ruta por ruta
s = sub(s, '    float4 outc = lerp(outer, innerC, U);\n',
        '    float4 outc = lerp(outer, innerC, U);\n    uint insT = 1u; float4 insP = outc;   // INSTRUMENTACION\n'
        '    float insW = (1 - U) * STEX * A + U * inner;\n', name='mix')
def step(after, k, name):
    global s
    s = sub(s, after, after + f'    if (peak(abs(outc.rgb - insP.rgb)) > 0) insT = {k}u; insP = outc;   // INSTRUMENTACION\n', name=name)
step('    outc = lerp(outc, franjaC, franjaW);\n', 2, 'franja')
step('    if (fl & 1u) outc = o15;\n', 3, 'holes')
step('    if (fl & 4u) outc = lerp(outc, o15, inc);\n', 4, 'fl4')
s = sub(s, '    { float3 sxc; float sxw = sxdSoft(id.xy, sxc); outc = float4(lerp(outc.rgb, sxc, sxw), outc.a); }   // FG17Debug4 (SXDSUAVE)\n',
        '    if (peak(abs(outc.rgb - insP.rgb)) > 0) insT = 5u; insP = outc;   // INSTRUMENTACION (silueta quieta)\n'
        '    { float3 sxc; float sxw = sxdSoft(id.xy, sxc); outc = float4(lerp(outc.rgb, sxc, sxw), outc.a); }   // FG17Debug4 (SXDSUAVE)\n'
        '    if (peak(abs(outc.rgb - insP.rgb)) > 0) insT = 6u; insP = outc;   // INSTRUMENTACION\n', name='sil')
s = sub(s, '    result[id.xy] = outc;\n    if (FON(11u) && transfer != 0) {\n        float4 lc = lppC[id.xy];',
        '    if (peak(abs(outc.rgb - insP.rgb)) > 0) insT = 7u;   // INSTRUMENTACION (HUD24)\n'
        '    ins[1][id.xy] = insT | (uint(saturate(insW) * 255 + .5) << 8) | (uint(saturate(U) * 255 + .5) << 16) | (uint(saturate(inner) * 255 + .5) << 24);\n'
        '    result[id.xy] = outc;\n    if (FON(11u) && transfer != 0) {\n        float4 lc = lppC[id.xy];', name='fin')
s = sub(s, '    if (s / 25 >= LPP_MINCH || !FON(15u)) result[id.xy] = lc;',
        '    if (s / 25 >= LPP_MINCH || !FON(15u)) { result[id.xy] = lc; ins[1][id.xy] = (ins[1][id.xy] & ~15u) | 8u; }   // INSTRUMENTACION', name='shmin')
out_s.write_text(s)

r = rep.read_text()
r = sub(r, 'sCol[6], sRec[4]', 'sCol[6], sRec[4], sIns[2]', name='r decl')
r = sub(r, '    for (auto &t : sCol) t.make(W, H); for (auto &t : sRec) t.make(W, H);',
        '    for (auto &t : sCol) t.make(W, H); for (auto &t : sRec) t.make(W, H); for (auto &t : sIns) t.make(W, H);', name='r make')
r = sub(r, '    for (int k = 0; k < 6; k++) sCol[k].rw(col[k]); for (int k = 0; k < 4; k++) sRec[k].rw(rec[k]);',
        '    for (int k = 0; k < 6; k++) sCol[k].rw(col[k]); for (int k = 0; k < 4; k++) sRec[k].rw(rec[k]); for (int k = 0; k < 2; k++) sIns[k].rw(ins[k]);', name='r bind')
r = sub(r, '    if (getenv("FG_DUMP_DON") && zpass) {',
        '''    if (getenv("FG_DUMP_INS") && zpass) {   // INSTRUMENTACION
        for (int k = 0; k < 2; k++) { FILE *f = fopen((g_outDir + "/ins" + std::to_string(k) + "_" + std::to_string(fidx) + ".raw").c_str(), "wb"); fwrite(sIns[k].v.data(), 4, sIns[k].v.size(), f); fclose(f); }
    }
    if (getenv("FG_DUMP_DON") && zpass) {''', name='r dump')
out_r.write_text(r)
print('instrumentado:', out_s, out_r)
