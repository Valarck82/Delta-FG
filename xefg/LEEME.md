# dlssg-to-xefg con recortes de Delta FG

Cambios sobre dlssg-to-xefg (FakeMichau, GPLv3), commit `cd12f3a`: `xefg/src` tiene los archivos de upstream ya modificados. El workflow `.github/workflows/xefg.yml` los copia encima de upstream, compila en Windows y sube el DLL como artefacto (`dlssg-to-xefg-reuse`) y el diff frente a upstream (`diff-vs-upstream`). Para trabajar en esto (Claude o Codex), leer antes `xefg/TRASPASO_CODEX_XEFG.md`.

## Opciones en el menú de OptiScaler

Pestaña **dlssg-to-xefg**, sección **Speed-ups** (debajo del título, el aviso amarillo "Possible image quality loss, use at your own risk"). Todo se puede cambiar con el juego en marcha y se guarda en el OptiScaler.ini **de cada juego** (salvo el perfil y el volcado de shaders): en un juego nuevo todo empieza apagado hasta que lo actives en su menú.

Por defecto **todo lo nuestro va apagado** y el plugin funciona exactamente como el dlssg-to-xefg original de Michau (también Direct output). El botón **Apply recommended** pone el ajuste recomendado, un buen equilibrio entre rendimiento y calidad: los tres reusos a 1 de cada 3, la U-Net a 3/4 y Direct output (en el menú salen marcados con "(recommended)"). **Apply maximum savings** pone cada opción en su máximo ahorro: reusos a 1 de cada 6, U-Net a 1/2, Direct output y "Reduced MVs and depth"; deja "Anti-ghosting on camera turns" en 0.004, porque sin esa protección el reuso a 1 de cada 6 duplicaba personajes en giros fuertes (si la subes, ahorra algo más con más riesgo). **Defaults (original)** lo apaga todo. Para comparar, usa la línea "GPU time" de la sección Status de la misma pestaña (se mide mientras el menú está abierto).

- **Reuse U-Net deep layers** (off, 2 a 6). Con *off* se calcula toda la red en cada imagen. Con N activo se calculan las capas 2 a 6 una vez cada N evaluaciones de cada posición. En las demás se usa la salida guardada de la capa 6 de esa misma posición y se recalculan 0, 1 y 7 a 11. En 3x y 4x cada imagen intermedia tiene su propio historial.
- **Reuse coarse flow net** (off, 2 a 6): la red de flujo gruesa (1/64) entera 1 de cada N frames reales; su cabeza en todos.
- **Reuse refinement flow net** (off, 2 a 6): las 6 convoluciones profundas de la red de flujo fino (1/16) 1 de cada N frames reales; su entrada, su primera convolución y su cabeza en todos. Mirar los bordes de lo que se mueve rápido.
- **Anti-ghosting on camera turns** (antes "Camera turn protection"; 0.004 por defecto, 0 = off). Solo cuenta si alguno de los tres reusos está activo. Cuando cambia el giro de la cámara (empieza, para, acelera o cambia de sentido), ese frame se recalcula entero en vez de reutilizar, para que no salgan personajes duplicados en giros fuertes. Más bajo = salta con giros más pequeños (más seguro, ahorra menos); más alto = ahorra más, con más riesgo de duplicados. No cambia cuántos frames se generan. Técnicamente: si el giro de la cámara por frame cambia más que este valor respecto a la última ejecución completa. Solo si el juego da los ejes de la cámara (el log lo dice). En el ini sigue siendo `ReuseMotion`.
- **Direct output** (sin pérdida): XeFG escribe el frame generado directamente en la salida de OptiScaler y se ahorra la copia. Casilla on/off, apagada por defecto (en 3x/4x solo el primer frame del par; la variable `DLSSG_TO_XEFG_DIRECT_OUTPUT=1` deja el modo "solo 2x"). En 3x/4x XeFG toma la lista de salidas al principio de cada par, así que los frames 2 y 3 se copian siempre.
- **U-Net resolution** (build 16, *Full* por defecto): calcula la U-Net de mezcla de XeFG (lo que más cuesta de cada frame generado) a *3/4* o *1/2* de su tamaño por eje. Su entrada se reduce y su salida se vuelve a estirar al tamaño de XeFG antes de la composición. Más rápida, con la mezcla algo más suave en los bordes de lo que se mueve; compárala con *Full*. Con 1440p la red pasa de 1280x720 a 960x540 (3/4) o 640x360 (1/2). Solo funciona en el modo Int8 dot products ("Wave matrices" en *Int8 dot products*, o *Auto*, que en RDNA2 elige ese) con "Run on vkd3d-proton's Vulkan device" activado; en cualquier otro modo se queda en *Full* (texto del tooltip pedido por la persona, build 20). Por qué 3/4 ahorra mucho menos que 1/2 (~0.12 frente a ~0.6 ms en NTE): los pases de encoger la entrada y estirar la salida leen y escriben las texturas de 1280x720 enteras, ~0.2 ms casi fijos, y en 3/4 la red solo ahorra ~0.35. El log dice "fusion U-Net at 960x540 of XeFG's 1280x720" al cambiarla. Variable: `DLSSG_TO_XEFG_UNET_SCALE=75` (3/4) o `50` (1/2).
- **Reduced MVs and depth** (build 20, apagada por defecto; es la casilla "Half-res MVs and depth" del original, movida aquí abajo y con el mismo ajuste del ini, `HalfInputs`): XeFG recibe vectores de movimiento y profundidad más pequeños, así que su splat de vectores (4004B) recorre menos píxeles. Sin upscaler o con AA nativo (MV del tamaño de la salida): a la mitad por eje, como el original. Con upscaler (MV a su resolución de render): al 80 % por eje con un pase propio (`xefg/kernels/DeltaScaledInputs.hlsl`, mismo criterio que el de Michau: cada texel toma un píxel de su zona, nunca una mezcla, y en un borde el más lejano si alrededor todo está delante). El log dice "Depth and motion vectors: 1707x960 -> 1366x768 (80 % of the upscaler's)" al activarla. Bordes de lo que se mueve algo menos definidos. Ojo: si en un juego ya tenías marcada la casilla del original, ahora también se aplica con upscaler.

