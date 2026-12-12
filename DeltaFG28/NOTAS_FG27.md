# DeltaFG27: una regla sustituida (TRAY) + limpieza de codigo muerto

Base: DeltaFG26 (protegida: con TRAY.off, FG27 es FG26 bit a bit en la configuracion del juego). Cambios de fuentes:
FG27_desde_FG26.patch. Plan acordado con ChatGPT (11 dic): primero visibilidad, despues coordenadas, despues apariencia;
"FG27 no debe anadir tres sistemas mas: debe sustituir reglas incorrectas por reglas correctas".

## Defecto A (captura 60490: rayas de guardarrail en el cielo)
Causa (medida en CPU, replay frente a GPU 99,35 % <= 2 codigos): celdas de P del guardarrail cercano de la izquierda
(cercania .046-.051) con vectores de P de miles de pixeles. El 99,9 % de esas celdas no tenia calibracion de VELP (C no
ve esa superficie), asi que se llevaban hacia t con la recta de su propio vector: la recta sale de la pantalla y cae
en el cielo (78 % clase 2, P directo). PDELANTE las dejaba ganar a los donantes de C certificados del cielo.

Lo que se probo y se descarto:
- PCERT (P directo solo con evidencia de C): quitaba las rayas, pero hacia desaparecer objetos cercanos al borde que C
  ya no ve (poste de 24221, furgoneta de 23966). Era cambiar deformaciones por objetos que parpadean: descartado.
- VELPDIR (calibrar con la direccion de C): no calibraba el guardarrail cercano; descartado.

Regla nueva, TRAY (sustituye a la recta en las celdas sin calibrar; TRAY.off = FG26):
- Para una celda de P sin calibracion de C, en lugar de extrapolar en linea recta con su vector, se sigue su
  trayectoria por el campo de movimiento de P (pasos de hasta 48 px, maximo 24): en cada paso se lee el movimiento de P
  en la nueva posicion y se continua con el mientras la superficie sea la misma (profundidad dentro de ZSEP y el
  movimiento en el mismo sentido). Si sale de su superficie o de la pantalla, sigue con el ultimo vector.
- El desplazamiento real de la trayectoria da una lambda (igual que la de VELP, mismos 7 bits del propietario). Si
  la trayectoria coincide con la recta (|lambda - 1| <= 5 %), no cambia nada. Si lambda queda fuera de [0,25 ; 3,2],
  la celda no se transporta (no hay forma coherente de llevarla a t). Si no, se transporta con esa lambda.
- Solo se usa P (su propio campo); no inventa nada sobre lo que C no ve. Por eso el poste y la furgoneta del borde,
  cuyo campo es coherente, se siguen transportando.

Resultado (CPU, configuracion del juego, FG27 frente a FG26, % de pixeles con cambio > 2 / > 16 codigos de 10 bits):

| captura | > 2 | > 16 | que cambia |
|---|---|---|---|
| 60490 | 4,28 % | 4,14 % | desaparecen las rayas del cielo; queda un punteado pequeno junto al poste. Frente a FG26 con PDELANTE.off: 0,80 % |
| 24221 | 0,29 % | 0,17 % | el poste del borde se conserva (con PCERT desaparecia) |
| 23966 | 1,93 % | 1,25 % | la furgoneta que sale por la izquierda se conserva; su forma cambia (ninguna de las dos es buena: sale muy deprisa) |
| 6003 | 1,77 % | 1,16 % | bordes de la pantalla (lo que sale), sin cambio en la moto |
| 23908 | 1,05 % | 0,73 % | esquinas de abajo (asfalto), visualmente igual |
| 52941 | 2,31 % | 1,70 % | barrido rapido de la derecha (basura en las dos versiones) |
| 24229 | 0,48 % | 0,11 % | bordes |
| 51929 | 0,13 % | 0,08 % | raya amarilla que entra por la esquina de abajo a la derecha |
| 23357, 23994, 15591, 32254, 45957 | < 0,04 % | < 0,02 % | |
| 58641 | 0 | 0 | |

