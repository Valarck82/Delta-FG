#!/usr/bin/env python3
# Alternative to cache_source.py: no allocation or descriptor changes. Existing scratch selA stores exact integer horizontal count and chosen neighbor.
from pathlib import Path
import sys
for fn in sys.argv[1:]:
 p=Path(fn);s=p.read_text();
 def sub(a,b):
  global s
  assert s.count(a)==1,(p.name,a,s.count(a));s=s.replace(a,b)
 sub('void source(int2 r, uint2 R, out float2 v, out uint key, out float best, out float2 sC) {','void sourceRaw(int2 r, uint2 R, out float2 v, out uint key, out float best, out float2 sC, out int2 chosen) {')
 sub('''    v = motionAt(bestN);
    key = asuint(saturate(best) + 1.0) & ~1u;
    sC = (float2(bestN) + .5) * toScreen;
}''','''    chosen = bestN;
    v = motionAt(bestN);
    key = asuint(saturate(best) + 1.0) & ~1u;
    sC = (float2(bestN) + .5) * toScreen;
}
void source(int2 r, uint2 R, out float2 v, out uint key, out float best, out float2 sC) {
    // Only first generated phase (and ordinary 2x) until provider certifies group depth metadata.
    uint ph = (options >> 8) & 7u;
    if (!FON2(14u) || ph > 1u) { int2 chosen; sourceRaw(r, R, v, key, best, sC, chosen); return; }
    uint code = selA[uint2(r)] >> 6;
    int2 bestN = code < 9u ? r + int2(int(code % 3u) - 1, int(code / 3u) - 1) : r;
    float2 toScreen = float2(size) / float2(R);
    sC = (float2(bestN) + .5) * toScreen;
    best = code < 9u ? closeness(currDepth, sC) : -1.0;
    v = motionAt(bestN);
    key = asuint(saturate(best) + 1.0) & ~1u;
}''')
 sub('''    source(int2(id.xy), R, v, key, best, sC);
    float cPp = closeness(prevDepth, sC + v);
    selB[id.xy] = asuint(selRaw(sC, v, best, cPp));''','''    int2 chosen;
    sourceRaw(int2(id.xy), R, v, key, best, sC, chosen);
    float cPp = closeness(prevDepth, sC + v);
    int2 delta = chosen - int2(id.xy);
    uint code = best > -1.0 ? uint((delta.y + 1) * 3 + delta.x + 1) : 9u;
    selB[id.xy] = uint(selRaw(sC, v, best, cPp)) | (code << 1);''')
 sub('selTile[k] = asfloat(selB[uint2(clamp(x0 + int(k), 0, int(R.x) - 1), y)]);','selTile[k] = float(selB[uint2(clamp(x0 + int(k), 0, int(R.x) - 1), y)] & 1u);')
 sub('selA[id.xy] = asuint(acc / (2 * SELW + 1));','selA[id.xy] = uint(acc) | ((selB[id.xy] >> 1) << 6);')
 sub('selTile[k] = asfloat(selA[uint2(x, clamp(y0 + int(k), 0, int(R.y) - 1))]);','selTile[k] = float(selA[uint2(x, clamp(y0 + int(k), 0, int(R.y) - 1))] & 63u) / (2 * SELW + 1);')
 p.write_text(s)
