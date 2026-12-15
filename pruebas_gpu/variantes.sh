#!/usr/bin/env bash
# Compila la Unificada y seis variantes (cada una apaga una sola ruta "quieta") y las pasa por el banco GPU
# con cada ráfaga. Guarda solo números e imágenes en $SALIDA (por defecto analisis_unificada/banco_variantes).
# Uso: FG_PROTON=... bash pruebas_gpu/variantes.sh capturas_unificada/DeltaLS_rafaga_5879.txt [más manifiestos]
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")/.." && pwd)
# Ruta absoluta antes de cambiar de carpeta: una ruta relativa dejaba los CSV fuera de la salida.
export SALIDA=$(realpath -m -- "${SALIDA:-$here/analisis_unificada/banco_variantes}")
source "$here/herramientas/temporales.sh"
deltafg_temporales "$here/pruebas_gpu/variantes.sh" "$@"
cd -- "$here"
for portable in "$HOME/.local/share/DeltaFG/dxc-1.8.2505"; do
if [[ -z ${DXC:-} && -x "$portable/bin/dxc" ]]; then
    export DXC="$(realpath "$portable/bin/dxc")"
    export LD_LIBRARY_PATH="$(realpath "$portable/lib")${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
fi
done
mkdir -p "$SALIDA"
# VARIANTES="etiqueta:DEF1,DEF2 ..." cambia la lista; DLL_EXTRA="etiqueta:/ruta/a/nvngx_dlssg.dll ..." añade DLL ya
# compiladas (p. ej. builds antiguas) al mismo banco.
if [[ -n ${VARIANTES:-} ]]; then read -r -a variantes <<< "$VARIANTES"; else
variantes=(base:"" sin_TAPADO:RUTA_TAPADO=0 sin_REVELADO:RUTA_REVELADO=0 sin_QUIETA:RUTA_QUIETA=0
           sin_SILUETA:RUTA_SILUETA=0 sin_SILQUIETA:RUTA_SILQUIETA=0 sin_LUZQUIETA:RUTA_LUZQUIETA=0)
fi
passes=$(grep -oP '^\s+"\K[a-zA-Z0-9]+ pass_[^"]+' build.sh)
dlls=$(mktemp -d -- "$TMPDIR/variantes-XXXXXX")
providers=()
for v in "${variantes[@]}"; do
    label=${v%%:*}; def=${v#*:}
    d="$dlls/$label"; mkdir -p "$d"; cp src/{provider.cpp,deltanova.hlsl} "$d/"
    (
        cd "$d"
        while read -r ep header symbol; do
            defs=(); IFS=, read -r -a parts <<< "$def"; for x in "${parts[@]}"; do if [[ -n $x ]]; then defs+=(-D "$x"); fi; done
            "${DXC:-dxc}" -T cs_6_6 -E "$ep" -O3 "${defs[@]}" -Fo "$ep.dxil" -Fh "$header" -Vn "$symbol" deltanova.hlsl >/dev/null
        done <<< "$passes"
        x86_64-w64-mingw32-g++ -static -include windows.h -std=c++17 -O2 -shared -fno-exceptions -fno-rtti -s \
            -DLS_NAME='"DeltaFG30"' provider.cpp -ld3d12 -ldxguid -luser32 -o nvngx_dlssg.dll
        cat *.dxil | sha256sum | cut -c1-16 > shaders.sha
    )
    echo "$label shaders $(cat "$d/shaders.sha")" | tee -a "$SALIDA/dll.txt"
    providers+=("$label" "$d/nvngx_dlssg.dll")
done
for extra in ${DLL_EXTRA:-}; do providers+=("${extra%%:*}" "${extra#*:}"); done
for manifest in "$@"; do
    export MANIFIESTO=$(realpath "$manifest")
    # El gancho mide en la carpeta del banco antes de que se borre y solo guarda resultados.
    FG_GPU_RESULTS="$here/analisis_unificada/scripts/gancho_variantes.sh" \
        bash pruebas_gpu/ejecutar.sh "$MANIFIESTO" 2 "${providers[@]}"
done
echo "Resultados en $SALIDA"
