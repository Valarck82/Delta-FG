"""corresp2.py id... : modelo unico de correspondencia P->C, prueba con celdas ocultadas (W = 8, 32, 96 px de render).
Verdad: cada pixel y de C da su punto p = y + mC en P y el desplazamiento d = -mC (z-buffer, misma superficie).
Modelos (z = d / -m, razon compleja: escala y giro):
  recta      d = -kr m (transporte actual sin calibrar)       relleno   d = -m (relleno actual: razon 1)
  global     d = -r m, r = mediana |z| de toda la imagen       global+giro  escala y giro medianos de toda la imagen
  esc        escala local (16 vecinos en espacio+profundidad)   ang      escala y giro locales
  vec        d local directo (mediana de d de los vecinos, sin usar m de la celda)
  pp-ang     escala y giro locales por tirar/empujar con peso de profundidad (lo que haria la GPU)
Error de posicion: |d_pred - d| en px de render a t = 1 (a t = .5, la mitad). Error de visibilidad: el punto previsto
cae en C sobre otra superficie (|log zC(y') / zC(y)| > .1): se tomaria por tapado o por otra cosa."""
import sys, numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import distance_transform_edt, binary_closing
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
def truth(mP,mC,zP,zC):
    h,w,_=mP.shape
    ys,xs=np.mgrid[0:h,0:w]; ys=ys.ravel(); xs=xs.ravel()
    c=mC.reshape(-1,2); px=np.rint(xs+c[:,0]).astype(int); py=np.rint(ys+c[:,1]).astype(int)
    ok=(px>=0)&(px<w)&(py>=0)&(py<h)&(zC.ravel()>0)
    ys,xs,c,px,py=ys[ok],xs[ok],c[ok],px[ok],py[ok]
    za=zC[ys,xs]; zb=zP[py,px]; same=np.abs(np.log(np.maximum(za,1e-12)/np.maximum(zb,1e-12)))<.3
    ys,xs,c,px,py,za=ys[same],xs[same],c[same],px[same],py[same],za[same]
    o=np.argsort(za); idx=py[o]*w+px[o]
    d=np.full((h*w,2),np.nan,np.float32); d[idx]=-c[o]
    zy=np.zeros(h*w,np.float32); zy[idx]=za[o]          # cercania real en C del punto
    return d,zy
def cplx(v): return v[...,0]+1j*v[...,1]
def vec(z): return np.stack([z.real,z.imag],-1)
def pushpull(K,V,Z,sig=.1,M=None,Mlev=None):
    """K: mascara conocida, V: complejo (log|z| + i angulo como vector unitario aparte), Z: log cercania. Devuelve campo lleno."""
    h,w=K.shape
    L=[(K.astype(np.float32),V*K,Z*K)]
    while min(L[-1][0].shape)>2:
        k,v,z=L[-1]; hh,ww=k.shape; hh2,ww2=(hh+1)//2,(ww+1)//2
        pad=lambda a: np.pad(a,((0,hh2*2-hh),(0,ww2*2-ww)))
        s=lambda a: pad(a).reshape(hh2,2,ww2,2).sum((1,3))
        L.append((s(k),s(v),s(z)))
    # valores normalizados por nivel
    lev=[(k>0, np.where(k>0,v/np.maximum(k,1e-9),0), np.where(k>0,z/np.maximum(k,1e-9),0)) for k,v,z in L]
    full_v=lev[-1][1]; full_z=lev[-1][2]; full_k=lev[-1][0].astype(np.float32)
    if M is not None:
        LM=[M*K]
        while len(LM)<len(L):
            a=LM[-1]; hh,ww=a.shape; hh2,ww2=(hh+1)//2,(ww+1)//2
            LM.append(np.pad(a,((0,hh2*2-hh),(0,ww2*2-ww))).reshape(hh2,2,ww2,2).sum((1,3)))
        mlev=[np.where(L[i][0]>0,LM[i]/np.maximum(L[i][0],1e-9),0) for i in range(len(L))]
        full_m=mlev[-1]
    for li in range(len(lev)-2,-1,-1):
        k,v,z=lev[li]; hh,ww=k.shape
        # muestras gruesas (ya llenas) en los 4 vecinos gruesos mas cercanos, peso bilineal x profundidad
        yy,xx=np.mgrid[0:hh,0:ww]; cy=(yy+.5)/2-.5; cx=(xx+.5)/2-.5
        y0=np.floor(cy).astype(int); x0=np.floor(cx).astype(int); fy=cy-y0; fx=cx-x0
        Zf=Zlev[li] if li<len(Zlev) else z
        acc=np.zeros((hh,ww),np.complex64); wsum=np.zeros((hh,ww),np.float32)
        H2,W2=full_v.shape
        for dy in (0,1):
            for dx in (0,1):
                yi=np.clip(y0+dy,0,H2-1); xi=np.clip(x0+dx,0,W2-1)
                wb=(fy if dy else 1-fy)*(fx if dx else 1-fx)
                wd=np.exp(-((Zf-full_z[yi,xi])/sig)**2)*(full_k[yi,xi]>0)
                if M is not None:
                    Mf=Mlev[li]; Mc=full_m[yi,xi]
                    wd=wd*np.exp(-(np.abs(np.log(np.maximum(np.abs(Mf),1e-3)/np.maximum(np.abs(Mc),1e-3)))/.3)**2)*np.maximum(0,np.cos(np.angle(Mf)-np.angle(Mc)))**2
                ww_=wb*wd; acc+=ww_*full_v[yi,xi]; wsum+=ww_
        filled=wsum>1e-6
        nv=np.where(k,v,np.where(filled,acc/np.maximum(wsum,1e-9),0))
        nz=np.where(k,z,Zf)
        nk=(k|filled).astype(np.float32)
        if M is not None: full_m=np.where(k,mlev[li],Mlev[li])
        full_v,full_z,full_k=nv,nz,nk
    return full_v,full_k>0
