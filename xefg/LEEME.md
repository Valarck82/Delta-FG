# dlssg-to-xefg con reutilización (DeepReuse)

Parche sobre dlssg-to-xefg (FakeMichau, GPLv3), commit `cd12f3a`. El workflow `.github/workflows/xefg.yml` lo compila en Windows y sube el DLL como artefacto.

Variables de entorno (opciones de lanzamiento de Steam, antes de `%command%`):

- `DLSSG_TO_XEFG_DEEP_REUSE=2..6`: capas profundas de la U-Net de fusión (por defecto de la 3 a la 6) solo 1 de cada N llamadas; el resto reutiliza su última salida.
- `DLSSG_TO_XEFG_DEEP_FROM=2..5`: primera capa reutilizada (2 = más ahorro, más pérdida).
- `DLSSG_TO_XEFG_COARSE_REUSE=2..6`: red de flujo gruesa (1/64): la entrada y las 7 convoluciones de 224 canales solo 1 de cada N; su cabeza y la red de refinado corren en cada frame.

Solo actúa con el "network port" activo (productos punto INT8 en RDNA2). Si XeFG cambia de textura de salida cada frame, la reutilización de la red gruesa se desactiva sola (lo dice el log).
- Protecciones del reuse (build 11): todo lo reutilizado se recalcula entero tras un reset, un corte de cámara, un par que no se pudo interpolar, apagar y encender el FG, un contexto nuevo de XeFG o un cambio de multiplicador. Tampoco se reutiliza entre frames con distinto tiempo de interpolación (tiempo elegido por el juego, o 3x/4x con "Share flow nets" desactivado).
- `DLSSG_TO_XEFG_REFINE_REUSE=2..6`: red de flujo fino (1/16): sus 6 convoluciones profundas solo 1 de cada N; la capa de entrada, la primera convolución y la cabeza corren en cada frame. Mismas protecciones que el resto (giros de cámara, cortes, resets, cambio de multiplicador).
- `DLSSG_TO_XEFG_PROFILE=1`: mide con timestamps de GPU cada dispatch de cada evaluación de XeFG (los de Intel por tamaño y hash del shader o por capa de la red, y los del port por parte y orden) y escribe cada 10 s en `dlssg_to_xefg_intel_is_better.log` la media en µs de cada uno, en orden. Cada intervalo incluye las barreras y copias justo antes del dispatch.
- Con `DLSSG_TO_XEFG_PROFILE=1` también sale "Profile (dll's evaluation)": el tiempo de las copias y capturas de dlssg-to-xefg alrededor de XeFG, que suman con XeFG lo que marca OptiScaler.
- `DLSSG_TO_XEFG_DUMP=1`: guarda cada shader que XeFG crea en la carpeta `xefg_shaders` junto al DLL, con el mismo nombre que en el perfil (p. ej. `42068B_5927_....dxil`).
- `DLSSG_TO_XEFG_REUSE_MOTION=0.004` (por defecto): si el giro de la cámara por frame cambia más que esto respecto al de la última ejecución completa, la parte reutilizada se recalcula en ese frame. Más bajo = más seguro y menos ahorro; 0 = desactivado. Solo funciona si el juego da los ejes de la cámara (el log lo dice).
- `DLSSG_TO_XEFG_DIRECT_OUTPUT` (sin pérdida, activo por defecto): XeFG escribe el frame generado directamente en la salida de OptiScaler y se ahorra la copia desde su textura propia. En 3x/4x solo el primer frame generado de cada par (XeFG toma la lista de salidas al principio del par; cambiarla después dejaba frames viejos en pantalla). `0` lo desactiva, `1` solo en 2x, `2` (por defecto) 2x y el primer frame del par en 3x/4x. Si la salida no es compatible copia como antes; el log dice cuál usa ("Direct output").
- `DLSSG_TO_XEFG_COMPACT_WARPS=1`: no ahorra nada en juegos con backbuffer de 8 o 10 bits, porque XeFG ya guarda los warps en el formato del backbuffer. El log lista cada imagen que crea XeFG ("D3D12OnVk: image #...").
- En 3x y 4x, `DLSSG_TO_XEFG_DEEP_REUSE` lleva la cuenta por posición del frame dentro del par: el frame 2 de un par reutiliza la salida profunda del frame 2 de un par anterior (mismo tiempo de interpolación). Compartirla dentro del mismo par (la antigua `DEEP_REUSE_PAIR`, ya quitada) parpadeaba, porque esa salida depende del tiempo.
- `DLSSG_TO_XEFG_WARP=nostore`: el shader 42068B de XeFG 1.3.1 se ejecuta sin escribir sus 4 imágenes de warp (imagen rota, solo para medir cuánto cuestan esas escrituras). Solo con "Run on vkd3d-proton's Vulkan device".
