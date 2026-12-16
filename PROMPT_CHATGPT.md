Te paso el relevo de Delta FG. Es mi frame generation propio: una DLL `nvngx_dlssg.dll` que carga OptiScaler en Neverness to Everness, en Linux (CachyOS). He trabajado con Claude y ahora sigues tú. Responde en español.

## Reglas

- Nada a `main`. Trabaja en ramas.
- No subas a GitHub el código de Delta FG X (el interpolador experimental) hasta que yo lo pruebe. Los hallazgos y las capturas sí se pueden subir.
- La Unificada (FG32, `src/deltanova.hlsl`) es la referencia. No la cambies.
- No quites nada sin preguntarme.
- Mide antes de afirmar. Cada diagnóstico va con captura, píxel o región y número. Lo que no esté comprobado, márcalo como "sin verificar".
- Resuelve los problemas en el interpolador base, no con parches por caso encima del resultado.
- En mi PC sigue `AGENTS.md`: todo bajo `python3 herramientas/temporales.py -- <comando>`, con los temporales en `/mnt/juegos-linux/DeltaFG-temp`.

## Dónde está todo

- **GitHub `Valarck82/Delta-FG`, rama `claude/project-thread-r56u0d`:**
  - **`HALLAZGOS_VERIFICADOS.md`**: empieza por aquí. Puntos 1 a 18, más "Abierto" y "Descartado". Lo del 16-dic está en los puntos 16 a 18.
  - `PROMPT_CHATGPT.md`: este texto.
  - `capturas_x/DeltaFGX3_nucleo/`: la ráfaga 44919 de la moto duplicada.
  - `capturas_x/`: ráfagas de X en el juego.
  - `NOTAS_FG21` a `NOTAS_FG32`, `FG32_desde_FG31.patch`, `src/deltanova.hlsl` (la Unificada) y `analisis_unificada/`.
- **Rama `claude/project-thread-b08tcg`:** `capturas_60fps/` (ráfagas a 60 fps para los tripletes con verdad) y `capturas_unificada/`.
- **En mi PC, `~/Escritorio/DELTA-FG- testeo/DeltaFGX6_experimental/` (lo último, 16-dic):** el código de X6 (`src/nucleo.hlsl` con las banderas `FLUJO_GEO`, `RAMPA_ON` y `AVANCE_VERIF`), `build.sh`, `banco_cpu/` y `analisis_scripts/` (los scripts de los puntos 16 y 17). La DLL está en `~/Escritorio/DELTA-FG- testeo/DeltaFGX6_nucleo/`.
- **En mi PC, `~/Escritorio/DELTA-FG- testeo/DeltaFGX2_experimental/` (versión anterior):**
  - el código de X: `src/nucleo.hlsl`, `src/base_*.hlsl`, `src/provider.cpp` y `build.sh`;
  - el banco en CPU: `banco_cpu/`, con su `LEEME_banco.md`;
  - `LEEME.md`, que explica las teclas, las vistas y cómo compilar.
- **DLL instaladas:** `OptiScaler/custom/` dentro de la carpeta del juego (`DeltaFGX2_nucleo`, `DeltaFGX2`, `DeltaFG31_Unificada`…). `FGNvngxReplacement` en `OptiScaler.ini` elige cuál carga.
- **Mi copia del repo:** `/home/robin/Delta-FG`. Está en la rama `herramientas-claude-code` con cambios sin commit: no los toques. Las notas de Claude del 16-dic están también en `/home/robin/Delta-FG/notas_claude/`.

## Lo principal: cómo vimos que casi todos los problemas vienen del interpolador base

En FG29 a FG32, varios artefactos se arreglaron con un parche para ese caso: "Silueta única" (FG29), y en FG31 `directSurface`, `singleSurface`, `resolveCoveredBackground`, `resolveStationaryAppearance` y la recuperación RGB. Esos parches actúan sobre el resultado en casos concretos, sin cambiar cómo se proyecta ni cómo se compone (hallazgo 15, que es lectura del código, no medida).

Con X lo hicimos al revés: un interpolador nuevo, desde la base, y cada artefacto se rastrea hasta la regla del interpolador que lo produce. Así se llegó a eso:

