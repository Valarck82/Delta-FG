"""diagtp.py run id kc x0 y0 x1 y1: por que transportP rechaza las celdas de P de una caja (coordenadas de salida)"""
import sys, numpy as np
run,cid=sys.argv[1:3]; kr=int(sys.argv[3])/64; x0,y0,x1,y1=map(int,sys.argv[4:8])
D=f'/home/claude/data/{cid}/'; files={}
for l in open(D+'manifest.txt'):
    if l.startswith('slot'):
        kv=dict(x.split('=',1) for x in l.split()[2:]); files[(kv['kind'],kv['pair'])]=kv['file']
SW,SH=2560,1440; RW,RH=1506,847; ZSEP=.1; BD_SUP=.1; BD_IDR=1.5
def mv(p):
    u=np.fromfile(D+files[('movimiento',p)],'<u4').reshape(RH,RW)
    a=(u&0xffff).astype(np.uint16).view(np.float16).astype(np.float32); b=(u>>16).astype(np.uint16).view(np.float16).astype(np.float32)
    return np.stack([a*SW/RW,b*SH/RH],-1)
mC,mP=mv('1'),mv('0')
zC=np.fromfile(D+files[('profundidad','1')],'<f4').reshape(848,1508); zP=np.fromfile(D+files[('profundidad','0')],'<f4').reshape(848,1508)
cov=np.fromfile(f'/home/claude/runs/{run}/{cid}/covP_1.raw','<u8').reshape(RH,RW)
def clo(z,s): qx=int(np.clip(int(s[0]/SW*1506),0,1507)); qy=int(np.clip(int(s[1]/SH*847),0,847)); return z[qy,qx]
def pm(s): qx=int(np.clip(int(s[0]/SW*RW),0,RW-1)); qy=int(np.clip(int(s[1]/SH*RH),0,RH-1)); return mP[qy,qx]
def ml(s):
    fx=s[0]/SW*RW-.5; fy=s[1]/SH*RH-.5; ix=int(np.floor(fx)); iy=int(np.floor(fy)); ax=fx-ix; ay=fy-iy
    g=lambda x,y: mC[np.clip(y,0,RH-1),np.clip(x,0,RW-1)]
    return (g(ix,iy)*(1-ax)+g(ix+1,iy)*ax)*(1-ay)+(g(ix,iy+1)*(1-ax)+g(ix+1,iy+1)*ax)*ay
from collections import Counter
cnt=Counter(); ex={}
for qy in range(int(y0/SH*RH),int(y1/SH*RH)):
    for qx in range(int(x0/SW*RW),int(x1/SW*RW)):
        sq=np.array([(qx+.5)*SW/RW,(qy+.5)*SH/RH]); c=clo(zP,sq)
        if not c>1e-6: r='cielo'
        else:
            cv=int(cov[qy,qx]); r=None
            if cv:
                cO=np.frombuffer(np.uint32(cv>>32).tobytes(),'<f4')[0]
                if cO/BD_IDR<=c<=cO*BD_IDR: r='cubierta'
            if r is None:
                m=pm(sq); lm=np.hypot(*m); nS=nA=nG=nB=0
                for dy in range(-2,3):
                    for dx in range(-2,3):
                        if dx==0 and dy==0: continue
                        nx=min(max(qx+dx,0),RW-1); ny=min(max(qy+dy,0),RH-1); sn=np.array([(nx+.5)*SW/RW,(ny+.5)*SH/RH]); cn=clo(zP,sn)
                        if abs(cn-c)>ZSEP*c: continue
                        mn=pm(sn)
                        if abs(dx)<=1 and abs(dy)<=1:
                            nS+=1; nA+= np.hypot(*(mn-m))<1+BD_SUP*lm
                        c2=int(cov[ny,nx])
                        if not c2: continue
                        cOn=np.frombuffer(np.uint32(c2>>32).tobytes(),'<f4')[0]
                        if not (cOn/BD_IDR<=cn<=cOn*BD_IDR): continue
                        ri=c2&0xffffffff; vr=mC[ri//RW,ri%RW]
                        if np.hypot(*(vr-kr*mn))<2+.25*kr*np.hypot(*mn): nG+=1
                        else: nB+=1
                if nS<3 or nA*2<nS: r='sin_apoyo'
                elif nB>nG: r=f'nBad>nGood'
                else:
                    cls=0
                    for is_ in range(9):
                        sk=1+.25*is_; xs=sq-sk*kr*m
                        if (xs<0).any() or xs[0]>=SW or xs[1]>=SH: cls=2;break
                        zc=clo(zC,xs); acc=zc>c*(1+ZSEP)
                        if not acc and zc>=c*(1-ZSEP): acc=np.hypot(*(xs+ml(xs)-sq))>2+.25*sk*kr*lm
                        if acc: cls=1;break
                    r='cls0' if cls==0 else f'transporta{cls}'
                if r in('nBad>nGood','cls0','sin_apoyo') and r not in ex: ex[r]=(qx,qy,sq.round(),m.round(1),nS,nA,nG,nB)
        cnt[r]+=1
print(cnt); [print(k,v) for k,v in ex.items()]
