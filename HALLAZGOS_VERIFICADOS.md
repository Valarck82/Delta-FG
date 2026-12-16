# Hallazgos verificados (Delta FG X, X2, X3, X5 y X6, 15 y 16-dic)

Este archivo recoge solo lo que se ha comprobado con datos. Cada punto indica la captura, el píxel o la región, el número medido y cómo repetir la medida. Las hipótesis sin comprobar aparecen marcadas como **causa sin verificar**. Lo que resultó falso está en la última sección, para no repetirlo.

El código de Delta FG X (interpolador experimental aparte) **no está en GitHub**, por decisión del usuario, hasta que se pruebe en el juego. Aquí solo hay hallazgos y medidas. La Unificada (FG32) sigue siendo la referencia y no se ha tocado.

## Cómo se mide

- **Tripletes a 60 fps (con verdad).** Se interpola entre los reales k−1 y k+1, con el vector compuesto, y se compara con el real k. Ráfagas: 17803, 17814, 17829, 17896, 17846 y 17872, con k de 2 a 5.
  - Métrica: % de píxeles con error > 0,1 (PQ; mínimo en 3×3; HUD fuera), por bandas de filas 0–720 / 720–1080 / 1080–1440, más el error medio ×1023.
- **Parejas reales a 30 fps (sin verdad).** Ráfagas 5654, 5676, 5792, 5866 y 5879, con k de 1 a 6, en t = 0,5, frente a la imagen inventada por la Unificada en la GPU.
  - Métrica "rotos": un píxel está roto donde P y C, llevados por el vector del juego, coinciden (< 60/1023) y la salida queda a más de 120/1023 fuera de su rango (con margen 5×5).
  - Bandas: arriba (0–720), medio (720–1240) y abajo (1240–1440).
- **Ejecución.** Los shaders HLSL se ejecutan en la CPU, traducidos uno a uno. La DLL se compila con DXC a partir de los mismos fuentes.

## 1. El instante real de cada fotograma no es la mitad: un banco de tripletes tiene que usarlo

- El ritmo del juego no es exacto. En los tripletes, el instante ajustado del real k entre k−1 y k+1 vale, por ejemplo:
  - 17872 k4: 0,17
  - 17846 k3: 0,43
  - 17896 k4: 0,51
  - 17872 k5: 0,56
- Si el banco interpola siempre en t = 0,5, el error de tiempo se suma al del interpolador y la comparación deja de valer. En 17814 k2 el orden se invertía:
  - con t = 0,5 fijo: X 10,6 frente a la Unificada 7,6 (media);
  - con el t real: X 6,1 frente a la Unificada 9,8.
- Con el t real, el desplazamiento de las muestras de X coincide con la verdad: factor de escala 1,000 en P y en C.

## 2. El vector del juego viene mezclado en el suelo entre las ruedas

- **Dónde:** 17896 k4 (vista lateral, 180 km/h), píxeles (1490, 985), (1510, 995), (1480, 1000) y (1520, 975). Es el suelo debajo del motor.
- **Qué vale el vector:** el del juego en esos píxeles es ≈ (207, −55) px. El suelo libre de al lado, a la misma cercanía (cociente 1,04), lleva ≈ (377, −118).
- **Comprobación con la imagen** (diferencia media de un parche 13×13 entre C y P desplazado):
  - con el vector del juego: 345, 320, 299 y 209;
  - con un desplazamiento que sí casa: 34 a 42;
  - en el suelo libre (1450, 1000), el vector del juego casa: 42.
- **Conclusión:** ahí el vector del juego no lleva C a P.
- **En X:** esos píxeles quedan sin ruta, porque la mejor muestra lleva el vector mezclado (muestra de P a (104, −27) = la mitad de (207, −55)) y no pasa la validación. Es el origen de los trozos oscuros bajo el motor. En la Unificada salen trozos parecidos en el mismo sitio; no está medido por qué.
- **Causa sin verificar:** probablemente el vector de la moto se dilata o se mezcla con el del suelo cercano. Encaja con lo que ya vio FG31 ("profundidad y vector extendidos a celdas de suelo").

## 3. A 30 fps y 180 km/h, el suelo más cercano a la cámara se mueve ~5 % más que el vector del juego

- **Dónde:** 5866 k3, la flecha pintada abajo a la izquierda (media resolución x 150–350, y 560–680).
- **Prueba:** se deforma P con el vector del juego × s y se compara con C en los píxeles con detalle (gradiente en el 30 % superior).
  - En la flecha, el mejor valor es s = 1,05: error 49,6, frente a 86,5 con s = 1,00.
  - En el resto del suelo (x 600–1100, y 500–700), el mejor es s = 1,00 (25,8).
  - En la cebra lejana, el mejor es s = 1,01 (23,2 frente a 23,3).
