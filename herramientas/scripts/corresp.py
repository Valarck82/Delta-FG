"""corresp.py W id... : prototipo del modelo unico de correspondencia P->C (rejilla del render).
Verdad: para cada pixel y de C, su punto en P es p = y + mC; la celda p recibe d = -mC (desplazamiento P->C), con
z-buffer (lo mas cercano) y misma superficie (|log zP/zC| < .3). Celdas de P sin verdad = zonas de una sola imagen.
Prueba de frontera: las celdas con verdad a <= W px de la zona sin verdad se predicen solo con las que estan a > W.
Modelos: recta (kr del pipeline), relleno (razon 1), global (mediana), local escalar (lambda de 16 vecinos en
espacio+profundidad), local complejo (escala + giro: corrige la componente perpendicular)."""
import sys, numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import distance_transform_edt
W=float(sys.argv[1])
def load(cid):
    D=f'/home/claude/data/{cid}/'; sl={}
    for l in open(D+'manifest.txt'):
        if l.startswith('slot'):
            kv=dict(x.split('=',1) for x in l.split()[2:]); sl[(kv['kind'],kv['pair'])]=kv
    def rd(kind,pair,dt,ch):
        kv=sl[(kind,pair)]; w,h=map(int,kv['size'].split('x')); a=np.fromfile(D+kv['file'],dt)
        return a.reshape(h,w,ch).astype(np.float32) if ch>1 else a.reshape(h,w).astype(np.float32)
    c=[l for l in open(D+'manifest.txt') if l.startswith('constants')][0].split(); opt=int(c[-1],16)
    kc=(opt&255) if (opt&0x8000) and (opt&255) else int(open(f'/home/claude/runs/tr27b/{cid}/kcode.txt').read())
    return rd('movimiento','0','<f2',2),rd('movimiento','1','<f2',2),rd('profundidad','0','<f4',1),rd('profundidad','1','<f4',1),kc/64
def err(pred,true): return np.linalg.norm(pred-true,axis=1)
for cid in sys.argv[2:]:
    mP,mC,zP,zC,kr=load(cid); h,w,_=mP.shape
    zP=zP[:h,:w]; zC=zC[:h,:w]
    ys,xs=np.mgrid[0:h,0:w]; ys=ys.ravel(); xs=xs.ravel()
    c=mC.reshape(-1,2); px=np.rint(xs+c[:,0]).astype(int); py=np.rint(ys+c[:,1]).astype(int)
    ok=(px>=0)&(px<w)&(py>=0)&(py<h)&(zC.ravel()>0)
    ys,xs,c,px,py=ys[ok],xs[ok],c[ok],px[ok],py[ok]
    za=zC[ys,xs]; zb=zP[py,px]; same=np.abs(np.log(np.maximum(za,1e-12)/np.maximum(zb,1e-12)))<.3
    ys,xs,c,px,py,za=ys[same],xs[same],c[same],px[same],py[same],za[same]
    order=np.argsort(za)            # z-buffer: el mas cercano (mayor cercania) escribe el ultimo
    idx=py[order]*w+px[order]
    dtrue=np.full((h*w,2),np.nan,np.float32); dtrue[idx]=-c[order]
    known=~np.isnan(dtrue[:,0]); valid=(zP.ravel()>0)
    from scipy.ndimage import binary_closing
    kc2=binary_closing(known.reshape(h,w),structure=np.ones((5,5),bool),iterations=2).ravel()
    unk=valid&~kc2           # zona de una sola imagen (sin los huecos de muestreo del splat)
    dist=distance_transform_edt(~unk.reshape(h,w)).ravel()   # distancia (px de render) a la zona sin verdad
    m=mP.reshape(-1,2); lm=np.linalg.norm(m,axis=1)
    mov=lm>=8
    train=known&(dist>W)&mov; test=known&(dist<=W)&(dist>0)&mov
    if test.sum()<100 or train.sum()<100: print(cid,'pocas celdas',int(test.sum()),int(train.sum())); continue
    # razon compleja z = d / (-m)  (escala y giro)
    def cdiv(a,b): A=a[:,0]+1j*a[:,1]; B=b[:,0]+1j*b[:,1]; return A/B
    ztr=cdiv(dtrue[train],-m[train])
    lg=np.median(np.log(np.abs(ztr)))
    zz=np.log(np.maximum(zP.ravel(),1e-12))
    S=320.0   # 10 % de profundidad = 32 px
    feat=lambda sel: np.stack([xs_all[sel],ys_all[sel],S*zz[sel]],1)
    xs_all=np.tile(np.arange(w),h).astype(np.float32); ys_all=np.repeat(np.arange(h),w).astype(np.float32)
    tr_idx=np.flatnonzero(train)
    if len(tr_idx)>400000: tr_idx=np.random.default_rng(1).choice(tr_idx,400000,replace=False)
    tree=cKDTree(feat(tr_idx)); te_idx=np.flatnonzero(test)
    if len(te_idx)>60000: te_idx=np.random.default_rng(2).choice(te_idx,60000,replace=False)
    _,nn=tree.query(feat(te_idx),k=16)
    zn=cdiv(dtrue[tr_idx[nn].ravel()],-m[tr_idx[nn].ravel()]).reshape(nn.shape)
    lam_loc=np.exp(np.median(np.log(np.abs(zn)),1))
    ang_loc=np.median(np.angle(zn),1)
    mt=m[te_idx]; dt=dtrue[te_idx]
    rot=lambda v,a: np.stack([v[:,0]*np.cos(a)-v[:,1]*np.sin(a),v[:,0]*np.sin(a)+v[:,1]*np.cos(a)],1)
    preds={'recta(kr)':-kr*mt,'relleno(1)':-mt,'global':-np.exp(lg)*mt,'local esc':-lam_loc[:,None]*mt,'local esc+giro':rot(-lam_loc[:,None]*mt,ang_loc)}
    ref=np.linalg.norm(dt,axis=1)
    s=' | '.join(f'{k} {np.median(err(v,dt)):5.1f}/{np.percentile(err(v,dt),90):5.1f}' for k,v in preds.items())
    print(f'{cid:>6s} W={W:.0f} test {len(te_idx):6d} |d| med {np.median(ref):5.1f}px | error px mediana/p90: {s}')
