# Trabajo en DeltaFG

## Temporales de investigación y compilación

- Ejecuta cada bloque con `python3 herramientas/temporales.py -- <comando> [args...]`. Los scripts de compilación y los bancos del repositorio que usan temporales arrancan este gestor automáticamente. El gestor comprueba el montaje de `/mnt/juegos-linux` y el acceso de escritura en `/mnt/juegos-linux/DeltaFG-temp` antes de crear una sesión privada. Si el almacenamiento no está disponible, resuelve el acceso antes de ejecutar la tarea.
- Usa `$TMPDIR` para capturas descomprimidas, compilaciones, planes, replays, bancos e imágenes intermedias. Para un directorio de trabajo usa `mktemp -d -- "$TMPDIR/banco-XXXXXX"` o `tempfile.TemporaryDirectory(dir=os.environ["TMPDIR"])`. Mantén los procesos de prueba bajo el gestor hasta que terminen. En CachyOS, `/tmp` es un tmpfs y queda fuera de las rutas de trabajo de DeltaFG.
- Antes de terminar cada bloque, guarda fuera de la sesión solo lo necesario para reproducir el resultado. Incluye el código o parche, la captura de referencia o su identificador y hash, los parámetros, las métricas y la evidencia visual pertinente. Usa un directorio persistente del proyecto o el destino indicado por el usuario.
- El gestor limpia la sesión propia en éxito, error y señales controlables. Ejecuta `python3 herramientas/temporales.py --listar` para revisar sesiones abandonadas. Los directorios sin bloqueo son candidatos a revisión. Comprueba su contenido y si otros procesos los usan antes de decidir su eliminación.
- Verifica al cierre que tu sesión desapareció del SSD. Para validar el almacenamiento, captura `free -h`, `zramctl` y `df -h /tmp` antes, durante y después del banco, y comprueba el montaje de `$TMPDIR` con `findmnt -T "$TMPDIR"`.