- Un cambio de zoom global no lo explica. El mejor zoom extra es 0 en abajo‑centro, abajo‑derecha y arriba; solo abajo‑izquierda pide −0,015.
- **Consecuencia comprobada:** en esa zona, P y C no coinciden a lo largo del vector del juego, aunque las muestras caen exactamente donde él dice (menos de 1 px de diferencia, medido en (560, 1190): muestra de P en (704,4, 1116,7) y C (388,6, 1277,0) + vector (314,8, −159,0) = (703,4, 1118,0)).
- **Causa sin verificar:** puede ser imprecisión del vector o el desenfoque de movimiento del juego a esa velocidad.

## 4. Una capa que separa textura y luz con el paso bajo confunde pintura con sombra

Esto es de X, pero vale para cualquier "capa de luz" o "sombra".

- La capa de luz de X suponía imagen = textura (va con el suelo) × luz (va con la pantalla). Decidía "luz" cuando:
  - las dos muestras de la geometría tenían distinto paso bajo (eg grande);
  - y el mismo sitio de la pantalla era igual en P y C (es pequeño).
- En 5866 k3, en (470, 1225): eg = 0,44, es = 0,01 y la luz en los sitios de donde salen las muestras era estable (0,03). La regla disparaba y repintaba la flecha con la luz del asfalto: fantasmas. La diferencia era la del punto 3 (geometría desplazada), no luz.
- **Arreglo medido:** solo se considera luz si el movimiento de la propia imagen (flujo óptico) no explica P y C siguiendo al suelo. La sombra de la moto la sigue el flujo con el vector de la pantalla, no con el del suelo.

  | Caso | Antes | Después | Unificada |
  |---|---|---|---|
  | 5866 k3, rotos en la banda media | 2728 | 531 | 646 |
  | 5676 k1, rotos en la banda media | 1031 | 208 | 147 |
  | 17814 k2, banda media (sombra de la moto) | 0,11 % | 0,10 % | 0,47 % |

- En 5676 k1, X dibuja la raya que pasa bajo la sombra de la moto; la Unificada la borra. La métrica de rotos no tiene verdad ahí.

## 5. Contorno transparente de la moto de lado: arreglado en X dentro del núcleo

- **Causa:** la rueda gira deprisa y su vector del juego es la tangente del giro. Una muestra llevada por ese vector cae en otro sitio del neumático o fuera de él.
- **Arreglo en el núcleo:** dentro de la "ocupación quieta" (lo que sigue a la cámara está en el mismo sitio de la pantalla en P y en C), la composición tiene un candidato más: la misma posición de la pantalla.
- **Comprobado:**
  - En 17896 k2 a k5, los recortes muestran neumáticos sólidos y sin transparencia; el mapa de procedencia es blanco en las ruedas.
  - Bandas medias en 17896:

    | k | Núcleo solo | Con capas | Unificada |
    |---|---|---|---|
    | 2 | 0,95 % | 0,85 % | 1,23 % |
    | 3 | 1,03 % | 0,77 % | 1,24 % |
    | 4 | 0,91 % | 0,86 % | 1,09 % |
    | 5 | 0,50 % | 0,37 % | 0,51 % |

  - También en las parejas a 30 fps 5654 k3 y 5676 k3: ruedas sólidas.

## 6. El desenfoque del juego cambia entre fotogramas reales

- **Dónde:** 17896 k5, abajo a la izquierda (x 250–450, y 1160–1270).
- **Qué se ve:** el mismo punto del asfalto se ve nítido en k−1 (región x 600–800, y 1070–1180) y con estelas de desenfoque en k.
- Cualquier interpolador que copie de P pone asfalto nítido donde el real está desenfocado. Por eso X pierde en la banda baja de 17896 k4/k5 (2,09 % y 2,81 %, frente a 1,37 % y 2,20 % de la Unificada).
- En esa zona, la Unificada pinta un polígono oscuro de sombra con borde duro, y X no.

## 7. Giro brusco de cámara: la regla de corte no lo detecta

- **Dónde:** 17872 k4. Diferencia media ×1023: |k − (k−1)| = 136 y |k − (k+1)| = 191.
- De los 16 puntos de la regla de corte, solo 6 superan 0,35·ancho de movimiento. El umbral es 8, así que no se declara corte.
- Las dos salidas quedan rotas:
  - Unificada: 41 %, 46 % y 36 % por banda;
  - X: 46 %, 53 % y 38 %.
- En 17846 k2 a k4 y 17872 k5 sí se detecta el corte, y las dos copian la imagen real (salidas idénticas).

## 8. "Ocupación quieta" aceptaba objetos que se mueven: eco del coche y del semáforo

- **Qué fallaba:** la ocupación quieta debe recoger lo que no es mundo quieto y se queda en su sitio de la pantalla (la moto, sus ruedas). La prueba solo pedía que P viera el mismo objeto (misma cercanía y vector parecido) en ese mismo punto de la pantalla. Eso lo cumple cualquier objeto más ancho que su movimiento.
- **Casos comprobados:**
  - 5654 k3: un coche que circula al lado, con un vector de ≈ −70 px. X lo pintaba como mezcla de P y C en el mismo sitio, es decir, con eco. En el mapa de procedencia, el coche entero salía blanco.
  - 5676 k6: el semáforo de arriba a la izquierda. El 93 % de los píxeles rotos solo en X salían de ese candidato.
