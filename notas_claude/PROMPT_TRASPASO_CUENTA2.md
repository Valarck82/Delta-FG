# Traspaso de Delta FG (16-dic): léelo entero antes de hacer nada

Vas a seguir el trabajo de Delta FG. Tu última build conocida es muy vieja, así que aquí tienes todo el contexto. Responde siempre en español y de forma breve.

## Qué es Delta FG

- Es frame generation propio: una DLL `nvngx_dlssg.dll` que OptiScaler carga en Neverness to Everness (NTE).
- Corre en Linux (CachyOS, Proton, RX 6700M).
- El escalado lo hace OptiScaler con FSR 4.1.2 (render 1280×720 → 2560×1440). El juego va a unos 40–45 fps reales y con FG a ×2.
- El juego da a la DLL, para cada imagen real:
  - la imagen con HUD (`Backbuffer`) y sin HUD (`HUDLess`);
  - los vectores de movimiento (`MVecs`, 1280×720, R16G16F; px de render × 2 = px de pantalla);
  - la profundidad (1280×720, invertida).
- Los vectores solo existen para los píxeles de la imagen actual (C) y apuntan a la anterior (P).

## Reglas del usuario (obligatorias)

- Nada a `main`. Trabaja en ramas.
- **No cambies código si no te lo pide.** Primero diagnostica con pruebas.
- La Unificada (FG32, `src/deltanova.hlsl`) es la referencia. No la toques.
- No quites nada sin preguntar.
- Mide antes de afirmar. Cada diagnóstico va con captura, píxel o región y número. Lo que no esté comprobado, márcalo como "sin verificar".
- Arregla en el interpolador base, no con parches por caso encima del resultado.
- No subas a GitHub el código de Delta FG X hasta que el usuario lo pruebe. Los hallazgos y las capturas sí se pueden subir.
- En el PC, sigue `AGENTS.md`: todo bajo `python3 herramientas/temporales.py -- <comando>`, con los temporales en `/mnt/juegos-linux/DeltaFG-temp`.
- El repo local `/home/robin/Delta-FG` está en la rama `herramientas-claude-code` con cambios sin commit: no los toques.

## Historia de las builds

| Build | Qué es |
|---|---|
| FG18 a FG28 | Primeras versiones (`NOTAS_FG*.md`, parches `FG*_desde_*.patch`). |
| FG29 (ChatGPT) | "Silueta única": tapa el síntoma. |
| FG31 / FG32 = **Unificada** | `src/deltanova.hlsl`, la referencia actual. FG31 añadió parches por caso: `coversCell`, `directSurface`, `singleSurface`, `resolveCoveredBackground`, `resolveStationaryAppearance` y la recuperación RGB. |
| **Delta FG X** (15-dic) | Interpolador nuevo desde la base, en `src/nucleo.hlsl` y `src/base_*.hlsl`, con un banco en CPU que da lo mismo que la GPU. |
| X2 | Malla en vez del splat 2×2, y la regla "tapado, entonces sin flujo" salvo la estela. |
| **X3** (`DeltaFGX3_nucleo`) | La que el usuario tenía instalada como referencia de X. |
| X5 | X3 + `FLUJO_GEO` + `RAMPA_ON` (transición de 64 px en el borde). |
| X6 (`DeltaFGX6_nucleo`) | X5 + `AVANCE_VERIF`. **Rechazada en el juego:** no quita el marco y empeora la moto, la sombra, las líneas y el velocímetro. |
| X7 / X8 | Existen en el PC del usuario, con la vista 1 de diagnóstico en los fotogramas inventados. Claude no tiene su código. Búscalo en `~/Escritorio/DELTA-FG- testeo/` y pregúntale qué cambia. |

## Dónde está todo

- **GitHub `Valarck82/Delta-FG`, rama `claude/project-thread-r56u0d`:**
  - `HALLAZGOS_VERIFICADOS.md`: puntos 1–18, "Abierto", "Descartado" y "Fallos de Claude". **Léelo entero.**
  - `PROMPT_CHATGPT.md`.
  - `capturas_x/`: ráfagas de X en el juego. Por ejemplo `DeltaFGX/` (31682, 31700) y `DeltaFGX3_nucleo/` (44919, la moto duplicada).
- **Rama `claude/project-thread-b08tcg`:** `capturas_60fps/` (tripletes con verdad) y `capturas_unificada/`.
- **Rama `claude/project-thread-vzn0e0`:** este traspaso y el diagnóstico del 16-dic, en `notas_claude/`.
- **En el PC:**
  - `~/Escritorio/DELTA-FG- testeo/DeltaFGX6_experimental/`: código de X6 (`src/nucleo.hlsl` con las banderas), `build.sh`, `banco_cpu/` (con `LEEME_banco.md`) y `analisis_scripts/`.
  - `DeltaFGX2_experimental/`: la versión anterior, con `LEEME.md` (teclas, vistas y cómo compilar).
  - Las versiones X7/X8 deberían estar al lado.
- **DLL instaladas:** `OptiScaler/custom/` dentro de la carpeta del juego. `FGNvngxReplacement` en `OptiScaler.ini` elige cuál carga.
- **Ráfagas nuevas:** el usuario dice que hay muchas en la carpeta del juego, junto a las builds (`DeltaLS_rafaga_*.txt` + `.raw`). Cada pareja tiene 5 ficheros:
  - `real` (sin HUD) y `real_hud`: 2560×1440, R10G10B10A2;
  - `movimiento`: 1280×720, RG16F;
  - `profundidad`: 1280×720, R32F;
  - `inventada`: la salida de la GPU.
