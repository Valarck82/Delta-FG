# FG21 — transporte bidireccional (diseño, Claude, 10 dic 2026)

## Mensaje para ChatGPT (breve)
Voy a desarrollar en FG21 el sistema que falta: transporte de P hacia el instante t. Hoy la geometría solo coloca en t lo
que tiene un escritor en C; lo que solo existe en P (asfalto que la rueda tapa, lo que destapa, la furgoneta que sale de la
pantalla) queda como hueco y lo tapan parches que se contradicen (EXH, OCLU, holeS/HOLESGEO/HOLESEXIT). FG21 añade un
splat desde P con propietario único y una sola resolución por píxel (C directo, P directo, relleno) por profundidad en t.
Sustituye, tras validarlo y con interruptor, a OCLU, HOLESGEO, HOLESEXIT y la imposición de holeS en huecos; EXH/EXHRA
quedan como respaldo solo en el borde hasta comprobar que P los cubre. Se quedan: OKMV (revalidado con el propietario),
toda la luz (SXDLUZ, relit, SST, LPP, GSH…) y la óptica fuera de huecos. El propietario único arregla también la carrera
lvV/lvA (vuestro punto C). Busquen en paralelo fallos de este diseño, sobre todo: velocidad de P (P→P-1) usada para P→t,
oclusores en P y el contrato de identidad de cada donante.

## Qué falta hoy
sourceT/splatZ/splatV parten de cada píxel de C con su vector C→P. Un punto visible en P pero tapado en C (o fuera de la
pantalla en C) no tiene escritor: en t queda un hueco (key&1) que se rellena (pullDown/pushUp) y luego se parchea.

## Sistema nuevo
1. splatZP / splatVP: cada píxel q de P, con su movimiento propio m = prevMotionAt(q) (P→P-1), estima su posición en t:
   x_t = q - k·m, con k = t·(intervalo P→C)/(intervalo P-1→P) (velocidad constante; tirones: no actúa).
   Solo escribe si en C ese punto NO tiene escritor de la misma superficie (lo tapa algo más cercano en C, o sale de la
   pantalla): así no duplica lo que C ya coloca. Clave = cercanía en t (mismo modelo que keyAtT) + índice de origen.
2. Propietario único: InterlockedMax de (clave de profundidad | índice) en un UAV por capa; solo el propietario escribe
   vector y alfa (arregla la carrera de splatV).
3. Resolución única en geoResolve: candidatos {C directo, P directo, relleno}; gana el más cercano en t con identidad
   comprobada (profundidad de su origen, no la de otro instante); el relleno solo si no hay ninguno. Cada candidato lleva
   su procedencia hasta la lectura RGB; un veto no se reabre por otro camino.
4. Interruptor BIDIR: apagado = FG20 exacta.

## Sistemas afectados
- Sustituidos (tras validar; quedan con interruptor hasta entonces): OCLU, HOLESGEO, HOLESEXIT, holeS en huecos.
- Reducidos a respaldo del borde: EXH, EXHRA (hasta comprobar que P cubre las salidas por el borde).
- Se quedan: OKMV (protección de rueda duplicada), SXDLUZ/SXD, relit, SST, LPP y sus protecciones, FRANJA (apagada),
  GEOPLT, óptica fuera de huecos, MENU, CUT.
- Proveedor: 2-3 texturas nuevas (lvZP, propietario, lvVP/lvAP) y 2 pases; sin segunda cola.

## Banco de aceptación
23357 (media luna), 23966 (furgoneta), 23994/24221 (detrás de la rueda), 23908 (raya amarilla), 15591 (sombra),
6003, 44713, 44227. Recortes por zona y por propietario; BIDIR.off = FG20 bit a bit.

## Shader model (decidido con Robin, 10 dic)
FG21 compila en SM 6.6 (cs_6_6): atómicos de 64 bits para el propietario único (profundidad|índice en un solo
InterlockedMax), [WaveSize] si hace falta, pack/unpack. SM 6.8 no aporta nada que usemos (work graphs, rangos de wave,
muestreo extendido). Comprobar al arrancar SM 6.6 + Int64 atomics (CheckFeatureSupport) y registrarlo en el log; si no,
camino 6.0 actual. Re-certificar el banco CPU frente a GPU con una captura tras el cambio (FMA/desnormales). No activar
tipos de 16 bits (-enable-16bit-types) sin decisión explícita.

