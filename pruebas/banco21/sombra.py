"""sombra.py <id> dir... : luminancia en la sombra estatica (oscura en P y en C), en el borde y fuera, frente a P y C"""
import sys, numpy as np, cv2
cid=sys.argv[1]; D=f'/home/claude/data/{cid}/'; files={}
for l in open(D+'manifest.txt'):
    if l.startswith('slot'):
        kv=dict(x.split('=',1) for x in l.split()[2:]); files[(kv['kind'],kv['pair'])]=kv['file']
def lum(p):
    v=np.fromfile(p,'<u4').reshape(1440,2560); c=np.stack([v&1023,(v>>10)&1023,(v>>20)&1023],-1)/1023.
    return c@np.array([.2126,.7152,.0722])
P=lum(D+files[('real','0')]); C=lum(D+files[('real','1')])
y0,y1,x0,x1=1185,1440,700,2300   # zona del suelo bajo la moto
sP=cv2.GaussianBlur(P,(31,31),0); sC=cv2.GaussianBlur(C,(31,31),0)
thr=.5*(np.median(sP[y0:y1,x0:x1])+np.percentile(sP[y0:y1,x0:x1],5))
inP=sP<thr; inC=sC<thr
m_in=(inP&inC); m_out=(~inP&~inC); m_edge=inP^inC
R=np.zeros_like(P,bool); R[y0:y1,x0:x1]=True
hud=np.zeros_like(R); hud[1240:1440,820:2050]=True   # velocimetro (no esta en P/C)
for nm,m in [('dentro',m_in),('borde',m_edge),('fuera',m_out)]:
    mm=m&R&~hud
    s=f'{nm:6s} n={mm.sum():7d} P={P[mm].mean():.4f} C={C[mm].mean():.4f}'
    for d in sys.argv[2:]:
        o=lum(d+'/out_1.raw'); s+=f' | {d.rstrip("/").split("/")[-2]}={o[mm].mean():.4f} dev={np.abs(o[mm]-.5*(P[mm]+C[mm])).mean():.4f}'
    print(s)
