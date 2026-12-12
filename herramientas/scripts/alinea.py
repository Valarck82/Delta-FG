"""alinea.py id run...: desalineacion en la frontera entre la zona de P directo (clase 2) y la de C directo (clase 1):
diferencia entre el desplazamiento a P de un pixel de clase 2 (su propietario: x + t kr f m) y el de su vecino de clase 1
(c + v, con lvV/lvA de la captura). Una superficie continua da ~0; la costura, lo que se ve."""
import sys, numpy as np
cid=sys.argv[1]; runs=sys.argv[2:]
D=f'/home/claude/data/{cid}/'; files={}; konst=None
for l in open(D+'manifest.txt'):
    if l.startswith('slot'):
        kv=dict(x.split('=',1) for x in l.split()[2:]); files[kv['kind']+kv['pair']]=kv
    if l.startswith('constants 1'): konst=[int(x,16) for x in l.split()[2:]]
def g(k): return np.fromfile(D+files[k]['file'],'<u4')
RW,RH=map(int,files['movimiento1']['size'].split('x'))
f16=lambda u: u.astype(np.uint16).view(np.float16).astype(np.float32)
mvP=g('movimiento0').reshape(RH,RW); mPx,mPy=f16(mvP&0xffff)*2560/RW,f16(mvP>>16)*1440/RH
mvC=g('movimiento1').reshape(RH,RW); mCx,mCy=f16(mvC&0xffff)*2560/RW,f16(mvC>>16)*1440/RH
lvV=g('inter_lvV1').reshape(RH,RW); lvA=g('inter_lvA1').reshape(RH,RW).view('<f4')
kr=(konst[15]&255)/64; t=.5
Y,X=np.mgrid[0:1440,0:2560].astype(np.float32)+.5
rx=np.clip((X*RW/2560).astype(int),0,RW-1); ry=np.clip((Y*RH/1440).astype(int),0,RH-1)
vx,vy=f16(lvV&0xffff)[ry,rx],f16(lvV>>16)[ry,rx]; A=lvA[ry,rx]
cx,cy=X-(1-A)*vx,Y-(1-A)*vy
qcx=np.clip((cx*RW/2560).astype(int),0,RW-1); qcy=np.clip((cy*RH/1440).astype(int),0,RH-1)
d1x,d1y=cx+mCx[qcy,qcx]-X, cy+mCy[qcy,qcx]-Y          # desplazamiento a P de clase 1
for run in runs:
    d=f'/home/claude/runs/{run}/{cid}'
    don=np.fromfile(d+'/don_1.raw','<u4').reshape(1440,2560); cls=don&7
    own=np.fromfile(d+'/ownP_1.raw','<u8').reshape(RH,RW)[ry,rx]
    lo=(own&0xffffffff).astype(np.int64); qi=lo&0x7fffff; n=(lo>>23)&127
    if run.endswith('off'): f=1+((lo>>23)&63)/16
    else: f=np.where(n>=9,2.0**((n-73)/32),1+n/4)
    qx,qy=qi%RW,qi//RW; mx,my=mPx[qy,qx],mPy[qy,qx]
    d2x,d2y=t*kr*f*mx,t*kr*f*my
    two=(cls==2)&(own!=0); one=cls==1
    errs=[]
    for dy,dx in [(0,1),(0,-1),(1,0),(-1,0),(0,2),(0,-2),(2,0),(-2,0)]:
        o1=np.roll(np.roll(one,dy,0),dx,1); e1x=np.roll(np.roll(d1x,dy,0),dx,1); e1y=np.roll(np.roll(d1y,dy,0),dx,1)
        m=two&o1&(np.hypot(d2x,d2y)>8)
        errs.append(np.where(m,np.hypot(d2x-e1x,d2y-e1y),np.nan))
    E=np.nanmin(np.stack(errs),0); v=E[~np.isnan(E)]
    if v.size==0: print(run,'sin frontera'); continue
    print(f'{run:8s} frontera {v.size:7d} px  desalineacion mediana {np.median(v):5.2f} px  media {v.mean():5.2f}  >2px {100*(v>2).mean():5.1f}%  >5px {100*(v>5).mean():5.1f}%   clase2 total {two.sum()}')
