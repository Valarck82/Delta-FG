# Análisis de la Unificada (FG32, 6844695) con las ráfagas 5654, 5676, 5792, 5866 y 5879

Hecho en la nube, sin tocar código. Base: `src/` de FG32 = FG31 + Sombra + Cebra.
Las ráfagas están en `capturas_unificada/` (commit 9e99083). En cada pareja k, la inventada está entre
la real k−1 (P) y la real k (C). Así lo confirma la comparación con el punto medio en la ráfaga 5654.

## Cómo se ha medido

- `scripts/errmap.py`: para cada píxel de la inventada se lleva P y C a t = 0,5 con el vector del juego. Solo
  cuenta donde las dos llevadas coinciden (referencia fiable). Un píxel se marca "roto" si se sale más de 120/1023
  de todo lo que hay a ±2 px en las dos. Se quitan el HUD y los trozos de menos de 3×3. En las imágenes, roto =
  magenta.
- `scripts/crop3.py` y `scripts/wheel.py`: recortes P | inventada | C a tamaño real o ampliados.
- Video 20261215_112121: de 0 a 5,3 s es juego normal, de 5,3 a 7,6 s la vista 2 y desde 7,6 s la vista 1.

## 1. Rayas amarillas al pasar rápido por debajo: la franja que sale por abajo

| Ráfaga | Roto en los 200 px de abajo | Roto en el resto |
|---|---:|---:|
| 5879 (cuadrícula amarilla, 180 km/h) | 2,53 % | 0,11 % |
| 5792 (cuadrícula amarilla, 169 km/h) | 1,21 % | 0,14 % |
| 5866 (flechas, 180 km/h) | 0,28 % | 0,08 % |
| 5654 | 0,24 % | 0,14 % |
| 5676 (77 km/h) | 0,00 % | 0,02 % |

En las de líneas amarillas, la franja de abajo se rompe entre 10 y 20 veces más que el resto (img 1 y 2):
las rayas salen cortadas en bloques y con una costura horizontal.

**Causa.** Es suelo que en C ya ha salido por el borde de abajo, así que C no lo ve. La Unificada lo rellena con
`EXH` (`geoResolve`, líneas 960-1010). Prolonga el desplazamiento a P **en línea recta** desde dos puntos a
`EXH_DS`. Con la perspectiva, el suelo de abajo acelera y la recta se tuerce. En la prueba DeltaFG33 del
15-dic se midió que la muestra de P se iba 1,2-11 px.

**Lo que ya se probó.** `EXHP_ON` de DeltaFG33 (12:32, `DeltaFG33_desde_DeltaFG32.patch`) hace la prolongación con
la homografía del plano (r = Z_P/Z_t y r·p son afines a lo largo de una recta). El error bajó a 0,5-1,7 px y las
rayas amarillas de abajo salieron continuas en 6383 y 4538. Pero iba encima de la DeltaFG32 de prueba (capa del
HUD, SUELO, etc.), no de la Unificada.

**Propuesta.** Portar **solo** `EXHP` a la Unificada detrás de un interruptor de compilación. Con el interruptor a 0,
la DLL tiene que salir byte a byte igual que la Unificada. No quita nada.

## 2. La franja roja de la rueda trasera duplicada o "como pista"

Lo que llamas velocímetro rojo es la franja de luz roja del neumático trasero (img 3, 4 y 5). En la inventada
sale partida en puntos, con puntos rojos sueltos al lado.

**Causa medida (5654, pareja 2).** El vector del juego en la franja es el **giro de la rueda**: mediana de 46 px
hacia abajo y hasta 56 px. El buje y el cuerpo de la moto tienen ~0 px. La franja, en cambio, está **quieta en
pantalla**: el 76-80 % de sus píxeles coinciden en P y C. La geometría la arrastra 23 px por el neumático
desde cada lado y se parte en dos copias. Además, el 8-13 % de los píxeles rojos de la inventada están donde
ninguna real tiene rojo: son los puntos sueltos.

