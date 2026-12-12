#!/usr/bin/env bash
# corre21.sh <binario> <id> <nombre> <mascara_banco1> <mascara_banco2>  (FG_KCODE: dt(P->C)/dt(Q->P) de la captura)
bin=$1; id=$2; n=$3; m=$4; m2=${5:-0}
od=${FG_RUNS:-/home/claude/runs}/$n/$id; mkdir -p "$od"
python3 -I /home/claude/work/banco/DeltaFG_banco/scripts/plan.py "/home/claude/data/$id" "$od/plan.txt"
kc=$(python3 -I -c "
import re,sys
t={}
for l in open('/home/claude/data/$id/manifest.txt'):
    if l.startswith('tiempo'):
        p=l.split(); kv=dict(x.split('=') for x in p[2:]); t[int(p[1])]=kv
pc=float(t[1]['ms']); qp=float(t[0]['ms']) or float(t[0]['normal'])
print(max(1,min(255,round(64*pc/qp))) if pc>0 and qp>0 else 0)")
echo "$kc" > "$od/kcode.txt"
env FG_F16=rtz FG_STORE16=rtz FG_BILIN_BITS=8 FG_SPLATV=wave FG_POINT_BITS=8 FG_HIST=self FG_ZDIMS=${FG_ZD:-1508x848} FG_OFF=$m FG_OFF2=$m2 FG_KCODE=$kc ${FG_EXTRA} "$bin" "$od/plan.txt" "$od" > /dev/null 2>&1