- **Arreglo en el núcleo:** entra en la ocupación quieta solo lo que tiene un vector por debajo de 1/4 del del mundo quieto en ese punto (o de 3 px), o lo que gira en su sitio. El giro se mide como el cambio del vector de una celda a la vecina, solo dentro de la misma superficie, porque en el borde de un objeto el vector salta y eso no es un giro. Además, el candidato "mismo sitio de la pantalla" exige que en x, P y C coincidan a escala gruesa (paso bajo, margen de 4 px, menos de 0,35 en log).
- **Datos de esa última prueba:** en las ruedas de la moto la superan casi todos los píxeles (no la superan el 0,1–1,7 %, en 5654 k3 y 17896 k2). En la zona del coche no la supera el 34,7 %.

  | Caso | Antes | Después | Unificada |
  |---|---|---|---|
  | 5654 k3, rotos arriba | 3877 | 3001 | 2737 |
  | 5676 k6, rotos arriba | 1056 | 476 | 465 |

  En 17896 las bandas medias no cambian (0,85 % y 0,86 % en k2 y k4) y las ruedas siguen sólidas.
- **Queda:** a las ruedas del coche les queda un eco pequeño. Giran y además se desplazan con el coche.

## 9. Resultados frente a la Unificada (versión final de hoy)

Las dos versiones comparten núcleo. "Con capas" añade la capa de luz y la capa pegada a la pantalla.

### Parejas a 30 fps (rotos)

| Versión | Total | Arriba | Medio | Abajo | Pierde en |
|---|---|---|---|---|---|
| Unificada | 123.552 | 35.796 | 38.159 | 49.597 | |
| Núcleo solo | 57.863 (−53 %) | 34.195 | 16.592 | 7.076 | 4 de 30: 5654 k6, 5676 k4, 5676 k6 (+28), 5866 k5 (+55) |
| Con capas | 74.227 (−40 %) | 33.993 | 24.479 | 15.755 | 6 de 30 |

### Tripletes a 60 fps (media ×1023)

| Triplete | Unificada | Núcleo solo | Con capas |
|---|---|---|---|
| 17803 k2 | 9,3 | 8,1 | 8,2 |
| 17803 k3 | 7,6 | 6,4 | 6,4 |
| 17803 k4 | 10,6 | 8,2 | 8,5 |
| 17803 k5 | 19,3 | 18,2 | 18,7 |
| 17814 k2 | 9,8 | 5,9 | 5,9 |
| 17814 k3 | 6,3 | 5,7 | 5,4 |
| 17814 k4 | 7,4 | 6,3 | 5,9 |
| 17814 k5 | 8,5 | 6,9 | 6,6 |
| 17829 k2 | 10,6 | 9,7 | 9,8 |
| 17829 k3 | 14,2 | 11,1 | 11,2 |
| 17829 k4 | 21,2 | 14,3 | 14,4 |
| 17829 k5 | 19,4 | 13,1 | 13,0 |
| 17896 k2 | 9,5 | 8,7 | 8,7 |
| 17896 k3 | 11,4 | 10,0 | 10,0 |
| 17896 k4 | 11,9 | 10,8 | 11,0 |
| 17896 k5 | 11,2 | 10,7 | 10,7 |

Por bandas, el núcleo solo pierde en:
- la sombra de la moto vista desde atrás: banda media de 17814, k2 a k5, con 0,56 / 0,66 / 0,87 / 0,95 %, frente a 0,47 / 0,14 / 0,32 / 0,46 % de la Unificada (con capas: 0,10 / 0,12 / 0,24 / 0,31 %);
- la banda baja de 17896 k4/k5 (punto 6);
- 17803 k2 abajo (0,31 % frente a 0,16 %);
- los giros de cámara 17846 k5 y 17872 k3/k4 (punto 7).

## 10. El banco en CPU da lo mismo que la DLL en el juego

- **Qué se comparó:** las ráfagas que el usuario capturó en el juego con las DLL del 15-dic.
  - `DeltaFGX_nucleo`: ráfagas 31580, 31591, 31626 y 31661.
  - `DeltaFGX`: ráfagas 31682 y 31700.
  - Son 6 parejas por ráfaga, 36 en total. Están en `capturas_x/` de esta rama.
