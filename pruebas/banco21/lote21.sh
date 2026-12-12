#!/usr/bin/env bash
# lote21.sh <binario> <nombre> <mascara1> <mascara2> ids...  (2 en paralelo)
bin=$1; n=$2; m=$3; m2=$4; shift 4
printf '%s\n' "$@" | xargs -P2 -I{} bash /home/claude/scripts/corre21.sh "$bin" {} "$n" "$m" "$m2"
