#!/usr/bin/env python3
from pathlib import Path
import sys
for fn in sys.argv[1:]:
 p=Path(fn);s=p.read_text(); debug='debug_provenance' in p.name
 def sub(a,b,n=1):
  global s
  assert s.count(a)==n,(p.name,a[:90],s.count(a));s=s.replace(a,b)
 # Existing OPT A1 already avoids producing FRANJA metadata, but clear still present.
 sub('if (transfer != 0) col[1][id.xy] = 0u;', 'if (transfer != 0 && FON(17u)) col[1][id.xy] = 0u;')
 # SXD legacy producer impossible with both SXDLUZ and SST on; both conditions required.
 sub('if (transfer != 0) { col[3][id.xy] = 0u; col[5][id.xy] = 0u; }','if (transfer != 0 && FON(19u) && FON(1u) && !(FON(29u) && FON(23u))) { col[3][id.xy] = 0u; col[5][id.xy] = 0u; }')
 sub('if (transfer == 0 || !FON(19u) || !FON(1u)) return 0;', 'if (transfer == 0 || !FON(19u) || !FON(1u) || (FON(29u) && FON(23u))) return 0;')
 # SSTA can only influence useS or the rescue branch. Debug uses att? inspect separately; this is normal only.
 if not debug:
  sub('if (FON(3u)) {   // SSTA_ON', 'if (FON(3u) && (useS || (okC && okP && vC && vP))) {   // SSTA_ON')
 # Exact positive support: stop on first occluder (not nearest / accumulated)
 sub('for (int oi = 0; oi < 8; oi++) {','for (int oi = 0; oi < 8 && !occNear; oi++) {')
 sub('for (int oj = 1; oj <= 2; oj++) {','for (int oj = 1; oj <= 2 && !occNear; oj++) {')
 # Loop bounds depend on value, remove unroll for early termination
 sub('[unroll] for (int oi = 0; oi < 8 && !occNear;', '[loop] for (int oi = 0; oi < 8 && !occNear;')
 sub('[unroll] for (int oj = 1; oj <= 2 && !occNear;', '[loop] for (int oj = 1; oj <= 2 && !occNear;')
 # No evidence if known visibility false; f must still be output, and no arithmetic reordering for valid cases.
 if not debug:
  sub('    float3 lCs = lg3(lpAtC(sc)), lPs = lg3(lpAtP(sp));\n', '')
  sub('    float3 lPg = lg3(lpAtP(gp));', '    if (transfer != 0 && !(visP && inC && inP)) { un = 0; at = 0; return; }\n    float3 lCs = lg3(lpAtC(sc)), lPs = lg3(lpAtP(sp));\n    float3 lPg = lg3(lpAtP(gp));')
 # This optimization is exact for finite nonnegative low-pass colors (log domain). signed zero not observable in weights; use FP32 intermediates unchanged.
 p.write_text(s)
