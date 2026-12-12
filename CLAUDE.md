# Delta FG: instrucciones para Claude

## Proyecto
Generación de fotogramas propia para el juego NTE: `nvngx_dlssg.dll` sustituye a DLSS-G. Partes:
- `src/deltanova.hlsl`: shaders de cálculo, todos los pases.
- `src/debug_provenance.hlsl`: la misma lógica más la vista de procedencia (tecla 7).
- `src/provider.cpp`: proveedor D3D12 (recursos, pases, interruptores, teclas, capturas).
- `build.sh`: DXC (SM 6.6 obligatorio) + zig (compilación cruzada de la DLL). Genera `DeltaFGxx/dlssg/`.

Historial: `NOTAS_FGxx.md` y `FGxx_desde_FGyy.patch`. La versión actual es la de `LEEME.txt`.

## Forma de trabajar (obligatoria)
- **Responder siempre en español.** El usuario es Robin; ChatGPT audita cada versión y Robin hace de enlace.
- **Causa raíz antes de parchear.** Medir antes de afirmar. No añadir sistemas independientes nuevos: sustituir reglas
  incorrectas por reglas correctas.
- **Proteger lo anterior.** Todo cambio va detrás de un interruptor. Apagado, debe dar la versión anterior **bit a bit**
  en el replay de CPU, en las 14 capturas.
- **Certificar.**
  - Interruptor apagado = versión anterior.
  - Vista de depuración = vista normal.
  - BIDIR.off sin cambios.
  - FG28 en SOLO INTERPOLADOR = FG26 con todos los .off (58641).
- **No dar por buena una mejora** que venga de descartar muestras. Contar los cambios de clase de donante y los
  descartes aparte del error de posición.

## Interruptores y bits
- Archivos en `dlssg/DeltaFG_interruptores/` (ver su LEEME.txt).
- Banco 1 (featOff) y banco 2 (featOff2, BIDIR = bit 0).
- `flags` (provider): bit 0 geometría, bit 1 LUZ24.off, bit 2 HUD24.off, bit 4 C1.off, bit 5 LUZSUAVE.off, bit 6 VELP.off,
  bit 7 HUECO24.off, bit 8 UNILAT.off, bit 9 LUZT.off, bit 10 TRAY.off, bit 11 CORRT (encendido), bit 12 CORRR
  (encendido), bit 13 SOLO INTERPOLADOR.
- Teclas: 0 = SOLO INTERPOLADOR, 7 = vista de procedencia, 9 = captura RAW (con INTERMEDIOS.on guarda también los
  intermedios).

## Replay en CPU (`herramientas/`)
- **Qué es:** `hlsl2cpp_b1.py` traduce `deltanova.hlsl` a C++ (`fg17.cpp`), y `replay.cpp` ejecuta los pases en el mismo
  orden que el proveedor sobre una captura RAW. Coincide con la GPU en un 99-99,9 % de píxeles a ≤ 2 códigos.
- **Compilar:**
  ```
  cd herramientas/replay_cpu
  python3 -I hlsl2cpp_b1.py ../../src/deltanova.hlsl hlslgpu.h > fg17.cpp
  g++ -std=c++20 -O2 -ffp-contract=off -march=x86-64 -o replay replay.cpp
  ```
- **Ejecutar:** `scripts/corre21.sh <binario> <id> <nombre_run> <mascara_banco1> <mascara_banco2>`. Necesita
  `scripts/plan.py`; `FG_EXTRA` pasa variables (FG_ON, FG_ON2, FG_FLAGSX, FG_FLAGSCLR, FG_DUMP_DON, FG_DUMP_OWN,
  FG_DUMP_CORR, FG_DUMP_INS).
- **Rutas fijas:** los scripts usan `/home/claude/data/<id>` (capturas descomprimidas: manifest.txt + .raw) y
  `/home/claude/runs/<run>/<id>`. En otra máquina, cambiarlas una vez (sed) o crear esas rutas.
- **Configuración del juego por captura:**
  - 6003 15591 23357 23908 23966 23994 24221 24229 32254 (ráfagas): `FG_EXTRA="FG_ON=0x2 FG_ON2=0x1"`, máscaras
    `0x20800 0x1400`.
  - 45957 52941 60490: máscaras `0 0` (las de la captura).
  - 51929: igual, más `FG_ZD=2560x1440`.
  - 58641, capturada todo apagado: en configuración por defecto,
    `FG_EXTRA="FG_ON=0xfffdf3bf FG_ON2=0xebff FG_FLAGSCLR=0x7fe"`; tal como se capturó, `0 0`.
  - CORR en el replay: `FG_FLAGSX=0x1800` (transporte + relleno), `0x800` (solo transporte), `0x1000` (solo relleno).
  - SOLO INTERPOLADOR: `FG_FLAGSX=0x27f6`, máscaras `0xfffffbbf 0xffff`.
- **Medidas** (`herramientas/scripts`):
  - `cambios.py` y `panel.py` / `zoomcmp.py`: imágenes;
  - `costura.py`, que necesita el replay con `instp.py` (punto de P por píxel);
  - `corrstat.py`, `traystat.py`, `holdout.py`;
  - bancos de correspondencia `corresp2.py`, `corresp3.py`, `corresp4.py`.
  - Resultados de FG27/FG28 en `herramientas/resultados/`.

## Máquina de Robin: CachyOS (Arch), el juego con Proton
- **Paquetes:**
  `sudo pacman -S --needed base-devel python python-numpy python-scipy python-pillow directx-shader-compiler zig git p7zip`
  (o `mingw-w64-gcc` en lugar de zig).
- **`build.sh`:** usa `dxc` del PATH, o `DXC=/ruta/dxc`, y `zig` o `x86_64-w64-mingw32-g++` para la DLL.
- **La DLL:** va junto al ejecutable del juego, en la carpeta `dlssg` de la instalación de NTE (la biblioteca de Steam
  o de Heroic que use Robin). No adivinar la ruta: preguntarla o buscarla con `find`.
- **Rutas del replay:** cambiar `/home/claude/data` y `/home/claude/runs` por carpetas del usuario (por ejemplo
  `~/DeltaFG/datos` y `~/DeltaFG/runs`) en `herramientas/scripts` con sed.

## Estado (FG28)
- **CORR** (correspondencia P→C única: z complejo medido donde C ve el punto, JFA + reunión, sin autoridad a > 192
  celdas) mejora las costuras del relleno (mediana 1,5 → 0,4 px; p90 13,5 → 3,4) y las del transporte de P.
- **Pendiente:**
  - el relleno de 58641 (~10 px con cualquier razón);
  - los píxeles sin donante de 23966;
  - el coste en GPU;
  - la apariencia (arco y halo = color del objeto, no sombra);
  - retirar VELP, TRAY y PACEL si CORR los iguala.
