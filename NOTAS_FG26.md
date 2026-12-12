# DeltaFG26: bloque A + bloque B (autoridad geometrica), con interruptores

Base: DeltaFG25 (protegida: con VELP.off + UNILAT.off + HUECO24.off + LUZT.off es FG25 bit a bit). Cambios de fuentes:
FG26_desde_FG25.patch. Plan acordado con ChatGPT (10 dic): pruebas de aceptacion = ruedas y guardarrail, sin parches
por objeto; una contradiccion se da por resuelta solo si queda resuelta por diseno.

## Causa de los "duplicados transparentes a los dos lados de la rueda" (45957, vista lateral a 176 km/h)
- No era la rotacion. Los vectores de la rueda son de 70-80 px (~0,7 rad por imagen): la cuerda queda DENTRO del disco
  (la interpolacion recta de un giro contrae; huecos internos, no fantasmas fuera). La medida anterior de 300-400 px era
  de pixeles del fondo pegados a la rueda. La deteccion por rotacional que se probo se disparaba en todo el contorno de
  la moto (vector y profundidad desalineados en el borde) y se descarto.
- Rastreo de donantes pixel a pixel: la moto casi no se mueve en pantalla y el suelo pasa a ~350 px por imagen. Junto a
  cada borde queda una franja de ~175 px que solo ve una imagen. Dos fallos:
  1. A la izquierda (solo P la ve): 0 pixeles de P directo. Relleno (clase 3) y OCUPA (clase 5, copia quieta de x)
     dibujaban un arco translucido con la forma de la rueda. Motivo: P se llevaba con su propio movimiento (P-1 -> P)
     por la razon de tiempos, pero el suelo se movio P-1 -> P un 25-37 % MAS que P -> C en el mismo sitio de la pantalla
     (y la razon de tiempos decia lo contrario: 1,34). El fondo de P no llegaba a su hueco.
  2. A la derecha (solo C la ve): rayas de P directo (clase 2) ganando "por estar mas cerca": suelo cercano de abajo a
     la izquierda que la busqueda de aceleracion (PACEL) explicaba con x2,25.
- Ademas, con el donante geometrico ya correcto (error 0,02 frente a la referencia exacta), la busqueda optica y su luz
  volvian a meter ~35 % de color equivocado en la franja de una sola imagen (la busqueda necesita ver el punto en las
  dos imagenes; alli solo encaja por casualidad con las rayas de la cebra).

## Cambios (bloque B)
| cambio | interruptor (flags) | que hace |
|---|---|---|
| VELP | VELP.off (bit 6) | La velocidad con la que P se lleva hacia t es la de SU superficie entre P y C: lambda = desplazamiento real P->C (escritores de C de vecinos certificados de la misma superficie y el mismo modelo de movimiento) / (kr * P-1->P). 5x5; si no hay, caminando por la recta del movimiento a los dos lados (hasta 480 px, sin cruzar otra superficie). Si los vecinos que C ve no siguen ni la recta calibrada (giro), no se transporta. Calibrada: sin busqueda de aceleracion. Sin calibracion: como FG25. lambda viaja en el propietario (7 bits, log2/32, de 1/4 a 3,2). |
| UNILAT | UNILAT.off (bit 8) | Donante certificado de un solo lado (C directo o P directo) => nada posterior le devuelve peso a la busqueda: Uraw = 0 con veto, A e inner a cero con veto, sin ruta fl&4. La re-iluminacion solo con la luz quieta comprobada en pantalla (useS), que es otra evidencia. LUZ24 no cambia. |
| certificado de UNILAT | (parte de UNILAT) | Un solo lado esta probado solo si, donde estaria el punto en la otra imagen, hay otra superficie DELANTE (mas cercana con margen ZSEP) o el punto esta fuera. Misma superficie (neumatico que gira visto de atras), superficie mas lejana (error de trayectoria) o movimiento distinto sin prueba de profundidad: no hay autoridad. Las versiones con prueba de movimiento rompian el neumatico trasero de 6003 (en una superficie que gira el movimiento cambia de un sitio a otro); se quitaron. |

Regla general (de ChatGPT, regla 3): un donante rechazado por identidad o visibilidad no lo recupera ningun sistema
posterior sin evidencia nueva.

## Bloque A
- A1 (LUZT.off, bit 9): la mezcla en t de las dos razones de LUZ24 con peso continuo en lugar de la rama dura (mejor
  en las 8 escenas del banco de sombras).
- A3 (HUECO24.off, bit 7): LUZ24 solo con donante geometrico real (no en el relleno, clase 3). En las rafagas, todo
  LUZ24 dentro de hueco era relleno y casi siempre lo pisaba la ruta HOLES.

## Banco lateral nuevo (scripts26/escena_lateral.py; referencia exacta)
Moto de lado (la camara la sigue), suelo con cebra y fachada que pasan deprisa (hasta ~670 px por imagen abajo), ruedas
con vectores de giro, postes finos delante de la fachada. lateral: velocidad distinta en cada intervalo; lat_const: igual;
lat_lenta: lenta. Metricas (milesimas de luminancia / % malos > 0,1): moto (falsos negativos), halo (fondo a < 200 px que
ven las dos: falsos positivos), una (franja que solo ve una imagen: cobertura), nadie (no la ve ninguna), postes,
frag (fondo oscuro como el neumatico sin serlo), dif_t (estabilidad: media |e_i+1 - e_i|).

