#!/usr/bin/env bash
# corre9.sh <bin> <nombre> [FG_EXTRA]: las 9 rafagas con la configuracion del juego (FG25), de dos en dos
bin=$1; n=$2; ex=${3:-}
ids="6003 15591 23357 23908 23966 23994 24221 24229 32254"
for id in $ids; do
  FG_EXTRA="FG_ON=0x2 FG_ON2=0x1 $ex" /home/claude/scripts/corre21.sh $bin $id $n 0x20800 0x1400 &
  while [ $(jobs -r | wc -l) -ge 2 ]; do sleep 1; done
done; wait; echo "$n listo"