**Por qué no lo coge `resolveStationaryAppearance`**, la regla pensada para "la rueda gira pero el contorno
está quieto". Los LED de la franja parpadean entre P y C: |P−C| ≈ 140-190/1023 en 5654 y 5879, y hasta 594 en
5792. Eso pasa los cortes `error > .074` y `peak(abs(op-oc)) > .135` y la regla se descarta. **Hipótesis, sin
comprobar en GPU.**

## 2b. El velocímetro de la moto (el aro rojo holográfico del manillar, no el HUD) se duplica

Img 8 (`8_velocimetro_moto_5654.jpg` y `8_velocimetro_moto_5866.jpg`, filas = parejas 1-4, P | inventada | C). En la
inventada el aro sale partido, a medias, desplazado hacia abajo a la izquierda. En 5866, pareja 4, sale **dos
veces**: una copia junto al brazo y otra tenue en su sitio.

| Ráfaga, pareja | Píxeles del aro P / inventada / C | Vector del juego bajo el aro | Cercanía bajo el aro |
|---|---|---|---|
| 5654, 2 | 119 / 78 / 119 | (0; −0,1) | 0,0147 |
| 5654, 4 | 110 / 71 / 111 | (0; −0,1) | 0,0152 |
| 5866, 2 | 285 / 121 / 284 | (61,5; −31,1) = el asfalto | 0,0100 = el asfalto |
| 5866, 4 | 313 / 230 / 309 | (50,4; −25,7) = el asfalto | 0,0100 = el asfalto |

**Causa.** El aro es un holograma translúcido. No escribe profundidad ni vector. Bajo él, el juego da los del
asfalto, que en 5866 se mueve 60 px. El aro va pegado a la moto, casi quieto en pantalla: está en el mismo sitio en
P y C, con la misma cantidad de píxeles. La geometría lo arrastra con el suelo. Lo pone una vez desde P y otra
desde C, en sitios distintos: de ahí el duplicado. En 5654 el vector es ~0, pero el suelo de detrás sí se mueve.
La reconstrucción del suelo tapa el 35-40 % del aro.

Es la misma familia que el halo del HUD y el holograma de 8791: una capa translúcida quieta encima de un fondo que
se mueve. Elegir una fuente por píxel siempre rompe una de las dos capas. En la DeltaFG32 de prueba se arregló el
halo del HUD componiendo las dos capas (`hudLayer`), pero eso iba en la build descartada y solo cubría el HUD.
**Propuesta.** Detectar la capa quieta del holograma comparando P(x) y C(x) en el sitio, con el mismo brillo
rojo y el fondo distinto. Sumarla encima del suelo generado. Interruptor propio, apagado = Unificada.

## 3. El "contorno negro" junto a la sombra: borde escalonado del neumático

En 5792 y 5879 (img 4 y 5), la base del neumático trasero en la inventada tiene un borde oscuro en escalera,
en bloques de 2×2 px, que entra en el asfalto o en la sombra. A lo largo de la sombra se ve como un contorno
negro fino.

**Causa probable.** La profundidad y los vectores son de 1280×720 y el color de 2560×1440. El color del
neumático sobresale de su silueta de profundidad, como ya describe FG31. No hay píxeles más oscuros que todas las
fuentes (`darkmap.py`: casi ninguno): es neumático puesto donde va asfalto, no un oscurecimiento inventado.

En la vista 1 del video (img 7), el borde de la sombra de la moto es un anillo de óptica (azul), re-iluminado
(naranja) y mezcla de pesos (punteado), y cambia en cada imagen. El re-iluminado usa un paso bajo de 10×10 px
(`lpBox`, 5×5 a media resolución). En un borde nítido de sombra, la ganancia `(Lt+.03)/(Lb+.03)` queda corrida
y puede oscurecer una banda de pocos píxeles. **Esto es una hipótesis.** En las 5 ráfagas no he encontrado un
caso claro de oscurecimiento en el borde de la sombra. Si lo ves, una ráfaga donde se vea de cerca lo confirmaría.

## 4. Otros defectos que salen en las ráfagas (no los reportaste, solo los anoto)

- 5654: la raya blanca que pasa por debajo de la sombra junto a la rueda sale cortada y deja un rastro
  transparente detrás del neumático (img 3).
