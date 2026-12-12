#!/usr/bin/env bash
# verif.sh <replay> <nombre> <ref_on> <ref_off> [mascara1_on] [mascara2_on] : 8 rafagas, BIDIR on (y mascaras) y BIDIR.off
cd /home/claude
B="23357 23908 24221 23966 23994 6003 15591 24229"
m1=${5:-0}; m2=${6:-0}
FG_EXTRA="FG_DUMP_DON=1" scripts/lote21.sh $1 $2 $m1 $m2 $B
scripts/lote21.sh $1 ${2}_off 0 1 $B
for i in $B; do echo "$i ON vs $3: $(python3 -I scripts/cmp.py ab runs/$3/$i runs/$2/$i) | OFF vs $4: $(python3 -I scripts/cmp.py ab runs/$4/$i runs/${2}_off/$i)"; done
