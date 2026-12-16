# De dónde salen las transparencias (diagnóstico, 16-dic)

Sin cambios de código. Solo medidas sobre lo que ya había: el vídeo nuevo con la vista 1 de FGX7/FGX8 (`Videocaptura de pantalla_20261216_004510.mp4`), el vídeo de X6 (`..._20261215_234032.mp4`), la ráfaga `31682` de DeltaFGX (rama `claude/project-thread-r56u0d`, `capturas_x/DeltaFGX/`) y el código de X6 y de la Unificada.

## Resumen

**Comprobado:**

- Las transparencias del borde y de la moto están en el límite de las zonas que el fotograma inventado solo puede sacar de **una** de las dos imágenes reales (zonas "solo P" o "solo C" de la vista 1).
- En esas zonas el juego no da el movimiento P→C. Sus vectores son solo de los píxeles de C, así que lo que solo ve P hay que colocarlo con un movimiento calculado, no medido.
- En la ráfaga 31682, dentro de la franja "solo P", P queda colocado unos 20–40 px más arriba de lo que corresponde. En el límite de la franja se ve una costura recta: eso es el marco.
- La Unificada también tiene que rellenar esas zonas con un solo lado. Por eso falla en los mismos sitios.

**Sin aislar:** cuál de las dos formas de colocar P da el error en la franja.

- `forwardP` (`nucleo.hlsl:365`) usa el inverso del modelo 0 (el movimiento P→C de verdad) solo si P pasa la prueba de mundo quieto.
- Si no la pasa, usa velocidad constante: el vector del fotograma anterior. Eso se equivoca hasta un 26 % aquí, porque la cámara de la moto cambia mucho de movimiento entre fotogramas (punto 2).
- Las dos candidatas son: (a) en la franja falla la prueba y entra la velocidad constante; o (b) el modelo 0 no acierta cerca del borde (como en el hallazgo 3, 5 % abajo a la izquierda). La prueba que lo decide está al final.

**La sombra de la moto es otro caso:** el vector del juego es el del suelo, y la sombra se queda con la moto (punto 4).

## 1. El marco del borde es la franja "solo P", y esa franja existe de verdad

- **Imagen:** `diagnostico_16dic/04_vista1_FGX8_franjas_004510.jpg`. Es un fotograma inventado del vídeo 004510 (en ese vídeo, los inventados salen con la vista 1 y los reales con la imagen normal).
- **Franja de abajo:** azul, con el borde de arriba **recto**.
- **Franja de la izquierda:** azul, en cuña.
- **Por qué tiene esa forma:** es la que da la geometría al avanzar sobre el suelo. En el suelo, cada fila de la pantalla está a una misma distancia de la cámara, así que el movimiento vertical es igual en toda la fila y el borde de la franja de abajo sale recto. En la columna del borde izquierdo la distancia cambia con la altura, así que la franja sale en cuña.
- **Qué es la franja:** el trozo de suelo que en el instante t aún está en pantalla, pero que en C ya se ha salido.
- **Su anchura:** vale (1 − t)·|v| en el borde. Con la cámara más inclinada hacia el suelo, el suelo cercano de abajo a la izquierda va más rápido y la franja se ensancha. Eso explica que "depende del ángulo de la cámara".
- **Conclusión:** no es un desfase, ni un error de coordenadas, ni un fallo de la imagen sin HUD.

## 2. La cámara cambia mucho de movimiento de un fotograma real al siguiente

Mediana del vector del juego (px a resolución completa) en las 7 parejas seguidas de `31682`:

| Pareja | Arriba (cielo/edificios) | Suelo abajo a la derecha (x, y) | Suelo abajo a la izquierda (x, y) |
|---|---|---|---|
| 0 | −96 | (−525, +29) | (−667, +60) |
| 1 | −112 | (−515, +13) | (−640, +58) |
| 2 | −167 | (−464, −25) | (−572, +69) |
| 3 | −210 | (−551, −65) | (−630, +66) |
| 4 | −275 | (−563, −117) | (−560, +50) |
| 5 | −146 | (−570, −114) | (−396, −51) |
| 6 | −122 | (−568, −120) | (−337, −78) |

- De la pareja 2 a la 3, el movimiento de arriba crece un 26 %, y el vertical de abajo a la derecha pasa de −25 a −65 px.
- Cualquier regla que coloque P con el movimiento del fotograma anterior se equivoca en decenas de píxeles. Es el retroceso a velocidad constante de `forwardP` (`return -back`), que usan las ruedas, la moto y lo que no pase la prueba de mundo quieto.
- Esto confirma y amplía el hallazgo 1 (el ritmo del juego no es regular).

