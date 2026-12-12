#!/usr/bin/env bash
# Bloque 5: replay CPU (Debug6/7) de una rafaga con mascara extra. Uso: corre.sh <bin> <id> <nombre> <mascara_extra>
bin=$1; id=$2; n=$3; m=$4
od=/home/claude/bloque5/runs/$n/$id; mkdir -p $od
python3 -I /home/claude/bloque3/scripts/b3_plan.py /home/claude/data/$id $od/plan.txt
env FG_F16=rtz FG_STORE16=rtz FG_BILIN_BITS=8 FG_SPLATV=wave FG_POINT_BITS=8 FG_HIST=self FG_ZDIMS=1508x848 FG_OFF=$m $bin $od/plan.txt $od > /dev/null 2>&1
