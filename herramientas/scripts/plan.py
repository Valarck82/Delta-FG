"""Escribe el plan de replay de una rafaga: tamanos, las 16 constantes de la captura y, por imagen real (pareja 0..4),
los .raw de imagen con HUD (currColor), sin HUD (currClean), movimiento y profundidad.
Uso: python3 -I b1_plan.py <id> <plan.txt> [primera_imagen]
(primera_imagen > 0: plan que empieza en esa imagen real, para el control de reset)"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import b1lib as L
cid, out = sys.argv[1], sys.argv[2]
start = int(sys.argv[3]) if len(sys.argv) > 3 else 0
end = int(sys.argv[4]) if len(sys.argv) > 4 else 99   # ultima imagen (incluida)
folder = cid if os.path.isdir(cid) else os.path.join(L.DATA, cid)
m = L.parse_manifest(os.path.join(folder, 'manifest.txt'))
by = {}
for s in m['slots']:
    by.setdefault(s['pair'], {})[s['kind']] = s
k = m['konst'][1]['_words'] if 1 in m['konst'] else m['konst'][0]['_words']
mv0 = by[0]['movimiento']
lines = [f"{k[0]} {k[1]} {mv0['crop'][2]} {mv0['crop'][3]}", ' '.join(f'{w:08x}' for w in k), str(len([q for q in by if start <= q <= end]))]
for q in sorted(by):
    if q < start or q > end: continue
    d = by[q]
    assert d["real"]["clean"] == 1
    lines.append(' '.join(os.path.realpath(os.path.join(folder, d[x]['file'])) for x in ('real_hud', 'real', 'movimiento', 'profundidad')))
open(out, 'w').write('\n'.join(lines) + '\n')
