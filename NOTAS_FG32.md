# FG32 · FG31 Sombra + FG31 Cebra

FG32 es FG31 (commit 2104d40) con los dos parches de prueba del 13 de diciembre aplicados juntos, sin ningún otro
cambio. Solo cambian `src/deltanova.hlsl` y el nombre de la carpeta de salida en `build.sh`.

## Qué trae cada parte

**Sombra** (composeA):

- `resolveStationaryAppearance` conserva el hueco de luz junto a la rueda trasera y la franja luminosa del neumático
  (RAW 23357, 4429).
- La comprobación de sombra en la recuperación RGB reconoce una zona oscura proyectada sobre asfalto iluminado: una
  sombra baja los tres canales, con menos caída en azul.
- Veto a la pintura cálida repetida (líneas amarillas, RAW 4538): si los donantes viajan con la superficie y ven el
  mismo cambio de color, el ancla de silueta no la vuelve a copiar.

**Cebra** (composeB):

- `panGround`: al girar la cámara a pie, el suelo detrás del personaje se reconstruye con la homografía del plano
  (cuatro vectores actuales alrededor de la zona y un quinto de control). Es el paso de cebra detrás del personaje
  (RAW 4371). composeA marca los píxeles candidatos con `PAN_TEST`.

Los dos parches tocan zonas distintas del shader y se aplican sin conflictos. Si los dos actúan en el mismo píxel,
manda Cebra, porque su proyección sustituye al resultado de composeB.

## Comprobaciones

- Cada parche sobre FG31 reproduce byte a byte su DLL entregada: Cebra `5da884ad…` (SOURCE_DATE_EPOCH=1797190449) y
  Sombra `15009498…` (SOURCE_DATE_EPOCH=1797166583).
- FG32 con SOURCE_DATE_EPOCH=1797190449: DLL `78b7e14d026f239565ca6fe737944ecd4207d50a49a4e9e7d69a4f2240fdadcb`, la
  misma que DeltaFG31_Unificada. El nombre de la carpeta de salida no cambia la DLL.
- Banco GPU al intervalo real (RX 6700 XT, vkd3d-proton), las tres DLL con las mismas entradas:
  - 4371 (giro a pie sobre el paso de cebra): FG32 sigue a Cebra. Se aparta de ella en 500-23.000 píxeles por
    fotograma, y de Sombra en 670.000-1.020.000 (la proyección del suelo de Cebra).
  - 4429 (sombra de la rueda): FG32 se aparta de Sombra en 4.700-29.000 píxeles y de Cebra en 11.000-19.000.
  - Los píxeles que no coinciden con ninguna de las dos (2.000-11.000 por fotograma) son casi todos de menos de un 1 %:
    los pases que leen vecinos mezclan los dos cambios.

## Compilar

```bash
sha256sum -c SHA256_FUENTES.txt
SOURCE_DATE_EPOCH=1797190449 bash build.sh
sha256sum DeltaFG32/dlssg/nvngx_dlssg.dll
```

El registro y las capturas siguen llamándose DeltaFG30. Las teclas no cambian: 0 alterna las protecciones (también
Cebra), 7 abre el diagnóstico, 6 y Mayús+6 cambian la vista y 9 guarda una ráfaga.
