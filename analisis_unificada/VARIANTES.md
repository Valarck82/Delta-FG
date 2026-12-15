# Variantes de diagnóstico sobre la Unificada

Objetivo: saber con certeza qué ruta del shader pone "lo quieto en pantalla" en los defectos de las ráfagas.
Son tres: rayas y patrones de la mitad de abajo, aro holográfico de la moto y franja roja del neumático.

## Qué cambia en `src/deltanova.hlsl`

Seis interruptores **solo de compilación** (no hay botones nuevos). Por defecto están a 1. Cada uno a 0 apaga una
sola ruta:

| Interruptor | Ruta que apaga | Color en la vista 1 |
|---|---|---|
| `RUTA_TAPADO` | `resolveCoveredBackground` (fondo tapado: mezcla en pantalla o muestra visible) | cian |
| `RUTA_REVELADO` | `revealedBackground` | cian |
| `RUTA_QUIETA` | `resolveStationaryAppearance` | blanco |
| `RUTA_SILUETA` | Silueta única (ancla y sustitución en composeB) | blanco |
| `RUTA_SILQUIETA` | Silueta quieta de composeB (`inc > 0`: P(x) y C(x) iguales, se pone `lerp(Px, Cx)`) | blanco |
| `RUTA_LUZQUIETA` | Luz quieta en pantalla (`useS`) | naranja |

**Con todo a 1, los 26 shaders compilados (DXC 1.8.2505) son byte a byte iguales a los de la Unificada
(6844695).** Comprobado aquí: la suma de los DXIL es `6dffab6a68691d0a` en los dos casos. Cada variante solo
cambia el shader esperado: composeB en `RUTA_SILQUIETA` y composeA en las demás.

## Cómo pasarlo en el PC

```bash
cd Delta-FG && git checkout claude/project-thread-r56u0d
FG_PROTON=/ruta/a/proton/files bash pruebas_gpu/variantes.sh \
  capturas_unificada/DeltaLS_rafaga_5879.txt capturas_unificada/DeltaLS_rafaga_5792.txt \
  capturas_unificada/DeltaLS_rafaga_5866.txt capturas_unificada/DeltaLS_rafaga_5654.txt
```

El script compila 7 DLL (base y las 6 variantes) con el DXC y el MinGW de `build.sh`. Las pasa por el banco GPU
(dos vueltas, porque el banco exige al menos 2; 7 parejas por ráfaga). Mide cada salida con `analisis_unificada/scripts/medir_variantes.py` antes
de que el gestor borre la carpeta del banco. Solo guarda resultados en `analisis_unificada/banco_variantes/`: un
CSV por ráfaga y recortes JPG/PNG de la franja de abajo, el aro y la franja roja. Necesita numpy, scipy y pillow.
Usa ~0,6 GB de RAM, porque mide una pareja cada vez.

Después: subir `analisis_unificada/banco_variantes/` a la rama. Con eso se ve qué variante quita los rotos de la
cuadrícula, la pérdida del aro y los puntos rojos sueltos, y qué rompe.

## Columnas del CSV

- `base_vs_juego`: diferencia media entre la base del banco y la inventada del juego. Si es grande, el banco no
  reproduce el juego.
- `cambia_vs_base`: píxeles que cambian más de 24/1023 respecto a la base.
- `rotos_*` y `quietos_*`: píxeles rotos por banda (método de `errmap.py`, sin el HUD) y cuántos de ellos son
  "lo quieto en pantalla".
- `aro_*` y `franja_*`: píxeles rojos quietos en P y C, cuántos conserva la generada y cuántos rojos pone donde
  ninguna real tiene rojo.

## Segunda ronda: lo que queda con Silueta única apagada, y las builds antiguas

Con Silueta única apagada, en 5879 siguen rotos 9.481 píxeles en la mitad y 27.125 en la franja de abajo. El
62-74 % de ellos sigue siendo "lo quieto en pantalla". Además, el usuario confirma que las rayas ya se rompían
antes de FG29. Para ver qué ruta pone el resto, y cómo fallaban las primeras builds con las mismas ráfagas:

```bash
VARIANTES="base: sin_SILUETA:RUTA_SILUETA=0 \
  silu_tapado:RUTA_SILUETA=0,RUTA_TAPADO=0 silu_revelado:RUTA_SILUETA=0,RUTA_REVELADO=0 \
  silu_quieta:RUTA_SILUETA=0,RUTA_QUIETA=0 silu_silquieta:RUTA_SILUETA=0,RUTA_SILQUIETA=0 \
  silu_luz:RUTA_SILUETA=0,RUTA_LUZQUIETA=0 silu_todas:RUTA_SILUETA=0,RUTA_TAPADO=0,RUTA_REVELADO=0,RUTA_QUIETA=0,RUTA_SILQUIETA=0,RUTA_LUZQUIETA=0" \
DLL_EXTRA="FG28:/ruta/DeltaFG28/dlssg/nvngx_dlssg.dll FG23:/ruta/DeltaFG23/dlssg/nvngx_dlssg.dll" \
SALIDA=$PWD/analisis_unificada/banco_variantes2 FG_PROTON=... bash pruebas_gpu/variantes.sh \
  capturas_unificada/DeltaLS_rafaga_5879.txt capturas_unificada/DeltaLS_rafaga_5792.txt
```

