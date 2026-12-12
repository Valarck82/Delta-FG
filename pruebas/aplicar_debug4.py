"""FG17Debug4 = FG17Debug3 + SXDSUAVE (bit 19).
SXD (entrar/salir de una sombra: muestra del juego con el estado de luz correcto) pintaba en composeA pixel a pixel con
un corte duro (rec[3] = 2) y eligiendo P o C en cada pixel: costuras en arco dentro de la sombra y muescas en el borde.
Apagar SXD quita las costuras pero vuelven el garbling bajo la rueda, los duplicados transparentes y las rayas del paso
de cebra (Robin, NTE 10 dic). SXDSUAVE conserva la decision de SXD pero la aplica en composeB:
  - el donante (P o C) se elige por mayoria en 9x9 entre los pixeles que SXD pinta (sin saltos pixel a pixel),
  - el peso es smoothstep(.2, 1, fraccion pintada en 9x9): 1 dentro, ~.5 en el borde (fundido de ~4 px), 0 en motas sueltas.
Pasa gP y gC (RGB10) y las banderas en col[3] y col[5] (libres con imagen codificada). En HDR, SXD como antes.
Con SXDSUAVE.off la salida es FG17Debug3 exacta. Uso: python3 -I aplicar_debug4.py <carpeta src>"""
import sys, os
src = sys.argv[1]


def patch(fn, reps):
    p = os.path.join(src, fn); s = open(p).read()
    for a, b in reps:
        assert s.count(a) == 1, (fn, a[:70], s.count(a))
        s = s.replace(a, b)
    open(p, 'w').write(s)


HELP = """uint pack2(float a, float b) { return f32tof16(a) | (f32tof16(b) << 16); }"""
HELP_NEW = HELP + """
uint packC10(float3 c) { uint3 q = uint3(saturate(c) * 1023 + .5); return q.x | (q.y << 10) | (q.z << 20); }   // FG17Debug4
float3 unpackC10(uint a) { return float3(float(a & 1023u), float((a >> 10) & 1023u), float((a >> 20) & 1023u)) / 1023.0; }"""
A_INIT = """    if (transfer != 0) col[1][id.xy] = 0u;   // FG17Debug3 (FRANJA): cambio de luz sobre la superficie (libre con imagen codificada)"""
A_INIT_NEW = A_INIT + """
    if (transfer != 0) { col[3][id.xy] = 0u; col[5][id.xy] = 0u; }   // FG17Debug4 (SXDSUAVE): SXD pendiente de fundir en composeB"""
SXD_N = """            if (clr && confP && agree) { result[id.xy] = sxC ? gC : gP; rec[3][id.xy] = 2u; aPaint = sxC ? gC : gP; aPainted = true; }"""
SXD_N_NEW = """            if (clr && confP && agree) {
                if (FON(19u) && transfer != 0) {   // FG17Debug4 (SXDSUAVE): la decision se guarda y se funde en composeB
                    col[3][id.xy] = packC10(gP.rgb) | (1u << 30) | (sxC ? (1u << 31) : 0u);
                    col[5][id.xy] = packC10(gC.rgb);
                } else { result[id.xy] = sxC ? gC : gP; rec[3][id.xy] = 2u; }
                aPaint = sxC ? gC : gP; aPainted = true;
            }"""
SXD_D = """            if (clr && confP && agree) { result[id.xy] = sxC ? gC : gP; rec[3][id.xy] = debugTag((rec[3][id.xy] & ~7u) | 2u, DBG_SXD); aPaint = sxC ? gC : gP; aPainted = true; }"""
SXD_D_NEW = """            if (clr && confP && agree) {
                if (FON(19u) && transfer != 0) {   // FG17Debug4 (SXDSUAVE): la decision se guarda y se funde en composeB
                    col[3][id.xy] = packC10(gP.rgb) | (1u << 30) | (sxC ? (1u << 31) : 0u);
                    col[5][id.xy] = packC10(gC.rgb);
                } else { result[id.xy] = sxC ? gC : gP; rec[3][id.xy] = debugTag((rec[3][id.xy] & ~7u) | 2u, DBG_SXD); }
                aPaint = sxC ? gC : gP; aPainted = true;
            }"""
B_FUNC = """// FG17Debug4 (SXDSUAVE): fundido de SXD. Donante por mayoria 9x9 entre los pixeles que SXD pinta; peso por la fraccion
// pintada alrededor (1 dentro, ~.5 en el borde, 0 en motas sueltas).
float sxdSoft(uint2 id, out float3 sc) {
    sc = 0;
    if (transfer == 0 || !FON(19u)) return 0;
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
"""
B_N = """        if (dS < SILH_K * dO && dO > .15) outc = lerp(outc, lerp(Px, Cx, phaseTime()), inc);
    }
    result[id.xy] = outc;"""
B_N_NEW = """        if (dS < SILH_K * dO && dO > .15) outc = lerp(outc, lerp(Px, Cx, phaseTime()), inc);
    }
    { float3 sxc; float sxw = sxdSoft(id.xy, sxc); outc = float4(lerp(outc.rgb, sxc, sxw), outc.a); }   // FG17Debug4 (SXDSUAVE)
    result[id.xy] = outc;"""
B_D = """            debugSilBlend = inc;
        }
    }
    result[id.xy] = outc;
    rec[3][id.xy] = debugTag(fl, franjaW > .5 && debugSilBlend < .5 ? DBG_FRANJA : debugDominant(U, A, inner, fl, inc, debugSilBlend));"""
B_D_NEW = """            debugSilBlend = inc;
        }
    }
    float3 sxc; float sxw = sxdSoft(id.xy, sxc); outc = float4(lerp(outc.rgb, sxc, sxw), outc.a);   // FG17Debug4 (SXDSUAVE)
    result[id.xy] = outc;
    rec[3][id.xy] = debugTag(fl, sxw > .5 ? DBG_SXD : (franjaW > .5 && debugSilBlend < .5 ? DBG_FRANJA : debugDominant(U, A, inner, fl, inc, debugSilBlend)));"""
GS = """groupshared uint bRec0[14 * 14], bRec1[14 * 14];"""
patch('deltanova.hlsl', [(HELP, HELP_NEW), (A_INIT, A_INIT_NEW), (SXD_N, SXD_N_NEW), (GS, B_FUNC + GS), (B_N, B_N_NEW)])
patch('debug_provenance.hlsl', [(HELP, HELP_NEW), (A_INIT, A_INIT_NEW), (SXD_D, SXD_D_NEW), (GS, B_FUNC + GS), (B_D, B_D_NEW)])
patch('provider.cpp', [
    ('#define LS_NAME "DeltaFG17Debug3"', '#define LS_NAME "DeltaFG17Debug4"'),
    ('"FRANJA", "FOLPLANO"};', '"FRANJA", "FOLPLANO", "SXDSUAVE"};'),
])
print('Debug4 aplicado')
