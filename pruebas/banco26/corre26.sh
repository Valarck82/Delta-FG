#!/usr/bin/env bash
# corre26.sh <bin> <nombre> escenas...   (banco26, configuracion del juego; FG_EXTRA: variables extra)
bin=$1; n=$2; shift 2
for sc in "$@"; do
  od=/home/claude/runs26/$n/$sc; mkdir -p "$od"
  env FG_F16=rtz FG_STORE16=rtz FG_BILIN_BITS=8 FG_SPLATV=wave FG_POINT_BITS=8 FG_HIST=self FG_ZDIMS=1506x847 FG_OFF=0x20800 FG_OFF2=0x1400 ${FG_EXTRA} "$bin" /home/claude/banco26/$sc/plan.txt "$od" > "$od/log.txt" 2>&1 &
  while [ $(jobs -r | wc -l) -ge 2 ]; do sleep 1; done
done
wait