## 3. En el juego, la costura está justo en el borde de la franja

- **Imagen:** `diagnostico_16dic/01_costura_franja_31682_p3_P_salida_C.jpg`. Es la salida de la GPU de la pareja 3 (en medio), entre P (arriba) y C (abajo), en el borde derecho, que en esa escena es la franja "solo P".
- **Qué se ve:** una línea diagonal recta. A la derecha de la línea, las rayas de la cebra saltan respecto a la izquierda.
- **Dónde está la línea:** coincide con el borde de la zona donde la muestra de C cae fuera de la pantalla (verde en `diagnostico_16dic/03_zonas_un_solo_lado_31682_p3.jpg`).
- **Medida aproximada del desplazamiento vertical.** Es el que hace que salida(x) ≈ P(x + d), comparado con el esperado −0,5·vector de C. Lo horizontal no es fiable, porque las rayas están borrosas a lo largo de x.

  | Zona | Medido | Esperado |
  |---|---|---|
  | Dentro de la franja | −28, −52 y −75 px | −23, −29 y −34 px |
  | Fuera de la franja | −25 y −37 px | −19 y −25 px |

  Dentro de la franja, P queda colocado 20 a 40 px más arriba. Es una medida ruidosa (error del parche 66–142).

## 4. Sombra de la moto: el vector del juego es el del suelo, y la sombra va con la moto

- **Imagen:** `diagnostico_16dic/02_moto_31682_p3_P_salida_C.jpg`.
- **Qué se ve:** en P y en C, la sombra está en el mismo sitio de la pantalla (a simple vista).
- **Qué vale el vector del juego bajo la moto:** el del suelo. Bajo el motor, (−433, +13) px; bajo la rueda delantera, (−431, 0) px.
- **Consecuencia:** el vector arrastra la sombra con el asfalto, así que un interpolador que lo siga la parte en dos medias sombras. En la salida se ve la sombra partida en bandas.
- El juego no da un vector para la luz. Solo lo puede recuperar el flujo óptico. En el vídeo 004510, la zona de la sombra sale violeta (flujo).

## 5. La moto copiada delante y detrás

- **Imagen:** `diagnostico_16dic/03_zonas_un_solo_lado_31682_p3.jpg`.
- **Qué se ve:** detrás de la rueda trasera hay una zona grande que se toma solo de P (rojo), y delante de la delantera otra que se toma solo de C (azul). Son las mismas zonas de un solo lado del punto 1, pero alrededor de la moto.
- Ahí, lo de P se coloca con el movimiento adivinado del punto 2. El hallazgo 17 ya lo midió con la goma de la rueda, llevada en línea recta a velocidad constante.
- El fondo es el mismo que el del marco: falta el movimiento real P→C para lo que C no ve.

## Lo que no he podido comprobar

- **Velocímetro duplicado.** En la ráfaga 31682 el panel sale bien (sin doble). El panel es translúcido: la máscara de HUD cubre todo el cristal, unos 800×170 px. La Unificada copia C entero en esos píxeles (`deltanova.hlsl:1526`). X mezcla con un `hudA` estimado (`nucleo.hlsl:794`). Lo más probable es que el doble salga de ahí cuando `hudA` se estima mal, pero está **sin verificar**. Hace falta una ráfaga (tecla 9) justo cuando se ve el doble.
- **Lo descartado:** que la imagen sin HUD del juego sea distinta de la que se ve fuera del HUD (que habría explicado un marco). En la ráfaga 31682 solo difieren los píxeles del HUD; el centro de la pantalla difiere en un 0,0 %.
- Las medidas del punto 3 son aproximadas (parche 25×25, cebra borrosa).

## Siguiente paso (sin tocar código, solo medir)

- **Qué mirar:** en las celdas de la franja azul de la ráfaga 31682, pareja 3, qué rama de `forwardP` se usa:
  - si se cumple `st` (modelo 1 = inverso del 0), cuánto se aleja el modelo 1 del desplazamiento que casa P con la salida;
  - si no se cumple, el `-back`.
- **Cómo:** se puede hacer con el banco en CPU (reproduce la GPU, hallazgo 10). La comprobación se hace en la imagen del juego, no en los números del banco.
- **Si sale (a), velocidad constante:** el marco viene de colocar el suelo con el movimiento anterior cuando la cámara de la moto acelera o gira.
- **Si sale (b), el modelo 0:** viene de que el modelo de cámara no reproduce el suelo cercano del borde.
- En los dos casos, ajustar umbrales, `RAMPA` o `FLUJO_GEO` dentro de la zona de dos lados no lo arregla.
