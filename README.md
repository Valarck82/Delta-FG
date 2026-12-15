# DeltaFG32

Generación de fotogramas D3D12 con Shader Model 6.6. FG32 es FG31 con los parches de prueba **Sombra** y **Cebra** unidos, sin otros cambios. Consulta [notas de FG32](NOTAS_FG32.md). La base es el interpolador experimental de FG11.

## Instalación

Compila con `SOURCE_DATE_EPOCH=1797190449 bash build.sh` y extrae la carpeta `DeltaFG32` en `OptiScaler/custom`. Selecciona `DeltaFG32/dlssg/nvngx_dlssg.dll` (SHA-256 `78b7e14d…`, la misma DLL que DeltaFG31 Unificada). El registro se sigue llamando `DeltaFG30.log`.

| Tecla | Función |
|---|---|
| 0 | Alterna Silueta única y la recuperación de fondo RGB. Arrancan activas. La proyección geométrica se mantiene. |
| 7 | Activa o desactiva el diagnóstico, apagado al inicio. |
| 6 o Mayús+6 | Avanza o retrocede por las vistas. |
| 9 | Guarda una ráfaga RAW antes de la superposición del diagnóstico. |

Los interruptores de texto y la guía de FG28 y FG29 corresponden a versiones anteriores. FG31 integra sus vistas en `src/deltanova.hlsl`. El archivo histórico `src/debug_provenance.hlsl` queda fuera de la compilación.

**Limitación conocida.** En algunos giros la sombra de la rueda trasera parece desplazarse hacia la transmisión de la moto. Persisten irregularidades en pelo, ropa y zonas de la carretera parcialmente ocultas.

Consulta [notas de FG31](NOTAS_FG31.md) para ver los cambios, las medidas y las instrucciones de compilación.
