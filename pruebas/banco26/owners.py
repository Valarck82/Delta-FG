"""owners.py run id x y [r]: propietario de P en las celdas de una caja (coordenadas de salida) y su celda de origen"""
import sys, numpy as np
run,cid=sys.argv[1:3]; X,Y=map(int,sys.argv[3:5]); rr=int(sys.argv[5]) if len(sys.argv)>5 else 0
D=f'/home/claude/data/{cid}/'; files={}
for l in open(D+'manifest.txt'):
    if l.startswith('slot'):
        kv=dict(x.split('=',1) for x in l.split()[2:]); files[(kv['kind'],kv['pair'])]=kv['file']
SW,SH=2560,1440; RW,RH=1506,847
def mv(p):
    u=np.fromfile(D+files[('movimiento',p)],'<u4').reshape(RH,RW)
    a=(u&0xffff).astype(np.uint16).view(np.float16).astype(np.float32); b=(u>>16).astype(np.uint16).view(np.float16).astype(np.float32)
    return np.stack([a*SW/RW,b*SH/RH],-1)
mC,mP=mv('1'),mv('0')
zC=np.fromfile(D+files[('profundidad','1')],'<f4').reshape(848,1508); zP=np.fromfile(D+files[('profundidad','0')],'<f4').reshape(848,1508)
own=np.fromfile(f'/home/claude/runs/{run}/{cid}/ownP_1.raw','<u8').reshape(RH,RW)
cx,cy=int(X/SW*RW),int(Y/SH*RH)
for gy in range(cy-rr,cy+rr+1):
    for gx in range(cx-rr,cx+rr+1):
        o=int(own[gy,gx])
        if not o: print((gx,gy),'sin propietario'); continue
        lo=o&0xffffffff; qi=lo&0x7fffff; cls=lo>>30; good=(lo>>29)&1; sc=(lo>>23)&63
        qx,qy=qi%RW,qi//RW
        nb=[(round(float(zP[min(qy+dy,846),min(qx+dx,1505)])*1e3,2),tuple(np.round(mP[min(qy+dy,846),min(qx+dx,1505)]).astype(int))) for dy in (-1,0,1) for dx in (-1,0,1)]
        print((gx,gy),'<- P celda',(qx,qy),'pantalla',(round((qx+.5)*SW/RW),round((qy+.5)*SH/RH)),'cls',cls,'nGood>0',good,'sc',sc)
        print('    vecinos 3x3 (cercania e-3, mvP):',nb)
