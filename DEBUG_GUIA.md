# Delta FG 17 Debug — Instrumentación visual

Esta edición parte exactamente de `DeltaFG17.tar.gz` entregado por Claude. No incorpora cambios de calidad, nuevas heurísticas ni ajustes de sus umbrales. El shader normal (`src/deltanova.hlsl`) permanece byte a byte igual. Los pases de composición y pintura de diagnóstico se compilan aparte desde `src/debug_provenance.hlsl`.

## Uso

- Compilar: `bash build.sh`. DLL: `DeltaFG17Debug/dlssg/nvngx_dlssg.dll`, dentro de la carpeta del código extraído. Instalar en la carpeta custom de OptiScaler, como antes.
- **7:** activar o desactivar diagnóstico. Inicialmente apagado. Conserva la última vista seleccionada.
- **6:** siguiente vista; **Mayús+6:** vista anterior. Funcionan también 6 y 7 del teclado numérico. Se recorren 32 vistas.
- **9:** ráfaga RAW original, SIN colores de diagnóstico. **8:** cazador de tirones sin cambios.
- El número de vista se pinta arriba a la izquierda en el fotograma generado y se registra junto con su nombre en `DeltaFG17Debug.log`.
- El efecto solo se muestra en los fotogramas generados; los reales permanecen intactos. A 2× alternan imagen normal y diagnóstico: el parpadeo de colores es esperado en este modo, no una medida de shimmering. Desactivar 7 para juzgar calidad visual.

## 01: Procedencia final (vista principal)

| Color | Significado |
|---|---|
| Verde vivo | Geometría domina (más de 50% del peso efectivo). |
| Cian | Geometría domina y GEOPLT fue activado en composeA. |
| Naranja | Reconstrucción geométrica reiluminada (`relit`) domina. |
| Rojo | Reiluminación dominante con SST activo (luz estacionaria). |
| Azul | Reconstrucción óptica `o15` domina. |
| Amarillo | SXD selecciona directamente un donante. |
| Violeta | LPP selecciona un donante y supera MINCH. |
| Magenta | LPP reilumina y supera MINCH. |
| Blanco | Protección de silueta por lectura directa de P/C domina. |
| Gris/negro rayado | Mezcla sin ganador mayoritario o coeficientes extrapolativos. |
| Trama cian | GEOPLT fue solicitado, pero no es la fuente final dominante. |
| Imagen normal | Copia directa (HUD, reset, corte, menú). Ver 24. |

La clasificación utiliza los coeficientes efectivos de `composeB` tras suavizado y protecciones de silueta; SXD y LPP se marcan solo cuando su sustitución se ejecuta. No es una clasificación de si el píxel es bueno o malo.

## Lista completa

