# FG21 — transporte bidireccional (bloque 6, Claude, 10 dic 2026)
Base: FG20 (fuentes del zip, sin cambios). Todo lo nuevo se genera con dos parches reproducibles sobre FG20:
`pruebas/aplicar_fg21.py` (los dos shaders, mismo parche) y `pruebas/aplicar_fg21_proveedor.py` (provider.cpp).
`pruebas/banco21/rebuild21.sh` rehace shaders + replay desde FG20 (ajustar rutas).

## Banco y reproduccion de FG20
- Herramientas: DXC v1.8.2505 Linux (release de GitHub), zig 0.13 (pip), py7zr. La DLL de FG20 recompilada solo
  difiere de la entregada en 2 bytes (fecha del PE): la cadena de compilacion reproduce FG20.
- Replay FG20 frente a la imagen de la GPU (con los bits posteriores a la captura apagados): 23908 87,96 % exacto,
  23357 97,25 %, 15591 94,19 % (iguales a los registrados), 6003 89,4 %.
- **BIDIR.off = FG20 bit a bit en las 8 rafagas** (23357 23908 24221 23966 23994 6003 15591 24229).
- Shader de depuracion = normal en FG21 (salida y registro de donante identicos, 23357 y 23966).

## Lo implementado (segun el diseno cerrado)
- Segundo banco: options bits 16..31 (FON2). Nombres 32+ en gFeatNames. BIDIR = bit 0. Capturas antiguas = todo encendido.
  comprobar_interruptores.py cubre los dos bancos (OK). Replay: FG_OFF2/FG_ON2 y strtoul en FG_OFF/FG_ON (J).
- Intervalos (C): dt(P->C)/dt(Q->P) en options bits 0..7 (codigo/64). 0 (reset, tiron en cualquiera de los dos, historia
  incompleta, razon fuera de [0.25, 3.9]) = sin transporte. Replay: FG_KCODE (corre21.sh lo saca del manifiesto; para
  Q->P usa 'normal' porque la primera pareja de la rafaga no lo trae). Las capturas nuevas lo guardan en konst[15].
- SM 6.6: todos los pases en cs_6_6 y en cs_6_0 (FG21_I64=0 = FG20) de respaldo; CheckFeatureSupport (SHADER_MODEL y
  Int64ShaderOps) al crear la tuberia, al log. Si un PSO 6.6 falla, todo a 6.0 y BIDIR apagado. Sin tipos de 16 bits.
- Recursos (space2): ownC, ownP, covP = RWStructuredBuffer<uint64_t> (una celda de la rejilla del render), donR (W x H).
  Sin pases nuevos: la cobertura y el propietario de C van en splatZ, el transporte de P en splatV, el borrado en clearZ.
- (A) cobertura EN P: cada escritor de C marca su punto de P (max de cercania en C | indice). Una celda de P esta
  representada si la cercania de P alli esta en [1/1.5, 1.5] de la del escritor (no se reutiliza occ).
- (B) velocidad de P como hipotesis: al menos 3 vecinos 3x3 de la misma superficie y la mitad con el mismo movimiento;
  los vecinos que C representa (su P->C real) no pueden contradecir la recta (frenada, giro, cambio de sentido).
- Trayectoria contra C (PACEL): la recta lleva el punto fuera de la pantalla en C (clase 2) o a un sitio donde C lo tapa
  (mas cercano, o lo que C muestra alli venia de otro sitio de P) (clase 1). Si C lo contradice (alli se ve otra cosa mas
  lejana), la menor aceleracion s en 1.25..3 con la que sale o queda tapado; si no hay, no se transporta. s va en el
  propietario. Es lo que arregla la furgoneta (acelera en pantalla al acercarse).
