# Ráfagas a ~60 fps de base con la Unificada (15-dic, 14:35-14:37 hora local)

Capturadas por Robin en el juego con `DeltaFG31_Unificada` (DLL 78b7e14d = FG32, commit 6844695). Sin procesar:
copia exacta de `OptiScaler/custom/DeltaFG31_Unificada/dlssg`. Escenas que pidió: cuadrícula amarilla a 180 km/h,
línea discontinua y paso de cebra, sombra de la moto, postes y giro de cámara.

| Ráfaga | Hora | fps de base en el log (mediana, mín-máx) |
|---|---|---|
| 17803 | 14:35:38 | 56,6 (34-69) |
| 17814 | 14:35:49 | 58,5 (48-71) |
| 17829 | 14:36:03 | 56,3 (46-72) |
| 17846 | 14:36:20 | 64,4 (51-72) |
| 17872 | 14:36:46 | 53,3 (48-56) |
| 17896 | 14:37:10 | 57,5 (47-64) |

Los fps salen de los contadores `gpuMs frame=` del log (cada 31 fotogramas reales), de 6 s antes a 3 s después de
cada "tecla 9". Seis pulsaciones de la tecla 9 en esa sesión y seis ráfagas escritas: no falta ninguna.
Cada ráfaga: `DeltaLS_rafaga_<id>.txt` y 35 `.raw` (7 parejas × real, real_hud, movimiento, profundidad, inventada).
`DeltaFG30.log` es el log completo (incluye sesiones anteriores, como la de 5654-5879, que iba a ~30 y ~51 fps).