| Vista | Descripción | Leyenda |
|---:|---|---|
| 01 | Procedencia final | Tabla anterior. |
| 02 | Depth C | Cercanía normalizada logarítmica: claro cerca, oscuro lejos; trama = inválido. |
| 03 | Depth P | Igual, fotograma anterior. |
| 04 | Depth interpolada | Clave `lvZ[0]` en t, misma escala que 02/03. |
| 05 | Cobertura de geometría | Verde escritura directa, naranja hueco rellenado, rojo sin clave. |
| 06 | MV C | Movimiento del juego C→P; dirección por color y magnitud por brillo. |
| 07 | MV P | Movimiento del fotograma anterior. |
| 08 | Flujo óptico | Campo `fAt` a resolución de pantalla. |
| 09 | MV interpolado | Campo `lvV` después de la reconstrucción de huecos. |
| 10 | Validez geométrica P/C | Verde ambos, azul solo P, naranja solo C, rojo ninguno. |
| 11 | Validez óptica P/C | Mismos colores; vP/vC de composeA. |
| 12 | Plano / GEOPLT | Cian GEOPLT activo; verde plano y vecindad; naranja solo centro; rojo no compatible. |
| 13 | Estado de sombra P | Amarillo luz, azul sombra, tonos intermedios penumbra estimada, trama desconocido, magenta objeto seguido. |
| 14 | Estado de sombra C | Igual para C. |
| 15 | Cobertura LPP | Verde zona activa, rojo exclusión próxima a objeto, azul oscuro fuera de zona. |
| 16 | Motivo LPP | Ver tabla de decisiones más abajo. |
| 17 | Confianza de zona | Azul baja, rojo alta (`trustAt`); no es la confianza combinada `trS`. |
| 18 | Pesos de composición | R=geometría, G=relit, B=óptica; blanco añade silueta, amarillo SXD, violeta/magenta LPP. Coeficientes efectivos cuantizados a 8 bits. |
| 19 | Candidato geométrico | Imagen `og` almacenada en `col`. |
| 20 | Candidato relit | Imagen de geometría reiluminada. |
| 21 | Candidato óptico | Imagen `o15`. |
| 22 | Propuesta LPP | Propuesta antes de MINCH, aunque no llegue a la salida. Trama si no existe. |
| 23 | Ocupación de P | Clave `occ` de visibilidad, rojo sin escritor, gris profundidad. |
| 24 | Copias especiales | Verde síntesis normal; rojo reset; naranja corte; morado menú; amarillo HUD; azul óptica sin geometría. |
| 25 | Evidencia directa P | Clasificación de shK, amarillo luz, azul sombra, trama sin evidencia, magenta objeto. |
| 26 | Evidencia directa C | Igual para C. |
| 27 | Donante geométrico P | Color gP registrado, rojo si rechazado. |
| 28 | Donante geométrico C | Color gC registrado, rojo si rechazado. |
| 29 | Desplazamiento al donante P | Vector p−x, rojo si rechazado. |
| 30 | Desplazamiento al donante C | Vector c−x, rojo si rechazado. |
| 31 | Magnitud propuesta LPP | Negro sin diferencia; magenta creciente hasta 0.25 en diferencia máxima RGB. |
| 32 | Clave de geoResolve | Rojo clave ausente, magenta salida por borde, naranja relleno, verde clave directa. |

Profundidad: no es distancia métrica; se muestra cercanía normalizada con escala logarítmica. Los vectores se expresan en píxeles de pantalla, con color aproximado por dirección (derecha naranja/rojo, izquierda cian/azul, abajo verde, arriba magenta) y brillo logarítmico. Gris oscuro = prácticamente estático. En las vistas de desplazamientos de donantes el rojo significa inválido, independientemente del significado direccional. Los colores de donantes 27/28 se cuantizan a RGB10 y limitan a [0,1]; no son un volcado HDR lineal exacto. En las vistas que requieren geometría se muestra trama si los datos no son válidos. En HDR PQ se atenúan las paletas artificiales.

### Vista 16: primera condición de rechazo de LPP (no clasificación simultánea de todos los filtros)

| Color | Decisión |
|---|---|
| Azul oscuro | Fuera de zona LPP. |
| Rojo | Exclusión por proximidad al objeto. |
| Turquesa | Movimiento del suelo insuficiente. |
| Amarillo | Fallo del plano en x o en c. |
| Verde | AGREE rechaza desacuerdo entre P y C. |
| Marrón | Estado de luz desconocido o intermedio. |
| Azul claro | No hay donante con estado válido. |
| Blanco | Según LPP, los donantes ya tienen la iluminación adecuada. |
| Rosa | CONS: diferencia de iluminación incompatible con estados estimados. |
| Gris | LPP no se usa con el modo de transferencia actual. |
| Naranja | Existía propuesta, pero no se adoptó en shMin/MINCH. |
| Violeta | Selección LPP aplicada. |
| Magenta | Reiluminación LPP aplicada. |
| Trama | Sin evaluación. |

## Protocolo recomendado

Prueba NTE a 30 FPS base, 2×. Para cada garbling, duplicado o contorno problemático, registra primero con debug apagado. Activa 7 y toma capturas de las vistas 01, 10, 11, 16 y 18; si sospechamos de visibilidad añade 02–05, 23, 27–30. Si sospechamos de sombras, añade 12–15, 19–22, 25–26 y 31. Pulsa 9 en la escena problemática y envía la ráfaga junto con el log y las capturas o vídeo de las vistas. La máscara coloreada no se guarda como `inventada` en la ráfaga: se captura primero la salida normal y después se pinta el overlay.

## Controles y límites