- 5866: la flecha blanca de la franja de abajo, rota, y la sombra estirada bajo el velocímetro (img 6). Es el
  mismo problema que el punto 1.

## Orden propuesto, sin tocar nada hasta que lo apruebes

1. **Rayas amarillas abajo:** portar solo `EXHP` (interruptor, apagado = Unificada byte a byte). Es el defecto
   más grande y el más medible: el criterio del ≥90 % se puede comprobar en 5792 y 5879 con `errmap.py`.
2. **Velocímetro de la moto y franja roja:** son el mismo tipo de error, apariencia quieta que la geometría arrastra.
   **Franja roja:** en píxeles donde el vector local es mucho mayor que el del buje y la apariencia está quieta
   en pantalla (P(x) ≈ C(x) a paso bajo, aunque parpadeen los LED), usar la apariencia quieta. Interruptor
   propio.
3. **Borde del neumático:** se mira después de 1 y 2, con una ráfaga nueva.

Las tres necesitan compilar y probar en tu GPU (aquí no hay GPU ni DXC para D3D12). La prueba en el juego la
haces tú.

## 5. ¿El velocímetro de la moto y las rayas son la misma causa? (medido 15-dic, 16:20)

No es el mismo objeto, pero sí **la misma decisión, que falla en los dos sentidos**: "¿esto está quieto en
pantalla o va con el suelo?".

**Velocímetro (aro holográfico).** Está quieto en pantalla, pero el vector del juego dice que se mueve.
- 5866 (vector del asfalto bajo el aro, 50-60 px): la generada respeta solo el **19 %** de los píxeles del aro
  quieto (rojo en el mismo sitio en P y C). El 81 % se pierde o se mueve.
- 5654 (vector ~0 bajo el aro): respeta el **88 %**.

**Rayas y patrones repetidos en la mitad de abajo.** Se mueven con el suelo, pero FG las trata como quietas.
- Los píxeles rotos aumentan de arriba abajo: 5879 da 0,00 % (0-720), 0,09 % (720-900), 0,40 % (900-1080),
  0,32 % (1080-1240) y 2,53 % (1240-1440). En 5792: 0,08 %, 0,12 %, 0,29 %, 0,39 % y 1,21 %.
- En 720-1240, la generada pone **lo que hay quieto en ese sitio de la pantalla** (P(x), C(x) o su media) en el
  80 % (5792) y el 92 % (5879) de los píxeles rotos. En 1240-1440 (5879), en el 95 %.
- En el 74-81 % de esos píxeles, P(x) ≈ C(x): el patrón ha avanzado casi un periodo y coincide consigo mismo en
  pantalla. En esos píxeles, el vector del juego lleva P y C al mismo color, así que el movimiento del juego era
  correcto y FG no lo usó.
- En 5654 (sin cuadrícula), solo el 38 %: allí los rotos son de otro tipo.

**Sin demostrar todavía:**
- Qué regla exacta del shader congela el patrón. Candidatas: luz quieta `useS`, `resolveStationaryAppearance`,
  Silueta única o la mezcla de `resolveCoveredBackground`. Aquí no hay GPU para ejecutar el shader.
- Que la sombra inestable del personaje sea la misma decisión. Es probable, porque la sombra también está quieta
  respecto a la moto mientras el suelo se mueve, pero ninguna de las 5 ráfagas lo enseña claramente.

**Cómo dejarlo al 100 %.** Ráfagas (tecla 9) con la vista 1 activa (o la 33), a 180 km/h sobre la cuadrícula
amarilla y otra donde se vea el aro. La vista marca píxel a píxel qué ruta del shader eligió cada color.

## 6. Video 20261215_121800 (Unificada, vista 1, 180 km/h)

En la esquina pone "DeltaFG31_Unificada x2". Tiene 1.159 imágenes en vista 1. Colores de la vista 1: verde =
geometría, azul = óptica (búsqueda), cian = fondo revelado o mezcla en pantalla, naranja = re-iluminado,
blanco/gris = real o apariencia quieta, rayado = pesos mezclados.

- **Media de las 1.159 imágenes por bandas** (columnas 160-2240): la geometría pasa del 95 % en 480-720 al 85 % en
  960-1200. El cian sube de 0,7 % a 4,8 % y el azul de 0,6 % a 2,6 %. Las rutas que no son geometría se concentran
  en la mitad de abajo.
