#!/usr/bin/env bash
# corre24.sh <bin> <nombre> <mascara1> <mascara2> escenas...   (FG_EXTRA: variables extra)
bin=$1; n=$2; m=$3; m2=$4; shift 4
for sc in "$@"; do
  od=/home/claude/runs24/$n/$sc; mkdir -p "$od"
  env FG_F16=rtz FG_STORE16=rtz FG_BILIN_BITS=8 FG_SPLATV=wave FG_POINT_BITS=8 FG_HIST=self FG_ZDIMS=1506x847 FG_OFF=$m FG_OFF2=$m2 ${FG_EXTRA} "$bin" /home/claude/banco24/$sc/plan.txt "$od" > "$od/log.txt" 2>&1 &
done
wait