- Shader original SHA-256: `138d961a8889661a392acfe878d73ec48c62c54c6adf9ee7b7bf1670e02bac93`.
- Tres comparaciones CPU sintéticas a 96×64, incluyendo una sin profundidad: salida previa al overlay idéntica byte a byte. 32 vistas por caso con dimensiones correctas y valores finitos. Pruebas directas de clasificación, aceptación/rechazo de LPP, paleta y pesos incluidas en `pruebas/`.
- Los pases normales se mantienen separados; el proveedor reserva cinco texturas R32_UINT adicionales para la instrumentación (70.3125 MiB nominales a 1440p). No se cambia la cola gráfica ni el formato de la captura.
- No se ha compilado la DLL con DXC ni probado en D3D12/Proton/NTE en este entorno. La traducción CPU no equivale a una validación de GPU. El emulador de control calcula el historial de LPP con su propia preparación sintética, no simula toda la secuencia temporal del juego. No es una certificación de ausencia de regresiones.
- La build de calidad original de Claude sigue protegida. Este paquete es solo para diagnóstico.

## FG17Debug2 (9 dic 2026)
- Interruptores en tiempo de ejecucion: carpeta `DeltaFG_interruptores` junto a la DLL (ver su LEEME.txt). 17 funciones.
  Mascara 0 = FG17 bit a bit (replay CPU). La mascara se guarda en cada captura (constants, palabra 11, antes nearOverFar sin uso).
- Captura de intermedios con `INTERMEDIOS.on` + tecla 9: 14 buffers internos de una pareja (decisiones rec0-3, colores candidatos,
  geometria lvZ/lvV/lvA, vector de la busqueda, estados de sombra shK/shF, confianza trT). Permiten comparar pase a pase con el replay CPU.
- Sin cambios de calidad: ninguna variante del Bloque 2 (camara 3D) entra porque todas tienen regresiones conocidas.


## FG17Debug3 (9 dic 2026)

- Nuevos interruptores: `FRANJA` (bit 17) y `FOLPLANO` (bit 18). Con los dos apagados la salida es FG17Debug2/FG17 exacta (CPU, bit a bit, 44227 y 44713).
- Vista de procedencia: clase nueva `FRANJA` en verde menta (0.55, 1, 0.75): textura de la geometría con la luz de la búsqueda.
- FRANJA usa `col[1]` (libre con imagen codificada) para pasar de composeA a composeB el cambio de luz sobre la superficie (f16) y si el donante de C está en el plano del suelo (bit 16). En HDR (transfer 0) no actúa.
- Carpeta `Interruptores_disponibles`: un archivo vacío por interruptor para copiar a `DeltaFG_interruptores`.

## FG17Debug4 (10 dic 2026)

- Interruptor nuevo `SXDSUAVE` (bit 19). Con él apagado la salida es FG17Debug3 exacta (CPU, ráfaga 15591).
- SXD guarda en composeA gP, gC y su decisión en `col[3]`/`col[5]` (libres con imagen codificada) y se funde en composeB: donante por mayoría 9x9, peso smoothstep(.2, 1, fracción pintada 9x9). En la vista de procedencia sigue saliendo amarillo (SXD) donde su peso es > .5.

## FG17Debug5 (10 dic 2026)

- Interruptores de ablación: `RELIT` (20, relit = og), `GAIN` (21, ganancia 1), `WB` (22, wb sin lightChg), `SST` (23, useS = false), `LTOPT` (24, ganancia 1 salvo con useS). Todos encendidos = Debug4 exacta.

## FG17Debug6 (10 dic 2026)

- Interruptor `HOLES` (bit 25): holeS (búsqueda forzada en huecos rellenos de la geometría). Encendido = Debug5 exacta.

## FG19 (10 dic 2026)

- FG18 + `OCLU` (26), `HOLESGEO` (27), `HOLESEXIT` (28), `SXDLUZ` (30). Todos apagados = FG18 exacta. Las 32 vistas y todos los interruptores se conservan.

## FG20 (10 dic 2026)

- `SXDLUZ` pasa al bit 29 (en FG19 el shader leía el 30). `OPTID` (30), `ZIDENT` (31). OPTID+ZIDENT apagados = FG19.