- (D) profundidad en t de un P exclusivo: razon C/P de los vecinos certificados (o 1) con el modelo de keyAtT.
- (E) propietario de 64 bits: clave en t (32) | clase (2) | velocidad certificada (1) | s (6) | indice (23 bits: 4K).
- PCAJA: splat conservador de P (caja con los vecinos de la misma superficie, hasta 6 celdas).
- Resolucion en geoResolve: C directo / P directo / relleno. P directo gana en huecos (y sin clave) salvo PHUECO (hueco
  de muestreo de 1-2 celdas entre escritores de C de la misma superficie: el relleno de C es el bueno) y salvo PBORDE (EXH
  certificado manda en la salida por el borde). Sobre C directo solo con PDELANTE (P mas cercano en t por > 20 %).
  Con P directo: holeS no se impone y no corren relleno/OCLU/HOLESGEO (siguen igual en los huecos que P no cubre).
- Identidad del donante P al leer: la profundidad de P en el punto muestreado es la de su origen (ZSEP).
- OKMV2 (punto 2): C directo se valida con el candidato real del propietario (indice -> source): movimiento propio de P
  en su extremo y profundidad de P alli; P directo y relleno con C en el destino (en t no lo tapa algo de C quieto en la
  pantalla mas cercano); el relleno generico conserva ademas su prueba de FG20; OCLU ya no la usa (fin de la excepcion E).
- COMPB2 (punto 1 + precaucion): composeB promedia U/A/inner solo con vecinos de la misma SUPERFICIE (misma clase de
  donante y profundidad en t dentro de ZSEP), no del mismo escritor; si el pixel esta vetado (Uraw anulado por cOut/pOut o
  GSH) el suavizado solo puede bajar U (minimo con el local). geoOnly no cuenta como veto (no es un candidato malo).
- Punto 4: og, gbase y la luz del relit salen del mismo donante de geoResolve (un P directo no recibe color de C:
  okC = false, wb = 0, Lb = luz de P en su punto). donR guarda clase, veto y D; faltan las coordenadas (pendiente).
- PROPC: splatV solo escribe vector y alfa si es el propietario (fin de la carrera lvV/lvA, Q1/C).

## Resultados en CPU (FG21 frente a FG20, pixeles distintos / >16 codigos)
23357 4,6 / 0,9 % - 23908 22,5 / 2,0 % - 24221 7,6 / 2,2 % - 23966 14,0 / 3,0 % - 23994 22,0 / 0,8 % - 6003 20,9 / 3,9 %
- 15591 2,1 / 0,4 % - 24229 12,4 / 0,9 %. La mayor parte de los "distintos" son cambios de pocos codigos (COMPB2, PROPC).
- 23357 media luna: el suelo delante de la rueda llega de P con su textura (sin la mancha plana); borde de la rueda limpio.
- 23966 furgoneta: sale entera hasta el pilar (techo, marco, puerta) en vez de los restos de FG20. Queda: el interior de
  la ventana deja ver el seto (C directo gana ahi: el cristal no es >20 % mas cercano) y la estela blanca vertical del
  relleno (igual que FG20).
- 6003 pared de cristal: igual o algo mas limpio que FG20 tras quitar CPPID (ver abajo).
- 23908 / 24221 rayas de abajo: sin regresion visible (EXH manda en el borde: PBORDE).
- 23994 astillas bajo la rueda: siguen (es el hueco DETRAS de la rueda, visible en C; no lo resuelve el transporte de P).
- Ablaciones (banco21/ablaciones_FG21.txt): OKMV2 0,3-0,7 %, COMPB2 1-4 %, PDELANTE 0,05-1,2 %, PACEL 0,07-0,7 %.
  PBORDE.off cambia 8-14 % (P directo sustituye a EXH en el borde de abajo); a la vista 23908 queda parecido, se deja
  encendido para proteger EXH hasta comprobarlo en el juego.

## Probado y descartado (probar lo contrario)
- CPPID (D: cPp de sourceT sin identidad -> sin perspectiva): con la cota 1,5 y con PERSPMAX rompe el borde de objetos
  cercanos que se acercan (astillas del poste de 6003); no ayuda a la furgoneta. Queda compilado fuera (CPPID_ON 0).
  Pendiente: estimar cPp con vecinos de la misma superficie en vez de quitar la perspectiva.
