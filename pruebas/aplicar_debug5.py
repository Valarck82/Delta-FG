"""FG17Debug5 = FG17Debug4 + cinco interruptores de ablacion del relit (pedidos en la auditoria de ChatGPT):
  RELIT (20): apagado -> relit = geometria pura (og)
  GAIN  (21): apagado -> mismos donantes (wb) con ganancia 1 (relit = gbase)
  WB    (22): apagado -> wb sin eleccion de donante por la luz (lightChg = 0 solo en wb; validez geometrica igual)
  SST   (23): apagado -> useS nunca sustituye la luz optica por la luz quieta (SST1 y SST2 apagadas)
  LTOPT (24): apagado -> la luz optica no re-ilumina la geometria (ganancia 1 donde Lt no viene de useS)
Con los cinco encendidos la salida es FG17Debug4 exacta. Uso: python3 -I aplicar_debug5.py <carpeta src>"""
import sys, os
src = sys.argv[1]
def patch(fn, reps):
    p = os.path.join(src, fn); s = open(p).read()
    for a, b in reps:
        assert s.count(a) == 1, (fn, a[:70], s.count(a)); s = s.replace(a, b)
    open(p, 'w').write(s)
R = [("""        if (useS) { Lt = Ls; hasL = true; }""",
      """        if (!FON(23u)) useS = false;   // FG17Debug5 (SST.off): sin sustitucion por la luz quieta
        if (useS) { Lt = Ls; hasL = true; }"""),
     ("""    float wb = both * (t + lightChg * (wl - t)) + oneC;""",
      """    float wb = both * (t + (FON(22u) ? lightChg : 0.0) * (wl - t)) + oneC;   // FG17Debug5 (WB.off): sin eleccion por la luz"""),
     ("""    float3 gain = clamp((Lt + .03) / (Lb + .03), 1 / GMAX, GMAX);
    float4 relit = float4(gbase.rgb * gain, gbase.a);""",
      """    float3 gain = clamp((Lt + .03) / (Lb + .03), 1 / GMAX, GMAX);
    if (!FON(21u) || (!FON(24u) && !useS)) gain = 1;   // FG17Debug5 (GAIN.off; LTOPT.off: la luz optica no re-ilumina)
    float4 relit = float4(gbase.rgb * gain, gbase.a);
    if (!FON(20u)) relit = og;   // FG17Debug5 (RELIT.off): geometria pura""")]
patch('deltanova.hlsl', R); patch('debug_provenance.hlsl', R)
patch('provider.cpp', [('#define LS_NAME "DeltaFG17Debug4"', '#define LS_NAME "DeltaFG17Debug5"'),
                       ('"FRANJA", "FOLPLANO", "SXDSUAVE"};', '"FRANJA", "FOLPLANO", "SXDSUAVE", "RELIT", "GAIN", "WB", "SST", "LTOPT"};')])
print('Debug5 aplicado')