`DLL_EXTRA` es opcional. Sirve con cualquier build antigua que se cargue en el banco. Si alguna no carga, se quita
de la lista.

### FSR 3 Frame Generation con las mismas ráfagas (referencia de un interpolador comercial)

`medir.cpp` ya trae la ruta de FidelityFX (`FG_FFX`). Si se compila con las cabeceras del SDK y se añade la DLL
de AMD como una variante más, el mismo medidor da los píxeles rotos de FSR 3 FG en la cuadrícula y en el borde:

```bash
FG_FFX_HEADERS=/ruta/FidelityFX-SDK/ffx-api/include \
DLL_EXTRA="FSR3:/ruta/amd_fidelityfx_dx12.dll" VARIANTES="base:" \
SALIDA=$PWD/analisis_unificada/banco_fsr3 FG_PROTON=... bash pruebas_gpu/variantes.sh \
  capturas_unificada/DeltaLS_rafaga_5879.txt capturas_unificada/DeltaLS_rafaga_5792.txt
```

Límite: la ráfaga no guarda la cámara, así que el banco le pasa a FSR un eje neutro y 60° de campo de visión. Si
FSR sale mucho peor en todo, puede ser por eso y no por el patrón.

**Cómo lo hace FSR 3 FG** (manual de FidelityFX, Frame Interpolation):
- Profundidad y vectores dilatados a resolución de render, igual que aquí: la mitad.
- Dos campos de vectores: el del juego y el de su flujo óptico, cada uno con prioridad (profundidad y parecido
  de color). Los huecos se rellenan con una pirámide.
- Máscaras de desoclusión hacia P y hacia C.
- Mezcla final del color por vectores del juego con el del flujo óptico según el parecido de color.

No tiene rutas que pongan "lo quieto en pantalla" para la escena. Lo fijo en pantalla solo lo trata a través del
color sin HUD. Esa es la diferencia de enfoque que se puede medir con esta ronda.

## Borde de la pantalla

No se toca, como pidió el usuario. Las builds antiguas de `DLL_EXTRA` y FSR 3 dan, sin cambiar nada, la
comparación de la franja `1240-1440` del CSV. Si alguna sale claramente mejor que la Unificada con las mismas
ráfagas, eso sería la prueba de una regresión. Si no, se queda como está.

## Tercera ronda: Silueta única limitada a la cercanía de la moto (elegida por el usuario)

Dato (capturas del juego, 5879/5792/5654/5866): los píxeles congelados de la mitad baja (P(x)≈C(x)) están casi todos
a más de 256 px de lo que se mueve despacio (la moto, menos de 42 px por fotograma). En la 5879 son 76.060 de 76.873.
Lo que protege la Silueta (rueda, franja roja, aro) está encima de la moto, a 0 px.

`SILU_CERCA=1` hace que, en suelo rápido, la Silueta solo actúe si a SILU_CERCA_R px (a 2560 de ancho) o menos hay algo
lento. Se comprueban 3 anillos de 8 puntos. Con SILU_CERCA=0 (por defecto) los 26 shaders son idénticos a la Unificada
(6dffab6a68691d0a). Cambian composeA y composeB, que usan las dos el ancla.

```
cd ~/Delta-FG && git pull
VARIANTES="base: cerca64:SILU_CERCA=1,SILU_CERCA_R=64.0 cerca128:SILU_CERCA=1,SILU_CERCA_R=128.0 cerca256:SILU_CERCA=1,SILU_CERCA_R=256.0 sin_SILUETA:RUTA_SILUETA=0" \
SALIDA=$PWD/analisis_unificada/banco_cerca FG_PROTON=... bash pruebas_gpu/variantes.sh \
  capturas_unificada/DeltaLS_rafaga_5879.txt capturas_unificada/DeltaLS_rafaga_5792.txt \
  capturas_unificada/DeltaLS_rafaga_5866.txt capturas_unificada/DeltaLS_rafaga_5654.txt
```
Se mira: rotos_dentro de las dos bandas (bajan) y franja/aro conservado y rojo_fuera (no deben empeorar frente a base).

Para las builds antiguas, el mismo comando con `DLL_EXTRA="Nova05:/ruta/... FG23d:/ruta/... FG28:/ruta/..."`.
La columna rotos_coinc_abajo cuenta los rotos de la mitad baja donde P(x)≈C(x), y rotos_nocoinc_abajo los demás.
Sirven para ver si las builds sin Silueta caían en la misma trampa por otra regla.