1. **El banco en CPU da lo mismo que la GPU** (hallazgo 10). Son los mismos HLSL traducidos a C++. Lo comprobamos en 36 parejas de mis ráfagas del juego: diferencia media de 0,5 a 8,4 /1023, con los mismos rotos. Por eso cualquier artefacto del juego se puede reproducir en el banco y seguir línea por línea. Si algo "no sale en el banco", es que falta esa escena, no que el banco esté mal.
2. **La vista 1 (procedencia) dice qué rama de la composición pintó cada píxel.** Las siluetas oscuras junto al personaje en `31700` salían violeta (flujo óptico) en zonas donde solo un lado ve el fondo. La causa era una regla de la composición: en una zona que se destapa, P y C no pueden coincidir, así que el flujo encontraba una coincidencia falsa (asfalto con asfalto en otro sitio).
3. **Arreglo de base, de una condición** (hallazgo 11): si el otro lado está tapado por algo más cercano, el flujo no entra. Los píxeles de flujo en `31700` bajan de 161.941 a 80.129 (k1) y de 225.624 a 95.976 (k4). Las siluetas desaparecen (imagen `analisis/05_siluetas_arregladas_31700.jpg` del ZIP) y la verdad a 60 fps no empeora.
4. **Atribución con un cambio por variante** (hallazgo 12):
   - La malla sola es neutra.
   - La condición sola rompía los postes con desenfoque de `17803`.
   - La excepción también sale de la causa, no de un umbral por caso: la estela de desenfoque se mueve con lo que tapa, así que el flujo entra si se mueve con el que tapa.
5. **La proyección 2×2 de X ensanchaba lo cercano** (hallazgo 13). FG31 vio el mismo problema y lo limitó con `coversCell < 0,75`, un umbral a mano. En X se sustituyó por una malla que rasteriza por centros de celda. El efecto medido fue pequeño, y por eso está en "Descartado" que explicara las siluetas.
6. **Límites de los datos de entrada, medidos para no confundirlos con fallos del interpolador:**
   - el instante real de cada fotograma no es 0,5 (hallazgo 1);
   - el vector del juego viene mezclado bajo el motor (2);
   - el suelo cercano se mueve un 5 % más que el vector a 30 fps (3);
   - el desenfoque del juego cambia entre fotogramas (6);
   - los giros bruscos de cámara no llegan al umbral de corte (7).

**Ojo con la métrica de "rotos" de las parejas a 30 fps:** solo cuenta donde P y C coinciden por el vector del juego. Es ciega justo en las zonas que se destapan, donde estaban las siluetas. Usa también los tripletes con verdad, la vista 1 y la imagen.

## Fallos de Claude / no repetir (16-dic, prueba del usuario en el juego con X6)

Vídeo del usuario: `Videocaptura de pantalla_20261215_234032.mp4`. Sus palabras: "no arreglaste nada, el borde lo sigo viendo, parece que depende el angulo en que pones la camara se ve más [...] pero la moto, la sombra y cuando la moto pasa por las lineas de transito se ven peor, y tambien el velocimetro de la moto se duplica".

- **El banco dijo que mejoraba y el juego lo contradice.** Los puntos 16 y 17 (X5 y X6) mejoraban en tripletes, parejas y recortes del banco, pero en el juego:
  - el marco de la esquina de abajo a la izquierda **sigue**, y se ve más según el ángulo de la cámara: `FLUJO_GEO` y la transición de 64 px (`RAMPA_ON`) **no lo arreglan**;
  - **X6 empeora frente a X3 y a la Unificada**: la moto, su sombra, la moto al pasar por las líneas del suelo, y el velocímetro de la moto se duplica.
- **No te fíes de los números del banco sin comprobarlo en el juego.** El banco reproduce la GPU en las ráfagas guardadas (punto 10), pero unas pocas ráfagas no representan lo que el usuario ve en movimiento. Toda mejora se valida con un vídeo del usuario antes de darla por buena.
- **Errores de diagnóstico de Claude:** dijo que el marco era un desfase de 2–4 px de P (falso, punto 16), que la moto duplicada venía de la ocupación quieta (falso, punto 17) y luego dio el marco por arreglado con medidas del banco (el juego dice que no).
- La causa del marco sigue sin aislar. Los puntos 16 y 17 quedan como "probado en el banco, rechazado en el juego". La versión de referencia para comparar sigue siendo X3 / la Unificada.

## Lo nuevo del 16-dic: X3 → X5 → X6 (todo en el núcleo, detalle en los puntos 16 y 17)