- **Sombra de la moto a 180 km/h** (img 10): toda la zona de la sombra sale **azul**, de la búsqueda óptica, con
  puntos rayados. No sale de la geometría. Alrededor de la moto hay un halo cian. Esto explica que la sombra sea
  inestable: la búsqueda se vuelve a hacer en cada imagen y sobre asfalto uniforme encuentra pareja casi al azar.
- **Cuadrícula amarilla** (img 11, 32,2 s): los bordes de las rayas amarillas en la mitad de abajo salen como
  líneas azules finas (óptica). En la franja de abajo hay una banda azul con un corte horizontal: es la franja de
  salida del punto 1. La zona del velocímetro del HUD enseña el color de la escena (copia directa).
- **Aro de la moto:** con la resolución del video no se puede asegurar qué ruta lo pinta. Cae en el límite entre
  verde y cian.

**Cómo encaja con las ráfagas (punto 5).** Allí, entre el 80 y el 95 % de los píxeles rotos de la cuadrícula
eran "lo que hay quieto en ese sitio de la pantalla". La óptica da exactamente eso cuando su vector de búsqueda
sale ~0. En un patrón que avanzó casi un periodo, P(x) ≈ C(x) en el 74-81 % de esos píxeles, así que "no se
movió" es la pareja que mejor encaja. **Es la explicación más probable, pero todavía no está demostrada.**

**Para demostrarlo al 100 %:** dos clips cortos en la misma zona a 180 km/h, con la vista 6 (movimiento del juego)
y la vista 8 (vector de la búsqueda). Si en la mitad de abajo la vista 8 sale gris (sin movimiento) o en otra
dirección donde la vista 6 marca movimiento grande, queda confirmado.

## 7. Vistas 6 y 8 (clips 123104, 123138 y 123210): la hipótesis de la búsqueda "a cero" queda descartada

123104 es la vista 6 (movimiento del juego). 123138 y 123210 son la vista 8 (vector de la búsqueda). Lo
distingo por el campo: la 6 es radial y limpia, la 8 tiene islas.

- **Píxeles "sin movimiento"** (gris en la vista 8) en la mitad de abajo, sobre la cuadrícula a 180 km/h: 0,1-0,2 %.
  **La búsqueda no da cero.**
- **Dirección horizontal al revés que el campo radial**, filas 960-1380:
  - vista 6: 0,0 %;
  - vista 8 en el resto del recorrido: 0,6-1,2 %;
  - vista 8 sobre la cuadrícula: 2,7-3,9 % de media, con una imagen (455) que llega al 14,4 % en el lado
    izquierdo (img 12).
- **Amplitud**, por el brillo de la vista: es igual en la 6 y en la 8 dentro de lo que deja medir la escala
  logarítmica del color. Un error de un periodo de raya no se distingue así.

**Conclusión.** La búsqueda falla en islas sobre la cuadrícula, pero no lo bastante como para explicar sola el
80-95 % de píxeles "quietos" de las ráfagas. Queda abierto qué ruta los pone. Candidatas: la mezcla en pantalla
de `resolveCoveredBackground` (cian), `resolveStationaryAppearance` o Silueta única (blanco), la óptica (azul) o
la luz quieta `useS`.

**Forma de cerrarlo al 100 % sin botones nuevos.** Compilar variantes con un interruptor de compilación por ruta
(cada una desactiva solo esa ruta; la base sigue siendo la Unificada byte a byte). Pasarlas por el banco GPU del
PC (`pruebas_gpu/ejecutar.sh`) con las ráfagas 5792, 5879, 5866 y 5654, y medir aquí con `errmap.py` cuál
quita los rotos de la cuadrícula y cuál los del aro.

## 8. Banco de variantes (PC, 4 ráfagas × 6 parejas, base = juego con diferencia media de 0-0,02)

Píxeles rotos (método de `errmap.py`, sin el HUD), base → sin Silueta única:

