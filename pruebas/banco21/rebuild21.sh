#!/usr/bin/env bash
set -e
cd /home/claude/work/fg21
cp /home/claude/work/fg20/DeltaFG20_src/src/deltanova.hlsl src/ && cp /home/claude/work/fg20/DeltaFG20_src/src/debug_provenance.hlsl src/
python3 -I pruebas/aplicar_fg21.py src/deltanova.hlsl > /dev/null && python3 -I pruebas/aplicar_fg21.py src/debug_provenance.hlsl > /dev/null
cd pruebas/replay_cpu && python3 -I hlsl2cpp_b1.py ../../src/deltanova.hlsl hlslgpu.h > fg17.cpp 2>/dev/null
g++ -std=c++20 -O2 -ffp-contract=off -march=x86-64 -o /home/claude/work/replay_fg21 replay.cpp
echo rebuilt
