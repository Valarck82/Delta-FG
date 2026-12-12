"""corresp3.py id... : banco 2 del modelo de correspondencia P->C (pedido de ChatGPT del 11 dic, 01:58).
Una sola prueba por captura: se ocultan las celdas con verdad a <= 192 px de la zona de una sola imagen; se predicen
con las de mas lejos; el error se da por distancia al donante observado mas cercano (espacio + profundidad, S = 320:
10 % de profundidad = 32 px). Cada estimador puede ABSTENERSE (sin apoyo): se cuenta aparte, no se rellena con 1.
  ang      ideal: mediana de los 16 donantes mas cercanos (escala + giro)
  pp       tirar/empujar con peso de profundidad (se abstiene donde no llega)
  jfa1     el donante mas cercano (lo que da un salto de inundacion, JFA)
  jfa9     JFA + reunion: los donantes mas cercanos de 25 sitios a +-r, +-r/2 (r = distancia a su donante), misma
           superficie (|dlog z| < .1), mediana; se abstiene si no hay ninguno
Error de posicion |d_pred - d| (px de render, t = 1). Desacuerdo de profundidad en el destino (no es visibilidad real)."""
import sys, numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import distance_transform_edt, binary_closing
exec(open('/home/claude/scripts27/corresp2.py').read().split('for cid in sys.argv[1:]:')[0].split('"""',2)[2])
BINS=[(0,16),(16,48),(48,96),(96,192),(192,1e8),(1e8,1e10)]
tot={}
for cid in sys.argv[1:]:
    mP,mC,zP,zC,kr=load(cid); h,w,_=mP.shape; zP=zP[:h,:w]; zC=zC[:h,:w]
    d,zy=truth(mP,mC,zP,zC)
    known=~np.isnan(d[:,0]); valid=zP.ravel()>0
    kc2=binary_closing(known.reshape(h,w),structure=np.ones((5,5),bool),iterations=2).ravel()
    unk=valid&~kc2
    dist=distance_transform_edt(~unk.reshape(h,w)).ravel()
    m=mP.reshape(-1,2); lm=np.linalg.norm(m,axis=1); mov=lm>=8
    zz=np.log(np.maximum(zP.ravel(),1e-12)).astype(np.float32); S=320.0
    xs=np.tile(np.arange(w),h).astype(np.float32); ys=np.repeat(np.arange(h),w).astype(np.float32)
    zall=np.full(h*w,np.nan,np.complex64); zall[known&mov]=cplx(d[known&mov])/cplx(-m[known&mov])
    train=known&(dist>192)&mov; test=known&(dist<=192)&(dist>0)&mov
    tr=np.flatnonzero(train)
    if len(tr)>500000: tr=np.random.default_rng(1).choice(tr,500000,replace=False)
    te=np.flatnonzero(test)
    if len(te)>80000: te=np.random.default_rng(2).choice(te,80000,replace=False)
    F=lambda i: np.stack([xs[i],ys[i],S*zz[i]],1)
    tree=cKDTree(F(tr))
    dd,nn=tree.query(F(te),k=64)
    same=np.abs(zz[tr[nn]]-zz[te][:,None])<.1                       # misma superficie (ZSEP)
    d2=np.hypot(xs[tr[nn]]-xs[te][:,None],ys[tr[nn]]-ys[te][:,None])
    d2s=np.where(same,d2,np.inf); dnear=d2s.min(1)                   # distancia 2D al donante de su superficie
    hasS=np.isfinite(dnear); dnear=np.where(hasS,dnear,1e9)
    order=np.argsort(d2s,1)[:,:16]; zs=zall[tr[np.take_along_axis(nn,order,1)]]; ks=np.take_along_axis(same,order,1)
    with np.errstate(all='ignore'):
        lm_=np.nanmedian(np.where(ks,np.log(np.abs(zs)),np.nan),1); la_=np.nanmedian(np.where(ks,np.angle(zs),np.nan),1)
    zn=zall[tr[nn[:,:16]]]
    est={}
    est['ang']=(np.exp(np.median(np.log(np.abs(zn)),1)+1j*np.median(np.angle(zn),1)),np.ones(len(te),bool))
    est['ang-sup']=(np.where(hasS,np.exp(lm_+1j*la_),1),hasS)
    est['jfa1']=(zn[:,0],np.ones(len(te),bool))
    # mapa del donante mas cercano para todas las celdas validas (lo que calcula JFA)
    allv=np.flatnonzero(valid)
    _,seed=tree.query(F(allv),k=1); seedmap=np.full(h*w,-1,np.int64); seedmap[allv]=tr[seed]
    sd=np.full(h*w,0,np.float32); sd[allv]=np.hypot(xs[allv]-xs[seedmap[allv]],ys[allv]-ys[seedmap[allv]])
    r=np.maximum(4,sd[te]); cand=[]
    for fy in (-1,-.5,0,.5,1):
        for fx in (-1,-.5,0,.5,1):
            xi=np.clip(np.rint(xs[te]+fx*r).astype(int),0,w-1); yi=np.clip(np.rint(ys[te]+fy*r).astype(int),0,h-1)
            s_=seedmap[yi*w+xi]; okk=(s_>=0)
            s_=np.where(okk,s_,0); okk&=np.abs(zz[s_]-zz[te])<.1
            cand.append(np.where(okk,zall[s_],np.nan+1j*np.nan))
    cand=np.stack(cand,1); hasc=~np.isnan(cand.real).all(1)
    with np.errstate(all='ignore'):
        lmag=np.nanmedian(np.log(np.abs(cand)),1); lang=np.nanmedian(np.angle(cand),1)
    est['jfa9']=(np.where(hasc,np.exp(lmag+1j*lang),1),hasc)
    # tirar/empujar con mascara de validez
    Kg=np.zeros(h*w,bool); Kg[tr]=True
    Vg=np.zeros(h*w,np.complex64); Vg[tr]=np.log(np.abs(zall[tr]))
    U=np.zeros(h*w,np.complex64); U[tr]=zall[tr]/np.abs(zall[tr])
    Zg=zz.reshape(h,w); Zlev=[Zg]
    while min(Zlev[-1].shape)>2:
        a=Zlev[-1]; hh,ww=a.shape; hh2,ww2=(hh+1)//2,(ww+1)//2
        Zlev.append(np.pad(a,((0,hh2*2-hh),(0,ww2*2-ww)),mode='edge').reshape(hh2,2,ww2,2).mean((1,3)))
    Vm,okv=pushpull(Kg.reshape(h,w),Vg.reshape(h,w),Zg); Ua,oku=pushpull(Kg.reshape(h,w),U.reshape(h,w),Zg)
    sup=(okv&oku).ravel()[te]
    est['pp']=(np.where(sup,np.exp(Vm.real.ravel()[te])*np.exp(1j*np.angle(Ua.ravel()[te])),1),sup)
    mt=cplx(m[te]); dtc=cplx(d[te]); p=np.stack([xs[te],ys[te]],1)
    est_rows=[]
    for k,(zp,sp) in est.items():
        v=-zp*mt; e=np.abs(v-dtc)
        yp=p+vec(v); yi=np.clip(np.rint(yp[:,1]).astype(int),0,h-1); xi=np.clip(np.rint(yp[:,0]).astype(int),0,w-1)
        inside=(yp[:,0]>=0)&(yp[:,0]<w)&(yp[:,1]>=0)&(yp[:,1]<h)
        bad=~(inside&(np.abs(np.log(np.maximum(zC[yi,xi],1e-12)/np.maximum(zy[te],1e-12)))<.1))
        for bi,(lo,hi) in enumerate(BINS):
            sel=(dnear>=lo)&(dnear<hi)
            tot.setdefault((k,bi),[]).append((int(sel.sum()),int((sel&~sp).sum()),e[sel&sp],bad[sel&sp]))
    uu=np.flatnonzero(unk&mov)
    if len(uu)>80000: uu=np.random.default_rng(3).choice(uu,80000,replace=False)
    kk=np.flatnonzero(known&mov)
    if len(kk)>500000: kk=np.random.default_rng(4).choice(kk,500000,replace=False)
    t2=cKDTree(F(kk)); ddu,nnu=t2.query(F(uu),k=64)
    su=np.abs(zz[kk[nnu]]-zz[uu][:,None])<.1
    du=np.where(su,np.hypot(xs[kk[nnu]]-xs[uu][:,None],ys[kk[nnu]]-ys[uu][:,None]),np.inf).min(1)
    tot.setdefault('reales',[]).append(du)
    print(cid,'listo',len(te),file=sys.stderr)
