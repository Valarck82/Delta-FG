#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
for portable in "$HOME/.local/share/DeltaFG/dxc-1.8.2505"; do
if [[ -z ${DXC:-} && -x "$portable/bin/dxc" ]]; then
    export DXC="$(realpath "$portable/bin/dxc")"
    export LD_LIBRARY_PATH="$(realpath "$portable/lib")${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
fi
done
here="$PWD"
if ! command -v "${DXC:-dxc}" >/dev/null 2>&1; then
    echo 'Falta DXC: instala dxc o configura DXC=/ruta/al/binario.' >&2
    exit 1
fi
if ! command -v x86_64-w64-mingw32-g++ >/dev/null && ! command -v "${ZIG:-zig}" >/dev/null; then
    echo 'Falta MinGW-w64 C++ o Zig para generar la DLL Windows.' >&2
    exit 1
fi
if command -v x86_64-w64-mingw32-g++ >/dev/null; then
    compiler=(x86_64-w64-mingw32-g++ -static -include windows.h)
else
    compiler=("${ZIG:-zig}" c++ -target x86_64-windows-gnu)
fi
passes=(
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
    "clearOcc pass_clearocc.h p_clearOcc"
    "splatOcc pass_splatocc.h p_splatOcc"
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
    "shClear pass_shclear.h p_shClear"
    "shEvid pass_shevid.h p_shEvid"
    "shQuad pass_shquad.h p_shQuad"
    "shBlurH pass_shblurh.h p_shBlurH"
    "shBlurV pass_shblurv.h p_shBlurV"
    "shNear0 pass_shnear0.h p_shNear0"
    "shNear1 pass_shnear1.h p_shNear1"
    "shFill pass_shfill.h p_shFill"
    "shMin pass_shmin.h p_shMin"
)
name=DeltaFG26
tmp=$(mktemp -d)
cp "$here"/src/{provider.cpp,deltanova.hlsl,debug_provenance.hlsl} "$tmp/"
(
    cd "$tmp"
    # FG21: cada pase en SM 6.6 (atomicos de 64 bits: BIDIR) y en SM 6.0 de respaldo (FG21_I64=0 = FG20), 2 a la vez
    for entry in "${passes[@]}"; do
        read -r ep header symbol <<< "$entry"
        echo "$ep $header $symbol deltanova.hlsl"
    done > lista.txt
    debug_passes=(
        "composeA pass_dbg_composea.h p_dbg_composeA"
        "composeB pass_dbg_composeb.h p_dbg_composeB"
        "shMin pass_dbg_shmin.h p_dbg_shMin"
        "debugPaint pass_dbg_paint.h p_dbg_paint"
    )
    for entry in "${debug_passes[@]}"; do
        read -r ep header symbol <<< "$entry"
        echo "$ep $header $symbol debug_provenance.hlsl"
    done >> lista.txt
    compila() {
        read -r ep header symbol file <<< "$1"
        echo "$name shader: $ep ($file)"
        "${DXC:-dxc}" -T cs_6_6 -E "$ep" -O3 -Fo "66_${header%.h}.dxil" -Fh "$header" -Vn "$symbol" "$file"
        "${DXC:-dxc}" -T cs_6_0 -D FG21_I64=0 -E "$ep" -O3 -Fo "60_${header%.h}.dxil" -Fh "pass60_${header#pass_}" -Vn "p60_${symbol#p_}" "$file"
    }
    export -f compila; export name
    xargs -P2 -I{} bash -c 'compila "$@"' _ {} < lista.txt
    "${compiler[@]}" -std=c++17 -O2 -shared -fno-exceptions -fno-rtti -s -DLS_NAME="\"$name\"" provider.cpp -ld3d12 -ldxguid -luser32 -o nvngx_dlssg.dll
    mkdir -p "$here/$name/dlssg"
    cp nvngx_dlssg.dll "$here/$name/dlssg/"
    mkdir -p "$here/$name/dlssg/DeltaFG_interruptores" && cp "$here/DeltaFG_interruptores/LEEME.txt" "$here/$name/dlssg/DeltaFG_interruptores/"
    mkdir -p "$here/$name/dlssg/Interruptores_disponibles"   # FG17Debug3: un archivo vacio por interruptor, para copiar y pegar
    for f in SSTQ SXD SSTS SSTA GSH OKMV MENU EXH EXW EXHRA CUT LPP GEOPLT AGREE KABS MINCH LPPPLANO FRANJA FOLPLANO SXDSUAVE RELIT GAIN WB SST LTOPT HOLES OCLU HOLESGEO HOLESEXIT SXDLUZ OPTID ZIDENT BIDIR PROPC OKMV2 COMPB2 PDELANTE PBORDE PCAJA PHUECO PACEL IDHUECO VALOPT COVP OCUPA GEOLUZ; do : > "$here/$name/dlssg/Interruptores_disponibles/$f.off"; done
    : > "$here/$name/dlssg/Interruptores_disponibles/INTERMEDIOS.on"
    for f in LPP IDC BORDEID LUZEXACTA; do : > "$here/$name/dlssg/Interruptores_disponibles/$f.on"; done
    for f in SOURCECACHE LUZ24 HUD24 C1 LUZSUAVE VELP HUECO24 UNILAT LUZT; do : > "$here/$name/dlssg/Interruptores_disponibles/$f.off"; done   # FG23c: solo proveedor   # FG22: apagados por defecto
    mkdir -p "$here/$name/dlssg/DeltaFG_interruptores" && : > "$here/$name/dlssg/DeltaFG_interruptores/FRANJA.off"   # FG22: prueba comparable
)
rm -rf -- "$tmp"
printf "DLL lista: %s\n" "$here/$name/dlssg/nvngx_dlssg.dll"
