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
