"""halo.py id run: apariencia pegada al objeto? Para puntos del fondo que ven P y C (C directo, |v| > 150 px), diferencia de
luminancia L_C(c) - L_P(p) segun la distancia de c al objeto (moto: |mv| < 60 px) en C y de p al objeto en P. Si el
brillo depende de la distancia en pantalla al objeto, es un halo que va con el objeto; si no, es del fondo."""
import sys, numpy as np, cv2
cid,run=sys.argv[1:3]
exec(open('/home/claude/scripts26/okp58.py').read().split("a0=np.fromfile")[0].replace("cid,run=sys.argv[1:3]",""))
mvP=g('movimiento0').reshape(RH,RW); mPx,mPy=f16(mvP&0xffff)*2560/RW,f16(mvP>>16)*1440/RH
def objmask(mx,my,z):
    m=(np.hypot(mx,my)<60)&(z>0.0)
    m=cv2.resize(m.astype(np.uint8),(2560,1440),interpolation=cv2.INTER_NEAREST)
    m[:300]=0; m[1250:]=0   # solo la franja de la moto
    return m
oC=objmask(mCx,mCy,zC[:RH,:RW]); oP=objmask(mPx,mPy,zP[:RH,:RW])
dC=cv2.distanceTransform(1-oC,cv2.DIST_L2,3); dP=cv2.distanceTransform(1-oP,cv2.DIST_L2,3)
def img(k):
    v=g(k).reshape(1440,2560); return (np.stack([v&1023,(v>>10)&1023,(v>>20)&1023],-1).astype(np.float32)/1023)@np.array([.2126,.7152,.0722],np.float32)
LC,LP=img('real1'),img('real0')
a0=np.fromfile(d+'/ins0_1.raw','<u4').reshape(1440,2560); cls=(a0>>12)&7; okP=((a0>>10)&1)>0; okC=((a0>>11)&1)>0; full=(a0>>31)==0
m=full&(cls==1)&okP&okC&(np.hypot(vx,vy)>150)&(Y>700)&(Y<1250)
ci,cj=np.clip(cx.astype(int),0,2559),np.clip(cy.astype(int),0,1439); pi,pj=np.clip(px.astype(int),0,2559),np.clip(py.astype(int),0,1439)
dl=LC[cj,ci]-LP[pj,pi]; a=dC[cj,ci]; b=dP[pj,pi]
print(f'{cid} puntos {m.sum()}; diferencia L_C - L_P (milesimas) segun distancia al objeto en C (filas) y en P (columnas)')
bins=[0,10,25,50,100,200,1e9]; lab=['<10','10-25','25-50','50-100','100-200','>200']
print('C\\P     '+' '.join(f'{l:>8s}' for l in lab))
for i in range(6):
    row=[]
    for j in range(6):
        s=m&(a>=bins[i])&(a<bins[i+1])&(b>=bins[j])&(b<bins[j+1])
        row.append(f'{1000*dl[s].mean():6.1f}/{s.sum()//1000:>1d}k' if s.sum()>300 else '      -  ')
    print(f'{lab[i]:>7s} '+' '.join(row))
