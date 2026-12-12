#!/usr/bin/env bash
# rebuild22.sh: FG20 + aplicar_fg21 + lote1 + lote2 (ChatGPT) + aplicar_fg22 -> shaders y replays FG22
set -e
cd /home/claude/work/fg22
cp /home/claude/work/fg20/DeltaFG20_src/src/deltanova.hlsl src/ && cp /home/claude/work/fg20/DeltaFG20_src/src/debug_provenance.hlsl src/
for f in src/deltanova.hlsl src/debug_provenance.hlsl; do
  python3 -I pruebas/aplicar_fg21.py $f > /dev/null
  python3 -I pruebas/aplicar_opt_lote1.py $f > /dev/null
done
python3 -I pruebas/aplicar_opt_lote2_chatgpt.py src/deltanova.hlsl src/debug_provenance.hlsl
if [ -f pruebas/aplicar_fg22.py ] && [ "${SIN22:-0}" != 1 ]; then for f in src/deltanova.hlsl src/debug_provenance.hlsl; do python3 -I pruebas/aplicar_fg22.py $f; done; fi
[ "${SINOPT22:-0}" = 1 ] || { python3 -I pruebas/aplicar_opt_fg22_chatgpt.py src/deltanova.hlsl src/debug_provenance.hlsl > /dev/null && python3 -I pruebas/aplicar_opt_lppmuerto_chatgpt.py src/deltanova.hlsl; }
cd pruebas/replay_cpu && python3 -I hlsl2cpp_b1.py ../../src/deltanova.hlsl hlslgpu.h > fg17.cpp 2>/dev/null
g++ -std=c++20 -O2 -ffp-contract=off -march=x86-64 -o /home/claude/work/replay_fg22 replay.cpp
python3 -I hlsl2cpp_b1.py ../../src/debug_provenance.hlsl hlslgpu.h > /tmp/dbgsrc22.cpp 2>/dev/null
sed 's#"fg17.cpp"#"/tmp/dbgsrc22.cpp"#' replay.cpp > /tmp/replay_dbg22.cpp
g++ -std=c++20 -O2 -ffp-contract=off -march=x86-64 -I. -o /home/claude/work/replay_fg22dbg /tmp/replay_dbg22.cpp
echo rebuilt22
