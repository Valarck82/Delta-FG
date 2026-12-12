"""cmp.py gpu <id> <run_dir>  : replay out_1 vs GPU slot 08 (exacto, <=2 codigos)
   cmp.py ab <dirA> <dirB>    : dos replays: bit a bit y % de pixeles distintos (por imagen)"""
import sys, os, numpy as np
def codes(p):
    v = np.fromfile(p, '<u4'); return np.stack([v & 1023, (v >> 10) & 1023, (v >> 20) & 1023], -1).astype(np.int32)
if sys.argv[1] == 'gpu':
    cid, rd = sys.argv[2], sys.argv[3]
    g = codes(f'/home/claude/data/{cid}/DeltaLS_rafaga_{cid}_08.raw'); c = codes(os.path.join(rd, 'out_1.raw'))
    d = np.abs(g - c).max(-1)
    print(f'{cid}: exacto {100*(d==0).mean():.2f} %  <=2 codigos {100*(d<=2).mean():.2f} %  >16 codigos {100*(d>16).mean():.3f} %')
else:
    a, b = sys.argv[2], sys.argv[3]
    for f in sorted(os.listdir(a)):
        if not f.startswith('out_'): continue
        ra, rb = open(os.path.join(a, f), 'rb').read(), open(os.path.join(b, f), 'rb').read()
        if ra == rb: print(f'{f}: IDENTICO bit a bit'); continue
        d = np.abs(codes(os.path.join(a, f)) - codes(os.path.join(b, f))).max(-1)
        print(f'{f}: distinto {100*(d>0).mean():.3f} %  >16 codigos {100*(d>16).mean():.3f} %')
