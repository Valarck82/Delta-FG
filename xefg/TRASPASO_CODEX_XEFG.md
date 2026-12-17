# Traspaso: acelerar XeFG (dlssg-to-xefg) — para Codex / ChatGPT

Escrito por Claude el 17 dic 2026. Codex y Claude trabajan en **la misma rama**, `claude/project-thread-vzw5jq` de `Valarck82/Delta-FG`. Lee este archivo entero antes de tocar nada; la sección 3 dice cómo no pisarnos.

La persona escribe en español: contéstale en español.

> **Codex, al volver (17 dic): lee primero [`XEFG_A_FONDO.md`](XEFG_A_FONDO.md)**, el estudio a fondo de XeFG que hizo Claude a petición de la persona: cómo funciona cada pase, dónde se va el tiempo, propuestas sin pérdida (las copias, tu pendiente 1, son la primera) e ideas exóticas. Claude está con la build 24 (mediciones en Debug para la idea de "las 6 fuentes coinciden").

## 1. Qué es y qué buscamos

- La persona juega con OptiScaler y el plugin **dlssg-to-xefg** de FakeMichau (GPLv3, <https://github.com/FakeMichau/dlssg-to-xefg>), que hace frame generation con la red de **Intel XeFG** en GPUs AMD. Juego de prueba: Stellar Blade a 1440p. GPU: **RX 6700M de portátil (Navi 22, RDNA2)**, no una 6700 XT. Linux (CachyOS) con Proton / vkd3d-proton.
- Nuestro trabajo: una versión del plugin **más rápida que la de FakeMichau con una diferencia de imagen imperceptible** frente a la suya. Base: upstream commit `cd12f3a`.
- Cómo funciona upstream, en corto: la dll llama a la API interna de XeFG (`xefgD3D12Execute`) y ejecuta los shaders de Intel sobre D3D12OnVk (D3D12 encima del dispositivo Vulkan de vkd3d-proton). El "Network port" de FakeMichau sustituye las tres redes de XeFG por kernels SPIR-V propios con productos punto int8 (más rápidos en RDNA2): red de flujo gruesa (features 160x90 → 80x46 → 40x23, convs de 224 canales), red de flujo fina (320x180 → 160x90, 64 canales) y la U-Net de fusión (entrada 1280x720, 12 capas, 15 dispatches; su última capa ya la fusiona FakeMichau). Los pases propios de Intel (warp 42068B, composición 6108B, splat 4004B, 7296B) siguen siendo de Intel.

## 2. Reglas de la persona (obligatorias)

1. **Calidad**: al comparar la build de FakeMichau con la nuestra, la diferencia tiene que ser tan pequeña que no se perciba. Primero lo que no pierde nada; una pérdida ligera solo si no se nota.
2. **Nada de redes propias**: ni entrenar, ni destilar, ni una U-Net más pequeña reentrenada. Se usa la red de Intel tal cual. Sí valen recortes del estilo "DeepReuse" de HelixSR: saltar o reutilizar trabajo, fusionar pases, quitar copias, formatos compactos, hacer menos trabajo donde no hace falta.
3. **Antes de entregar cualquier build**, revisar sus efectos en **2x y en 3x/4x (multi frame generation)**: sincronización de las salidas, estado tras resets, cambio de multiplicador, FG apagado y encendido, contexto nuevo. Ya hubo frames pegados y parpadeo en 4x (sección 7). Decir de antemano a la persona lo que no se puede comprobar sin el juego.
4. **Toda opción nueva va en el menú de OptiScaler**: pestaña *dlssg-to-xefg*, sección *Speed-ups*, cambiable con el juego en marcha y guardada en `OptiScaler.ini` (uno por juego). En la interfaz visible no se pone "Delta FG" (lo pidió la persona en la build 17); el aviso amarillo "Possible image quality loss, use at your own risk" va bajo el título de la sección. **Valores por defecto = el original de Michau: todo lo nuestro apagado**, también lo que da la misma imagen (Direct output) y cualquier opción futura (regla de la persona, 17 dic). El ajuste recomendado (reusos 1 de cada 3, U-Net 3/4, Direct output) va en el botón "Apply recommended" y con "(recommended)" en esos valores, nunca como valor por defecto; "Defaults (original)" lo apaga todo. Las variables de entorno solo dan el valor inicial. La persona no quiere salir del juego para probar cada cosa. Las herramientas de diagnóstico (Debug lines, perfil, volcado de shaders) van en la sección "Debug", debajo de *Speed-ups*; a la vista solo lo que da rendimiento (persona, 17 dic).
5. **No proponer ajustes de kernels, tamaños de wave ni medir la línea base**: la persona ya lo probó. XeFG de FakeMichau marca ~3.0 ms en 2x en el overlay de OptiScaler (2.45 ms en NTE).
6. **Git**: nunca a `main` ni a `historial-delta`. Solo esta rama. Sin force-push.

## 3. Cómo trabajamos los dos en la misma rama

- **Tablero** (sección 9): antes de empezar un pendiente, `git pull`, pon tu nombre en su fila, commit `Tablero: <Codex|Claude> coge <pendiente>` y push. Solo entonces tocas código. No toques un pendiente que tenga el otro.
- **Commits pequeños**, uno por idea. `git pull --rebase` antes de cada push (solo sobre tus commits aún no subidos). Nunca reescribas historia ya subida.
- **Código compartido**: el menú (`Plugin.cpp`, `DrawSpeedups`) y las opciones (`Plugin.h`, `Plugin::Options`) los tocamos los dos. Añade siempre **al final** (opción nueva al final del struct, control nuevo al final de `DrawSpeedups`, clave ini nueva al final de `OptiPluginInit`) para que los merges no choquen.
- **Builds**: cada push que toca `xefg/**` lanza el workflow y genera la dll (sección 4). Numera las builds que entregues a la persona: commit `Build N (<Codex|Claude>): <resumen>`, con N el siguiente libre de la tabla de builds (sección 6), que actualizas en el mismo commit. Espera a que el run salga verde antes de dar la build a la persona; si sale rojo, arréglalo antes de nada.
- **Al terminar algo**, apunta aquí el resultado y lo aprendido (secciones 6 y 7), para que el siguiente no lo repita.

## 4. Estructura y cómo compilar

- `xefg/src/` tiene **archivos completos** de upstream ya modificados: `FrameGenerator.cpp/.h`, `NetworkPort.cpp/.h`, `Plugin.cpp/.h`. El workflow los copia encima de `src/` de upstream `cd12f3a` y compila. Si necesitas cambiar otro archivo de upstream, copia antes el original de `cd12f3a` a `xefg/src/` y edítalo ahí. (Hasta la build 13 esto era `xefg/reuse.patch`; los archivos de ahora dan exactamente el mismo diff.)
- `.github/workflows/xefg.yml` (windows-latest, MSBuild Release x64): clona Delta-FG y upstream `cd12f3a` con submódulos, copia `xefg/src`, compila y sube dos artefactos:
  - `dlssg-to-xefg-reuse`: la carpeta `custom\dlssg-to-xefg\dlssg\dlssg_to_xefg_intel_is_better.dll` + LICENSE, tal cual va en la carpeta de OptiScaler del juego.
  - `diff-vs-upstream`: el diff completo frente a upstream, para revisar.
- Para compilar en local: Windows + Visual Studio 2022, clonar upstream en `cd12f3a` con `--recursive`, `git -C third_party/dxil-spirv submodule update --init third_party/spirv-headers subprojects/dxbc-spirv`, copiar `xefg/src/*` a `src/` y `msbuild dlssg-to-xefg.sln -p:Configuration=Release -p:Platform=x64`.
- `xefg/kernels/` (Delta FG, build 16): `DeltaUNetDown.comp` y `DeltaUNetUpscale.comp` (GLSL propios) y `build_unet_scale.py`, que genera `xefg/src/DeltaUNetScale.h` (SPIR-V ya compilado, no se edita a mano). Para regenerarlo: `python3 xefg/kernels/build_unet_scale.py <upstream cd12f3a>/src/shaders <glslang 16+>` (también usa `spirv-opt`). glslang 15 no vale (le falta `GL_EXT_integer_dot_product`). Compila además el `PortUNetConvDot.comp` de upstream con otros defines para las capas 0 y 11.
- `xefg/kernels/DeltaWatch.comp` + `build_watch.py` (build 24) generan `xefg/src/DeltaWatch.h`: los kernels de las mediciones de Debug, uno por `WATCH` (0 fuentes de 6108B, 1 luminancia de 7296B, 2–3 entrada de la U-Net). `python3 xefg/kernels/build_watch.py <glslang 16+>` (usa `spirv-opt` y `spirv-val`). Sus root signatures las crea la dll (`CreateWatchKernel`, binding N = parámetro N).
- `xefg/LEEME.md` es la guía para la persona (opciones del menú y resultados). Actualízala cuando añadas o quites opciones.

## 5. Mapa del código (lo que hemos añadido)

**`FrameGenerator.cpp`**
- `Spans`: tiempos de las copias de la propia dll (captura, copia del frame generado, copia del real), solo con el perfil activo.
- `DirectOutputUsable()` + `Interpolate()`: "Direct output". XeFG escribe el frame generado directamente en la salida de OptiScaler (sin copia) si el recurso es compatible (mismo formato, UAV, tamaño, 1 mip). En 3x/4x solo para el primer frame del par (ver contrato en la sección 7). `Context::outputPtrs` es la lista de salidas que se le da a XeFG; no cambia dentro de un par.
- `HalfUsable()` / `CaptureHalf()` (build 20, "Reduced MVs and depth"): `Reduce::Half` (MV y profundidad del tamaño del backbuffer: el `HalfInputs.hlsl` de upstream) o `Reduce::Scaled` (de un upscaler: `DeltaScaledInputs`, al 80 % por eje, con su propio `scaledPass`). El escalado de los MV se ajusta igual que en upstream (`half / size`).
- `Evaluate()`: con salida directa solo pone una barrera UAV; si no, copia como upstream. Llama a `NetworkPort::ResetReuse()` en un contexto nuevo, con FG apagado y tras un par que no se pudo interpolar.

**`NetworkPort.cpp`**
- `namespace Profile`: timestamps por dispatch (opción "Per-dispatch profile"); cada 10 s escribe medias en µs en `dlssg_to_xefg_intel_is_better.log`. Cuesta ~40 µs por timestamp, así que con el perfil activo los totales suben (~4.4 ms en vez de 2.45): compara dispatches entre sí, no totales.
- `struct Reuse` (`Due()`, `DueInner()`, `TurnSteps()`, `Reset()`): decide si toca ejecutar entero o reutilizar. Lee la opción del menú en cada frame; un cambio de N o de cualquier opción fuerza una ejecución completa. `TurnSteps()` (build 22) cuenta cuántos pasos baja el reuso según cuánto cambió el giro de cámara (media de 3 frames reales) desde la última ejecución completa (`ReuseMotionLimit()`, opción "Anti-ghosting on camera turns").
- `deepReuse[5]` (una por posición del frame en el par en 3x/4x), `coarseReuse`, `refineReuse`; `ApplyReuseReset()` las resetea; `TimeKey()` mete el tiempo de interpolación (y la posición) en la clave de reuso.
- `RecordCoarse()`: red gruesa entera 1 de cada N frames reales; la cabeza siempre.
- `RecordRefine()`: convoluciones 2–7 de la red fina 1 de cada N; entrada, primera conv y cabeza siempre.
- `RecordUNet()`: capas 2 a 6 de la U-Net una vez cada N evaluaciones de cada posición. Las demás evaluaciones reutilizan `part.deepSlots[slot]` (tensor por posición en 3x/4x) o `t[DeepLast]` en 2x.
- `RecordUNet()`, resolución reducida (build 16, opción "U-Net resolution"): con 3/4 o 1/2 toda la U-Net va a `W x H` reducidos (pares). `DeltaUNetDown` pasa la textura de entrada de XeFG a `part.reduced[0]` (como la lee la capa 0: cada dword + 0x80808080, halo 0x80808080) y `part.reduced[1]` (skip de la capa 11, tal cual). Las capas 0 y 11 usan `DeltaUNetScaleLayers` (los mismos kernels de upstream con `IN_TEX=0` / `OUT_TEX=0 SKIP_TEX=0`, misma configuración de grupos). `DeltaUNetUpscale` interpola bilinealmente `part.reduced[2]` a la textura de salida de XeFG, que 6108B lee igual que siempre. Solo en la ruta de productos punto SPIR-V. La clave de reuso lleva el tamaño reducido, así que cambiar la opción fuerza una ejecución completa.
- Volcado de shaders (`DLSSG_TO_XEFG_DUMP` / opción del menú) en `OnPipeline()`.
- `namespace Watch` (build 24): las mediciones de Debug. 6108B y 7296B son ahora shaders conocidos (`Layer::Compose`, `Layer::Luma`; sus etiquetas del perfil no cambian) para que `DispatchSeen` grabe la medición alrededor de su dispatch (`Watch::Around`) y restaure el estado de XeFG con `Apply`; la de la U-Net va en `RecordUNet` (`Watch::UNetInput`). Los kernels suman en `port.watch.counters` (nunca se borran); `Watch::End` los copia tras cada evaluación medida a un anillo de 8 slots de readback, que se lee 8 evaluaciones después, y las diferencias van a medias de 10 s en el log (`Watch: ...`). Si un kernel de medición no se crea, solo esa medición se apaga (`watchFailed`), no el port. `Profile::Part` ahora restaura el contador de dispatches de la parte de fuera (las mediciones dentro de la U-Net no renumeran `port unet #NN`).
- La prueba "42068B test" (builds 20–23) ya no existe: se quitó del código tras la última medida (`D3D12OnVk.cpp` vuelve a ser el de upstream; no hay copia en `xefg/src`).
- `NetworkPort::Replacement()` es de upstream (sustituye el flow upsample de XeFG por hash); no lo borres (ya rompió el link una vez).

**`Plugin.cpp / Plugin.h`**
- `Plugin::Options`: `deepReuse`, `coarseReuse`, `refineReuse`, `reuseMotion`, `directOutput`, `profile`, `dumpShaders`, `unetScale` (atómicos, se leen en caliente).
- `environmentRead`: variables `DLSSG_TO_XEFG_*` como valores iniciales. `OptiPluginInit`: claves ini `DeepReuse`, `CoarseReuse`, `RefineReuse`, `ReuseMotion`, `DirectOutput`, `UNetScale`. `DrawSpeedups()`: la sección del menú (API en `optiscaler_plugin.h`: `SliderInt`, `SliderFloat`, `Combo`, `Checkbox`, `ItemTooltip`, `Disabled`, `GetInt/SetInt`…).

## 6. Estado y mediciones

| Build | Commit | Qué | Resultado de la persona |
|---|---|---|---|
| 7 | 72b4a65 | Direct output | 2x: 2.87 ms frente a 3.0 de Michau |
| 8 | c150a8b | Compact warps, DEEP_REUSE_PAIR | Compact warps inútil; DEEP_REUSE_PAIR parpadeaba en 4x (quitados) |
| 9 | 7e6095c | Deep reuse por posición en 3x/4x | — |
| 10 | ab939ae | Direct output solo en el primer frame del par en 3x/4x | 4x sin opciones: 0.1 ms menos que Michau, sin fallos. 4x con U-Net y flujo grueso a 1 de cada 3: 6.3 frente a 6.86 ms, "no veo problemas" |
| 11 | 6a44459 | Reuse se rehace entero tras resets, pares saltados, FG off, contexto nuevo, cambio de multiplicador | — |
| 12 | ba3772e | Reuse de la red de flujo fina | sin probar |
| 13 | 6e6b3ff | Todo en el menú de OptiScaler | Robin comprobó que pasar de 2 a 3–5 en el selector aumenta el coste. Reuso de la red fina sin verificar |
| 14 | f16d008 (run 49960191045) | Reuso de U-Net fijo desde 2. Se retira el selector y se conserva la frecuencia | Prueba de dependencias superada. Pendiente de prueba en el juego |
| 15 | 3681cac (run 49961244443) | Pendiente 2: última capa de la U-Net + composición 6108B en un solo kernel (opción "Fuse U-Net output with the composition", apagada por defecto). Incluye la 14 | **Fusión desastrosa**: 4x con reuso 3/3/3, 2.08 → 3.93 ms por frame falso (6.25 → 11.79 por real). Sin la opción, igual que la 14 |
| 16 | 9ab7ff3 (run 49964537838, con el merge 636eb5c) | Quita la fusión de la 15 (código de la 14). Pendiente 4: selector "U-Net resolution" Full / 3/4 / 1/2 (Full por defecto) | Sin probar |
| 17 | 60a300d, d0cc00e, a167753, 54ea48a (Claude, no se entregó sola: va en la 18) | Sección del menú renombrada a "Speed-ups" (sin "Delta FG"), aviso amarillo "Possible image quality loss, use at your own risk", botones "Apply recommended" (reusos 3, U-Net 3/4) y "Defaults (original)", y "(recommended)" en esos valores. "Direct output" pasa de desplegable a casilla on/off (on = modo 2) y **apagada por defecto** | — |

- 2x con U-Net y flujo grueso a 1 de cada 3 (y protección de giro): **2.5 ms frente a 3.0** de Michau, sin personajes duplicados.
| 18 | 3aea5b7 + 60c116a (run 49972263589) | Pendiente 7: **Own composition** (6108B propio, casilla apagada por defecto, no está en "Apply recommended" hasta probarla). Incluye la 17 (menú). "Camera turn protection" pasa a llamarse **"Anti-ghosting on camera turns"** con una explicación sencilla (pedido de la persona; la clave del ini sigue siendo `ReuseMotion`) | — |
| 19 | 8f75be9 (run 49974594885) | Own composition corregida: en la 18 cada fuente se leía dentro de su rama de mezcla y esperaba a la anterior (lecturas en serie, +0.05 ms en NTE 4x según la persona; el kernel sí corrió y la imagen estaba bien). Ahora se lanzan todas las lecturas necesarias juntas y luego se mezcla con selects, sin ramas; la textura de la U-Net se lee antes de la barrera. Sección nueva **Debug** debajo de *Speed-ups* con "Debug lines" (sacada de *Settings*), "Per-dispatch profile (log)" y "Dump XeFG shaders" (`DrawDebug()`; nada se guarda). Pedido de la persona: en la vista normal solo lo que da rendimiento | — |

| 20 | f2ac4ec (Claude, run 49980615127) | Quita "Own composition" (pendiente 7 descartado). Botón **"Apply maximum savings"** (pedido de la persona): reusos 6/6/6, U-Net 1/2, Direct output, Anti-ghosting se queda en 0.004. **"Reduced MVs and depth"** (pedido de la persona): la casilla "Half-res MVs and depth" de Michau pasa a *Speed-ups* (misma clave `HalfInputs`); en nativo/AA nativo sigue a la mitad, con upscaler ahora reduce al 80 % por eje (`FrameGenerator::HalfUsable` devuelve `Reduce::Half/Scaled`, `CaptureHalf(..., scaled)` con `scaledPass` y `xefg/kernels/DeltaScaledInputs.hlsl`, compilado por el workflow con el dxc del SDK de Windows); entra en "Apply maximum savings". Debug: **"42068B test"** (sin escrituras de warp / sin lecturas / sin ambas; `D3D12OnVk.cpp` copiado de upstream con `WarpTestSurgery()`, pipelines creados al elegir cada prueba en `NetworkPort::WarpTestPipeline()`). Tooltip de "U-Net resolution": solo en el modo Int8 dot products | — |

| 21 | 44c78aa (Claude, run 49982276447, **no se entregó**: la sustituye la 22) | Anti-ghosting menos agresivo (la persona, 17 dic: "con simplemente mover ligeramente la cámara, todas las optimizaciones se esfuman"). Dos casillas bajo "Anti-ghosting on camera turns", apagadas por defecto y fuera de los botones hasta probarlas: **"Ignore camera shake"** (`smoothTurn`, `SmoothTurn`: `Reuse::Moved()` compara la media de los últimos 3 giros, `CameraMotion::smooth`; cambiar la casilla fuerza una ejecución completa) y **"Anti-ghosting on flow nets only"** (`turnFlowsOnly`, `TurnFlowsOnly`: `Reuse::deep` hace que la U-Net ignore los giros) | — |

| 22 | f4d5f5e (Claude, run 49983410012) | La persona (17 dic): los duplicados en giros también salen con el de Michau (son de XeFG); que el anti-ghosting no quite los reusos de golpe sino **gradualmente** y con pasos largos ("si lo tengo en 3, para que baje a 2 tiene que ser justificable el ghosting"). Quita las dos casillas de la 21. `Reuse::TurnSteps()`: pasos = cambio del giro (media de 3 frames reales, `CameraMotion::smooth`) frente a la última ejecución completa / `reuseMotion`; `DueInner()` ejecuta completo cuando `calls >= every - pasos` (mínimo 1). Valor por defecto 0.01 (~16 px por frame a 1440p), clave nueva `ReuseTurnStep`; los botones ponen 0.01 | — |

| 23 | 87b77e9 (Claude, run 49987712770) | "42068B test" con un 5.º modo, **"Without buffer reads"** (`test & 4`: los 44 `OpAccessChain` sobre los SSBO del flujo y de los candidatos del splat leen el elemento 0; comprobado con dxil-spirv local sobre el DXIL real, mismas cuentas que en el juego: 16 / 52 / 44). Para decidir si compensa reescribir 42068B leyendo una sola vez lo que comparten los 4 píxeles de cada hilo. La persona pidió borrar la prueba en cuanto responda. Tooltip de U-Net resolution sin arquitecturas | — |

| 24 | 8012761 (Claude, run 49995590948) | Mediciones en Debug para las ideas de `XEFG_A_FONDO.md` (todas apagadas, solo leen, no se guardan): **"Measure: blended images that agree"** (antes de 6108B, cuánto coinciden sus 6 fuentes), **"Measure: luma of the previous frame"** (alrededor de 7296B, si la luminancia de A es la de B del par anterior bit a bit), **"Measure: U-Net input that repeats"** (antes de la U-Net, bloques idénticos a la última evaluación de la misma posición). Lleva también la retirada de la prueba 42068B test (dd56e98) | — |

- La siguiente build libre es la **25**.

Coste por dispatch medido (1440p, 2x, ya descontado el coste del perfil), en µs:

| Pase | µs | Nota |
|---|---|---|
| U-Net de fusión (nuestra) | ~810 | 50–65 % del pico int8 dot4 del 6700M |
| 42068B (Intel): warp de los dos frames + entrada de la U-Net | 465–585 | memory-bound; quitar sus 4 escrituras de warp solo ahorra ~120 |
| 6108B (Intel): composición final | 360–400 | memory-bound |
| Red de flujo fina | ~355 | |
| Red de flujo gruesa | ~305 | |
| Splat 4004B (Intel) | 90–156 | |
| 7296B (Intel) | ~79 | |
| Copias de la dll: captura / frame generado / frame real | ~133 / ~85 / ~116 | la del generado desaparece con Direct output |

## 7. Lecciones (no las repitas)

- **Contrato de XeFG (`XeFG.h`)**: el trabajo caro de un par solo se hace en la llamada que empieza en el frame 0; las siguientes lo reutilizan y **deben pasar los mismos frames y la misma lista `ppOutputs`**. XeFG coge las salidas al principio del par. Cambiar una entrada a mitad de par dio en 4x frames de más de 1 s antes "pegados" y parpadeo rápido. Por eso Direct output solo vale para el primer frame del par.
- **La salida profunda de la U-Net depende del tiempo de interpolación**: compartirla entre los frames de un mismo par en 3x/4x parpadea. Se reutiliza por posición.
- **Sin protección de giro**, reutilizar a 1 de cada 6 duplicaba al personaje en giros fuertes de cámara.
- Los 4 warps de XeFG ya están en el formato del backbuffer (R10G10B10A2 en Stellar Blade): compactarlos no ahorra nada.
- La entrada y la salida de la U-Net son R32G32B32A32_UINT a 1280x720 (16 canales int8).
- Los pases de Intel están limitados por memoria; fusionar 42068B con 6108B no compensa.
- Con el perfil activo, cada timestamp cuesta ~40 µs.
- Interpolar la UI es más barato que no hacerlo (~0.1 ms): no tocar.

### Revisión de Codex sobre el código de la build 13

Análisis estático en `759aac2`. Sin cambios de binario ni nuevas medidas. Las siguientes cifras son estimaciones.

- **U-Net y trabajo sin consumidor.** En `NetworkPort.cpp`, `UNetDefs` y `RecordUNet`, cuando `reuse` es verdadero se conserva la salida 6 de esa posición. La capa 7 lee 6 y 1, la 9 lee 8 y 0, y la 11 lee 10 y la entrada. La capa 2 solo alimenta a 3 y 5, que tampoco llegan a la salida durante el reuso. Por tanto basta ejecutar 0, 1 y 7–11. Con `DeepFrom=3` se calcula 2 en vano, con 4 sobran 2–3 y con 5 sobran 2–4. Con 2 ya se omiten. Las pasadas completas siguen necesitando todas las capas. La ayuda del menú sugiere una diferencia de calidad que el grafo actual no justifica.
- **Comprobación propuesta.** Comparar el mismo tramo y los mismos reinicios con `DeepReuse=3` y `DeepFrom=3` frente a 2, opción ya disponible. Cambiarla reinicia el historial. Igualar las posiciones temporales, las decisiones de giro y las pasadas completas antes de comparar píxeles. Con 1280×720 de entrada, la capa 2 representa 1,062 de 10,351 mil millones de operaciones de multiplicación y acumulación de la red. Si el coste fuera proporcional al trabajo aritmético, 810 µs × 10,26 % × 2/3 darían unos 55 µs por par en 2x. Las lecturas, escrituras y pasadas completas forzadas cambian el resultado. Ahorro nulo con reuso apagado o si ya se usa 2.
- **Captura.** `FrameGenerator::Evaluate` copia a `OutputReal` si se solicita, incluso con FG apagado. Solo el primer índice captura el historial. Con dos destinos probaría primero agrupar las transiciones de ambas copias manteniendo `CopyResource`. Después valoraría una lectura con dos escrituras para formatos compatibles. El historial debe quedar limpio, la barra solo se dibuja en las salidas. Mantener la ruta original si falta un destino, las vistas no son compatibles o la captura falla. No deducir que se puede omitir una escritura por repetirse un puntero. En el código público de OptiScaler, `FlipMeterFG_Dx12.cpp` y `FlipMeterFG_Vk.cpp` pasan `OutputReal` nulo, mientras que `NvngxReprojection_Dx12.cpp` puede restaurarlo entre llamadas. Falta confirmar la ruta concreta del juego.
- **Otro posible ahorro en 3x/4x.** Sin compartir los flujos y con tiempos propios, `TimeKey` incluye la posición pero `coarseReuse` y `refineReuse` tienen un historial cada uno. Si se ejecutan por posición, alternar la clave impide reutilizar. Estudiar historiales y tensores separados por posición solo si interesa ese modo. Reutilizar datos de pares anteriores puede afectar a la imagen. No tocar `ppOutputs` ni compartir resultados entre tiempos distintos.

### Valoración de Claude sobre la revisión de Codex (17 dic)

- **Capas sin consumidor: correcto.** Comprobado en `RecordUNet`: en un frame reutilizado la salida de la capa 2 solo la leen la 3 y la 5 (skip), que no se ejecutan. `DeepFrom` 3, 4 o 5 dan **la misma imagen** que 2 y solo gastan más. Arreglo: en reuso saltar siempre 2–6 y quitar la opción "U-Net reuse from layer" (y la clave `DeepFrom`). Sin pérdida frente al reuso actual. Como la U-Net corre una vez por frame generado, en 3x/4x el ahorro se multiplica: ~55 µs por frame generado con N=3, unos 0.15 ms por frame real en 4x (estimación). Prueba inmediata con la build 13: poner "U-Net reuse from layer" a 2.
- **Copias de captura: viable, sin pérdida, poco ahorro.** Unos 20–50 µs por frame real; no crece con el multiplicador. Mantener la ruta original como respaldo, como propone Codex.
- **Más interesante para 3x/4x:** `Evaluate` copia el backbuffer a `OutputReal` en cada llamada que lo trae. Si OptiScaler lo pasa en los 3 frames de un par en 4x, son 2 copias de ~116 µs más por frame real. Antes de quitar nada, registrar en el log (una vez por par) en qué índices llega `OutputReal` y con qué puntero; quitarla solo con pruebas de que OptiScaler no la necesita.
- **Historiales por posición con flujos sin compartir: descartado.** La persona deja "Share flow nets" siempre activo; con él las redes de flujo corren una vez por par.

### Build 14 (Codex) · Pendiente 5 resuelto

Robin confirmó en la build 13 que elegir una capa inicial mayor que 2 sube el coste. Ahora, cuando `Due` permite reusar, la 7 lee la salida guardada de 6 para esa posición y la 1 actual. Ejecutar las capas 2 a 5 solo produciría entradas descartadas. Una comprobación en compilación detecta futuras conexiones desde ellas a las capas posteriores a 6. Cada pasada completa mantiene la red entera. El ajuste antiguo `DeepFrom` y su variable de entorno se ignoran. El ahorro adicional es cero si ya se usaba 2 o el reuso estaba desactivado.

Comparación con el código anterior de `cd43636` en un banco C++ de dependencias. Se ejecutó la lógica de selección y reuso, representando cada salida por su capa y sus entradas, con las cuatro posiciones iniciales del selector antiguo, 2x/3x/4x, N de 1 a 6, reinicios, cambios de frecuencia, resolución, tiempo de interpolación y giro. Coincidieron la salida y la historia de las 8.888 evaluaciones (4.276 completas y 4.612 con reuso). La comprobación rechazó una conexión de prueba de 2 a 7. Esto comprueba dependencias, quedan pendientes los píxeles y los tiempos GPU de la build en el juego. Se mantienen las salidas de XeFG, la capa final y `6108B` sin cambios.

### Lección de las builds 18–19 (composición propia)

6108B y 42068B están limitados por el ancho de banda de memoria (6108B mueve ~32 B por píxel a ~260 GB/s; 42068B ~160 MB por evaluación en ~600 µs, cerca del pico de ~320 GB/s del 6700M). Hacer su cálculo más barato no gana nada: solo cuenta leer o escribir menos bytes. Saltar fuentes por peso casi nunca se aplica en escena quieta. Además, en un kernel así hay que lanzar todas las lecturas a la vez; si dependen de un cálculo previo (los pesos), se pierde latencia. Para comparar un dispatch, usa su línea del perfil en el mismo sitio con la opción encendida y apagada; 4004B y 42068B cambian mucho con la escena (117 frente a 220 µs, 610 frente a 700).

### Lección de la build 15 (fusión de la capa 11 con 6108B)

- Meter la composición en el epílogo de la conv de la U-Net costó ~1.85 ms más por frame generado en vez de ahorrar ~0.1. Causa probable: la conv de 1440p tiene pocos hilos (cada uno hace 4 texels = 16 píxeles) y escribe y lee píxeles separados 8 posiciones dentro de cada instrucción. Las escrituras a la salida quedan dispersas (líneas de caché a medio llenar, con la salida probablemente comprimida) y las lecturas de las 6 imágenes no aprovechan la caché, mientras que 6108B lee y escribe bloques contiguos de 8x8 con 64 hilos por grupo.
- Para pases de Intel que van limitados por memoria, la forma de los accesos importa más que el tráfico ahorrado. Si alguien lo reintenta, la composición tiene que hacerse con hilos por píxel contiguos (pasar los texels por LDS y recolocar hilos), y aun así la ganancia máxima es ~0.1 ms por frame.

### MFG de 2x a 6x · Investigación de Codex sobre 3681cac

**Perfil real de Stellar Blade, 4x, 1440p.** En el intervalo de 975 evaluaciones de la build 15 que terminó a las 22:51:15 se registraron 325 capturas y 325 copias a `OutputReal`. Compatible con una copia por par. El agregado no indica en qué índice se escribe ni permite omitirla. En vkd3d los objetos de `Vkd3dParameters` se crean de nuevo en cada evaluación. Si se instrumenta, seguir la identidad original y el índice, no la dirección del envoltorio. El pase de salida del generado se marca incluso en la ruta directa, así que su media incluye barreras y el coste del perfil.

**Qué se repite con los flujos compartidos.** Las 650 evaluaciones adicionales del intervalo registran `FlowUp`, `4004B a467` y `42068B 5927` antes de la U-Net. El primero escala el flujo al tiempo de la imagen. El segundo proyecta usando el vector escalado a ese tiempo. Compartir el resultado completo cambiaría la geometría. No hay evidencia para multiplicar `7296B` por todas las imágenes generadas. `Profile::Report` agrupa por posición ordinal de dispatch y etiqueta, y filtra recuentos menores que la mitad de las evaluaciones. Esto explica por qué faltan pases de la primera imagen y de la U-Net con reuso. Para estudiar MFG conviene sumar por pase independientemente del ordinal y dividir por el número de pares. Mantener también la frecuencia por índice.

**Banco aislado Vulkan en la RX 6700M, 2560×1440.** Patrón distinto por posición en R10G10B10A2. Se comparó una primera salida directa y el resto con copia frente a escribir cada salida directamente en su destino. Mismos bytes al alternar multiplicadores. Dos tandas, 24 rondas de calentamiento y 71 comparaciones en orden aleatorio por tanda y multiplicador. Mediana de la diferencia por par de imágenes reales en las 142 comparaciones. Se descartó una tanda con el juego en marcha.

| Multiplicador | 2x | 3x | 4x | 5x | 6x |
|---|---:|---:|---:|---:|---:|
| Copias evitables en el banco | 0 | 1 | 2 | 3 | 4 |
| Ahorro aislado en µs por par | ≈0 | 40,4 | 72,8 | 133,8 | 220,5 |

Es un ensayo de escritura y copia, sin ejecutar XeFG. La ruta en el juego sigue pendiente. Idea para investigar sin cambiar `ppOutputs`: en D3D12OnVk, al grabar cada llamada, resolver la vista de almacenamiento de la salida privada de esa posición al destino compatible de OptiScaler. Antes comprobar todos los usos, barreras, vida del recurso y escritura efectiva para esa posición. Conservar la copia si no se puede asegurar antes de grabar. No cambiar la lista a mitad del par ni modificar los shaders de composición.

**Tres pruebas descartadas en 42068B.** Se compiló el GLSL del repo y tres variantes de banco que comparten lecturas por dirección, comparten la vecindad de flujo en un bloque 2×2 o recuperan el candidato de splat ya leído. Coincidieron las cuatro imágenes y el tensor de entrada byte por byte en cinco casos sintéticos con tiempos distintos, en RADV y Vulkan por software. Pese a bajar de 130 a 116 instrucciones VMEM en la segunda variante, ninguna produjo una ganancia grande y estable en los cinco casos. No introducirlas en la DLL. Los datos y pesos del banco son sintéticos. No equiparar esos tiempos al DXIL del juego.

Se amplió además el banco de dependencias de la build 14 a cinco posiciones. Coincidieron los historiales y la salida simbólica en 22.208 evaluaciones de 2x a 6x, con cambios de multiplicador. Referencia local del banco y resultados en `~/.codex/visualizations/2026/12/12/01a2687c-fd46-77a3-bfa0-90412c922b67/XeFG_MFG_coste`.

### U-Net a 3/4 ahorra poco (Claude, 17 dic, build 20)

La persona midió en NTE ~0.12 ms con 3/4 y ~0.6 con 1/2. Perfil de una evaluación tras cambiar a 3/4 (log de las 23:51): `DeltaUNetDown` ~184 µs y `DeltaUNetUpscale` ~61 µs ya descontado el perfil. Los dos leen o escriben las texturas de 1280x720 enteras, así que su coste casi no baja con la escala; en 3/4 la red solo ahorra ~0.35 ms y se lo comen. Mejora posible, no hecha (la persona pide ahorros grandes): leer la textura con el reescalado dentro de la capa 0 y de la última capa up y quitar `DeltaUNetDown` y sus tensores (~0.1 ms más en 3/4). Para confirmarlo falta un perfil estable a 3/4 con los reusos en off.

### Estudio a fondo de XeFG (Claude, 17 dic, pedido de la persona: "optimizaciones claras sin tocar la calidad" e ideas exóticas tipo deep reuse)

Informe completo: [`XEFG_A_FONDO.md`](XEFG_A_FONDO.md) (copia en el repo; la de la persona: https://claude.ai/artifact/GQxJUh6AYSkwzLHPKRyva5 ). Hecho con los 38 shaders del volcado de la persona (zip en las subidas del proyecto, descompilados con `dxil-spirv --glsl`), el código de upstream y los perfiles de las builds 22–23. Nada implementado: la persona decide.

- Por par: 7296B (luminancia de A y B a 640x360 y 160x90 int8; lee los dos frames enteros), red gruesa, 3916B (sube rasgos de la gruesa), 3832B (sube el flujo a 1/4; tres variantes por escala 2/4/8), 3216B (deforma la luminancia con el flujo grueso), red fina. Por frame generado: FlowUp (upstream), 4004B (splat de MV a t con atomicMax por profundidad), 42068B (warps: `_23` A por flujo, `_24` B por flujo, `_25` A por MV, `_26` B por MV, alfa escrito a 0; entrada de la U-Net), U-Net, 6108B (5 pesos sigmoides; mezcla `_14/_15` con w0, `_12/_13` con w2, `_24/_25` sin mover con w3, w1 y w4 entre ellas; luego UI). 4324B/4680B/6676B son variantes de 7296B, 6032B de 6108B, 38704B/38888B/41888B de 42068B (otros modos de UI); no corren en NTE.
- Sin pérdida, por orden: copias (pendiente 1, Codex: generados 2–3 directos, captura y copia del real con una sola lectura del backbuffer; ~0.1–0.3 ms por frame real en 4x); 7296B tomando la luminancia de A del par anterior (~40 µs por frame real; comprobar que XeFG usa la misma textura cada par); splat de los 3 tiempos de un par en una pasada (~25 µs por frame generado); no guardar warps y recalcularlos en la composición (0–130 µs, arriesgado); los 3 frames de un par juntos (~100 µs por frame generado, muy arriesgado).
- Exótica con más futuro: **las 6 fuentes de 6108B coinciden** → la salida no depende de los pesos de la U-Net (la mezcla queda entre el mínimo y el máximo de las fuentes; si son iguales, idéntica bit a bit; si difieren ≤ 1 paso de 10 bits, error ≤ 1/1023). Ahí se puede saltar la última capa de la U-Net, leer 1 warp en vez de 4 en la composición y escribir 1 en 42068B. Marca calculada dentro de 42068B (cirugía de SPIR-V como la prueba de las builds 20–23) y guardada en los 2 bits de alfa de los warps. Primer paso propuesto: una medición en Debug del % de bloques 8x8 que coinciden con 0/1/2/4 pasos.
- Descartadas en el informe: FlowUp una vez por par (cambia el redondeo), quitar barreras (no medible con el perfil), cola asíncrona (la decide OptiScaler), formatos menores para los warps (con pérdida).

## 8. Shaders de XeFG: volcado y descompilación

- Los shaders de Intel van cifrados dentro de `libxess_fg.dll`. Para sacarlos: opción del menú *Dump XeFG shaders* (o `DLSSG_TO_XEFG_DUMP=1`); se guardan en `xefg_shaders/` junto a la dll, con nombre `<tamaño>B_<hash>.dxil` (DXIL con su root signature). Necesita a la persona y el juego.
- Descompilar: compila `dxil-spirv` (está en `third_party/dxil-spirv` de upstream, con CMake) y ejecuta `dxil-spirv <archivo>.dxil --glsl --typed-uav-read-without-format --enable-shader-i8-dot --output <salida>.glsl`.
- Ya descompilados en `xefg/shaders/` (derivados del código de Intel: no publicar fuera de este repo privado):
  - `42068B_warp_y_entrada_unet.glsl`: warp a resolución completa de los dos frames (flujo + MV/profundidad); escribe 4 imágenes RGB a resolución completa y la entrada de la U-Net (16 canales int8, media resolución).
  - `6108B_composicion_final.glsl`: composición final a resolución completa. Conv 1x1 subpíxel de la salida de la U-Net → 5 pesos sigmoide, mezcla de los 4 warps + modos de UI. Bindings: `t0` salida de la U-Net, `t1`–`t4` los warps, etc.

## 9. Pendientes, en orden recomendado (tablero)

| # | Pendiente | Dueño | Estado |
|---|---|---|---|
| 1 | Copias de captura y copias de salida de los generados en 3x+ | Codex | Evaluadas en banco de 2x a 6x (0 / 40 / 73 / 134 / 220 µs por par). Propuesta en §7, sin modificar la DLL. **Integración: Codex** (es su diseño y su banco), en la siguiente build libre. Claude revisa antes de entregarla la sincronía de salidas en MFG (contrato de `ppOutputs`, lecciones de las builds 7, 10 y 11) |
| 2 | Última capa de la U-Net dentro de la composición (6108B) | Claude | Descartado: casi el doble de lento en la build 15. Quitado en la build 16. Ver §7 |
| 3 | U-Net dispersa | libre | — |
| 4 | U-Net a resolución reducida: selector "completa / 3/4 / 1/2" en el menú (pedido por la persona, apagado por defecto) | Claude | Hecho en build 16, pendiente de prueba en el juego (calidad frente a Full y a Michau, ms en 2x y 4x) |
| 5 | U-Net en reuso: saltar siempre capas 2–6 y quitar `DeepFrom` (hallazgo de Codex) | Codex | Resuelto en build 14. Ver §7. La capa 11 queda para Claude |
| 6 | MFG, índices y copias de `OutputReal` | Codex | 325 copias en 975 llamadas de 4x. Índices sin confirmar. Se conservan todas las escrituras |
| 7 | Composición final (6108B) propia: convs 1x1 con productos punto int8, pesos en memoria compartida y sin leer las fuentes cuyo peso no cambia el píxel | Claude | **Descartado** (builds 18–19, código en 8f75be9): en el mismo sitio de NTE 4x, 485 µs frente a 462 del 6108B de Intel. 6108B está limitado por el ancho de banda (~32 B por píxel, ~80 % del pico del 6700M), el cálculo más barato no cuenta y los pesos casi nunca se saturan, así que no se ahorran lecturas. Quitado. Ver §7 |
| 8 | U-Net resolution en DXIL (D3D12: Windows, o vkd3d-proton con "Run on vkd3d-proton's Vulkan device" apagado), modo Int8 dot products: `DeltaUNetDown`/`DeltaUNetUpscale` en HLSL y variantes DXIL `IN_TEX=0` / `OUT_TEX=0 SKIP_TEX=0` de `PortUNetConvDot.hlsl`, compiladas con el dxc del CI | Claude | Aplazado por la persona (17 dic: "vemos eso luego"). Se puede probar en Linux apagando esa casilla |
| 9 | Mediciones de las ideas exóticas (6 fuentes de 6108B, luminancia de 7296B, entrada de la U-Net) | Claude | Build 24, esperando el log de la persona. Con sus números se decide qué se construye |

Reparto propuesto: Codex empieza por el 1 (pequeño, sirve para aprender el ciclo de build) y sigue con el 4 y el 3, que tocan los dos `RecordUNet()` y conviene que los lleve el mismo. Claude coge el 2 solo si la persona se lo pide. Cada uno lo marca en la tabla antes de empezar.

1. **Copias de captura** (sin pérdida, ~0.05 ms, `FrameGenerator.cpp`). Quedan dos lecturas completas del backbuffer: `CaptureRealFrame()` lo copia al historial (~133 µs con profundidad/MV/hudless) y `Evaluate()` copia el frame real a la salida de OptiScaler (~116 µs). Idea: un único pase de compute que lea el backbuffer una vez y escriba las dos cosas. Mirar también si OptiScaler necesita de verdad la copia del frame real (si puede presentar el backbuffer él mismo, la copia sobra). Riesgo: estados de recursos y barreras; comprobar 2x y 4x.
2. **Fusionar la última capa de la U-Net en 6108B** (sin pérdida, ~0.05–0.09 ms, difícil). Se ahorra escribir y leer el tensor 1280x720x16 int8 (~30 MB de tráfico). Exige sustituir el 6108B de Intel por un shader propio que haga esa capa + la composición, igual que hace upstream con el flow upsample (`NetworkPort::Replacement`, enganchado en `D3D12OnVk.cpp` al crear el pipeline, por tamaño + hash) manteniendo la root signature de XeFG. Hay que reproducir también los modos de UI de 6108B. Poca ganancia para el esfuerzo: hazlo después de los demás si no hay nada mejor.
3. **U-Net dispersa** (con pérdida controlada). Marcar teselas donde los 4 warps coinciden y la entrada apenas cambió respecto a la última ejecución, y en ellas saltar la U-Net y conservar su salida anterior (reuso por tesela). Los kernels de la U-Net son nuestros, así que cada workgroup puede leer una máscara y salir antes (D3D12OnVk no tiene ExecuteIndirect ni predicación). Cuidado con el campo receptivo: las capas profundas mezclan vecinos; empezar por las capas a resolución completa. Opción en el menú con umbral.
4. **U-Net a 3/4 de resolución** (con pérdida, ~0.3 ms, la mayor ganancia que queda). Reescalar la entrada de 16 canales que deja 42068B a 960x540, ejecutar la U-Net ahí y reescalar su salida a 1280x720 para 6108B. Riesgo: pesos de mezcla más suaves en bordes finos y en personajes en movimiento. Opción en el menú, apagada por defecto, para que la persona compare con Michau en 2x y 4x.

### Progreso del pendiente 2 (Claude, 17 dic)

Viable. Diseño:
- A 1440p la última capa de la U-Net son dos dispatches: el up (`port unet #13`, ~65 µs netos) y la conv 3x3 que escribe la textura de salida de 1280x720x16 bytes (`#14`, ~135 µs). Luego 6108B (~360 µs) la vuelve a leer.
- El kernel fusionado es la variante de la capa 11 de `PortUNetConvDot.comp` con `-DCOMPOSE=1`: en vez de `imageStore` de los 16 canales, cada hilo hace la composición de 6108B en sus 2x2 píxeles a resolución completa (conv 1x1 subpíxel → 5 sigmoides → mezcla de las 6 fuentes → modos de UI → escritura en la salida de 6108B). Mismo resultado bit a bit en la parte entera; la mezcla repite las operaciones de 6108B en el mismo orden.
- 6108B se reconoce por tamaño + hash (6108 bytes, `0x1213971ea7ad8726`). Su root signature: tablas con t0 (salida de la U-Net), t1–t4 (warps), t5–t7 (pesos, escala y sesgo, buffers tipados), u0 (salida), t8–t12 (UI y 2 fuentes más) y 18 constantes en b0. El kernel fusionado recibe sus descriptores tal cual (`Descriptor(c, Srv, n)`) y las 18 constantes tras las 12 suyas.
- `RecordUNet` deja la conv de la capa 11 pendiente; si el siguiente dispatch de XeFG es 6108B, se graba el kernel fusionado y 6108B no se ejecuta. Si no (otro dispatch, fin de la grabación, kernel aún no creado, tamaños que no cuadran), la capa 11 se graba como siempre y 6108B corre normal.
- Toca: `NetworkPort.cpp`, `D3D12OnVk.cpp` (reflexión de buffers tipados en kernels propios), un header nuevo con el SPIR-V y una opción en el menú (apagada por defecto hasta que Robin la compare).
- Ahorro esperado: escribir y releer ~15 MB por frame generado, 0.05–0.1 ms por frame generado (x3 en 4x). Riesgo: que el kernel fusionado no oculte bien la latencia de memoria y no gane; por eso va con opción.
- Hecho (build 15): `xefg/kernels/PortUNetConvDot.comp` (el de upstream + `COMPOSE`; con `COMPOSE=0` da los mismos SPIR-V que upstream, comprobado), `xefg/kernels/build_compose.py` genera `xefg/src/DeltaCompose.h` (necesita glslang 16+ y spirv-opt; el workflow no lo regenera). En `NetworkPort.cpp`: `Layer::Compose`, `Recording::LastLayer`, `Fuse()`, `FlushLastLayer()`, `CreateFusedKernel()` (root signature propia: 30 constantes, las 6 de la capa y 13 tablas). Un fallo al crear el kernel fusionado solo apaga la fusión (`fusedFailed`), no el port. `D3D12OnVk.cpp`: `Reflect` reconoce buffers tipados.
- Qué no se puede comprobar sin el juego: que el kernel se cree en el driver de Robin, que la imagen sea idéntica (debería) y que sea más rápido. En 3x/4x cada frame generado graba su U-Net y su 6108B, y la fusión va dentro de cada uno, así que no toca la lista de salidas del par.

### Pendiente 7 (Claude, 17 dic): composición propia

Perfil de NTE en 4x con el ajuste recomendado (build 16, con el coste del perfil incluido), por frame generado: 42068B ~690–720 µs, 6108B ~460, splat 4004B ~195–230, U-Net a 3/4 ~600 en total, FlowUp ~85; copias de la dll: generado ~105, real ~180, captura ~195. Con la U-Net reducida y reutilizada, **42068B y 6108B son ya lo más caro** de cada frame generado.

- 6108B (descompilado en `xefg/shaders/`) hace por píxel 5 convs 1x1 de 16 bytes (80 extracciones de byte, 80 productos) leyendo 30 elementos de buffer tipado, y luego lee siempre 6 fuentes (4 warps + 2) aunque su peso de mezcla sea 0 o 1.
- `DeltaCompose.comp`: la misma cuenta en el mismo orden; cada conv son 4 `dotPacked4x8EXT` (exacto), los pesos se leen una vez por grupo a memoria compartida, y con `skip` una fuente cuyo peso en su mezcla es < 1/4096 (o > 1 − 1/4096 para la otra) no se lee. Error máximo de cada mezcla: 1/4096 de la diferencia de sus dos lados (3/4096 en todo el árbol), por debajo de un paso de la salida de 10 bits. Modos de UI (C14 = 2..5) y cuadrados de depuración (C15) copiados de 6108B.
- Revisión 2x / MFG: escribe la misma salida (u0 de XeFG, en C8/C9 + píxel), con los mismos límites (C12/C13) y en el mismo punto de la lista; no guarda nada entre evaluaciones salvo los pesos (constantes de la red), así que no hay frames viejos, ni dependencia de la posición en el par, ni nada que resetear; la lista `ppOutputs` no se toca; con Direct output usa el descriptor de salida que ponga XeFG. Cambiarla en marcha afecta solo a los dispatches siguientes.
- Sin el juego no se puede comprobar: que el driver cree el kernel, que el repack lea t5–t7 como los lee 6108B (si no, se vería con colores claramente rotos desde el primer frame, no un fallo sutil) y cuánto ahorra (depende de cuántos píxeles tienen pesos saturados).

Prueba de la build 18 en NTE 4x (log con perfil de la persona, 17 dic): "port composition (own)" 396–409 µs frente a 456 de "XeFG Compose (6108B)" (~55 µs menos por frame generado). En esos bloques 4004B pasó de ~117 a ~210–228 µs y 42068B de ~610 a ~690–710, pero **no es por la composición**: en el primer bloque la persona la encendió y apagó (ninguna de las dos etiquetas llega a la mitad de las evaluaciones, así que cada una está en al menos 177 de 706) y 4004B se quedó en ~117; y en el perfil de la build 16 en moto, sin composición propia, ya daban ~200 y ~700. Dependen de la escena y del movimiento. Para medir la composición, compara solo su línea en el mismo sitio con la opción encendida y apagada (≥ 10 s cada una), no el "GPU time" total.

### 42068B a fondo (Claude, 17 dic, tras descartar la composición propia)

- Estructura (`xefg/shaders/42068B_warp_y_entrada_unet.glsl`): cada hilo hace 2x2 píxeles de salida. Por píxel: 8 lecturas del flujo (`_8`, bilineal a 1/4), 6 pares `_9`/`_16` (búsqueda de candidatos en el splat de 4004B, a la resolución de los MV), 1 de `_15` y 1 de `_17`, y 3 de cada frame (`_13`, `_14`: 2 `textureLod` + 1 `texelFetch`). Escribe los 4 warps (4 B por píxel cada uno) y, por hilo, un texel de 16 canales int8 de la entrada de la U-Net (conv con pesos en el CBV `_37`, productos punto).
- Tráfico estimado por píxel de salida: ~20 B de lecturas (frames ~8, splat y `_15`/`_17` ~8, flujo poco) y ~20 B de escrituras (warps 16, entrada de la U-Net 4). A 1440p, ~148 MB por evaluación en ~600 µs = ~250 GB/s: **limitado por memoria** (pico ~320).
- Todo depende del tiempo de interpolación (flujo escalado por FlowUp, splat de 4004B al tiempo t): **nada se puede compartir entre los frames falsos de un par**.
- No guardar los warps y recalcularlos en la composición: 42068B ahorra sus 16 B/px de escrituras (~120 µs), pero la composición tendría que leer para recalcularlos ~15 B/px (frames, splat, `_15`/`_17`) en lugar de los 16 B/px de los warps, con cadenas de lecturas dependientes (flujo → posición → muestra). Ganancia neta estimada 0.05–0.1 ms por frame falso, con mucho riesgo. **No recomendado.**
- Nota: el GLSL descompilado se puede recompilar con glslang (es la salida de SPIRV-Cross del SPIR-V de dxil-spirv), así que una versión propia partiría del rendimiento de la de Intel, no del 14x más lento de la reconstrucción en HLSL.
- La persona preguntó si es seguro que está limitado por memoria: no lo es al 100 %. La build 20 trae la prueba "42068B test" (sección Debug) para medirlo. Comprobado con el GLSL descompilado recompilado (glslang + `spirv-val`): sin escrituras quita 16 `OpImageWrite` y deja vivas las 112 lecturas (la entrada de la U-Net las usa), así que mide solo el coste de escribir los warps; sin lecturas cambia las 112 coordenadas por 0 (tras optimizar quedan ~36 lecturas idénticas), así que mide lecturas frente a cálculo.
- **Resultado de la prueba (build 22, NTE 4x, 2560x1440, todo por defecto, quieto en el mismo sitio, log de la persona 17 dic 01:50–01:51)**: 42068B normal 603 µs (incluye ~40 del perfil); sin escrituras de warp 468 (−135); sin lecturas de texturas 419 (−184); sin ambas 279 (−324, la suma de las dos: se reparten el mismo ancho de banda). El resto de dispatches no cambió (4004B 114, U-Net igual), así que la comparación es limpia. En la traducción real la prueba "sin lecturas" cambió 52 lecturas (las de texturas: fotogramas, `_15`, `_16`, `_17`); las ~60 de búferes (flujo `_8` y candidatos `_9`) se leen como SSBO y no se tocaron, y siguen dentro de los ~240 µs que quedan. Conclusión: al menos ~57 % de su tiempo es tráfico de memoria, más lo de los búferes; abaratar el cálculo no ganaría casi nada.
- **Build 23, lecturas de búferes (log de la persona, 17 dic, NTE 4x)**: 42068B normal 619–638 µs; "sin lecturas de búferes" (los 44 SSBO del flujo y de los candidatos leen el elemento 0) 457–467. Es decir, **todas** sus lecturas de búferes cuestan como mucho ~160 µs, y casi todo eso son datos distintos que la imagen necesita. Leer una sola vez lo que comparten los 4 píxeles de un hilo solo quita lecturas repetidas, que ya vienen de la caché: es justo la variante que Codex midió en su banco (byte a byte igual, 130 → 116 instrucciones VMEM) sin ganancia grande ni estable. **Decisión (Claude, 17 dic): no se reescribe 42068B**; la ganancia realista (0–40 µs) no compensa el riesgo ni el trabajo de sustituir su SPIR-V con los bindings de D3D12OnVk. La prueba se quitó del código.
- Conclusión: sin cambiar la imagen, lo que queda son las copias de la dll (pendiente 1 de Codex, ~0.1–0.4 ms por frame real en 4x). El resto del coste es tráfico de memoria propio del algoritmo de Intel a 1440p.

### Más ideas revisadas por Claude (17 dic, tras la build 15)

Coste por frame generado a 1440p (lo que se multiplica en MFG): U-Net ~810 µs (menos con reuso), 42068B ~500, 6108B ~360 (build 15: fusionado con la última capa), splat 4004B ~100–150, 7296B ~80. Las redes de flujo van una vez por par con "Share flow nets". El reparto entre coste por frame y por par lo está mirando Codex (7296B, splat, copias), así que Claude no lo toca.

- **42068B sin escribir sus 4 warps y la composición fusionada recalculándolos** (sin pérdida). Se ahorran las escrituras (~120 µs medidos con `WARP=nostore`), pero la composición tendría que repetir por píxel ~20 lecturas de flujo, MV y fotogramas, y necesita las 51 constantes de 42068B (no caben en push constants junto a las demás), su sampler estático y sus CBV en tabla. Ganancia dudosa para mucho trabajo: **no recomendado** salvo que la build 15 demuestre que fusionar en ese kernel sale muy barato.
- **U-Net a 3/4 de resolución** (pendiente 4): la mayor ganancia que queda, ~0.3 ms por frame generado (U-Net a 960x540 = 56 % de los píxeles), ~0.9 ms por frame real en 4x. Con pérdida: pesos de mezcla más suaves en bordes de lo que se mueve. Solo con opción apagada por defecto y comparación con Michau. Pendiente de que Robin decida.
- **Variante de la capa 11 con el up dentro de la conv a 1440p** (como ya hace la configuración de 1080p): se ahorra escribir y leer otro tensor de 15 MB por frame (~30–60 µs), pero es elegir otra configuración de kernel; FakeMichau eligió la separada a 1440p. Baja prioridad.

Otras ideas con menos prioridad: reuso adaptativo según el movimiento medido en la GPU (sin readback ni ExecuteIndirect es complicado).

## 10. Antes de dar una build a la persona

- [ ] Run del workflow en verde.
- [ ] Revisado en 2x y en 3x/4x: lista de salidas sin cambios dentro del par, nada que dependa del tiempo de interpolación compartido entre posiciones, todo se rehace tras reset / multiplicador / FG off / contexto nuevo / cambio de opción.
- [ ] Opción nueva en el menú (sección *Speed-ups*), con valor por defecto seguro, y en `xefg/LEEME.md`.
- [ ] Decirle a la persona qué build es, qué opción probar, qué mirar (2x y 4x, giros fuertes, bordes de lo que se mueve) y qué no has podido comprobar.
- [ ] Tablas de las secciones 6 y 9 actualizadas.
