# Bloque 5 — notas de trabajo (se actualizan sobre la marcha)
Ráfagas: 23357 (rueda transparente, SXD off), 23908 (franja amarilla), 23966/23994 (moto), 24221/24229 (más capturas). FG18 en el juego.
## Hallazgos
1. 23357: «rueda transparente» = hueco de la geometría (celda rellena, key&1) con forma de media luna delante de la rueda (suelo que la rueda tapa entre t y C). El relleno genérico (punto de P cuyo movimiento lo trae aquí) falla junto al salto del campo rueda/asfalto; holeS impone o15 en parte y en el resto queda og mal rellenado -> contorno transparente.
2. Rayas rotas en la franja de abajo (23908 amarilla, 24221 blancas): las pinta holeS. En los huecos de salida por el borde
   (EXH) la geometria ya tiene una muestra de P comprobada y buena; holeS la sustituye por la busqueda (vista 21) rota.
   CONTRADICCION: holeS no mira si la geometria ya resolvio el hueco. Replay CPU (Debug7):
   - HOLES.off: raya amarilla limpia; EXW.off: no cambia nada visible.
   - V2 HOLESEXIT (holeS no en exitHole): arregla 23908, mejora 24221, NO toca la media luna de 23357 (0,013 %).
   - V1 HOLESGEO (holeS solo si no hay okP): ~= HOLES.off; arregla abajo pero EMPEORA la media luna (holeS la tapaba).
   Siguiente: V3 = holeS fuera si okP y no hay objeto mas cercano alrededor (el relleno es fiable lejos de oclusores).
3. OCLU (prolongacion EXH en huecos interiores): casi no actua (0,016 %); pendiente.
   RESULTADO: HOLESGEO con prueba de PROFUNDIDAD (algo >10 % mas cercano a 24/48 px) + HOLESEXIT = elegido. La prueba por
   MOVIMIENTO quitaba holeS en la media luna (empeoraba 23357); HUECOOBJ (forzar optica junto a oclusores) reactivaba holeS
   en la franja de abajo (pendiente del suelo) -> descartado. La media luna de 23357 queda como estaba (pendiente).
4. Candidato final Debug7 (todo por defecto): OCLU + HOLESGEO (profundidad) + HOLESEXIT. Cambia 3-9 % de la imagen en las
   rafagas con franja de abajo (23908, 24221, 24229, 23966, 23994) y 0,05 % en 23357. Rayas amarilla/blancas de abajo
   limpias; sin regresiones visibles en 24229/23966/23994. Interruptores nuevos: OCLU(26) HOLESGEO(27) HOLESEXIT(28).
5. Media luna (23357): instrumentado. La parte que queda mal es donde el relleno generico NO converge (campo rueda/asfalto)
   y la OCLU antigua no actuaba (seguia el vector del hueco hacia la rueda). OCLU nueva: busca en 8 direcciones la primera
   celda valida y se queda con la MAS LEJANA (el fondo), usa su desplazamiento a P, con prueba de movimiento (EXH_LO/HI) y de
   profundidad en P (+-20 %). Mejora visible de la media luna (borde mas tenue); cambia 0,26 % en 23357 y 0,09 % en 23908.
   Queda un arco tenue: frontera entre la zona con holeS (o15) y la zona con og. Siguiente paso posible: OCLU tambien donde
   el relleno converge junto a un oclusor; o quitar holeS donde OCLU encontro el fondo (probar en ambos sentidos).
6. OCLU nueva en las demas rafagas: cambia 0,04-0,18 %; sin regresiones visibles. 23966: la furgoneta que sale por la
   izquierda queda rota (restos de la furgoneta de P) antes y despues: problema aparte (objeto que sale de la pantalla
   moviendose distinto que el fondo) -> PENDIENTE prioritario.
7. Pendientes de ChatGPT revisados: Q1 (empate de clave en splatV: lvV y lvA de escritores distintos) es real; la clave
   tiene 22 bits de cercania, los empates son raros salvo en el cielo (todas las claves = 1.0): impacto visual bajo.
   Q2-Q4 afectan a LPP, que casi no actua en estas rafagas: baja prioridad.
8. SXD replanteado (SXDLUZ, bit 30, por defecto): la decision de SXD (la sombra va con la pantalla aqui) ya no copia el color
   entero de P o C; pone la textura de la geometria con la luz quieta de ese sitio (P y C mezcladas en t) y deja que
   composeB la funda con los vecinos. 15591: sin costuras ni puntos (igual de limpio que SXD.off), cambia 0,27 % frente a
   SXD.off (la original 0,85 %). 23994 (cebra): las astillas blancas bajo la rueda estan en las tres variantes -> no son SXD,
   son el hueco detras de la rueda (pendiente). Banco de las pruebas pedidas: OKMV.off y EXH.off apenas cambian la media
   luna; EXH.off vuelve a romper la raya amarilla de abajo (EXH es necesario: el arreglo de holeS se apoya en el).
