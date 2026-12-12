#!/usr/bin/env bash
# Bloque 4: cada interruptor (y parejas) en el banco CPU con el shader real de la Debug4. Uso: corre.sh <captura>
B=/home/claude/bloque4; cap=$1
declare -A BIT=([SSTQ]=0 [SXD]=1 [SSTS]=2 [SSTA]=3 [GSH]=4 [OKMV]=5 [MENU]=6 [EXH]=7 [EXW]=8 [EXHRA]=9 [CUT]=10 [LPP]=11 [GEOPLT]=12 [AGREE]=13 [KABS]=14 [MINCH]=15 [LPPPLANO]=16 [FRANJA]=17 [FOLPLANO]=18 [SXDSUAVE]=19 [RELIT]=20 [GAIN]=21 [WB]=22 [SST]=23 [LTOPT]=24)
F="FG_F16=rtz FG_STORE16=rtz FG_BILIN_BITS=8 FG_SPLATV=wave FG_POINT_BITS=8 FG_HIST=self FG_ZDIMS=1508x848"
while read -r name rest; do
  m=0; for s in $rest; do m=$((m | (1 << ${BIT[$s]}))); done
  od=$B/runs/$name/$cap; mkdir -p $od
  [ -f $od/out_1.raw ] && continue
  python3 -I /home/claude/bloque3/scripts/b3_plan.py /home/claude/data/$cap $od/plan.txt
  echo "env $F FG_OFF=$m /tmp/replay_d5 $od/plan.txt $od > /dev/null 2>&1"
done < $B/configs5.txt | xargs -P 2 -I{} bash -c "{}"