- **Cómo:** se ejecutan los mismos fuentes en la CPU con las entradas guardadas en la ráfaga. El resultado se compara con la imagen que la GPU inventó y guardó en la misma ráfaga.
- **Resultado:**
  - La diferencia media |GPU − CPU| va de 0,5 a 8,4 /1023, con mediana 2,3.
  - En 29 de las 36 parejas, menos del 0,9 % de los píxeles de cada banda difiere en más de 0,1. Las 7 restantes son las escenas más caóticas: 31700 k1/k3/k4, 31591 k2/k3/k6 y 31626 k6, con hasta un 2,7 %.
  - Los rotos casi no cambian:

    | Pareja | GPU (arriba, medio, abajo) | CPU (arriba, medio, abajo) |
    |---|---|---|
    | 31682 k1 | 6658, 2599, 3396 | 6629, 2569, 3376 |
    | 31700 k4 | 31752, 21576, 679 | 31768, 21947, 667 |

- **Conclusión:** lo que falla en el juego está en el interpolador, no en la DLL ni en cómo se le pasan los datos. Si el banco no lo veía, era porque no tenía esas escenas: el personaje girando sobre la cebra y la moto rápida junto a la cebra.

## 11. Siluetas oscuras ("transparencia") junto al personaje y la moto: el flujo óptico entraba en las zonas que se destapan. Arreglado en el núcleo

- **Dónde:**
  - 31700 k1 y k4: el personaje girando sobre el paso de cebra.
  - 31682 k3: la moto.
- **Qué se ve:** siluetas oscuras del personaje sobre las rayas blancas, a los lados. Imagen: `/mnt/project-files/delta_fgx/analisis/05_siluetas_arregladas_31700.jpg`. Columnas: P, antes, ahora y C.
- **Vista 1 (procedencia):** las siluetas salen en violeta (flujo óptico), justo en la zona de la silueta.
- **Causa (en el código de la composición):** en la rama de un solo lado, donde en t solo P o solo C ve ese punto, mandaba el flujo óptico si "explicaba P y C".
  - En una zona que se destapa, P y C no pueden ver lo mismo. Lo que el flujo encuentra ahí es una coincidencia falsa: asfalto con asfalto en otro sitio.
  - Por eso la silueta sale con el color del asfalto, oscura sobre la raya blanca.
- **Arreglo:** una condición en esa rama de la composición.
  - Si el otro lado está tapado por algo más cercano, el flujo no entra y manda la geometría de un lado. "Tapado" quiere decir que la profundidad del otro lado está más cerca que la superficie elegida, con margen ZREL.
  - Excepción: el flujo sí entra si se mueve con lo que tapa (punto 12).
- **Medido:**
  - Píxeles de flujo (violeta en la vista 1) en 31700:

    | Pareja | Antes | Ahora |
    |---|---|---|
    | k1 | 161.941 | 80.129 |
    | k4 | 225.624 | 95.976 |

    Pasan a solo P o solo C (naranja y azul).
  - La salida cambia (> 0,1) en el 2,5 % de los píxeles en k1 y en el 3,1 % en k4, alrededor del personaje.
  - En 31682 k3 también mejora (visual).
  - En los tripletes a 60 fps no hay regresión (punto 14).
- **Por qué la métrica de rotos no lo veía:** solo cuenta donde P y C coinciden a lo largo del vector del juego. En una zona que se destapa no coinciden, así que es ciega justo ahí. La prueba de este punto es la imagen y la vista 1.

## 12. Postes y troncos con desenfoque de movimiento: ahí el flujo sí acierta, porque la estela se mueve con lo que tapa

- **Qué pasó:** con la condición del punto 11 sola ("tapado, entonces sin flujo"), empeoraba la banda alta de 17803 (postes y árboles).
- **Causa:** el desenfoque de movimiento del juego pinta la estela del poste fuera de la silueta de la profundidad. Ahí el otro lado está tapado, y aun así el flujo acierta, porque la estela se mueve con el poste.
- **Arreglo:** el flujo vuelve a entrar si se mueve con lo que tapa, es decir, si |flujo − vector de lo que tapa| < VTOL·|vector| + VTOL_B.
  - Se probó también aceptar el flujo que se mueve con el fondo: mismo resultado.
  - Se dejó solo "con lo que tapa": si se mueve con el fondo, es la misma muestra que ya da la geometría de un lado.
- **Atribución:** con una variante por cambio. La malla del punto 13 sola es neutra, y la condición sola da lo mismo que la condición con malla.

  | Variante | 17803 k2 arriba | 17803 k3 arriba | Media k2 | Media k3 |
  |---|---|---|---|---|
  | 15-dic | 1,72 % | 0,59 % | 8,1 | 6,4 |
  | Solo malla | 1,73 % | 0,60 % | 8,1 | 6,5 |
  | Solo condición "tapado" (sin malla) | 1,94 % | 0,74 % | 8,3 | 6,6 |
  | Malla + "tapado" | 2,00 % | 0,77 % | 8,4 | 6,7 |
  | Malla + "tapado" salvo estela (con lo que tapa o con el fondo) | 1,76 % | 0,62 % | 8,1 | 6,5 |
  | **Malla + "tapado" salvo estela (solo con lo que tapa; entregado)** | **1,76 %** | **0,62 %** | **8,1** | **6,5** |

