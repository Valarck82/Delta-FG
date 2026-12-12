"""instp.py in.hlsl out.hlsl : registra por pixel el punto de P que usa la geometria (p de geoResolve): ins0 = x, ins1 = y"""
import sys
from pathlib import Path
s = Path(sys.argv[1]).read_text()
def sub(a, b):
    global s
    assert s.count(a) == 1, a[:70]
    s = s.replace(a, b)
sub('RWTexture2D<uint>  rec[4]', 'RWTexture2D<uint>  ins[2]   : register(u121, space1);   // INSTRUMENTACION\nRWTexture2D<uint>  rec[4]')
sub('    geoResolve(x, t, useHUD, gC, gP, og, okC, okP, D, key, c, p, exitHole, exitOk, donor, occO);\n',
    '    geoResolve(x, t, useHUD, gC, gP, og, okC, okP, D, key, c, p, exitHole, exitOk, donor, occO);\n    ins[0][id.xy] = asuint(p.x); ins[1][id.xy] = asuint(p.y);   // INSTRUMENTACION\n')
Path(sys.argv[2]).write_text(s); print('ok')