| Ráfaga | Mitad (720-1240) | Franja de abajo (1240-1440) | Píxeles que cambian |
|---|---|---|---:|
| 5879 (cuadrícula, 180) | 21.470 → 9.481 (−56 %) | 77.598 → 27.125 (−65 %) | 337.347 |
| 5792 (cuadrícula, 169) | 20.760 → 17.179 (−17 %) | 37.191 → 23.051 (−38 %) | 522.808 |
| 5866 (flechas, 180) | 5.592 → 5.335 (−5 %) | 8.461 → 5.861 (−31 %) | 418.278 |
| 5654 | 10.805 → 9.191 (−15 %) | 7.522 → 7.881 (**+5 %**) | 866.460 |

- **Silueta única es la ruta que congela el patrón.** En 5879, los rotos "quietos" bajan de 73.743 a 20.128 en la
  franja de abajo y de 19.768 a 5.859 en la mitad. No llega al 90 %, porque el resto de la franja de abajo es la
  franja de salida (punto 1).
- **Apagarla entera no vale.** Cambia 0,3-0,9 M píxeles por ráfaga, empeora 5654 abajo y empeora la franja roja:
  5654 pasa de 365 a 513 píxeles rojos sueltos y de 2.158 a 1.660 conservados; 5879 pasa de 28.040 a 31.191
  rojos sueltos. Además protege la rueda (FG29).
- **Las otras cinco rutas apenas influyen.** La que más, `RUTA_TAPADO`: −16 % en la mitad de 5866 y −13 % en la
  de 5792. Además, en 5654 deja la franja roja con 172 píxeles sueltos en vez de 365, y en 5879 conserva 3.847 en
  vez de 2.066, pero allí añade un 2 % de sueltos.
- **El aro holográfico no lo pone ninguna de las seis.** En 5866 conserva 133 de 707 píxeles en la base y 158
  como mucho en las variantes. Lo pierde la propia geometría, que lo lleva con el vector del asfalto. Necesita una
  regla nueva, no quitar una.

**Propuesta.** No quitar Silueta única, sino limitarla: que no se active donde el vector del juego, llevado a P y
a C, explica el mismo color (es suelo que se mueve, no una silueta quieta). Es la regla 4 de `SUELO` de la
DeltaFG32 de prueba del 15-dic, que se puede portar aislada con su interruptor. Se mide con el mismo banco.

## 9. Segunda ronda del banco (Silueta apagada con cada ruta, builds antiguas, FSR 3.1.6 FG)

Rotos sumados 5879+5792 (banda media 720–1240 / banda baja 1240–1440):
Unificada 42.230 / 114.783 · sin Silueta 26.657 / 50.177 · sin ninguna regla 22.898 / 50.175 ·
FG28 132.493 / 33.784 · FG23d 136.235 / 37.987 · FSR3 29.265 / 18.720.

- Banda media: la Unificada es 3 veces mejor que FG28/FG23d. Con las reglas quietas apagadas queda por debajo de FSR3.
- Banda baja: la medida antigua mezcla la banda de salida (el punto de C sale por el borde). Allí la referencia de C se
  recorta y no es fiable. Medido con las capturas del juego (= Unificada): 5879 tiene 26.849 de 77.600 rotos dentro de
  la imagen; 5792 tiene 16.877 de 37.194. Así, más de la mitad de los rotos de abajo están en la banda de salida.
  Por eso la comparación con FG28 abajo no demuestra una regresión del borde.
- medir_variantes.py ahora añade estas columnas: rotos_dentro_<banda> (fuera de la banda de salida), y salida_px,
  rotos_salida y quietos_salida (la banda de salida medida solo contra P llevado por su movimiento).
- En los recortes, lo que queda sin reglas es un borde en escalera de 2×2 en las rayas amarillas junto al panel del HUD.
  FSR3 deja las rayas limpias, pero duplica la sombra de la rueda y empeora la franja roja: 5792 rojo_fuera 2.357 frente a 899.
- img/13: 5879 p2, salida de la Unificada frente a P llevado. La línea cian marca dónde empieza la banda de salida. Hay
  rayas rotas encima y debajo de ella.
- El usuario descarta volver a FG28 o copiar su lógica: esos problemas ya estaban allí. Se trabaja desde la Unificada.