- **Mismo arreglo en 31700:** la salida entregada y la de "malla + tapado" difieren solo en el 0,13 % (k1) y el 0,26 % (k4) de los píxeles. Las siluetas siguen arregladas.

## 13. La proyección 2×2 de X ensanchaba lo cercano una celda. Sustituida por una malla; el efecto medido es pequeño

- **Comprobado en el código del 15-dic** (`footprint`, `splatZ` y `splatV`): cada celda proyectada se escribía en las 4 celdas de alrededor del punto destino (floor(d) y +1 en x e y), aunque alguna no tuviera solapamiento.
  - Como gana lo más cercano, un objeto cercano crecía hasta una celda (2 px a resolución completa) sobre el fondo, hacia la derecha y abajo.
  - Es lo mismo que FG31 diagnosticó y limitó con `coversCell` (< 0,75).
- **Probado `coversCell` 0,75 en X:** 55.362 rotos frente a 57.863 en las 30 parejas. Pierde en las mismas 4 parejas.
- **Sustituida por una malla** (`MALLA=1`):
  - Cada celda se pone en su centro proyectado.
  - Las celdas vecinas de la misma superficie (|log(za/zb)| < ZREL) se unen en dos triángulos, que se rasterizan por centros de celda, como en un rasterizador.
  - Un triángulo de más de `TRI_MAX` = 4 celdas de lado no se dibuja: es un borde de objeto estirado.
  - Así no hay ensanche, ni huecos donde la superficie se estira poco.
- **Medido:** neutro en verdad (17803 k2: 1,73 % frente a 1,72 %), y no cambia las siluetas de 31700.
  - **Las siluetas grandes no venían de aquí, sino del punto 11.**
  - La malla se deja porque es la forma correcta de proyectar y no empeora nada de lo medido.

## 14. Resultados de DeltaFGX2 (núcleo) frente al 15-dic y a la Unificada

### Tripletes a 60 fps (media ×1023)

| Triplete | Unificada | Núcleo 15-dic | DeltaFGX2_nucleo |
|---|---|---|---|
| 17803 k2 | 9,3 | 8,1 | 8,1 |
| 17803 k3 | 7,6 | 6,4 | 6,5 |
| 17803 k4 | 10,6 | 8,2 | 8,4 |
| 17803 k5 | 19,3 | 18,2 | 18,1 |
| 17814 k2 | 9,8 | 5,9 | 6,0 |
| 17814 k3 | 6,3 | 5,7 | 5,8 |
| 17814 k4 | 7,4 | 6,3 | 6,4 |
| 17814 k5 | 8,5 | 6,9 | 7,0 |
| 17829 k2 | 10,6 | 9,7 | 9,8 |
| 17829 k3 | 14,2 | 11,1 | 11,3 |
| 17829 k4 | 21,2 | 14,3 | 14,4 |
| 17829 k5 | 19,4 | 13,1 | 13,2 |
| 17896 k2 | 9,5 | 8,7 | 8,8 |
| 17896 k3 | 11,4 | 10,0 | 10,1 |
| 17896 k4 | 11,9 | 10,8 | 10,9 |
| 17896 k5 | 11,2 | 10,7 | 10,8 |

- Los 16 quedan a ±0,2 del 15-dic y siguen por debajo de la Unificada.
- **Pequeña regresión medida:** la banda media de 17814 (sombra de la moto vista desde atrás) pasa de 0,56 / 0,66 / 0,87 / 0,95 % a 0,68 / 0,74 / 1,02 / 1,03 % (k2 a k5).
  - En k4 y k5, la malla sola no la cambia (0,87 % y 0,94 %), y la condición "tapado" sola sí (0,93 % y 1,02 %): viene sobre todo de la condición del punto 11.
  - Está sin aislar dentro de la condición.
- Los giros de cámara 17846 y 17872 dan los mismos números que el 15-dic (punto 7).

### Parejas a 30 fps (rotos)

| Versión | Total | Arriba | Medio | Abajo | Pierde en |
|---|---|---|---|---|---|
| Unificada | 123.552 | 35.796 | 38.159 | 49.597 | |
| Núcleo 15-dic | 57.863 | 34.195 | 16.592 | 7.076 | 4 de 30: 5654 k6, 5676 k4, 5676 k6, 5866 k5 |
| **DeltaFGX2_nucleo** | **53.052 (−57 % frente a la Unificada; −8 % frente al 15-dic)** | 29.699 | 16.342 | 7.011 | 1 de 30: 5676 k4 (984 frente a 804) |

- Las tres parejas que dejó de perder: 5654 k6 (5.596 frente a 5.689), 5676 k6 (445 frente a 465) y 5866 k5 (2.049 frente a 2.138).
- La mejora está sobre todo en la banda de arriba (34.195 → 29.699).
- Recuerda que esta métrica es ciega en las zonas que se destapan (punto 11).
- `DeltaFGX2` (con capas) no se ha vuelto a medir después de este cambio.

