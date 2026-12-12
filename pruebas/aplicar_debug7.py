"""FG17Debug7 = FG17Debug6 + OCLU (bit 26): hueco de la geometria DENTRO de la pantalla junto a un objeto que va con la
camara (suelo que la rueda tapa entre t y C: media luna delante de la rueda = 'rueda transparente'). Si el punto de P
cuyo propio movimiento lo trae aqui no converge (el campo salta en el borde de la rueda), se usa la misma prolongacion
que EXH (desplazamiento a P del primer vecino valido en la direccion del movimiento), sin exigir que salga por el borde,
con la comprobacion de EXH (lo que P muestra se movia como el suelo) y de profundidad (en P no es algo mas cercano).
Encendido = cambia solo esos huecos. OCLU.off = Debug6 exacta. Uso: python3 -I aplicar_debug7.py <carpeta src>"""
import sys, os
src = sys.argv[1]
def patch(fn, reps):
    p = os.path.join(src, fn); s = open(p).read()
    for a, b in reps:
        assert s.count(a) == 1, (fn, a[:70], s.count(a)); s = s.replace(a, b)
    open(p, 'w').write(s)
R = [("""    bool exUsed = false;
    exitHole = false;""", """    bool exUsed = false;
    exitHole = false;
    bool ocCand = false; float2 ocPe = 0;   // FG17Debug7 (OCLU): prolongacion de EXH para huecos interiores"""),
     ("""            exitHole = ex0;   // sale por el borde de C (con o sin muestra prolongada)""",
      """            exitHole = ex0;   // sale por el borde de C (con o sin muestra prolongada)
            ocCand = !ex0 && ok1 && pine && mvok; ocPe = pe;   // FG17Debug7 (OCLU)"""),
     ("""        }   // si no converge: el vector del relleno (vecinos de C) con su prueba de profundidad (giros: campo suave)""",
      """        }   // si no converge: el vector del relleno (vecinos de C) con su prueba de profundidad (giros: campo suave)
        else if (FON(26u) && ocCand && closeness(prevDepth, ocPe) <= D * (1 + ZSEP) + 1e-6) {   // FG17Debug7 (OCLU)
            gP = srcP(useHUD, ocPe);
            okP = true;
            okC = false;
            p = ocPe;
        }""")]
patch('deltanova.hlsl', R); patch('debug_provenance.hlsl', R)
patch('provider.cpp', [('#define LS_NAME "DeltaFG17Debug6"', '#define LS_NAME "DeltaFG17Debug7"'),
                       ('"LTOPT", "HOLES"};', '"LTOPT", "HOLES", "OCLU"};')])
print('Debug7 aplicado')
