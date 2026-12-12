#!/usr/bin/env bash
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cp "$here"/{hlslrun.h,run17.cpp,run_debug.cpp,test_provenance.cpp} "$tmp/"
python3 "$here/hlsl2cpp.py" "$here/../src/deltanova.hlsl" hlslrun.h > "$tmp/fg17_run.cpp"
python3 "$here/hlsl2cpp.py" "$here/../src/debug_provenance.hlsl" hlslrun.h > "$tmp/fg17_debug.cpp"
cd "$tmp"
${CXX:-g++} -std=c++20 -O2 -pthread run17.cpp -o run_base
${CXX:-g++} -std=c++20 -O2 -pthread run_debug.cpp -o run_debug
${CXX:-g++} -std=c++20 -O2 -pthread test_provenance.cpp -o test_provenance
./test_provenance
for d in static moving no_depth; do
    src="$d"; [[ "$d" == no_depth ]] && src=moving
    cp -r "$here/fixtures/$src" "$d"
    if [[ "$d" == no_depth ]]; then export NOVA_NOGEO=1; else unset NOVA_NOGEO; fi
    ./run_base "$d"
    cp "$d/out.bin" "$d/base.bin"
    ./run_debug "$d"
    cmp "$d/base.bin" "$d/out.bin"
    echo "$d: salida pre-debug identica byte a byte"
    python3 - "$d" <<'PY'
import sys,struct,math,pathlib
p=pathlib.Path(sys.argv[1]); n=(p/'out.bin').stat().st_size
for k in range(1,33):
 b=(p/f'debug{k:02d}.bin').read_bytes()
 assert len(b)==n
 assert all(math.isfinite(v[0]) for v in struct.iter_unpack('<f',b)), k
print('32/32 vistas: tamano correcto y valores finitos')
PY
done
