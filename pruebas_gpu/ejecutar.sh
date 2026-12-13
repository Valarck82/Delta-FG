#!/usr/bin/env bash
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
source "$here/../herramientas/temporales.sh"
deltafg_temporales "$here/ejecutar.sh" "$@"

: "${FG_PROTON:?indica la carpeta files de Proton}"
capture=$1
runs=$2
shift 2
work=$(mktemp -d -- "$TMPDIR/gpu-fg30-XXXXXX")
args=()
if [[ -n ${FG_FFX_HEADERS:-} ]]; then args=(-DFG_FFX -I "$FG_FFX_HEADERS"); fi
x86_64-w64-mingw32-g++ -std=c++17 -O2 -static -include windows.h "${args[@]}" "$here/medir.cpp" -ld3d12 -ldxgi -o "$work/medir.exe"
python3 -B "$here/plan.py" "$capture" "${FG_PAIRS:-7}" > "$work/plan.txt"
cp -- "$FG_PROTON/lib/wine/vkd3d-proton/x86_64-windows/"{d3d12.dll,d3d12core.dll} "$work/"
cp -- "$FG_PROTON/lib/wine/dxvk/x86_64-windows/dxgi.dll" "$work/"

providers=()
while (($#)); do
    label=$1
    module=$2
    shift 2
    [[ $label =~ ^[[:alnum:]_-]+$ ]] || exit 2
    mkdir -p "$work/$label"
    cp -- "$module" "$work/$label/"
    providers+=("$label" "Z:$work/$label/${module##*/}")
done

export WINEPREFIX="$work/wine"
export XDG_CACHE_HOME="$work/cache"
export VKD3D_SHADER_CACHE_PATH="$work/cache-vkd3d"
mkdir -p "$XDG_CACHE_HOME" "$VKD3D_SHADER_CACHE_PATH"
export MESA_SHADER_CACHE_DIR="$XDG_CACHE_HOME"
export WINEDEBUG="${WINEDEBUG:--all}"
export DXVK_LOG_LEVEL="${DXVK_LOG_LEVEL:-none}"
export VKD3D_DEBUG="${VKD3D_DEBUG:-none}"
export VK_LOADER_LAYERS_DISABLE='~implicit~'
export WINEDLLOVERRIDES='mscoree,mshtml=;d3d12,d3d12core,dxgi=n'
if [[ -z ${FG_GPU_DISPLAY:-} ]]; then unset DISPLAY WAYLAND_DISPLAY; fi
cd "$work"
# La instancia de Wine y los RAW de salida pertenecen a esta sesión del SSD.
trap 'wineserver -k || true; wineserver -w || true' EXIT
wine ./medir.exe plan.txt "$runs" "${providers[@]}"
if [[ -n ${FG_GPU_RESULTS:-} ]]; then
    "$FG_GPU_RESULTS" "$work"
fi
