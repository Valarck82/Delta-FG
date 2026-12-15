# Ráfagas de la Unificada (FG32) del 15-dic

Capturadas por Robin en el juego con `DeltaFG31_Unificada` (DLL 78b7e14d = FG32, commit 6844695), 11:13-11:16
hora local (UTC−4). Sin procesar: copia exacta de `OptiScaler/custom/DeltaFG31_Unificada/dlssg`.

- Ráfagas: 5654, 5676, 5792, 5866, 5879. Cada una: `DeltaLS_rafaga_<id>.txt` (slots) y 35 `.raw`
  (7 parejas × real, real_hud, movimiento, profundidad, inventada). `inventada` = el fotograma que generó el juego.
- `DeltaFG30.log`: registro del juego de esa sesión (incluye el video de las 11:21).
- `ver.py`: P | inventada | C de una ráfaga (cambiar la ruta D a esta carpeta).
- Video de la misma sesión: `Videocaptura de pantalla_20261215_112121.mp4` en los archivos del proyecto.

Este commit solo añade capturas: el código de FG32 es su padre, 6844695.
