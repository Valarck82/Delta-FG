# DeltaFG18 — código fuente conservador sobre FG17Debug6

**No incluye DLL compilada.** El entorno de auditoría no dispone de DXC ni MinGW-w64/Zig y no tiene acceso a la descarga. No se ha renombrado ni reutilizado la DLL de Debug6. Compilar en el entorno que ya utilizó Claude o en CachyOS con las herramientas instaladas.

## Compilar

Desde el directorio DeltaFG18:

```bash
bash build.sh
```

Requisitos: DXC (Shader Model 6.0) y x86_64-w64-mingw32-g++ o Zig. Se respeta la ruta portable de DXC del script original (`~/.local/share/DeltaFG/dxc-1.8.2505`), o `DXC=/ruta/al/dxc bash build.sh`. El script construye los shaders normal y debug, y genera `DeltaFG18/dlssg/nvngx_dlssg.dll` relativo al directorio fuente. Se mantienen los interruptores, las 32 vistas y las capturas ampliadas. Mantener la DLL anterior para el A/B. No activar los archivos de ablación por defecto.

## Cambios admitidos

1. shNear0: el contador de bits no puede decrecer; al superar 25 la salida es necesariamente 1.
2. shNear1: el OR de valores binarios queda decidido al encontrar un 1. shN0 escribe exclusivamente 0 o 1.
3. shFill: el OR de bits de exclusión queda decidido al encontrar un 1. No se modifica el relleno fotométrico posterior.
4. franjaWeight: el máximo de valores FP16 provenientes de lightChg saturado a [0,1] queda decidido al llegar a 1. Se conserva el inicio en 0 y el orden de búsqueda original; no se altera la reconstrucción 5x5.
5. shMin: si MINCH está desactivado, la aceptación es incondicional para una propuesta válida; se omite la suma que no puede cambiar esa decisión. Si MINCH está activo, la suma se ejecuta en el orden original. Es una mejora solo para la ablación MINCH.off.

Se aplican en ambos shaders. No se modifican resolución, precisión, trayectoria, pesos, umbrales, textura, clasificación, HUD, colas ni barreras. Las condiciones de equivalencia asumen entradas válidas, recursos coherentes y las barreras originales; no garantizan un resultado determinista de las carreras preexistentes. Los nuevos bucles pueden reducir lecturas, pero el coste real depende del compilador y la divergencia de waves: no hay medición GPU de FPS.

## Validación

Se compilaron los dos shaders traducidos al modelo CPU incluido en Debug6 con g++ C++20. Se compararon 4 escenarios de 96x64: static, moving, no_depth y moving con MINCH.off. 56 archivos por caso (salida normal, salida previa a pintar debug, 32 vistas y 22 intermedios): 224/224 idénticos byte a byte. Véase RESULTADOS_AB_CPU.txt. No se presupone que estos fixtures activen todas las ramas o representen NTE. No se ha ejecutado DXC ni GPU. Para repetir:

```bash
python3 VALIDAR_AB.py /ruta/DeltaFG17Debug6.zip
```

**Aceptación pendiente en GPU:** usar las mismas entradas, mismas opciones, comparar salida en formato nativo byte a byte y medir tiempos por pase. Si alguna diferencia o regresión de rendimiento se reproduce, revertir y aislar el cambio. No usar grabaciones de recorridos diferentes como certificación bit a bit.

## Reparaciones de calidad no incorporadas

La carrera de splatV, la selección de recursos limpios/HUD y el uso de coordenadas de distintos instantes en LPP se mantienen pendientes. Son errores o incoherencias identificados estáticamente, pero corregirlos altera decisiones de reconstrucción y no se ha demostrado que todas las escenas mejoren. El usuario ha exigido no introducir regresiones. Tampoco se toca relit, holeS, FRANJA, SXD, EXW ni sus umbrales. Esta revisión no pretende corregir el flickering.

La documentación histórica y los scripts históricos de Debug6 se conservan como referencia; no son resultados de FG18.
