"""halo2.py id run: separa halo y sombra. Misma prueba que halo.py (muestra cerca del objeto en su imagen frente a lejos)
pero por separado: fondo vertical (por encima de la altura de los ejes: valla/muro) y suelo (por debajo), y el tinte de la
diferencia (azul = sombra de cielo, neutro = halo/desenfoque). Diferencias en milesimas."""
import sys, numpy as np, cv2
cid,run=sys.argv[1:3]; ycut=int(sys.argv[3]) if len(sys.argv)>3 else 1000
exec(open('/home/claude/scripts26/halo.py').read().split("LC,LP=img")[0].replace("cid,run=sys.argv[1:3]",""))
def imgc(k):
    v=g(k).reshape(1440,2560); return np.stack([v&1023,(v>>10)&1023,(v>>20)&1023],-1).astype(np.float32)/1023
IC,IP=imgc('real1'),imgc('real0')
a0=np.fromfile(d+'/ins0_1.raw','<u4').reshape(1440,2560); cls=(a0>>12)&7; okP=((a0>>10)&1)>0; okC=((a0>>11)&1)>0; full=(a0>>31)==0
m=full&(cls==1)&okP&okC&(np.hypot(vx,vy)>150)&(Y>700)&(Y<1250)
ci,cj=np.clip(cx.astype(int),0,2559),np.clip(cy.astype(int),0,1439); pi,pj=np.clip(px.astype(int),0,2559),np.clip(py.astype(int),0,1439)
dRGB=IC[cj,ci]-IP[pj,pi]; a=dC[cj,ci]; b=dP[pj,pi]
LW=np.array([.2126,.7152,.0722],np.float32)
for nm,zone in [('vertical (y<%d)'%ycut,Y<ycut),('suelo (y>=%d)'%ycut,Y>=ycut)]:
    print(f'== {cid} {nm}')
    for lab,sel in [('C cerca (<25), P lejos (50-200)',(a<25)&(b>=50)&(b<200)),('P cerca (<25), C lejos (50-200)',(b<25)&(a>=50)&(a<200)),('los dos lejos (>=50)',(a>=50)&(b>=50)&(a<200)&(b<200))]:
        s=m&zone&sel
        if s.sum()<200: print(f'   {lab:34s} -'); continue
        dl=(dRGB[s]@LW).mean()*1000; tint=((dRGB[s][:,2]-dRGB[s][:,0])).mean()*1000
        print(f'   {lab:34s} n={s.sum():7d}  dif lum {dl:6.1f}  tinte (b-r) {tint:6.1f}')