Versiones: X3 = `DeltaFGX3_nucleo` (la que tengo instalada). X5 = X3 + dos cambios. X6 = X5 + uno más. Cada cambio tiene su bandera en `src/nucleo.hlsl`; la DLL de X6 los lleva los tres.

1. **Marco azul transparente abajo a la izquierda** (igual que la franja azul "solo P" de la vista 1). Claude dijo primero que era el lado de P llegando 2 a 4 px tarde: **era falso**, un artefacto del banco de tripletes. La causa medida:
   - **`FLUJO_GEO`:** el flujo óptico sustituía a la geometría exacta del suelo quieto aunque se moviera casi igual (4,5 % de diferencia); casaba P y C "mejor" solo por el desenfoque distinto de cada imagen. Rompía la raya amarilla en el borde de la franja. Ahora, donde las dos imágenes ven el punto y la superficie es mundo quieto verificado, manda la geometría. El mismo mecanismo era el desgarro de la cebra de 31580 (2,86 → 1,94 %).
   - **`RAMPA_ON` (64 px):** el paso de "las dos" a "solo una" en el borde de la franja era brusco; ahora es gradual junto al borde de la pantalla. **Puede ser un apaño:** el ancho está elegido a mano y en la verdad es neutro. Si te parece un workaround, pruébalo con `RAMPA_ON 0` y justifícalo con medidas.
   - Tus casos, vueltos a medir con X5: 31700 (manga, líneas laterales, puntos blancos) idéntico; sombra de la moto desde atrás (17814) igual; 31580 mejor. En 16 tripletes con verdad mejora la banda media y la de abajo; lo peor, +0,07 puntos arriba en algún triplete. En las 30 parejas a 30 fps, +2,4 % de rotos (métrica que premia justo lo que hacía el flujo).
2. **La moto duplicada, en mis palabras:** "como si la parte trasera y delantera de la moto se duplicaran delante de ella misma, pero solo de color transparente". Se ve en el vídeo 224505 (fotogramas 23–24) y en la ráfaga 44919 (en la rama).
   - Claude sospechó primero de la "ocupación quieta" (mezcla P(x) y C(x) en el mismo sitio): **era falso**. Las ruedas en ocupación quieta salen bien.
   - **Causa medida píxel a píxel:** la copia es la superficie de P (ruta "solo P"): goma de la rueda de la imagen anterior llevada a t con velocidad constante (−vector del fotograma anterior). La rueda gira; la línea recta la saca del círculo y la deja sobre el suelo, detrás y delante de la moto.
   - **`AVANCE_VERIF`:** si en el sitio previsto C ve algo claramente más lejos, ese punto de P no está allí y no se proyecta. Los píxeles de la copia bajan un 80–90 % en las 6 parejas de la ráfaga.
   - Regresiones de X6, medidas: 31700 y 31580 iguales a X5; 16 tripletes con verdad iguales a X5 (±0,02 puntos); 30 parejas 54.728 rotos frente a 56.176 de X3 (−2,6 %). Falta que yo lo vea en el juego.

## Estado

- **Para probar en el juego:** `DeltaFGX6_nucleo` frente a `DeltaFGX3_nucleo` y la Unificada: la esquina de abajo a la izquierda, la raya amarilla, las ruedas de la moto de lado. Lo pruebo yo. Nada a `main` hasta que yo lo diga.
- **Abierto:**
  - bajo el motor, entre las ruedas, la raya blanca sale en tiras (ninguna imagen ve ese suelo);
  - en `31700` k4 falta parte de la chaqueta negra y quedan manchas blancas pequeñas;
  - trazos finos oscuros en el contorno;
  - `5676` k4 y `5654` k6;
  - giros bruscos de cámara;
  - X es más cara que la Unificada (8,45 frente a 4,90 ms en X3, punto 18).

## Cómo trabajar cada artefacto

1. Yo capturo una ráfaga en el juego con la vista 1 activa: tecla 7 para el diagnóstico, 6 para cambiar de vista y 9 para la ráfaga.
2. La reproduces en el banco en CPU y compruebas que GPU = CPU en esa pareja.
3. Con la vista 1, ves qué rama la pintó y buscas la regla del interpolador que la produce.
4. Cambias esa regla. Una variante por cambio.
5. Mides con los tripletes con verdad y las parejas a 30 fps, y miras la imagen.
6. Añades a `HALLAZGOS_VERIFICADOS.md` solo lo comprobado, y lo que resulte falso a "Descartado".
