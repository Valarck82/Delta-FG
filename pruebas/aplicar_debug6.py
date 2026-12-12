"""FG17Debug6 = FG17Debug5 + interruptor HOLES (bit 25): apagado -> holeS no fuerza la busqueda (vista 21) en los huecos de
la geometria (rellenos) aunque la busqueda este comprobada en P y C. Para diagnosticar las rayas rotas detras de la rueda
y en el borde de abajo. Encendido = Debug5 exacta. Uso: python3 -I aplicar_debug6.py <carpeta src>"""
import sys, os
src = sys.argv[1]
def patch(fn, reps):
    p = os.path.join(src, fn); s = open(p).read()
    for a, b in reps:
        assert s.count(a) == 1, (fn, a[:70], s.count(a)); s = s.replace(a, b)
    open(p, 'w').write(s)
A = "    bool holeS = key != 0 && (key & 1u) != 0 && inC && inP && vC && vP && sCons && err < .06 && trS > HOLE_TR;"
patch('deltanova.hlsl', [(A, A[:-1] + " && FON(25u);   // FG17Debug6 (HOLES)")])
patch('debug_provenance.hlsl', [(A, A[:-1] + " && FON(25u);   // FG17Debug6 (HOLES)")])
patch('provider.cpp', [('#define LS_NAME "DeltaFG17Debug5"', '#define LS_NAME "DeltaFG17Debug6"'),
                       ('"WB", "SST", "LTOPT"};', '"WB", "SST", "LTOPT", "HOLES"};')])
print('Debug6 aplicado')
