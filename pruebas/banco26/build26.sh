#!/usr/bin/env bash
# build26.sh: replay normal (work/replay_fg26) e instrumentado (work/replay_ins26) desde work/fg26
set -e
R=/home/claude/work/fg26/pruebas/replay_cpu
cd $R && python3 -I hlsl2cpp_b1.py ../../src/deltanova.hlsl hlslgpu.h > fg17.cpp 2>/tmp/e.err
g++ -std=c++20 -O2 -ffp-contract=off -march=x86-64 -o /home/claude/work/replay_fg26 replay.cpp &
python3 ../instrumentar.py ../../src/deltanova.hlsl replay.cpp /tmp/ins26.hlsl /tmp/replay_ins26_src.cpp > /dev/null
mkdir -p /tmp/ins26b && cp hlslgpu.h hlsl2cpp_b1.py /tmp/ins26b/ && cp /tmp/replay_ins26_src.cpp /tmp/ins26b/replay.cpp
cd /tmp/ins26b && python3 -I hlsl2cpp_b1.py /tmp/ins26.hlsl hlslgpu.h > fg17.cpp 2>/dev/null
g++ -std=c++20 -O2 -ffp-contract=off -march=x86-64 -o /home/claude/work/replay_ins26 replay.cpp
wait; echo build26 ok
