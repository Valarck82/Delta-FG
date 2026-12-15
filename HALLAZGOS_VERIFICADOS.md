# Hallazgos verificados (Delta FG X, 15-dic)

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

## Abierto (comprobado que pasa; causa sin aislar)

- **5676 k4:** X sigue con más rotos arriba: 992 con el núcleo solo, frente a 786 de la Unificada. Está sin aislar.
- **Semáforo de 5676 k6 (dato medido):** el vector del juego (−66,8 px) casa con la imagen (error 20). El modelo de cámara con su profundidad predice −52,5 px (error 174), así que para el modelo el semáforo no es mundo quieto.
- **5654 k6:** X pierde abajo: 1654 con el núcleo solo, frente a 960 de la Unificada. Está sin aislar.

## Descartado (resultó falso o sin efecto; no repetir)

- **"El suelo bajo el motor está tapado en P y en C" (falso).** El suelo se ve en las dos; lo que falla es el vector (punto 2). Un relleno con "el mismo sitio de la pantalla" basado en esa idea no cambiaba nada y se quitó.
- **"Medir el giro solo dentro de la misma superficie basta para quitar el eco" (falso).** Por sí solo no cambió 5676 k4/k6. La causa era la definición de ocupación quieta (punto 8). El giro medido así sí se usa, dentro de ese arreglo.