## 15. Lectura del código de los arreglos de ChatGPT (FG29, FG31): juicio, no medida

- **FG31 `source`** (leer profundidad y vector del mismo texel): es un arreglo de raíz. X ya lo hacía.
- **FG31 `coversCell`** (|celda − proyectado| < 0,75): el diagnóstico es de raíz (punto 13), pero el umbral está a mano. Lo correcto es rasterizar por cobertura del centro de la celda, que es lo que hace la malla.
- **El resto de FG31** (`directSurface`, `singleSurface`, `resolveCoveredBackground`, `resolveStationaryAppearance`, recuperación RGB): son arreglos por caso sobre el resultado, no cambian cómo se proyecta ni cómo se compone.
- **FG29 "Silueta única":** tapa el síntoma. En X, el equivalente de base es la ocupación quieta con el candidato "mismo sitio de la pantalla" (puntos 5 y 8).

## Fallos de Claude / no repetir (16-dic, prueba del usuario en el juego con X6)

Vídeo del usuario: `Videocaptura de pantalla_20261215_234032.mp4`. Sus palabras: "no arreglaste nada, el borde lo sigo viendo, parece que depende el angulo en que pones la camara se ve más [...] pero la moto, la sombra y cuando la moto pasa por las lineas de transito se ven peor, y tambien el velocimetro de la moto se duplica".

- **El banco dijo que mejoraba y el juego lo contradice.** Los puntos 16 y 17 (X5 y X6) mejoraban en tripletes, parejas y recortes del banco, pero en el juego:
  - el marco de la esquina de abajo a la izquierda **sigue**, y se ve más según el ángulo de la cámara: `FLUJO_GEO` y la transición de 64 px (`RAMPA_ON`) **no lo arreglan**;
  - **X6 empeora frente a X3 y a la Unificada**: la moto, su sombra, la moto al pasar por las líneas del suelo, y el velocímetro de la moto se duplica.
- **No te fíes de los números del banco sin comprobarlo en el juego.** El banco reproduce la GPU en las ráfagas guardadas (punto 10), pero unas pocas ráfagas no representan lo que el usuario ve en movimiento. Toda mejora se valida con un vídeo del usuario antes de darla por buena.
- **Errores de diagnóstico de Claude:** dijo que el marco era un desfase de 2–4 px de P (falso, punto 16), que la moto duplicada venía de la ocupación quieta (falso, punto 17) y luego dio el marco por arreglado con medidas del banco (el juego dice que no).
- La causa del marco sigue sin aislar. Los puntos 16 y 17 quedan como "probado en el banco, rechazado en el juego". La versión de referencia para comparar sigue siendo X3 / la Unificada.

## 16. Marco azul de la esquina de abajo a la izquierda y desgarro de la cebra: flujo sobre geometría verificada y cambio brusco de lado (X5)

- **Lo que ve el usuario:** en el juego, un marco transparente con la forma de la franja azul de la vista 1 (solo P) en la esquina de abajo a la izquierda (vídeo 215411, imagen `capturas_x/analisis/09_marco_azul_215411.jpg`).
- **Corrección de un diagnóstico mío anterior (era falso):** dije que el lado de P llegaba 2 a 4 px tarde y que la profundidad de P de 17803 iba un 1,4 % desviada. En parejas reales del juego (5866_3, 5792_3, 5654_3, 31661_4) la profundidad de P casa con el modelo de cámara al 0,1–0,2 % y la ida y vuelta es exacta. Ese desfase lo crea el banco de tripletes al componer vectores; no está en el juego. Ver "Descartado".
- **Causa 1 (medida en 31661_4):** donde las dos imágenes ven el suelo (ruta "las dos"), el flujo óptico (a media resolución) sustituía a la geometría de una superficie quieta verificada aunque se moviera casi igual: mediana 18 px de diferencia sobre |v| = 402 (4,5 %) en la raya amarilla; 13,9 px (14,5 %) en la banda de arriba de 17896. Casa P y C "mejor" solo porque cada imagen real tiene distinto desenfoque de movimiento. Rompe los bordes de lo pintado: raya amarilla cortada y trozos sueltos en el borde de la franja (imagen `capturas_x/analisis/12_esquina_31661_X3_vs_X5.jpg`).
  - **Arreglo (`FLUJO_GEO`, solo en la ruta "las dos"):** en una superficie de mundo quieto verificada, si el flujo se mueve como la geometría (dentro de `VTOL`), manda la geometría. La luz que va con la pantalla sigue entrando por `matchLight` (va después en el código).
  - Aplicarlo también donde solo un lado ve el punto empeoraba la pared borrosa de la vista lateral (17896 arriba 0,34 → 0,50 %): ahí el flujo sí acierta (punto 12). Por eso solo en "las dos".
