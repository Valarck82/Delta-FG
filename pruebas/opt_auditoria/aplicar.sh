#!/usr/bin/env bash
# Lote de rendimiento de las auditorias de ChatGPT (ampliacion FG22 + FG23 P1-P4) sobre un arbol FG23 (copia).
# Uso: aplicar.sh <raiz_del_arbol>   (con src/ y pruebas/replay_cpu/)
# Verificado en CPU: 8 rafagas + 32254 identicas a FG23; LPP.on (3 rafagas) identico; BIDIR.off = FG20 (8 rafagas).
# SOURCECACHE: el script original usaba FON2(14u), que en FG23 es OCUPA. Se usa el bit 11 de options (libre: fase en 8-10,
# cuenta en 12-14). El proveedor no lo pone todavia: la cache siempre activa en la fase 1.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); r=$(realpath "$1")
python3 -I "$here/cache_source_packed.py" "$r/src/deltanova.hlsl" "$r/src/debug_provenance.hlsl"
sed -i 's/if (!FON2(14u) || ph > 1u)/if ((options \& 0x800u) != 0 || ph > 1u)/' "$r/src/deltanova.hlsl" "$r/src/debug_provenance.hlsl"
[ "$(grep -c 'options & 0x800u' "$r/src/deltanova.hlsl")" = 1 ]
python3 -I "$here/optimizar_local.py" "$r/src/deltanova.hlsl" "$r/src/debug_provenance.hlsl"
python3 -I "$here/history_only.py" "$r"
python3 -I "$here/optimizar_fg23_p1p4.py" "$r/src/deltanova.hlsl" "$r/src/debug_provenance.hlsl"
echo "lote de rendimiento aplicado en $r"
