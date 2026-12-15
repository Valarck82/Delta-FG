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

    | k | X | Unificada |
    |---|---|---|
    | 2 | 0,84 % | 1,23 % |
    | 3 | 0,74 % | 1,24 % |
    | 4 | 0,84 % | 1,09 % |
    | 5 | 0,29 % | 0,51 % |

  - También en las parejas a 30 fps 5654 k3 y 5676 k3, con la misma versión: ruedas sólidas.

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

## 8. Resultados de Delta FG X frente a la Unificada

### X completo (núcleo + capa de luz + capa pegada)

**Parejas a 30 fps:** 76.696 rotos en total, frente a 123.552 de la Unificada (−38 %).

| Banda | X | Unificada |
|---|---|---|
| arriba | 36.360 | 35.796 |
| medio | 24.581 | 38.159 |
| abajo | 15.755 | 49.597 |

X pierde en 8 de 30 parejas: 5654 k3 y k6; 5676 k1, k2, k4, k5 y k6; 5866 k5. Casi todo es la banda de arriba en 5676.

**Tripletes a 60 fps (media ×1023):**

| Triplete | X | Unificada |
|---|---|---|
| 17803 k2 | 8,2 | 9,3 |
| 17803 k3 | 6,5 | 7,6 |
| 17803 k4 | 8,7 | 10,6 |
| 17803 k5 | 19,2 | 19,3 |
| 17814 k2 | 5,9 | 9,8 |
| 17814 k3 | 5,5 | 6,3 |
| 17814 k4 | 5,9 | 7,4 |
| 17814 k5 | 6,6 | 8,5 |
| 17829 k2 | 9,8 | 10,6 |
| 17829 k3 | 11,2 | 14,2 |
| 17829 k4 | 14,3 | 21,2 |
| 17829 k5 | 13,1 | 19,4 |
| 17896 k2 | 8,8 | 9,5 |
| 17896 k3 | 10,0 | 11,4 |
| 17896 k4 | 11,1 | 11,9 |
| 17896 k5 | 10,7 | 11,2 |

En los giros de cámara (17846, 17872) las dos salen rotas. X sale igual o mejor, salvo en 17872 k4 (punto 7).

### Núcleo solo (sin capa de luz ni capa pegada)

- En los tripletes, las medias son prácticamente iguales a X completo.
- Pierde en la sombra de la moto vista desde atrás. Banda media de 17814, k2 a k5:

  | k | Núcleo | X completo | Unificada |
  |---|---|---|---|
  | 2 | 0,56 % | 0,10 % | 0,47 % |
  | 3 | 0,67 % | 0,12 % | 0,14 % |
  | 4 | 0,87 % | 0,24 % | 0,32 % |
  | 5 | 0,95 % | 0,31 % | 0,46 % |

## Abierto (comprobado que pasa; causa sin aislar)

- **5654 k3 (pareja a 30 fps):** el coche blanco que circula arriba a la izquierda sale con eco en X (una copia transparente desplazada). La Unificada lo dibuja limpio. Es parte de la pérdida de X en la banda de arriba de 5654.
- **5676 k4, k5 y k6:** X tiene más rotos arriba (1004, 939 y 1056, frente a 786, 463 y 465 de la Unificada). En k6, el 93 % de esos píxeles salen del candidato "mismo sitio de la pantalla" (ocupación quieta), en el semáforo de arriba a la izquierda.
  - Medido: el vector del juego del semáforo (−66,8 px) casa con la imagen (error 20); el modelo de cámara con su profundidad predice −52,5 px (error 174). Para el modelo, el semáforo no es mundo quieto.
  - Sin aislar: por qué gana el candidato de la pantalla.

## Descartado (resultó falso o sin efecto; no repetir)

- **"El suelo bajo el motor está tapado en P y en C" (falso).** El suelo se ve en las dos; lo que falla es el vector (punto 2). Un relleno con "el mismo sitio de la pantalla" basado en esa idea no cambiaba nada y se quitó.
- **"El giro de la rueda se detecta por el gradiente del vector entre celdas vecinas" (sin efecto donde se sospechaba).** En el borde de un objeto el gradiente también es grande. Medirlo solo dentro de la misma superficie no cambió 5676 k4/k6, así que la pérdida de arriba en 5676 tiene otra causa, todavía sin aislar.