- **Causa 2:** en el borde de la franja, el paso de "las dos" a "solo uno" era brusco. P y C nunca coinciden del todo, así que un cambio brusco dibuja una línea.
  - **Arreglo (`RAMPA_ON`, `RAMPA_BORDE 64`):** el peso de cada lado baja de forma continua en los 64 px junto al borde de la pantalla. **Ojo: el usuario puede verlo como un apaño.** Es una transición gradual con un ancho elegido a mano; en la verdad es neutra (±0,07 puntos). Si se quiere quitar, se puede probar `RAMPA_ON 0` con `FLUJO_GEO 1`.
- **Verdad a 60 fps, X3 → X5 (media ×1023):** 17803 k2–k5 8,2/6,5/8,4/18,0 → 8,0/6,4/8,2/17,6; 17829 9,9/11,3/14,4/13,4 → 9,8/11,1/14,1/13,4; 17896 8,7/9,9/10,8/10,7 → 8,8/10,0/10,9/10,7; 17814 igual. Banda media: 17803 k2 0,29 → 0,12 %, k3 0,58 → 0,36 %; 17829 k4 1,26 → 1,04 %. Lo peor: subidas de hasta 0,07 puntos en la banda de arriba (17829 k5 2,82 → 2,89 %).
- **Casos de ChatGPT con X5:** 31700 (izq 0, der 1, puntos 1, manga 628, manga2 314, pelo 127) idéntico a X3. Sombra de la moto vista desde atrás (17814, banda media 0,11/0,15/0,24/0,29 %) igual. Desgarro de la cebra de 31580 k1: zona con error > 0,15 del 2,86 % al 1,94 %; píxeles de flujo en la zona 10.518 → 391. Es el mismo mecanismo que la causa 1.
- **Parejas a 30 fps (rotos):** X3 56.176, X5 57.510 (+2,4 %, sobre todo banda media). Pierde las mismas dos que X3 (5654 k6, 5676 k4). Recuerda que esta métrica premia que P y C coincidan, que es justo lo que el flujo forzaba.

## 17. Moto duplicada "delante de sí misma", transparente: la imagen anterior proyectada en línea recta (X6)

- **Lo que ve el usuario:** "como si la parte trasera y delantera de la moto se duplicaran delante de ella misma, pero solo de color transparente". Vídeo 224505, fotogramas 23–24 (`capturas_x/analisis/11_moto_duplicada_video_224505.jpg`), y ráfaga 44919 de `DeltaFGX3_nucleo` (en `capturas_x/DeltaFGX3_nucleo/`, 7 parejas seguidas, moto de lado).
- **El banco reproduce el juego en esa ráfaga:** pareja 3, recorte de la moto: |GPU − CPU| mediana 0,0005, p99 0,025.
- **Qué son los píxeles de la copia (medido píxel a píxel):** píxeles oscuros alrededor de las ruedas donde P(x) y C(x) son suelo. Son ruta "solo P" con superficie de P (tipo 2). Su origen en P es goma de la rueda (cercanía 0,0185–0,019, luminancia 0,03–0,13) llevada a t por 0,54 × (−vector anterior). Ejemplo: x1116 y1015, origen bp − x = (+14,2, +21,1), vector anterior allí (+26,5, +38,3).
- **Causa:** para lo que no es mundo quieto, `forwardP` supone velocidad constante (−vector del fotograma anterior). La goma de una rueda que gira va en círculo; seguir la cuerda en línea recta la saca del círculo y la deja sobre el suelo, detrás de la rueda trasera y delante de la delantera. Lo mismo pasa si el objeto acelera o frena. Las ruedas en sí (ocupación quieta, blanco en la vista 1) están bien.
- **Arreglo (`AVANCE_VERIF`, en `surfacesCP` y `splatCell`):** C sí mide qué hay en el sitio previsto. Si allí ve algo claramente más lejos que el punto (fuera de `ZREL`), el punto no puede estar allí (nada que esté detrás lo tapa): la previsión es falsa y P no proyecta ese punto. Lo dibujan la superficie de C y lo que ven las dos imágenes. Si C ve algo más cerca, el punto puede estar tapado y se queda. El mundo quieto (modelo de cámara) no cambia. No añade lecturas de memoria en la GPU (`zcf` ya se leía).
- **Resultado (píxeles oscuros junto a la moto donde P y C son suelo; entre paréntesis, los de ruta "solo P"):**

  | Pareja | X3 (juego) | X6 |
  |---|---|---|
  | 1 | 1.834 (1.226) | 727 (119) |
  | 2 | 1.157 (630) | 633 (107) |
  | 3 | 1.409 (503) | 1.072 (166) |
  | 4 | 1.277 (1.026) | 376 (125) |
  | 5 | 1.716 (656) | 1.184 (100) |
  | 6 | 2.631 (1.776) | 1.103 (246) |

  Imagen: `capturas_x/analisis/13_ruedas_44919_X3_vs_X6.jpg`.