- Validar la clase 1 al leer (C en la posicion prevista): vetaba la parte derecha de la furgoneta (acelera). Se paso al
  transporte (PACEL) y al leer queda solo la validacion en el destino.

## Pendiente / siguiente
1. Recertificar CPU frente a GPU con una captura de FG21 (SM 6.6 puede cambiar FMA/desnormales), primero con BIDIR.off.
2. Mirar en el juego: media luna (23357), furgoneta (23966), rayas abajo (23908/24221), poste/cristal (6003), y con la
   tecla 7 si hace falta. Medir el coste de splatV (transporte) en el log de tiempos.
3. Interior de la ventana de la furgoneta: PDELANTE con la razon de la superficie del vecino en vez de un 20 % fijo.
4. Contadores pedidos en el diseno (suavizado que sube un vetado = 0 por construccion; og/relit de superficies distintas
   = 0 por construccion): anadir contadores reales en el replay (FG_DUMP) y la vista de depuracion de que prueba eligio
   y cual valido; coordenadas del donante en donR.
5. Retirar OCLU/HOLESGEO/HOLESEXIT/holeS donde P cubre (hoy ya no actuan ahi) y probar EXH como respaldo puro.
6. Hueco detras de la rueda (23994): es del lado de C; otro bloque.

## Como continuar
Datos: preparar_rafagas.sh como en LEEME_banco.md. `banco21/rebuild21.sh` (rutas absolutas de este entorno: ajustarlas),
`banco21/lote21.sh <replay> <nombre> <mascara1> <mascara2> ids...` (FG_EXTRA="FG_DUMP_DON=1" guarda don_1.raw),
`cmp.py ab dirA dirB`, `ver.py` (P, C, A, B, diferencia y donante: gris C, verde P, rojo relleno, azul optica, amarillo
veto), `zoom.py`. BIDIR.off: mascara2 = 1.

## DeltaFG21b: optimizaciones exactas, lote 1 (auditoria de rendimiento de ChatGPT)
`pruebas/aplicar_opt_lote1.py` (despues de aplicar_fg21.py; cada ficha entera o nada por archivo).
- Aplicadas en produccion: A1 A2 A3 A5 A6 A8 A9 B1+B7 B4 B6 C1 C2 G1 G2 G3 O1 S1 S2 S3 S5. En depuracion todas menos B4
  (su silueta lleva debugSilBlend; queda como en FG20).
- Verificado en CPU: BIDIR encendido = DeltaFG21 bit a bit; BIDIR.off = FG20 bit a bit (8 rafagas); depuracion = normal
  (imagen y registro de donante). No demuestra milisegundos: medir en el juego sin INTERMEDIOS.on, misma escena.
- Notas de contrato FG21: B1/B7 son compatibles con COMPB2 (COMPB2 solo cambia la media 3x3 de U/A/inner, no el filtro
  5x5 de texRaw); G1 vale con BIDIR (el candidato P no usa el re-anclaje); G2 sigue (HOLESGEO actua en los huecos que P no
  cubre); A9: ningun otro hilo escribe rec[2] de ese pixel en composeA.
- Correccion FG21: donR = 0 al empezar composeA (los pixeles de bypass dejaban el de la pareja anterior en la GPU; en CPU
  no cambia nada). Intermedios: + donante (hueco 23).
- No aplicadas todavia: A4 y A7 (rutas de bypass y HDR que el banco no recorre), B2/A7b (proveedor y buffers que lee la
  depuracion), C1 ya incluida; S4, S6, O2 (pequenas); P1 (FG21 anade la dependencia splatZ -> splatV por covP/ownC: solo
  ClearOcc+ClearZ y SplatOcc+SplatZ se pueden agrupar), P2 (contrato shL[13] y replay), B3 (solo produccion), B5 (FRANJA
  apagada), W1 (operaciones de wave: el banco CPU no las emula), W2 (no exacta), W3 (cambia el reparto de hilos), W4
  (falta demostrar que lppD nunca es NaN). AUTO ya se cumple: cs_6_6 sin [WaveSize].
