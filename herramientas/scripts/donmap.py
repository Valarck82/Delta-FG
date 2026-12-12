"""donmap.py run id x0 y0 w h out: mapa de clase de donante, ruta final, og y salida"""
import sys, numpy as np
from PIL import Image, ImageDraw
run,cid=sys.argv[1:3]; x0,y0,w,h=map(int,sys.argv[3:7]); out=sys.argv[7]
d=f'/home/claude/runs/{run}/{cid}'
def ld(n): return np.fromfile(f'{d}/{n}_1.raw','<u4').reshape(1440,2560)[y0:y0+h,x0:x0+w]
def col(v): return np.stack([v&1023,(v>>10)&1023,(v>>20)&1023],-1)/1023
a=ld('ins0'); b=ld('ins1'); dn=ld('don'); full=(a>>31)==0
cls=(a>>12)&7; T=b&15
pal=np.array([[0,0,0],[.2,.4,1],[1,.3,.2],[1,1,0],[0,1,1],[1,0,1],[1,1,1],[.5,.5,.5]])
cm=pal[cls]; cm[~full]=[.3,.3,.3]
pal2=np.array([[0,0,0],[.5,.5,.5],[1,.5,0],[1,0,0],[0,1,0],[0,0,1],[1,0,1],[0,1,1],[1,1,1]])
tm=pal2[np.clip(T,0,8)]
hole=((a>>2)&1)>0; hm=np.zeros((h,w,3)); hm[hole]=[1,0,0]; hm[((a>>10)&1)>0,1]=1; hm[((a>>11)&1)>0,2]=1  # rojo holeS, verde okP, azul okC
tl=[('clase',cm),('ruta',tm),('holeS/okP/okC',hm),('og',col(ld('og'))),('relit',col(ld('relit'))),('out',col(ld('out')))]
W=Image.new('RGB',(w*3,h*2))
for k,(n,im) in enumerate(tl):
    I=Image.fromarray((np.clip(im,0,1)*255).astype(np.uint8)); ImageDraw.Draw(I).text((4,4),n,fill=(255,255,0)); W.paste(I,((k%3)*w,(k//3)*h))
W.save(out)
for k in range(8):
    m=(cls==k)&full
    if m.sum(): print('clase',k,m.sum(),' rutas',{j:int(((T==j)&m).sum()) for j in range(9) if ((T==j)&m).sum()})