- **Lo que queda:** bajo el motor, entre las ruedas, la raya blanca sale rota en tiras (ruta "ninguno", 55–751 px por pareja, sin cambio). Ninguna de las dos imágenes ve ese suelo en su sitio: el suelo se mueve ~300 px por fotograma y las ruedas lo tapan en P y en C. Sin verificar si se puede hacer mejor.
- **Regresiones de X6 (medidas):**
  - 31700: izq 0, der 1, puntos 1, manga 628, manga2 314, pelo 127, igual que X3 y X5.
  - 31580 k1 (cebra): 1,94 % con error > 0,15, igual que X5 (X3: 2,86 %).
  - 16 tripletes con verdad: iguales a X5 a ±0,02 puntos por banda; ninguna media sube. 17814 arriba 0,31/0,28 → 0,29/0,26 % (k2/k4); 17896 medio 0,80 → 0,77 % (k2).
  - 30 parejas a 30 fps (rotos): X3 56.176, X5 57.510, **X6 54.728** (−2,6 % frente a X3; banda de abajo 6.593 → 5.499). Pierde las mismas dos que X3 (5654 k6, 5676 k4).

## 18. Coste en GPU de X3 frente a la Unificada

| Pase | X3 (ms) | Unificada (ms) |
|---|---|---|
| Total | 8,45 | 4,90 |
| Ajuste del modelo de cámara | 2,51 | 0,15 |
| composeA | 3,50 | 2,05 |
| Proyección | 1,12 | 0,15 |

Todo es trabajo del núcleo; no hay pases añadidos como parche.

## Abierto (comprobado que pasa; causa sin aislar)

- **31700 k4, en DeltaFGX2:**
  - Falta parte de la chaqueta negra. Sus celdas son de superficie de C (tipo 1). Está sin aislar.
  - Quedan manchas blancas pequeñas a la derecha del personaje. Salen igual con y sin la condición del punto 11; casi todas son flujo con los dos lados.
- **Trazos finos oscuros en el contorno del personaje** (31700): quedan después del punto 11. Están sin aislar.
- **31580 k1:** desgarro poligonal en la cebra: aislado y arreglado en X5 (punto 16).
- **Bordes dentados en los neumáticos.** La parte de fuera de la rueda era la copia del punto 17 (arreglada en X6); el resto, sin aislar.
- **Suelo bajo el motor** (punto 17): ruta "ninguno", raya blanca en tiras.
- **5676 k4:** X sigue con más rotos arriba: 957 con DeltaFGX2_nucleo (992 el 15-dic), frente a 786 de la Unificada. Está sin aislar.
- **Semáforo de 5676 k6 (dato medido):** el vector del juego (−66,8 px) casa con la imagen (error 20). El modelo de cámara con su profundidad predice −52,5 px (error 174), así que para el modelo el semáforo no es mundo quieto.
- **5654 k6:** X pierde abajo: 1.606 con DeltaFGX2_nucleo (1.654 el 15-dic), frente a 960 de la Unificada; en el total ya gana. Está sin aislar.

## Descartado (resultó falso o sin efecto; no repetir)

- **"El suelo bajo el motor está tapado en P y en C" (falso).** El suelo se ve en las dos; lo que falla es el vector (punto 2). Un relleno con "el mismo sitio de la pantalla" basado en esa idea no cambiaba nada y se quitó.
- **"Medir el giro solo dentro de la misma superficie basta para quitar el eco" (falso).** Por sí solo no cambió 5676 k4/k6. La causa era la definición de ocupación quieta (punto 8). El giro medido así sí se usa, dentro de ese arreglo.
- **"El ensanche de la proyección 2×2 explica las siluetas oscuras junto al personaje" (falso).** Al quitarlo con la malla (punto 13), las siluetas de 31700 siguen igual. Venían del flujo en las zonas que se destapan (punto 11).
- **"`flags = 0` en la cabecera de la ráfaga quiere decir que la DLL del juego tiene apagada una pasada" (falso).** Las constantes de la cabecera se copian antes de poner `flags`, así que ese 0 no prueba nada. La GPU y el banco dan lo mismo (punto 10).
- **"El marco azul es la franja de P llegando 2 a 4 px tarde; la profundidad de P de 17803 va un 1,4 % desviada" (falso).** Es un artefacto del banco de tripletes al componer vectores. En parejas reales, 0,1–0,2 % (punto 16).
- **"La moto duplicada viene de la ocupación quieta, que mezcla P(x) y C(x) en el mismo sitio" (falso).** Las ruedas en ocupación quieta salen bien; la copia es la superficie de P fuera de la rueda (punto 17).
- **Catmull-Rom en las muestras finales y suavizado bilineal del vector ganador (X4) (sin efecto o peor).** Más nitidez, pero la verdad empeora en todos los tripletes (media +0,1 a +0,3; banda de abajo hasta +0,25 puntos).
