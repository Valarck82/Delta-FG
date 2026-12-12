"""Bloque 5: recorte de una rafaga con capas y procedencia (intermedios GPU). Uso: mapas.py <id> x0 y0 w h <png>"""
import sys; sys.path.insert(0,'/home/claude/bloque1/scripts'); import b1lib as L, numpy as np
from PIL import Image, ImageDraw
cap=sys.argv[1]; x0,y0,w,h=map(int,sys.argv[2:6]); out=sys.argv[6]
m,fr=L.load_capture('/home/claude/data/'+cap)
D=f'/home/claude/data/{cap}/DeltaLS_rafaga_{cap}_%02d.raw'
def c(p): v=np.fromfile(p,'<u4').reshape(1440,2560); return np.stack([v&1023,(v>>10)&1023,(v>>20)&1023],-1)/1023
rec0=np.fromfile(D%9,'<u4').reshape(1440,2560); rec3=np.fromfile(D%12,'<u4').reshape(1440,2560)
U=np.frombuffer(np.array((rec0>>16)&0xffff,np.uint16).tobytes(),np.float16).reshape(1440,2560).astype(float)
lz=np.fromfile(D%16,'<u4').reshape(847,1506)
yy,xx=np.mgrid[0:1440,0:2560]; ly=np.clip((yy*847)//1440,0,846); lx=np.clip((xx*1506)//2560,0,1505)
k=lz[ly,lx]; filled=(k&1)>0; nokey=k==0
tiles=[('P',fr[0]['real'][...,:3]),('C',fr[1]['real'][...,:3]),('final GPU',c(D%8)),('og 19',c(D%13)),('o15 21',c(D%15)),
 ('rojo=relleno azul=sin clave verde=optica forzada',np.stack([filled,(rec3&1)>0,nokey],-1).astype(float))]
o=[]
for nm,im in tiles:
    t=Image.fromarray((np.clip(im[y0:y0+h,x0:x0+w],0,1)*255).astype(np.uint8)).resize((w*400//h if h>w else 640, 640*h//w if w>=h else 400)); ImageDraw.Draw(t).text((4,4),nm,fill=(255,255,0)); o.append(np.asarray(t))
Image.fromarray(np.concatenate([np.concatenate(o[:3],1),np.concatenate(o[3:],1)],0)).save(out)
