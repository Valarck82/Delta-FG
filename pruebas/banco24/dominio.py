"""dominio.py cid x0 y0 x1 y1: razon sombra/luz por material (asfalto, pintura) en varios dominios"""
import sys, numpy as np
from scipy.ndimage import binary_erosion, uniform_filter
cid=sys.argv[1]; x0,y0,x1,y1=map(int,sys.argv[2:6]); frame=sys.argv[6] if len(sys.argv)>6 else '1'
D=f'/home/claude/data/{cid}/'; files={}
for l in open(D+'manifest.txt'):
    if l.startswith('slot'):
        kv=dict(x.split('=',1) for x in l.split()[2:]); files[(kv['kind'],kv['pair'])]=kv['file']
v=np.fromfile(D+files[('real',frame)],'<u4').reshape(1440,2560); E=np.stack([v&1023,(v>>10)&1023,(v>>20)&1023],-1)/1023.
E=E[y0:y1,x0:x1]
# PQ (ST 2084) -> lineal relativo; sRGB -> lineal
def pq2lin(N):
    m1,m2,c1,c2,c3=2610/16384,2523/4096*128,3424/4096,2413/4096*32,2392/4096*32
    Np=np.power(np.clip(N,0,1),1/m2); return np.power(np.maximum(Np-c1,0)/(c2-c3*Np),1/m1)
def srgb2lin(c): return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
sm=uniform_filter(E,(5,5,1))   # material y luz con 5x5 (menos textura)
r,g,b=sm[...,0],sm[...,1],sm[...,2]
yellow=(r>1.25*b)&(g>1.1*b)&((r-b)>.06)
neutral=(np.abs(r-b)<.06)&(np.abs(g-b)<.06)|((b>=r)&(b-r<.12)&(np.abs(r-g)<.05))
lum=sm@np.array([.3,.59,.11])
res={}
for name,m in [('pintura',yellow),('asfalto',neutral&~yellow)]:
    m=binary_erosion(m,iterations=4)
    L=lum[m]; t=np.percentile(L,[10,90]); thr=(t[0]+t[1])/2
    sh=m&(lum<thr); li=m&(lum>=thr)
    sh=binary_erosion(sh,iterations=3); li=binary_erosion(li,iterations=3)
    res[name]=(np.median(E[sh],0),np.median(E[li],0),sh.sum(),li.sum())
print(f'{cid} region {x0},{y0}-{x1},{y1}')
for name,(s,l,ns,nl) in res.items(): print(f'  {name:8s} sombra {s.round(3)} (n={ns})  luz {l.round(3)} (n={nl})')
(sp,lp,_,_),(sa,la,_,_)=res['pintura'],res['asfalto']
for dom,f in [('codificado log',lambda c: np.log(c)),('codificado log(+0,03)',lambda c: np.log(c+.03)),('lineal sRGB',lambda c: np.log(srgb2lin(c))),('lineal PQ',lambda c: np.log(pq2lin(c))),('lineal gamma 2,2',lambda c: np.log(c**2.2))]:
    rp=f(sp)-f(lp); ra=f(sa)-f(la)
    print(f'  {dom:22s} pintura {rp.round(3)}  asfalto {ra.round(3)}  diferencia {np.abs(rp-ra).round(3)}  (media {np.abs(rp-ra).mean():.3f})')
