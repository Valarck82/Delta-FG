#!/usr/bin/env python3
"""Cambios conservadores FG22; trabaja sobre copia, falla ante cambios de base."""
import sys
from pathlib import Path
for name in sys.argv[1:]:
 p=Path(name); s=p.read_text()
 def sub(a,b,n=1):
  global s
  assert s.count(a)==n,(name,a[:100],s.count(a),n)
  s=s.replace(a,b)
 # 1. conservar lectura RAW antes de cualquier correccion CPPID
 sub('out float best, out float2 sC) {\n    source(r, R, v, key, best, sC);','out float best, out float2 sC, out float rawP) {\n    source(r, R, v, key, best, sC);')
 sub('float cPp = closeness(prevDepth, sC + v);\n    // FG21 (CPPID)', 'rawP = closeness(prevDepth, sC + v);\n    float cPp = rawP;\n    // FG21 (CPPID)')
 sub('float best; float2 sC;\n    sourceT(int2(id.xy), R, v, key, tp, al, best, sC);','float best; float2 sC; float rawP;\n    sourceT(int2(id.xy), R, v, key, tp, al, best, sC, rawP);',2)
 sub('float cPw = closeness(prevDepth, sC + v);','float cPw = rawP;')
 # 2. max(x,0) no modifica uint64
 sub('[unroll] for (int j2 = 0; j2 < 4; j2++) {','if (mc != 0)\n        [unroll] for (int j2 = 0; j2 < 4; j2++) {')
 # 3. la lectura bilineal de movimiento no tiene consumidor si profundidad ya decide
 sub('bool other = length(xs + motionLinear(xs) - sq) > 2 + .25 * sk * kr * lm;   // lo que C muestra alli venia de otro sitio de P\n        if (zc > cCe * (1 + ZSEP) + 1e-6 || (other && zc >= cCe * (1 - ZSEP) - 1e-6)) { cls = 1u; sc = uint(round((sk - 1) * 16)); break; }',
 '''bool accepted = zc > cCe * (1 + ZSEP) + 1e-6;
        if (!accepted && zc >= cCe * (1 - ZSEP) - 1e-6)
            accepted = length(xs + motionLinear(xs) - sq) > 2 + .25 * sk * kr * lm;
        if (accepted) { cls = 1u; sc = uint(round((sk - 1) * 16)); break; }
        if (all(m == float2(0, 0))) break; // 4: todas las siguientes pruebas son identicas''')
 # 5. no visitar celdas fuera de pantalla; acotacion despues del fallback de caja
 sub('''    [loop] for (int oy = b0.y; oy <= b1.y; oy++)
        [loop] for (int ox = b0.x; ox <= b1.x; ox++)
            if (ox >= 0 && oy >= 0 && ox < int(R.x) && oy < int(R.y)) InterlockedMax(ownP[uint(oy) * R.x + uint(ox)], me);''', '''    b0 = max(b0, int2(0, 0)); b1 = min(b1, int2(R) - 1);
    [loop] for (int oy = b0.y; oy <= b1.y; oy++)
        [loop] for (int ox = b0.x; ox <= b1.x; ox++)
            InterlockedMax(ownP[uint(oy) * R.x + uint(ox)], me);''')
 p.write_text(s);print('5 cambios aplicados:',p)