| escena | version | moto | halo | una | nadie | postes | dif_t |
|---|---|---|---|---|---|---|---|
| lateral | FG25 | 18,8/6,5 | 3,2/0,8 | 101,9/25,1 | 393,6/79,6 | 14,3/7,1 | 54,5 |
| lateral | solo VELP | 19,1/6,5 | 2,9/0,7 | 67,5/18,9 | 395,0/79,5 | 14,1/7,1 | 42,5 |
| lateral | FG26 | 19,7/6,6 | 2,5/0,6 | 31,7/6,7 | 379,3/76,1 | 14,1/7,1 | 25,9 |
| lat_const | FG25 | 20,7/7,0 | 2,5/0,6 | 69,9/19,3 | 468,3/87,6 | 15,0/6,8 | 41,0 |
| lat_const | FG26 | 21,3/7,1 | 2,3/0,6 | 27,0/5,8 | 468,8/87,7 | 14,7/6,7 | 22,0 |
| lat_lenta | FG25 | 4,7/1,2 | 1,1/0,2 | 33,1/5,9 | 68,9/24,6 | 4,7/1,7 | 5,5 |
| lat_lenta | FG26 | 4,7/1,2 | 1,0/0,2 | 22,6/4,9 | 69,4/24,6 | 4,6/1,7 | 4,7 |
frag = 0,00 en todas.

Regresion pendiente (moto +0,6..0,9): un anillo de 1-3 px en el borde superior de las ruedas. La rueda que gira se
contrae al llevarla en linea recta (cuerda) y no llega a su borde; alli queda el fondo certificado de un solo lado, donde
antes la mezcla con la busqueda ponia color de neumatico. Atribucion: VELP +0,3, UNILAT +0,6. No se toca en FG26 (seria
"el punto esta tapado en t si P y C ven delante la misma superficie quieta": OCUPA ampliado; para FG27 con su prueba).
Version sin certificado de UNILAT: una 22,0 (mejor) pero rompia el neumatico trasero en 6003; se eligio la segura.

## Banco de sombras (8 escenas, configuracion del juego)
FG25 -> FG26 (media): nucleo 12,91 -> 12,87, borde 44,55 -> 44,35, luz cerca 27,55 -> 27,49, suelo 15,47 -> 15,45,
malos 7,21 -> 7,15, err_lum 13,00 -> 12,95, dif_t 19,00 -> 18,91. Mejor o igual en las 8 (suelo +0,01 en curva e
inclinada). VELP y UNILAT no cambian este banco (velocidad constante; lo que cambia es A1).

## Rafagas reales (configuracion del juego; 32254 con BIDIR encendido)
FG26 frente a FG25, pixeles distintos / > 16 codigos: 6003 6,2/3,8 %; 15591 1,5/0,5; 23357 4,9/1,9; 23908 2,2/0,8;
23966 4,3/2,0; 23994 1,1/0,4; 24221 4,0/2,2; 24229 2,7/0,8; 32254 6,2/2,2; 45957 6,0/3,8 (configuracion de la captura).
Donde cambia: franjas de una sola imagen junto a la moto y al piloto, cristales y barrotes del muro que pasan deprisa,
bordes de edificios. Revisado a resolucion completa: 45957 sin el arco ni las rayas; 32254 sombra y raya mas limpias
junto a las ruedas; 6003 neumatico trasero igual que FG25 y una mancha blanca junto a la mano del piloto desaparece;
cristales de 6003 parecidos (es transparencia: la profundidad del cristal y el color de lo de detras).
45957 con FG26: hueco izquierdo de la rueda delantera reclamado por P directo (49.972 px; relleno 124, OCUPA 82); rayas
de la derecha de la rueda trasera: 2.591 -> 5 px.

## Certificacion
- VELP.off + UNILAT.off + HUECO24.off + LUZT.off = FG25 bit a bit: 9 rafagas + 45957 + banco lateral.
- BIDIR.off: FG26 = FG25 (y FG25 = FG20).
- Depuracion = normal (replay con debug_provenance.hlsl).
- DXC 6.6 y 6.0 sin errores ni avisos; DLL compilada.
- Falta: NTE (vista lateral, guardarrail, vista trasera), coste en GPU del pase de transporte de P (la caminata de VELP
  solo corre en celdas de P que C no representa y sin calibradores en 5x5), captura real a 4x.

## Herramientas nuevas
scripts26/: escena_lateral.py (banco), met26.py (metricas), corre26.sh, corre9.sh, donmap.py (clase de donante, ruta,
og/relit/salida), owners.py (propietario de P y su celda), diagtp.py (por que transportP rechaza), mvgrid.py,
zoomcmp.py, cambios.py, build26.sh. El replay vuelca propietarios y cobertura con FG_DUMP_OWN=1.
