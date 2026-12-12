"""rotamask.py id out [H W V]: donde dispara la regla ROTA (lado C y lado P), sobre la imagen C"""
import sys, numpy as np
from PIL import Image
cid=sys.argv[1]; out=sys.argv[2]
H=float(sys.argv[3]) if len(sys.argv)>3 else 6.0; WT=float(sys.argv[4]) if len(sys.argv)>4 else .12; VT=float(sys.argv[5]) if len(sys.argv)>5 else 16.
D=f'/home/claude/data/{cid}/'; files={}
for l in open(D+'manifest.txt'):
    if l.startswith('slot'):
        kv=dict(x.split('=',1) for x in l.split()[2:]); files[(kv['kind'],kv['pair'])]=kv['file']
SW,SH=2560,1440; RW,RH=1506,847
def mv(p):
    u=np.fromfile(D+files[('movimiento',p)],'<u4').reshape(RH,RW)
    a=(u&0xffff).astype(np.uint16).view(np.float16).astype(np.float32); b=(u>>16).astype(np.uint16).view(np.float16).astype(np.float32)
    return np.stack([a*SW/RW,b*SH/RH],-1)
def dep(p): return np.fromfile(D+files[('profundidad',p)],'<f4').reshape(848,1508)
mC,mP=mv('1'),mv('0'); zC,zP=dep('1'),dep('0')
ys,xs=np.mgrid[0:RH,0:RW]; sx=(xs+.5)*SW/RW; sy=(ys+.5)*SH/RH
def zs(z,x,y):
    qx=np.clip((x/SW*RW).astype(int),0,1507); qy=np.clip((y/SH*RH).astype(int),0,847); return z[qy,qx]
def ms(m,x,y):
    qx=np.clip((x/SW*RW).astype(int),0,RW-1); qy=np.clip((y/SH*RH).astype(int),0,RH-1); return m[qy,qx]
def rota(prevF):
    m=mP if prevF else mC
    v=ms(m,sx,sy); zc0=zs(zC,sx,sy); zp0=zs(zP,sx,sy); z0=zp0 if prevF else zc0
    ok=(z0>1e-6)&(np.abs(zc0-zp0)<=.1*z0)&((v**2).sum(-1)>=VT*VT)
    dd=[(H,0),(-H,0),(0,H),(0,-H)]; sk=[];vk=[]; edge=np.zeros_like(ok); still=np.ones_like(ok)
    for dx,dy in dd:
        x=np.clip(sx+dx,0,SW-1); y=np.clip(sy+dy,0,SH-1)
        zc=zs(zC,x,y); zp=zs(zP,x,y); sC=np.abs(zc-z0)<=.1*z0; sP=np.abs(zp-z0)<=.1*z0
        s=sP if prevF else sC; sk.append(s); edge|=~s; still&=(sC==sP); vk.append(ms(m,x,y))
    okx=sk[0]|sk[1]; oky=sk[2]|sk[3]
    gx=np.where(sk[0]&sk[1],(vk[0][...,1]-vk[1][...,1])/(2*H),np.where(sk[0],(vk[0][...,1]-v[...,1])/H,(v[...,1]-vk[1][...,1])/H))
    gy=np.where(sk[2]&sk[3],(vk[2][...,0]-vk[3][...,0])/(2*H),np.where(sk[2],(vk[2][...,0]-v[...,0])/H,(v[...,0]-vk[3][...,0])/H))
    w=.5*(gx-gy)
    fire=ok&edge&still&okx&oky&(np.abs(w)>WT)
    cand=ok&edge&okx&oky&(np.abs(w)>WT)   # sin exigir silueta quieta
    return fire,cand,w
fC,cC,wC=rota(False); fP,cP,wP=rota(True)
print('C: dispara',fC.sum(),'cand(sin quieta)',cC.sum(),' P: dispara',fP.sum(),'cand',cP.sum())
v=np.fromfile(D+files[('real','1')],'<u4').reshape(SH,SW); img=np.stack([v&1023,(v>>10)&1023,(v>>20)&1023],-1)/1023
img=img[((ys+.5)*SH/RH).astype(int),((xs+.5)*SW/RW).astype(int)]*.6
img[cC&~fC]=[1,1,0]; img[fC]=[1,0,0]; img[fP&~fC]=[0,1,1]; img[fP&fC]=[1,0,1]
Image.fromarray((np.clip(img,0,1)*255).astype(np.uint8)).save(out)
