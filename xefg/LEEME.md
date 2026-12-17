# dlssg-to-xefg con recortes de Delta FG

Cambios sobre dlssg-to-xefg (FakeMichau, GPLv3), commit `cd12f3a`: `xefg/src` tiene los archivos de upstream ya modificados. El workflow `.github/workflows/xefg.yml` los copia encima de upstream, compila en Windows y sube el DLL como artefacto (`dlssg-to-xefg-reuse`) y el diff frente a upstream (`diff-vs-upstream`). Para trabajar en esto (Claude o Codex), leer antes `xefg/TRASPASO_CODEX_XEFG.md`.

## Opciones en el menú de OptiScaler

Pestaña **dlssg-to-xefg**, sección **Speed-ups (Delta FG)**. Todo se puede cambiar con el juego en marcha y se guarda en OptiScaler.ini (salvo el perfil y el volcado de shaders). Para comparar, usa la línea "GPU time" de la sección Status de la misma pestaña (se mide mientras el menú está abierto).

- **Reuse U-Net deep layers** (off, 2 a 6). Con *off* se calcula toda la red en cada imagen. Con N activo se calculan las capas 2 a 6 una vez cada N evaluaciones de cada posición. En las demás se usa la salida guardada de la capa 6 de esa misma posición y se recalculan 0, 1 y 7 a 11. En 3x y 4x cada imagen intermedia tiene su propio historial.
- **Reuse coarse flow net** (off, 2 a 6): la red de flujo gruesa (1/64) entera 1 de cada N frames reales; su cabeza en todos.
- **Reuse refinement flow net** (off, 2 a 6): las 6 convoluciones profundas de la red de flujo fino (1/16) 1 de cada N frames reales; su entrada, su primera convolución y su cabeza en todos. Mirar los bordes de lo que se mueve rápido.
- **Camera turn protection** (0.004 por defecto, 0 = off): si el giro de la cámara por frame cambia más que esto respecto a la última ejecución completa, lo reutilizado se recalcula en ese frame. Solo si el juego da los ejes de la cámara (el log lo dice).
- **Direct output** (sin pérdida): XeFG escribe el frame generado directamente en la salida de OptiScaler y se ahorra la copia. Off / solo 2x / 2x y el primer frame del par en 3x/4x (por defecto). En 3x/4x XeFG toma la lista de salidas al principio de cada par, así que los frames 2 y 3 se copian siempre.
- **Per-dispatch profile (log)**: escribe cada 10 s en `dlssg_to_xefg_intel_is_better.log` la media en µs de cada dispatch de XeFG y de las copias de la dll ("Profile (dll's evaluation)"). Cuesta ~40 µs por dispatch mientras está activo. No se guarda.
- **Dump XeFG shaders**: guarda los shaders que XeFG crea a partir de ese momento en `xefg_shaders` junto al DLL. No se guarda.
- **Fuse U-Net output with the composition** (build 15, apagada por defecto): la última capa de la U-Net hace también la composición final de XeFG (6108B), así su salida de 1280x720x16 bytes no se escribe en memoria ni se vuelve a leer en cada frame generado. Debe dar la misma imagen. Solo en la ruta de productos punto int8 (RDNA2/3). El log dice "the U-Net's last layer does XeFG's composition (6108B) too" la primera vez que actúa. Variable: `DLSSG_TO_XEFG_FUSE_COMPOSE=1`.

Protecciones del reuse, siempre activas: todo se recalcula entero tras un reset del juego, un corte de cámara, un par que no se pudo interpolar, apagar y encender el FG, un contexto nuevo de XeFG, un cambio de multiplicador o de cualquiera de estas opciones. Tampoco se reutiliza entre frames con distinto tiempo de interpolación (tiempo elegido por el juego, o 3x/4x con "Share flow nets" desactivado).

El reuse solo actúa con el "Network port" activo (productos punto INT8 en RDNA2).

## Variables de entorno

Dan el valor inicial cuando OptiScaler.ini no tiene uno guardado (opciones de lanzamiento de Steam, antes de `%command%`): `DLSSG_TO_XEFG_DEEP_REUSE`, `DLSSG_TO_XEFG_COARSE_REUSE`, `DLSSG_TO_XEFG_REFINE_REUSE`, `DLSSG_TO_XEFG_REUSE_MOTION`, `DLSSG_TO_XEFG_DIRECT_OUTPUT` (0, 1, 2), `DLSSG_TO_XEFG_PROFILE=1`, `DLSSG_TO_XEFG_DUMP=1`.

## Quitado

- Desde la build 14 se ignoran el ajuste **U-Net reuse from layer** (`DeepFrom`) y la variable `DLSSG_TO_XEFG_DEEP_FROM`. Equivale a elegir 2 en la build 13 con la misma frecuencia de reuso. Los valores 3 a 5 calculaban capas que se descartaban. Si ya usabas 2 o tenías el reuso apagado, este cambio no ahorra trabajo adicional. No necesitas editar el INI.

- `DEEP_REUSE_PAIR`: compartir la salida profunda dentro del mismo par parpadeaba (depende del tiempo de interpolación).
- `COMPACT_WARPS`: XeFG ya guarda los warps en el formato del backbuffer (10 bits en Stellar Blade), no había nada que ahorrar.
- `WARP=nostore`: era solo para medir (las escrituras de los warps cuestan ~0.12 ms).

## Resultados (Stellar Blade, 1440p, RX 6700M)

- 2x: 2.87 ms con solo Direct output (Michau 3.0); 2.5 ms con U-Net y flujo grueso a 1 de cada 3, sin duplicados.
- 4x: 0.1 ms por debajo de Michau sin reuse; 6.3 frente a 6.86 ms con U-Net y flujo grueso a 1 de cada 3, sin fallos visibles.
