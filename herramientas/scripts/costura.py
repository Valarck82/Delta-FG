"""costura.py run id... : continuidad del punto de P en las fronteras con C directo (misma superficie).
Para un pixel de clase 2 (P directo), 3 (relleno) o 5 (OCUPA) junto a uno de clase 1 (a 1-2 px, misma profundidad en t),
error = |(p - x) - (p' - x')|: lo que no encaja el desplazamiento hacia P a los dos lados de la frontera."""
import sys, numpy as np
run=sys.argv[1]
OFF=[(0,1),(0,-1),(1,0),(-1,0),(0,2),(0,-2),(2,0),(-2,0)]
for cid in sys.argv[2:]:
    d=f'/home/claude/runs/{run}/{cid}'
    px=np.fromfile(f'{d}/ins0_1.raw','<u4').view('<f4').reshape(1440,2560); py=np.fromfile(f'{d}/ins1_1.raw','<u4').view('<f4').reshape(1440,2560)
    don=np.fromfile(f'{d}/don_1.raw','<u4').reshape(1440,2560); k=don&7; valid=(don&32)!=0
    D=(don>>16).astype(np.uint16).view(np.float16).astype(np.float32)
    Y,X=np.mgrid[0:1440,0:2560].astype(np.float32)+.5
    ox,oy=px-X,py-Y
    one=(k==1)&valid
    out=[]
    for kc,name in ((2,'P directo'),(3,'relleno'),(5,'OCUPA')):
        me=(k==kc)&valid
        best=np.full((1440,2560),np.inf,np.float32)
        for dy,dx in OFF:
            sh=lambda a: np.roll(np.roll(a,dy,0),dx,1)
            ok=me&sh(one)&(np.abs(D-sh(D))<=.1*np.maximum(D,sh(D)))
            e=np.hypot(ox-sh(ox),oy-sh(oy))
            best=np.where(ok,np.minimum(best,e),best)
        v=best[np.isfinite(best)]
        out.append(f'{name}: n {v.size:6d} med {np.median(v) if v.size else 0:5.2f} p90 {np.percentile(v,90) if v.size else 0:6.2f} >2px {100*np.mean(v>2) if v.size else 0:5.1f}%')
    print(f'{cid:>6s} {run:5s} | '+' | '.join(out))
