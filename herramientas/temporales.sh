# Inicia la sesión gestionada antes de que el script cambie su directorio de trabajo.
deltafg_temporales() {
    local session=${DELTAFG_TEMP_DIR:-}
    if [[ "$session" == /mnt/juegos-linux/DeltaFG-temp/deltafg-* &&
          "${TMPDIR:-}" == "$session" && ! -L "$session" &&
          -f "$session/.deltafg-lock" ]] && mountpoint -q /mnt/juegos-linux; then
        return
    fi
    exec python3 "${BASH_SOURCE[0]%/*}/temporales.py" -- bash "$@"
}
