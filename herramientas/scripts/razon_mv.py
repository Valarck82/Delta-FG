"""razon_mv.py id... : razon real (desplazamiento P->C) / (movimiento P-1->P) medida solo con los vectores del juego:
para puntos de C en rejilla dispersa, p = y + mC (sitio en P) y mP = movimiento de P alli. r = <mC,mP>/|mP|^2 con
|mP| >= 8 px, residuo perpendicular < 25 % y misma superficie (profundidad +-30 %). Sin usar el pipeline."""
import sys, numpy as np
def load(cid):
    D=f'/home/claude/data/{cid}/'; sl={}
    for l in open(D+'manifest.txt'):
        if l.startswith('slot'):
            kv=dict(x.split('=',1) for x in l.split()[2:]); sl[(kv['kind'],kv['pair'])]=kv
    def mv(pair):
        kv=sl[('movimiento',pair)]; w,h=map(int,kv['size'].split('x'))
        return np.fromfile(D+kv['file'],'<f2').reshape(h,w,2).astype(np.float32)
    def dp(pair):
        kv=sl[('profundidad',pair)]; w,h=map(int,kv['size'].split('x'))
        return np.fromfile(D+kv['file'],'<f4').reshape(h,w)
    return mv('0'),mv('1'),dp('0'),dp('1')
for cid in sys.argv[1:]:
    mP,mC,zP,zC=load(cid); h,w,_=mC.shape
    ys,xs=np.mgrid[2:h-2:6,2:w-2:6]; ys=ys.ravel(); xs=xs.ravel()
    c=mC[ys,xs]; px=np.rint(xs+c[:,0]).astype(int); py=np.rint(ys+c[:,1]).astype(int)
    ok=(px>=0)&(px<w)&(py>=0)&(py<h)
    ys,xs,c,px,py=ys[ok],xs[ok],c[ok],px[ok],py[ok]
    p=mP[py,px]; n2=(p**2).sum(1)
    r=(c*p).sum(1)/np.maximum(n2,1e-9)
    perp=np.linalg.norm(c-r[:,None]*p,axis=1)
    za=zC[ys,xs]; zb=zP[py,px]
    good=(np.sqrt(n2)>=8)&(r>0)&(perp<.25*np.sqrt(n2)*np.maximum(r,1e-3))&(za>0)&(zb>0)&(np.abs(np.log(np.maximum(za,1e-9)/np.maximum(zb,1e-9)))<.262)
    if good.sum()<50: print(cid,'pocas muestras',int(good.sum())); continue
    lr=np.log(r[good])
    print(f'{cid:>6s} muestras {int(good.sum()):6d}  r mediana {np.exp(np.median(lr)):.2f}  [p10 {np.exp(np.percentile(lr,10)):.2f}, p90 {np.exp(np.percentile(lr,90)):.2f}]')