Sección **Debug** (debajo de *Speed-ups*, nada se guarda; no acelera nada, es para diagnosticar):

- **Debug lines** (del original, antes en *Settings*): XeFG dibuja líneas de depuración en los frames generados.
- **Per-dispatch profile (log)**: escribe cada 10 s en `dlssg_to_xefg_intel_is_better.log` la media en µs de cada dispatch de XeFG y de las copias de la dll ("Profile (dll's evaluation)"). Cuesta ~40 µs por dispatch mientras está activo.
- **Dump XeFG shaders**: guarda los shaders que XeFG crea a partir de ese momento en `xefg_shaders` junto al DLL.
- **42068B test** (build 20, *Off* al arrancar; **rompe la imagen mientras está activa**, solo para medir): ejecuta el shader más grande de XeFG (42068B, el warp de los dos frames y la entrada de la U-Net) *sin sus 4 escrituras de warp*, *sin lecturas de memoria* (todas leen el mismo texel) o *sin ambas*, para ver cuánto de su tiempo es memoria y cuánto cálculo. Con el profile activo, unos 15 s por opción en el mismo sitio: su línea pasa a llamarse "XeFG 42068B test ...". Solo con "Run on vkd3d-proton's Vulkan device" (el cambio se hace en la traducción a SPIR-V; el log dice "42068B test N: X instructions changed").

Protecciones del reuse, siempre activas: todo se recalcula entero tras un reset del juego, un corte de cámara, un par que no se pudo interpolar, apagar y encender el FG, un contexto nuevo de XeFG, un cambio de multiplicador o de cualquiera de estas opciones. Tampoco se reutiliza entre frames con distinto tiempo de interpolación (tiempo elegido por el juego, o 3x/4x con "Share flow nets" desactivado).

El reuse solo actúa con el "Network port" activo (productos punto INT8 en RDNA2).

## Variables de entorno

Dan el valor inicial cuando OptiScaler.ini no tiene uno guardado (opciones de lanzamiento de Steam, antes de `%command%`): `DLSSG_TO_XEFG_DEEP_REUSE`, `DLSSG_TO_XEFG_COARSE_REUSE`, `DLSSG_TO_XEFG_REFINE_REUSE`, `DLSSG_TO_XEFG_REUSE_MOTION`, `DLSSG_TO_XEFG_DIRECT_OUTPUT` (0, 1, 2), `DLSSG_TO_XEFG_PROFILE=1`, `DLSSG_TO_XEFG_DUMP=1`, `DLSSG_TO_XEFG_UNET_SCALE` (75 o 50).

## Quitado

- Desde la build 14 se ignoran el ajuste **U-Net reuse from layer** (`DeepFrom`) y la variable `DLSSG_TO_XEFG_DEEP_FROM`. Equivale a elegir 2 en la build 13 con la misma frecuencia de reuso. Los valores 3 a 5 calculaban capas que se descartaban. Si ya usabas 2 o tenías el reuso apagado, este cambio no ahorra trabajo adicional. No necesitas editar el INI.

- `DEEP_REUSE_PAIR`: compartir la salida profunda dentro del mismo par parpadeaba (depende del tiempo de interpolación).
- `COMPACT_WARPS`: XeFG ya guarda los warps en el formato del backbuffer (10 bits en Stellar Blade), no había nada que ahorrar.
- `WARP=nostore`: era solo para medir (las escrituras de los warps cuestan ~0.12 ms).
- **Own composition** (`OwnCompose`, `DLSSG_TO_XEFG_OWN_COMPOSE`), builds 18–19: la composición final (6108B) con un kernel propio. No ganaba: 6108B está limitado por el ancho de banda de memoria y casi nunca se podía saltar una fuente (build 19 en NTE 4x, mismo sitio: 485 µs frente a 462 del de Intel). Quitada; el ajuste guardado se ignora.
- **Fuse U-Net output with the composition** (`FuseCompose`, `DLSSG_TO_XEFG_FUSE_COMPOSE`), build 15: casi duplicaba el coste por frame generado (2.08 → 3.93 ms en 4x). Quitada en la build 16; el ajuste guardado se ignora.

## Resultados (Stellar Blade, 1440p, RX 6700M)

- 2x: 2.87 ms con solo Direct output (Michau 3.0); 2.5 ms con U-Net y flujo grueso a 1 de cada 3, sin duplicados.
- 4x: 0.1 ms por debajo de Michau sin reuse; 6.3 frente a 6.86 ms con U-Net y flujo grueso a 1 de cada 3, sin fallos visibles.