for cid in sys.argv[1:]:
    mP,mC,zP,zC,kr=load(cid); h,w,_=mP.shape; zP=zP[:h,:w]; zC=zC[:h,:w]
    d,zy=truth(mP,mC,zP,zC)
    known=~np.isnan(d[:,0]); valid=zP.ravel()>0
    kc2=binary_closing(known.reshape(h,w),structure=np.ones((5,5),bool),iterations=2).ravel()
    unk=valid&~kc2
    dist=distance_transform_edt(~unk.reshape(h,w)).ravel()
    distU=distance_transform_edt(~known.reshape(h,w)).ravel()   # para las celdas sin verdad: distancia a la verdad
    m=mP.reshape(-1,2); lm=np.linalg.norm(m,axis=1); mov=lm>=8
    du=distU[unk&mov]
    print(f'== {cid} (kr {kr:.2f}): celdas de una sola imagen con movimiento {int((unk&mov).sum())}; distancia a la verdad px: mediana {np.median(du) if len(du) else 0:.0f}, p90 {np.percentile(du,90) if len(du) else 0:.0f}, p99 {np.percentile(du,99) if len(du) else 0:.0f}')
    zz=np.log(np.maximum(zP.ravel(),1e-12)); S=320.0
    xs=np.tile(np.arange(w),h).astype(np.float32); ys=np.repeat(np.arange(h),w).astype(np.float32)
    zall=np.full(h*w,np.nan,np.complex64); zall[known&mov]=cplx(d[known&mov])/cplx(-m[known&mov])
    for W in (8,32,96):
        train=known&(dist>W)&mov; test=known&(dist<=W)&(dist>0)&mov
        if test.sum()<100 or train.sum()<100: print(f'  W={W}: pocas'); continue
        zt=zall[train]; rg=np.exp(np.median(np.log(np.abs(zt)))); ag=np.median(np.angle(zt))
        tr=np.flatnonzero(train)
        if len(tr)>400000: tr=np.random.default_rng(1).choice(tr,400000,replace=False)
        te=np.flatnonzero(test)
        if len(te)>60000: te=np.random.default_rng(2).choice(te,60000,replace=False)
        F=lambda i: np.stack([xs[i],ys[i],S*zz[i]],1)
        _,nn=cKDTree(F(tr)).query(F(te),k=16)
        zn=zall[tr[nn]]; dn=d[tr[nn]]
        lr=np.median(np.log(np.abs(zn)),1); la=np.median(np.angle(zn),1)
        mt=cplx(m[te]); dtc=cplx(d[te])
        # tirar/empujar (rejilla completa: solo celdas de entrenamiento como conocidas)
        Kg=train.reshape(h,w)
        Vg=np.zeros(h*w,np.complex64); Vg[train]=np.log(np.abs(zall[train]))+1j*0
        U=np.zeros(h*w,np.complex64); U[train]=zall[train]/np.abs(zall[train])
        global Zlev
        Zg=zz.reshape(h,w).astype(np.float32); Zlev=[Zg]
        while min(Zlev[-1].shape)>2:
            a=Zlev[-1]; hh,ww=a.shape; hh2,ww2=(hh+1)//2,(ww+1)//2
            Zlev.append(np.pad(a,((0,hh2*2-hh),(0,ww2*2-ww)),mode='edge').reshape(hh2,2,ww2,2).mean((1,3)))
        Vm,ok1=pushpull(Kg,Vg.reshape(h,w),Zg); Ua,ok2=pushpull(Kg,U.reshape(h,w),Zg)
        ppz=np.exp(Vm.real.ravel()[te])*np.exp(1j*np.angle(Ua.ravel()[te]))
        Mg=cplx(m).reshape(h,w).astype(np.complex64); Ml=[Mg]
        while len(Ml)<len(Zlev):
            a=Ml[-1]; hh,ww=a.shape; hh2,ww2=(hh+1)//2,(ww+1)//2
            Ml.append(np.pad(a,((0,hh2*2-hh),(0,ww2*2-ww)),mode='edge').reshape(hh2,2,ww2,2).mean((1,3)))
        Vm2,_=pushpull(Kg,Vg.reshape(h,w),Zg,.05,Mg,Ml); Ua2,_=pushpull(Kg,U.reshape(h,w),Zg,.05,Mg,Ml)
        ppz2=np.exp(Vm2.real.ravel()[te])*np.exp(1j*np.angle(Ua2.ravel()[te]))
        # anillos (lo que haria la GPU por celda): 8 direcciones x radios 4..256 px, misma superficie (|dlog z| < .1),
        # los 8 primeros por radio; mediana de log|z| y de angulo
        zmap=np.full(h*w,np.nan,np.complex64); zmap[train]=zall[train]
        R=[4,8,16,32,64,128,256]; ang8=np.arange(8)*np.pi/4+np.pi/8
        offs=[(r*np.cos(a),r*np.sin(a)) for r in R for a in ang8]
        xt=xs[te]; yt=ys[te]; zt0=zz[te]
        S_l=[]; S_a=[]
        for ox,oy in offs:
            xi=np.rint(xt+ox).astype(int); yi=np.rint(yt+oy).astype(int)
            ins=(xi>=0)&(xi<w)&(yi>=0)&(yi<h); ii=np.clip(yi,0,h-1)*w+np.clip(xi,0,w-1)
            zv=zmap[ii]; okk=ins&~np.isnan(zv.real)&(np.abs(zz[ii]-zt0)<.1)
            S_l.append(np.where(okk,np.log(np.abs(zv)+1e-9),np.nan)); S_a.append(np.where(okk,np.angle(zv),np.nan))
        S_l=np.stack(S_l,1); S_a=np.stack(S_a,1)
        cnt=np.cumsum(~np.isnan(S_l),1); keep=(cnt<=8)&~np.isnan(S_l)
        Lr=np.where(keep,S_l,np.nan); Ar=np.where(keep,S_a,np.nan)
        has=keep.any(1)
        rl=np.where(has,np.nanmedian(np.where(has[:,None],Lr,0),1),np.log(rg)); ra=np.where(has,np.nanmedian(np.where(has[:,None],Ar,0),1),ag)
        P={'anillos':-np.exp(rl+1j*ra)*mt,'recta':-kr*mt,'relleno':-mt,'global':-rg*mt,'global+giro':-rg*np.exp(1j*ag)*mt,
           'esc':-np.exp(lr)*mt,'ang':-np.exp(lr+1j*la)*mt,'vec':np.median(dn[...,0],1)+1j*np.median(dn[...,1],1),'pp-ang':-ppz*mt,'pp-ang-mov':-ppz2*mt}
        p=np.stack([xs[te],ys[te]],1); ytrue=p+vec(dtc); zt_true=zy[te]
        out=[]
        for k,v in P.items():
            e=np.abs(v-dtc)
            yp=p+vec(v); yi=np.clip(np.rint(yp[:,1]).astype(int),0,h-1); xi=np.clip(np.rint(yp[:,0]).astype(int),0,w-1)
            zpred=zC[yi,xi]; inside=(yp[:,0]>=0)&(yp[:,0]<w)&(yp[:,1]>=0)&(yp[:,1]<h)
            vis=inside&(np.abs(np.log(np.maximum(zpred,1e-12)/np.maximum(zt_true,1e-12)))<.1)
            out.append(f'{k} {np.median(e):5.1f}/{np.percentile(e,90):5.1f}/{100*(1-vis.mean()):4.1f}%')
        print(f'  W={W:3d} prueba {len(te):6d} |d| {np.median(np.abs(dtc)):5.1f}: '+' | '.join(out))
