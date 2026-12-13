# FG31 · Movimiento

FG31 identifica la versión de FG30 Movimiento validada en el juego. El SHA-256 de la DLL es `d4405e8403f20e97607e37765065760074b6b2db2673e239e1cc81afa1010e46`. El identificador interno de registro y capturas conserva el nombre anterior para distribuir los mismos bytes.

## Por qué aparecía la transparencia

Antes de proyectar, el barrido extendía la profundidad y el movimiento del objeto cercano a celdas que todavía mostraban suelo. El color de la rueda también podía sobresalir de la silueta descrita por la profundidad. Al combinar el movimiento del asfalto con ese color se formaba un segundo borde. La recuperación RGB por sí sola podía borrar una extremidad que pasaba delante del fondo o sustituir una línea amarilla por asfalto.

- `source` conserva la profundidad y el vector del mismo texel. `coversCell` limita cuánto se extiende la proyección a la celda vecina.
- `geoResolve` evita filtrar otra vez el movimiento cuando se ha llegado al centro del texel. En un borde, el redondeo de FP16 podía introducir el vector de la otra capa y el siguiente ajuste amplificaba el error.
- `directSurface` comprueba profundidad, movimiento y color de los dos extremos. Cuando son coherentes mantiene su proyección, incluso si un objeto cruza una posición donde ambos fotogramas reales enseñaban fondo.
- `singleSurface` reconstruye la posición de la pintura cuando un objeto tapa uno de sus extremos. En fase media usa la pendiente local del suelo para estimar la perspectiva. `resolveCoveredBackground` comprueba los alrededores de la muestra y la desviación de las dos profundidades para distinguir el contacto de la rueda de un cambio de perspectiva.
- `resolveStationaryAppearance` y la recuperación RGB contrastan los originales con la apariencia observada. En la rueda, el material gira aunque el contorno permanezca casi fijo. La prueba en juego confirmó que desapareció la copia transparente. La sombra de la rueda trasera presenta una regresión pendiente de investigación.

## Coste y validación

Se combinaron los pases de limpieza y de proyección para ocupación y profundidad. El proveedor coloca los cuatro recursos de color en t0 a t3 y el vector en t4. El shader elige el recurso de color antes de muestrear. La composición evita nuevos cálculos ópticos en muestras directas fiables y reutiliza el centro de la ventana de silueta.

Medianas en milisegundos de GPU por interpolado, 2560 × 1440 a 2× con D3D12 y vkd3d-proton. El adaptador se identificó como Radeon RX 6700 XT. Se alternaron ambas DLL en orden A, B, B, A durante 22 vueltas por bloque. Se excluyeron el reinicio y las dos primeras vueltas. Las medidas no incluyen la carga de renderizado del juego.

| Escena | Muestras por DLL | FG30 Ruedas | FG31 |
|---|---:|---:|---:|
| Cebra | 80 | 7,295 | 6,468 |
| Cuadrícula amarilla | 40 | 5,816 | 4,983 |
| Arcos de rueda | 80 | 7,218 | 6,433 |
| Llanta | 240 | 5,576 | 4,898 |
| Sombra | 40 | 5,360 | 4,687 |
| Personaje | 80 | 6,145 | 5,772 |

En las zonas de pintura evaluables con el plano estimado de la carretera, las discrepancias fuertes bajaron de 426 a 5 en la cebra y de 944 a 6 en la cuadrícula. El control sintético lateral dio cero errores fuertes de contorno en ambos sentidos y dos al invertir el movimiento. La prueba real también mostró irregularidades en pelo y ropa. Los cambios de contraste local en el recorte del personaje pasaron de 596 a 656 píxeles por encima del umbral de 140 niveles RGB10. Este indicador también cuenta detalles reales.

## Compilar y comprobar

El gestor de temporales requiere el SSD montado en `/mnt/juegos-linux` y su directorio escribible `DeltaFG-temp`. Las herramientas empleadas fueron DXC 1.8.2505 y MinGW GCC 16.2.0. Con ese entorno y la marca de tiempo original del enlazador se comprobó que el binario recompilado coincide byte a byte.

```bash
sha256sum -c SHA256_FUENTES.txt
SOURCE_DATE_EPOCH=1797164099 bash build.sh
sha256sum DeltaFG31/dlssg/nvngx_dlssg.dll
```

El banco sintético usa Python, NumPy, SciPy, Pillow y g++. La carpeta del control es el árbol de fuentes de FG30 Ruedas. Para medir en GPU, indica en `FG_PROTON` la carpeta `files` de Proton y utiliza el manifiesto de una captura local.

```bash
python3 -B herramientas/temporales.py -- python3 -B pruebas_cpu/lateral.py . "$CONTROL_FG30" "$RESULTADOS"
bash pruebas_gpu/ejecutar.sh "$MANIFIESTO" 22 antes "$DLL_CONTROL" nueva "$DLL_FG31" nueva2 "$DLL_FG31" antes2 "$DLL_CONTROL"
```

Los RAW, vídeos y registros de juego se conservan fuera del repositorio.
