#!/usr/bin/env bash
# Gancho de pruebas_gpu/ejecutar.sh: mide la carpeta del banco ($1) antes de que se borre.
exec python3 -B "$(dirname -- "$0")/medir_variantes.py" "$1"
