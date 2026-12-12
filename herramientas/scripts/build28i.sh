#!/usr/bin/env bash
# replay de FG28 con el punto de P por pixel (FG_DUMP_INS)
set -e
R=/home/claude/work/fg28/pruebas/replay_cpu
python3 /home/claude/scripts27/instp.py /home/claude/work/fg28/src/deltanova.hlsl /tmp/p28.hlsl > /dev/null
cd $R && python3 ../instrumentar.py ../../src/deltanova.hlsl replay.cpp /tmp/discard28.hlsl /tmp/replay_p28_src.cpp > /dev/null
mkdir -p /tmp/p28b && cp hlslgpu.h hlsl2cpp_b1.py /tmp/p28b/ && cp /tmp/replay_p28_src.cpp /tmp/p28b/replay.cpp
cd /tmp/p28b && python3 -I hlsl2cpp_b1.py /tmp/p28.hlsl hlslgpu.h > fg17.cpp 2>/dev/null
g++ -std=c++20 -O2 -ffp-contract=off -march=x86-64 -o /home/claude/work/replay_p28 replay.cpp 2>/tmp/gp28.err || { grep -m5 error /tmp/gp28.err; exit 1; }
echo build28i ok
