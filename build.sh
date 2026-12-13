#!/usr/bin/env bash
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
source "$here/herramientas/temporales.sh"
deltafg_temporales "$here/build.sh" "$@"
cd -- "$here"
for portable in "$HOME/.local/share/DeltaFG/dxc-1.8.2505"; do
if [[ -z ${DXC:-} && -x "$portable/bin/dxc" ]]; then
    export DXC="$(realpath "$portable/bin/dxc")"
    export LD_LIBRARY_PATH="$(realpath "$portable/lib")${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
fi
done
if command -v x86_64-w64-mingw32-g++ >/dev/null; then
    compiler=(x86_64-w64-mingw32-g++ -static -include windows.h)
else
    compiler=("${ZIG:-zig}" c++ -target x86_64-windows-gnu)
fi
passes=(
    "prepareFrame pass_prepare_frame.h p_prepareFrame"
    "halfDown pass_halfdown.h p_halfDown"
    "lpBox pass_lpbox.h p_lpBox"
    "lumaLevel0 pass_lumalevel0.h p_lumaLevel0"
    "pyrDown pass_pyrdown.h p_pyrDown"
    "censusPass pass_censuspass.h p_censusPass"
    "search pass_search.h p_search"
    "median pass_median.h p_median"
    "transport pass_transport.h p_transport"
    "refine pass_refine.h p_refine"
    "medianR pass_medianr.h p_medianR"
    "selU pass_selu.h p_selU"
    "selBlurH pass_selblurh.h p_selBlurH"
    "selBlurV pass_selblurv.h p_selBlurV"
    "clearZ pass_clearz.h p_clearZ"
    "splatZ pass_splatz.h p_splatZ"
    "splatV pass_splatv.h p_splatV"
    "pullDown pass_pulldown.h p_pullDown"
    "pushUp pass_pushup.h p_pushUp"
    "genVec pass_genvec.h p_genVec"
    "evid pass_evid.h p_evid"
    "aggT pass_aggt.h p_aggT"
    "splatT pass_splatt.h p_splatT"
    "composeA pass_composea.h p_composeA"
    "composeB pass_composeb.h p_composeB"
    "paintSilhouetteDebug pass_silhouette_debug.h p_silhouetteDebug"
)
# FG31 conserva el identificador del binario validado para el log y las capturas.
name=DeltaFG31
log_name=DeltaFG30
tmp=$(mktemp -d -- "$TMPDIR/build-fg31-XXXXXX")
cp "$here"/src/{provider.cpp,deltanova.hlsl} "$tmp/"
(
    cd "$tmp"
    for entry in "${passes[@]}"; do
        read -r ep header symbol <<< "$entry"
        echo "$name shader: $ep"
        "${DXC:-dxc}" -T cs_6_6 -E "$ep" -O3 -Fo "$ep.dxil" -Fh "$header" -Vn "$symbol" deltanova.hlsl
    done
    "${compiler[@]}" -std=c++17 -O2 -shared -fno-exceptions -fno-rtti -s -DLS_NAME="\"$log_name\"" provider.cpp -ld3d12 -ldxguid -luser32 -o nvngx_dlssg.dll
    mkdir -p "$here/$name/dlssg"
    cp nvngx_dlssg.dll "$here/$name/dlssg/"
)
printf "DLL lista: %s\n" "$here/$name/dlssg/nvngx_dlssg.dll"