## Limpieza (aprobada: LPP, FRANJA, IDC, BORDEID, LUZEXACTA, respaldo SM 6.0; OKMV y OKMV2 al nucleo)
- Eliminados del codigo: FRANJA (composeB y su funcion), IDC, BORDEID (y srcId), LUZEXACTA, todo el camino SM 6.0
  (FG21_I64 y los 35 pases pass60_*). OKMV y OKMV2 ya no tienen interruptor (siempre encendidos; OKMV2 con BIDIR).
- SM 6.6 con Int64ShaderOps es obligatorio. Sin ello, DeltaFG lo escribe en el log y no crea la generacion de imagenes
  (antes caia en silencio a FG20 sin BIDIR).
- LPP NO se ha borrado fisicamente. Motivo: el ajuste del plano del suelo que nacio con LPP (shClear/shEvid,
  lppOnPlane, geoPlane) lo usan hoy LUZ24 (solo en el plano del suelo) y GEOPLT. Con LPP apagado
  (por defecto) sus pases propios ya no se ejecutan (lppSkip, desde FG22). Separar lo compartido de lo exclusivo de LPP
  (lppApply, ShQuad..ShFill, ShMin, lppC/lppD) es una operacion aparte con su propia certificacion; queda pendiente.
- Archivos antiguos en DeltaFG_interruptores (FRANJA.off, OKMV.off, OKMV2.off, IDC.on, BORDEID.on, LUZEXACTA.on) ya no
  hacen nada; se pueden dejar o borrar.

Certificacion de la limpieza (replay CPU, imagen de salida completa, 14 capturas):
- FG27 = FG27 antes de la limpieza (con TRAY) bit a bit en las 14 capturas, en la configuracion del juego: 9 rafagas,
  45957, 52941, 60490, 51929 (profundidad 2560x1440) y 58641 (convertida a la configuracion por defecto).
- TRAY.off = FG26 bit a bit (6003, 23966, 24221, 60490, 52941, 45957).
- BIDIR.off: FG27 = FG26 bit a bit (6003, 23357, 32254).
- Depuracion = normal bit a bit (6003, 23357, 32254).

Tamano del codigo compilado (instrucciones DXIL estaticas por pase, SM 6.6, FG26 -> FG27): composeB 4467 -> 1729,
composeA 13348 -> 12065, splatV 2482 -> 2673 (TRAY); el resto igual. Es tamano, no tiempo: el codigo quitado ya estaba
saltado por ramas cuando estaba apagado, asi que la ganancia en ms hay que medirla en el juego (puede ser nula).

## Transparencias (bloque B): medido, sin cambio en FG27
Se separo halo de sombra con medidas independientes, como pidio ChatGPT (58641 en configuracion por defecto):
- Sobre fondo vertical (donde no hay sombra posible), la muestra junto al objeto tiene el color del objeto: C cerca/P
  lejos -30,9; P cerca +32,4; tono (azul - rojo) -18 / +9,7. Es color de la moto (rojizo) que se mezcla en el fondo,
  no una sombra azulada. En el suelo la medida esta contaminada (las dos lejos: +76) y no sirve para decidir.
- Coordenadas del relleno: el relleno usa el movimiento P-1 -> P y queda desalineado (mediana de la costura en px,
  52941/51929/45957): sin VELP 50,3/42,5/30,7; FG26 14,0/0,49/1,82. Una escala global no lo arregla; una correccion
  por direccion (simulada: 4,0/0,77/1,52) necesitaria un buffer nuevo.
- Anillo oscuro: pixeles de relleno (clase 3) oscurecidos por la ruta HOLES / la mezcla.
- Los contrafactuales probados (banda quieta de P o de C; muestra contaminada) no fueron convincentes. No se ha metido
  ningun cambio de apariencia sin una medida que lo valide.

## Medir en el juego
1. 60490 o similar: guardarrail cercano a la izquierda a velocidad. Ya no deben salir rayas en el cielo.
2. Postes, farolas y vehiculos que salen por el borde: no deben desaparecer ni parpadear (si pasa, TRAY.off y avisar).
3. Las pruebas de siempre (ruedas de lado, neumatico trasero, sombra de la moto): deben estar como en FG26.
4. El log al arrancar: "FG27: trayectoria de P ... (TRAY): si; sin SM 6.0 ...". Si dice que falta SM 6.6, avisar.
