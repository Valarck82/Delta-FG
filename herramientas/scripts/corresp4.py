"""corresp4.py id... : misma superficie por PROFUNDIDAD IGUAL (|dlog z| < .1) frente a CONTINUIDAD DE PLANO (la
profundidad del donante coincide con la que predice el gradiente local de log z en la celda, |error| < .1).
Donantes: los 64 mas cercanos en 2D. Escala + giro: mediana de los 16 mas cercanos que pasan. Sin ninguno: abstencion."""
import sys, numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import distance_transform_edt, binary_closing, uniform_filter
exec(open('/home/claude/scripts27/corresp2.py').read().split('for cid in sys.argv[1:]:')[0].split('"""',2)[2])
BINS=[(0,16),(16,48),(48,96),(96,192),(192,1e8)]
acc={}; real={}
for cid in sys.argv[1:]:
    mP,mC,zP,zC,kr=load(cid); h,w,_=mP.shape; zP=zP[:h,:w]; zC=zC[:h,:w]
    d,zy=truth(mP,mC,zP,zC)
    known=~np.isnan(d[:,0]); valid=zP.ravel()>0
    kc2=binary_closing(known.reshape(h,w),structure=np.ones((5,5),bool),iterations=2).ravel()
    unk=valid&~kc2; dist=distance_transform_edt(~unk.reshape(h,w)).ravel()
    m=mP.reshape(-1,2); mov=np.linalg.norm(m,axis=1)>=8
    L=np.log(np.maximum(zP,1e-12)).astype(np.float32)
    gy,gx=np.gradient(uniform_filter(L,5)); gx=gx.ravel(); gy=gy.ravel(); zz=L.ravel()
    xs=np.tile(np.arange(w),h).astype(np.float32); ys=np.repeat(np.arange(h),w).astype(np.float32)
    zall=np.full(h*w,np.nan,np.complex64); zall[known&mov]=cplx(d[known&mov])/cplx(-m[known&mov])
    rng=np.random.default_rng(1)
    def donors(src,qry,k=64):
        t=cKDTree(np.stack([xs[src],ys[src]],1)); _,nn=t.query(np.stack([xs[qry],ys[qry]],1),k=k); return src[nn]
    def gates(D,q):
        dx=xs[D]-xs[q][:,None]; dy=ys[D]-ys[q][:,None]; d2=np.hypot(dx,dy)
        eq=np.abs(zz[D]-zz[q][:,None])<.1
        pl=np.abs(zz[D]-(zz[q][:,None]+gx[q][:,None]*dx+gy[q][:,None]*dy))<.1
        return d2,eq,pl
    # prueba de frontera (W = 192)
    train=np.flatnonzero(known&(dist>192)&mov); test=np.flatnonzero(known&(dist<=192)&(dist>0)&mov)
    if len(train)>300000: train=rng.choice(train,300000,replace=False)
    if len(test)>40000: test=rng.choice(test,40000,replace=False)
    D=donors(train,test); d2,eq,pl=gates(D,test)
    mt=cplx(m[test]); dtc=cplx(d[test])
    for name,g in (('prof-igual',eq),('plano',pl)):
        ds=np.where(g,d2,np.inf); o=np.argsort(ds,1)[:,:16]; zs=zall[np.take_along_axis(D,o,1)]; ks=np.take_along_axis(g,o,1)
        has=ks.any(1); dn=np.where(has,ds.min(1),1e9)
        with np.errstate(all='ignore'):
            zp=np.exp(np.nanmedian(np.where(ks,np.log(np.abs(zs)),np.nan),1)+1j*np.nanmedian(np.where(ks,np.angle(zs),np.nan),1))
        e=np.abs(-zp*mt-dtc)
        for bi,(lo,hi) in enumerate(BINS):
            sel=(dn>=lo)&(dn<hi); acc.setdefault((name,bi),[]).append(e[sel&has])
        acc.setdefault((name,'abst'),[]).append((~has).mean())
    # celdas reales de una sola imagen
    uu=np.flatnonzero(unk&mov); kk=np.flatnonzero(known&mov)
    if len(uu)>40000: uu=rng.choice(uu,40000,replace=False)
    if len(kk)>300000: kk=rng.choice(kk,300000,replace=False)
    D=donors(kk,uu); d2,eq,pl=gates(D,uu)
    for name,g in (('prof-igual',eq),('plano',pl)):
        real.setdefault(name,[]).append(np.where(g,d2,np.inf).min(1))
    print(cid,'listo',file=sys.stderr)
for name in ('prof-igual','plano'):
    print(f'== misma superficie por {name}: abstencion en la prueba {100*np.mean(acc[(name,"abst")]):.1f}% (media de capturas)')
    for bi,(lo,hi) in enumerate(BINS):
        e=np.concatenate(acc[(name,bi)]); hs=f'{lo:.0f}-{hi:.0f}' if hi<1e7 else f'>{lo:.0f}'
        if len(e): print(f'   {hs:>8s} n {len(e):7d}  error {np.median(e):5.1f} / {np.percentile(e,90):5.1f} px')
    du=np.concatenate(real[name])
    print('   celdas REALES de una sola imagen, distancia a un donante de su superficie:',' '.join(f'{lo:.0f}-{hi:.0f}: {100*np.mean((du>=lo)&(du<hi)):.1f}%' for lo,hi in BINS[:4]),f'>192: {100*np.mean((du>=192)&np.isfinite(du)):.1f}%  sin donante en los 64 mas cercanos: {100*np.mean(~np.isfinite(du)):.1f}%')