print('Por distancia 2D al donante observado de la MISMA superficie (|dlog z| < .1, entre los 64 mas cercanos; "sin sup." = ninguno), 14 capturas juntas. n | abstenciones | error mediana / p90 px | desacuerdo de profundidad %')
for k in ['ang','ang-sup','pp','jfa1','jfa9']:
    for bi,(lo,hi) in enumerate(BINS):
        L=tot[(k,bi)]; n=sum(x[0] for x in L); a=sum(x[1] for x in L)
        e=np.concatenate([x[2] for x in L]); b=np.concatenate([x[3] for x in L])
        hs=f'{lo:.0f}-{hi:.0f}' if hi<1e8 else (f'>{lo:.0f}' if lo<1e8 else 'sin sup.')
        if len(e)==0: print(f'  {k:5s} {hs:>8s} n {n:7d} abst {a:6d}'); continue
        print(f'  {k:5s} {hs:>8s} n {n:7d} abst {100*a/max(n,1):5.1f}%  error {np.median(e):6.1f} / {np.percentile(e,90):6.1f}  prof {100*b.mean():5.1f}%')
du=np.concatenate(tot['reales'])
print('Celdas REALES de una sola imagen (con movimiento): distancia 2D a la verdad de su misma superficie:',
      ' '.join(f'{lo:.0f}-{hi:.0f}: {100*np.mean((du>=lo)&(du<hi)):.1f}%' for lo,hi in BINS[:4]), f'>192: {100*np.mean((du>=192)&np.isfinite(du)):.1f}%', f'sin superficie: {100*np.mean(~np.isfinite(du)):.1f}%')
