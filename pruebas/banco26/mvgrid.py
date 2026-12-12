"""mvgrid.py id x0 y0 x1 y1 step [pair]: tabla de MV (px de salida) y cercania en pantalla"""
import sys, numpy as np
cid=sys.argv[1]; x0,y0,x1,y1,st=map(int,sys.argv[2:7]); pr=sys.argv[7] if len(sys.argv)>7 else '1'
D=f'/home/claude/data/{cid}/'; files={}
for l in open(D+'manifest.txt'):
    if l.startswith('slot'):
        kv=dict(x.split('=',1) for x in l.split()[2:]); files[(kv['kind'],kv['pair'])]=kv['file']
SW,SH=2560,1440; RW,RH=1506,847
u=np.fromfile(D+files[('movimiento',pr)],'<u4').reshape(RH,RW)
a=(u&0xffff).astype(np.uint16).view(np.float16).astype(np.float32)*SW/RW; b=(u>>16).astype(np.uint16).view(np.float16).astype(np.float32)*SH/RH
z=np.fromfile(D+files[('profundidad',pr)],'<f4').reshape(848,1508)
print('      '+''.join(f'{x:>13d}' for x in range(x0,x1,st)))
for y in range(y0,y1,st):
    r=[]
    for x in range(x0,x1,st):
        qx=int(x/SW*RW); qy=int(y/SH*RH); r.append(f'{a[qy,qx]:5.0f},{b[qy,qx]:4.0f}|{z[qy,qx]*1e3:4.1f}'[:12].rjust(13))
    print(f'{y:5d} '+''.join(r))
