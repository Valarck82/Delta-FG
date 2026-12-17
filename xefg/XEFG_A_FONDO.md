# XeFG a fondo: dónde va el tiempo y qué se puede ahorrar sin perder calidad

Informe de Claude, 17 dic 2026, pedido por la persona ("optimizaciones claras que no afecten la calidad de imagen de ninguna manera" e "ideas exóticas como el deep reuse"). Copia en Markdown del documento que se le dio a la persona (<https://claude.ai/artifact/GQxJUh6AYSkwzLHPKRyva5>), para que Codex lo lea. Resumen corto en `TRASPASO_CODEX_XEFG.md`, sección 7, "Estudio a fondo de XeFG".

Fuentes: los 38 shaders que volcó la persona (descompilados con `dxil-spirv --glsl`), el código de upstream (`cd12f3a`) y los perfiles de las builds 22–23 en NTE (2560x1440, RX 6700M). Los µs son aproximados y ya sin el coste del perfil (~40 µs por dispatch).

## Resumen

Los dos pases de Intel que más pesan por frame generado (el warp 42068B y la composición 6108B, ~1 ms de los 1.73 con "Apply maximum savings") ya mueven datos a un 75–100 % del ancho de banda de la RX 6700M. No se pueden acelerar sin cambiar la imagen. Lo que sí se repite con el mismo resultado exacto está fuera de ellos o entre los frames de un par:

- **Copias de la dll**: ~0.1–0.3 ms por frame real en 4x que se pueden quitar (las de los frames 2 y 3, y leer el backbuffer una vez en vez de dos). Es lo más seguro y lo más grande sin pérdida.
- **Lo que los 3 frames generados de un par vuelven a leer** (los frames reales sin mover, la UI, los MV y la profundidad): ~0.1 ms por frame generado en 4x, pero obliga a calcular los 3 frames juntos. Riesgo alto.
- **7296B** recalcula cada par la luminancia del frame anterior, que ya calculó el par pasado: ~0.04 ms por frame real.

La idea exótica con más futuro: donde las 6 imágenes que mezcla la composición coinciden en menos de un paso de 10 bits, la U-Net no puede cambiar el píxel más que ese paso, así que su trabajo allí se puede saltar con un error máximo garantizado de 1/1023. Antes de construirla hay que medir en NTE cuánta pantalla cumple eso.

Orden recomendado: copias primero, luego la medición de la idea de las imágenes que coinciden, y el resto solo si compensa.

## Cómo funciona XeFG, paso a paso

Cada par de frames reales (A, el anterior, y B, el nuevo) pasa por dos fases. Primero se calcula una vez el flujo óptico entre A y B (con "Share flow nets", al tiempo 0.5). Después, por cada frame generado (1 en 2x, 3 en 4x), se lleva todo a su tiempo t y se compone.

| Pase | Cuándo | Qué hace | µs reales |
|---|---|---|---|
| Captura (dll) | Por frame real | Copia el backbuffer, la profundidad y los MV del juego al historial de XeFG | ~140 |
| Copia del frame real (dll) | Por frame real | Copia el backbuffer a la salida que OptiScaler presenta como frame real | ~140 |
| 7296B | Por frame real (XeFG solo lo graba en la primera evaluación del par) | Luminancia BT.709 de A y de B: caja 4x4 a 640x360 (u1, int8 escrito como (A, B, A, A)) y caja 16x16 a 160x90 (u0). Lee los dos frames enteros | ~80 |
| Red de flujo gruesa (port, 9 dispatches) | Por frame real | Flujo de A a B a 1/16 de resolución, convs de 224 canales | ~270 |
| 3916B, 3832B, 3216B | Por frame real | Suben el flujo grueso a 1/4 y deforman la luminancia con él, que es la entrada de la red fina | ~50 |
| Red de flujo fina (port, 9 dispatches) | Por frame real | Corrige el flujo a 1/4 de resolución (640x360) | ~320 |
| FlowUp (de upstream) | Por frame generado | Suma la corrección (residual x 0.02735) y escala los dos flujos (hacia A y hacia B) al tiempo t | ~15–45 |
| 4004B, splat | Por frame generado | Proyecta los MV del juego al tiempo t, a la resolución de los MV, ganando el más cercano por profundidad (atomicMax) | ~75 |
| 42068B, warp | Por frame generado | 4 warps a resolución completa (`_23` A por flujo, `_24` B por flujo, `_25` A por MV, `_26` B por MV; alfa escrito a 0) y la entrada de la U-Net, 16 canales int8 a 1280x720 | ~580 |
| U-Net (port, 15 dispatches) | Por frame generado | 1280x720 → 640x360 → … → 80x45 y vuelta a 1280x720, 16 canales por texel | ~765 sin reuso |
| 6108B, composición | Por frame generado | Con la salida de la U-Net calcula 5 pesos sigmoides por píxel, mezcla los 4 warps con A y B sin mover y luego pone la UI | ~420–480 |
| Copia del generado (dll) | Por frame generado | Copia el frame a la salida de OptiScaler; con Direct output no se hace en el primero del par | ~90 |

Todo lo que va "por frame generado" depende de t: el flujo, los MV proyectados, los warps y los pesos cambian con el tiempo del frame. Por eso nada de esa fase se puede compartir tal cual entre los frames de un par, salvo las lecturas de cosas que no se mueven (sección de propuestas).

Detalle de 6108B (del GLSL descompilado): con `t1..t4` los warps en (x, y), `t11/t12` A y B sin mover en (C6 + x, C7 + y) y los pesos w0..w4 de la U-Net (texel en (x/2, y/2), 1x1 conv por subpíxel con `t5..t7`):
`mixA = t4 + (t3 - t4)·w0`, `mixB = t2 + (t1 - t2)·w2`, `mixC = t12 + (t11 - t12)·w3`, `out = mixC + ((mixB + (mixA - mixB)·w1) - mixC)·w4`; luego los modos de UI (C14 = 2..5, con t8..t10) y los cuadrados de debug (C15). Límites C12/C13, salida en (C8 + x, C9 + y).

Variantes que no corren en NTE: 4324B/4680B/6676B (de 7296B), 6032B (de 6108B), 38704B/38888B/41888B (de 42068B), otros modos de UI.

## Dónde se va el tiempo

Perfil de NTE en 4x, todo por defecto y sin reusos (log de la build 23, 17 dic), sin el coste del perfil, por frame real (aproximado):

| Pase | ms por frame real en 4x |
|---|---|
| U-Net (port) | 2.30 |
| 42068B warp (Intel) | 1.74 |
| 6108B composición (Intel) | 1.35 |
| Redes de flujo y 7296B | 0.72 |
| Copias de la dll | 0.55 |
| 4004B splat | 0.23 |
| FlowUp | 0.09 |
| **Total** | **~7.0** (42068B + 6108B = 3.1 ms, 44 %) |

Con todo por defecto la U-Net es lo que más pesa, pero ya tiene sus opciones de reuso y de resolución. Con "Apply maximum savings" (1.73 ms por frame generado en la captura de la persona) la U-Net baja mucho y 42068B y 6108B pasan a ser alrededor del 60 % de cada frame generado. En 2x pesan más las redes de flujo y las copias, porque se reparten entre un solo frame generado.

## Lo que ya está al límite

42068B y 6108B están limitados por la memoria: el tiempo se va en mover bytes que son la propia imagen, así que hacer su cálculo más barato no gana nada. El pico de la RX 6700M es ~320 GB/s (bus de 160 bits a 16 Gbps).

- **42068B**: por píxel lee ~20 B (los dos frames, los MV, la profundidad, el splat y el flujo) y escribe ~20 B (los 4 warps, 16 B, y la entrada de la U-Net, 4 B). Son ~140 MB por frame generado en ~580 µs, ~240 GB/s. Las pruebas de las builds 20–23 lo confirman: sin escribir los warps baja 135 µs, sin leer texturas 184 y sin leer búferes como mucho 160. Leer una sola vez lo que comparten los 4 píxeles de cada hilo no ayuda, porque esas lecturas repetidas ya salen de la caché (banco de Codex, idéntico byte a byte, sin ganancia).
- **6108B**: por píxel lee los 4 warps (16 B), la salida de la U-Net (4 B), A y B sin mover (8 B) y la UI (4–8 B), y escribe 4 B. Son ~140 MB en ~420–480 µs, más de 300 GB/s: está en el pico. Nuestra composición propia (builds 18–19) no lo mejoró.
- **U-Net**: son los kernels int8 de FakeMichau. Lo caro son las capas a resolución completa (la 0 y la última, ~0.4 ms de los ~0.77). Afinar sus kernels queda fuera por la regla de la persona de no tocar kernels ni waves; reducirla o reutilizarla ya está en el menú, con pérdida.
- **Redes de flujo**: ya van una vez por par. Sus reusos del menú tienen pérdida.

La vuelta de los warps por memoria es el mayor gasto de todo XeFG: 42068B los escribe (16 B por píxel) y 6108B los vuelve a leer (otros 16 B), ~118 MB por frame generado, unos 0.39 ms a pico. Pero la U-Net va entre los dos pases y necesita lo que escribe 42068B, así que no se pueden unir.

## Propuestas sin pérdida (imagen idéntica bit a bit)

La mayor ganancia segura está en las copias de la dll, no en los shaders. Ordenadas por ahorro frente a riesgo:

| Propuesta | Ahorro estimado | Modos | Dificultad | Riesgo |
|---|---|---|---|---|
| 1. Copias: frames generados 2 y 3 directos a su salida | 40 µs por par en 3x, 73 en 4x (banco de Codex); en el juego cada copia sale en ~90 µs | 3x y más | Media | Medio: la lista de salidas de OptiScaler en MFG ya dio problemas (builds 7, 10, 11) |
| 2. Copias: captura y copia del frame real leyendo el backbuffer una sola vez | ~50 µs por frame real; ~140 si OptiScaler no necesita la copia del real | Todos, también 2x | Baja | Bajo |
| 3. 7296B reutiliza la luminancia de B del par anterior como la de A | ~40 µs por frame real | Todos | Media | Bajo: si algo no cuadra (reset, primer frame, cambio de tamaño) corre el de Intel |
| 4. Splat (4004B) de los 3 tiempos de un par en una pasada | ~25 µs por frame generado | 3x y más | Alta | Medio |
| 5. No guardar los warps y recalcularlos en la composición | De 0 a 130 µs por frame generado | Todos | Muy alta | Alto: puede salir más lento |
| 6. Calcular los 3 frames de un par juntos y leer una vez lo que no se mueve | ~100 µs por frame generado | 3x y más | Muy alta | Alto: cambia cuándo se escriben las salidas y usa ~180 MB más de VRAM |

Detalles:

- **1 y 2** son el pendiente 1 del tablero, que es de Codex (su banco y su diseño). En 4x, después de Direct output todavía quedan ~0.1–0.3 ms de copias por frame real. Si Codex no lo retoma, lo puede hacer Claude.
- **3**: 7296B lee A y B enteros (~15 MB cada uno) para sacar su luminancia, y la de A es exactamente la de B del par anterior (mismo frame, misma cuenta). Sería un shader nuestro en lugar del suyo, como ya hace upstream con FlowUp. El nuestro calcularía solo B y tomaría A de lo que dejó el par anterior. Hay que comprobar en el juego que XeFG usa la misma textura cada par.
- **4**: los 3 splats de un par leen los mismos MV y la misma profundidad; solo cambia el destino. Juntarlos ahorra dos lecturas por par, pero hay que guardar 3 resultados y dar el suyo a cada frame.
- **5**: el warp de 42068B solo existe para que 6108B lo lea. Sin escribirlo, 42068B baja ~135 µs (medido), pero 6108B tendría que repetir el cálculo y leer casi los mismos bytes que ahorra. Estimado en 0.05–0.1 ms; no recomendado.
- **6**: en 4x la composición de los 3 frames vuelve a leer A y B sin mover y la UI (8–16 B por píxel de ~40). Es la única forma de ahorrar dentro de 6108B sin tocar la imagen, pero exige rehacer cómo XeFG reparte el trabajo del par.

## Ideas exóticas, al estilo del deep reuse

La más prometedora es saltar trabajo donde las imágenes que XeFG mezcla ya coinciden, porque ahí la U-Net no puede cambiar nada. Las otras dos solo ayudan con la cámara quieta.

### 1. "Las 6 fuentes coinciden": la U-Net no importa ahí

6108B mezcla 6 imágenes (los 4 warps y A y B sin mover) con mezclas encadenadas cuyos pesos van de 0 a 1. El resultado siempre queda entre la más oscura y la más clara de las 6. Si en un píxel las 6 coinciden, da igual qué pesos diga la U-Net:

- **Coinciden exactamente**: el píxel sale idéntico bit a bit con cualquier peso (`(a - a)·w + a = a`). Sin pérdida.
- **Difieren como mucho 1 paso de 10 bits**: el píxel puede cambiar como mucho ese paso (1/1023). Invisible y con límite garantizado, no estimado.

En las zonas que cumplen eso se podría saltar, de menos a más ambicioso:

1. La última capa de la U-Net (a resolución completa; entera cuesta ~0.2 ms por frame generado), por bloques.
2. En la composición, leer 1 warp en vez de 4 y no leer la salida de la U-Net (hasta 16 de sus ~40 B por píxel). Aquí sí ganaría nuestra composición propia de las builds 18–19, que perdió porque no podía saltar lecturas.
3. En 42068B, escribir 1 warp en vez de 4 (hasta 12 de sus ~40 B por píxel).

Con la mitad de la pantalla cumpliendo, los tres juntos rondarían 0.25–0.3 ms por frame generado, x3 en 4x. La marca de "coinciden" se calcula dentro de 42068B, que ya tiene los 6 colores a mano, y cabe gratis en los 2 bits de alfa de los warps (XeFG los escribe a 0 y nadie los lee). Calcularla en un pase aparte costaría ~0.3 ms y se comería la ganancia.

Lo que no se sabe es cuánta pantalla cumple en NTE. Con el estilo anime de colores planos puede ser mucha, pero las texturas, el ruido del TAA y la cámara en movimiento lo bajan. **Primer paso**: una opción en Debug que cuente qué % de bloques de 8x8 coinciden con 0, 1, 2 y 4 pasos, quieto y moviendo la cámara. Con esos números se decide si se construye.

### 2. Reuso exacto por bloques cuando ya se reutilizan las capas profundas

En las evaluaciones en que el deep reuse usa las capas profundas guardadas, cada bloque de la salida de la U-Net solo depende de su entrada cercana. Si esa entrada es idéntica a la de la última evaluación de esa posición, su salida también lo es y se puede copiar. Es exacto respecto al deep reuse de ahora, pero solo ayuda en zonas quietas.

### 3. Frames reales idénticos (menús, pausa)

Si A y B son idénticos y los MV son cero, el frame generado es exactamente A y se puede saltar todo XeFG. Ahorra consumo y calor en menús y pausas, no fps jugando.

## Descartadas y por qué

| Idea | Por qué no |
|---|---|
| Reescribir 42068B leyendo una vez lo que comparten los 4 píxeles de cada hilo | Esas lecturas repetidas ya salen de la caché; el banco de Codex no ganó nada (build 23 y sección 7 del traspaso) |
| Composición propia sin saltar lecturas (builds 18–19) | 6108B ya va al pico de memoria: 485 frente a 462 µs |
| Última capa de la U-Net dentro de 6108B (build 15) | Casi el doble de lento por cómo quedaban las escrituras |
| Unir 42068B y 6108B | La U-Net va en medio y necesita lo que escribe 42068B |
| Compartir la U-Net profunda entre los frames de un par | Parpadeaba: depende del tiempo de cada frame |
| FlowUp una vez por par y escalar después | Ahorra 10–30 µs y cambia el redondeo de los flujos (deja de ser idéntico) |
| Quitar barreras para solapar pases independientes (el splat con las redes de flujo) | Ganancia pequeña e imposible de medir: el perfil pone una marca de tiempo entre dispatches y eso ya los separa |
| Correr el FG en una cola asíncrona | Lo decide OptiScaler: la dll graba en la lista que le da y no elige la cola |
| Afinar los kernels de la U-Net o las waves | Regla de la persona |
| Warps en un formato más pequeño | Ya van en el del backbuffer (10 bits en NTE); menos sería con pérdida |

## Orden recomendado y qué no se puede comprobar sin el juego

Propuesta: medir antes de construir lo grande.

1. **Build 24 con la medición de "las 6 fuentes coinciden"** (en Debug, apagada por defecto) y sin la prueba vieja del 42068B. Cuesta poco y decide si la idea exótica 1 vale la pena. (En curso, Claude.)
2. **Copias** (propuestas 1 y 2, pendiente 1 del tablero): es lo seguro. Lo hace Codex o Claude, como prefiera la persona.
3. **7296B** (propuesta 3): pequeña, va junto con la siguiente build real.
4. Si la medición sale bien, la idea exótica 1 por pasos: última capa de la U-Net, luego composición y warps.

Sin el juego no se puede comprobar:

- Cuánta pantalla de NTE tiene las 6 fuentes iguales, quieto y moviendo la cámara.
- Si XeFG reutiliza las mismas texturas de 7296B en cada par (si no, la propuesta 3 no aplica).
- Si OptiScaler necesita de verdad la copia del frame real (si no, ~140 µs más por frame real).
- Que la marca dentro de 42068B no lo haga más lento. Iría en la traducción a SPIR-V, como la prueba de las builds 20–23, así que solo con "Run on vkd3d-proton's Vulkan device" activado.