- **Vídeos del usuario:** `~/Vídeos/Videocapturas de pantalla/`. Los últimos:
  - `20261215_234032`: X6, vista normal;
  - `20261216_004510`: X7/X8; los fotogramas inventados salen con la vista 1.
- **Teclas en el juego:** 7 = diagnóstico, 6 = cambiar de vista, 9 = ráfaga, 8 = cazador de tirones.
- **Vista 1 (procedencia):**

  | Color | Rama que pintó el píxel |
  |---|---|
  | Verde | Las dos imágenes |
  | Azul | Solo P |
  | Naranja | Solo C |
  | Violeta | Flujo óptico |
  | Blanco | Ocupación quieta |

## Qué queremos arreglar (palabras y vídeos del usuario)

1. **Marco o borde transparente** abajo a la izquierda y en los bordes de la pantalla. Se ve más o menos según el ángulo de la cámara.
2. **Copia transparente de la parte delantera y trasera de la moto**, delante de ella misma.
3. **La sombra de la moto**: rota o doble.
4. **La moto al pasar por las líneas del suelo** (cebra, rayas): se rompen.
5. **El velocímetro** (panel translúcido abajo en el centro) **se duplica**.

## Fallos de Claude: no repetir

- El banco de X5/X6 decía que mejoraba y el juego lo desmintió. **No des nada por arreglado sin un vídeo del usuario en el juego.**
- Diagnósticos de Claude que resultaron falsos:
  - el marco como un desfase de 2–4 px de P;
  - la moto duplicada como fallo de la ocupación quieta.
- Ver "Descartado" en `HALLAZGOS_VERIFICADOS.md`.
- No mezcles hipótesis con hechos en las respuestas.

## Diagnóstico del 16-dic (sin cambios de código)

Está detallado en `notas_claude/DIAGNOSTICO_TRANSPARENCIAS.md`, con sus imágenes.

**Comprobado:**

- **El marco es el límite de la franja "solo P" de la vista 1.** Es real, geométrica: el suelo que en t aún está en pantalla y en C ya ha salido.
  - Al avanzar, la franja de abajo sale con el borde recto y la de la izquierda en cuña.
  - Su ancho es (1 − t)·|v| en el borde; por eso depende del ángulo de la cámara.
  - No es un fallo de coordenadas ni de la imagen sin HUD. En la ráfaga 31682, la imagen sin HUD solo difiere en los píxeles del HUD.
- **La costura en el juego.** En la ráfaga 31682, pareja 3 (salida de la GPU de DeltaFGX):
  - hay una costura diagonal recta en el límite de la franja, y la cebra salta;
  - dentro de la franja, P queda unos 20–40 px más arriba de lo esperado (−0,5·vector de C). Es una medida aproximada.
- **La cámara de la moto no se mueve a velocidad constante.** El vector de arriba, en 7 parejas seguidas: −96, −112, −167, −210, −275, −146 y −122 px. De la pareja 2 a la 3 crece un 26 %.
- **En las zonas de un solo lado el juego no da el movimiento P→C.** Esas zonas son la franja del borde y las bandas delante y detrás de la moto. Lo que solo ve P se coloca con `forwardP` (`nucleo.hlsl:365`):
  - con el modelo 1 (el inverso del modelo 0, que se ajusta con los vectores de C) si P pasa la prueba de mundo quieto;
  - si no, con velocidad constante (`return -back`).
  - Las ruedas usan la velocidad constante: es la copia de la moto (hallazgo 17).
- **La sombra de la moto.** Bajo la moto, el vector del juego es el del suelo, (−433, +13) px, pero la sombra se queda con la moto en la pantalla. Cualquier interpolador que siga el vector la parte. Solo el flujo óptico puede recuperar su movimiento.

**Sin aislar (lo primero que hay que medir):** en las celdas de la franja azul de la ráfaga 31682, pareja 3, qué rama de `forwardP` se usa.

- (a) Falla `st` y entra la velocidad constante, que aquí se equivoca hasta un 26 %.
- (b) Se usa el modelo 1, pero no acierta cerca del borde (como el 5 % del hallazgo 3).
- **Cómo medirlo:** el banco en CPU reproduce la GPU. Compara el desplazamiento de cada rama con el que casa P con la salida.

**Velocímetro, sin verificar:**

- En la ráfaga 31682 sale bien.
- Lo que hace cada versión con el panel:
  - la Unificada copia C entero en los píxeles del HUD (`deltanova.hlsl:1526`);
  - X mezcla con un `hudA` estimado (`nucleo.hlsl:794`).
- **Lo más probable (sin verificar):** el doble viene de un `hudA` mal estimado.
- **Para comprobarlo:** busca entre las ráfagas del juego una con el velocímetro doble (en el `.raw` de `inventada`).

## Cómo trabajar

1. Lee `HALLAZGOS_VERIFICADOS.md` y `notas_claude/DIAGNOSTICO_TRANSPARENCIAS.md`.
2. Haz inventario de las ráfagas de la carpeta del juego: ruta, fecha, build (primera línea del `.txt`) y número de parejas. Pregúntale al usuario cuál corresponde a cada artefacto.
3. Reproduce la ráfaga en el banco en CPU y comprueba que GPU = CPU en esa pareja.
4. Con la vista 1, mira qué rama pintó cada píxel y busca la regla del interpolador que la produce.
5. Cambia una cosa por variante, solo si el usuario lo pide. Mide con los tripletes con verdad, las parejas a 30 fps y la imagen, y **valida siempre con un vídeo del usuario en el juego.**
6. Apunta en `HALLAZGOS_VERIFICADOS.md` solo lo comprobado. Lo falso va a "Descartado".
