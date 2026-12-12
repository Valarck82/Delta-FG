#!/usr/bin/env python3
# Solo deltanova.hlsl NORMAL. No cambiar el shader de depuracion ni su vista de diagnostico.
import sys
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
for a,b in [('    lppC[id.xy] = float4(0, 0, 0, -1);','    if (FON(11u) && transfer != 0) lppC[id.xy] = float4(0, 0, 0, -1);'),('    lppD[id.xy] = 0u;','    if (FON(11u) && transfer != 0) lppD[id.xy] = 0u;'),('void shMin(uint3 id : SV_DispatchThreadID) {\n    if (any(id.xy >= size)) return;','void shMin(uint3 id : SV_DispatchThreadID) {\n    if (!FON(11u) || transfer == 0 || any(id.xy >= size)) return;')]:
 assert s.count(a)==1, a;s=s.replace(a,b)
p.write_text(s)
