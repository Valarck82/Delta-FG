#!/usr/bin/env bash
set -e
R=/home/claude/work/fg28/pruebas/replay_cpu
cd $R && python3 -I hlsl2cpp_b1.py ../../src/deltanova.hlsl hlslgpu.h > fg17.cpp 2>/tmp/e28.err
g++ -std=c++20 -O2 -ffp-contract=off -march=x86-64 -o /home/claude/work/replay_fg28 replay.cpp 2>/tmp/g28.err || { grep -m10 error /tmp/g28.err; exit 1; }
echo build28 ok