## Ajustes tras la auditoría de diseño de ChatGPT (10 dic, aceptados)
- A. Identidad en el dominio de P: antes de transportar P, un mapa de cobertura EN P construido con las correspondencias
  C→P (cada escritor de C marca su punto en P con su profundidad de P y su origen). Cada píxel de P queda: representado por C,
  no representado con evidencia (tapado en C / fuera de pantalla) o incierto. Solo los dos últimos se transportan, y el
  incierto pierde siempre frente a un donante certificado. No reutilizar occ (guarda una clave en t).
- B. La velocidad de P es una hipótesis: velocidad con apoyo de vecinos de la misma superficie, separada en cámara y objeto
  cuando haya datos (modelo rígido del bloque 2) y con margen de incertidumbre. Casos negativos obligatorios: frenada, giro,
  cambio de sentido.
- C. Intervalos: guardar dt(Q→P) y dt(P→C) por pareja con validez; m escalado por la razón. Reset, corte, recreación, cambio
  de escala o historia incompleta: sin transporte de P.
- D. Profundidad en t de un P exclusivo: no se conoce; se estima con la razón C/P de vecinos certificados de la misma
  superficie y se lleva como intervalo. Si se solapa con otro candidato, no se decide por la clave: referencia geométrica y
  desempate registrado. Corregir también cPp de sourceT (profundidad de P sin comprobar identidad).
- E. Propietario: clave de 64 bits (32 de cercanía completa + 32 de índice de origen), sin perder precisión.

## Cuatro puntos más de la auditoría (cierre del diseño)
1. composeB no puede resucitar candidatos. Hoy suaviza U/A/inner en 3×3 y un píxel vetado puede recuperar peso de sus
   vecinos (fantasmas en bordes de oclusión). En FG21: (a) solo promedia vecinos con el mismo propietario y la misma
   clase (certificado / hipótesis de P / incierto / óptica de hueco); (b) el suavizado solo puede bajar la confianza de
   un píxel vetado, nunca subirla (mínimo con el veto local). Prueba: contador de píxeles donde el suavizado sube el peso
   de un candidato vetado; debe ser 0. Comparar también contra composeB sin suavizar en las cinco ráfagas.
2. OKMV no circular. El validador recibe el candidato real que eligió el propietario (índice y coordenadas de origen), no
   una coordenada recalculada por otra ruta, y valida con pruebas que no se usaron para elegirlo: donante elegido por el
   movimiento de C → se valida con el movimiento propio de P en su extremo (prevMotionAt) y la profundidad en P; donante
   transportado desde P → se valida con la ocupación y la profundidad de C en el destino. La excepción OCLU de FG20 (E)
   desaparece. Vista de depuración: qué prueba eligió y cuál validó.
3. Bits para BIDIR. Los 32 bits de featOff están usados y Params ocupa sus 16 palabras (igual que konst[16] de las
   capturas). options solo usa los bits 8..14, así que los bits 16..31 de options serán un segundo banco de 16
   interruptores (FON2). No crece el cbuffer ni cambia el formato de captura. Las capturas antiguas leen 0 = todo
   encendido. El proveedor mapea los nombres del 32 en adelante a options bit 16+; el banco gana FG_OFF2/FG_ON2 y
   comprobar_interruptores.py cubre los dos bancos. BIDIR = banco 2, bit 0. No se retira ningún bit antiguo hasta validar.
4. El donante se conserva hasta el RGB final. La resolución escribe un registro de donante (P, C o ambos; coordenadas en
   cada uno; propietario; clase). composeA toma og, gbase y la ganancia de relit de ese mismo registro: la elección wb
   queda limitada a los fotogramas del donante (un donante solo-P no recibe color de C) y la luz se evalúa en su
   correspondencia. composeB solo mezcla capas del mismo donante o un respaldo marcado como tal (óptica de hueco).
   Prueba: contador de píxeles donde og y relit vienen de superficies distintas; debe ser 0 salvo respaldo marcado.
