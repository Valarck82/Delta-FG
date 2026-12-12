"""ver.py <id> x0 y0 w h out.png dirA dirB [...]  : P, C, cada replay, diferencia A-B y donante de B (si hay don_1.raw)
Colores del donante: gris C directo, verde P directo, rojo relleno, azul optica impuesta, negro nada; amarillo = veto"""
import sys, os, numpy as np
from PIL import Image, ImageDraw
cid=sys.argv[1]; x0,y0,w,h=map(int,sys.argv[2:6]); out=sys.argv[6]; dirs=sys.argv[7:]
D=f'/home/claude/data/{cid}/'
man=open(D+'manifest.txt').read()
def col(p):
    v=np.fromfile(p,'<u4').reshape(1440,2560); return np.stack([v&1023,(v>>10)&1023,(v>>20)&1023],-1)/1023
files={}
for l in man.splitlines():
    if l.startswith('slot'):
        kv=dict(x.split('=',1) for x in l.split()[2:]); files[(kv['kind'],kv['pair'])]=kv['file']
tiles=[('P',col(D+files[('real','0')])),('C',col(D+files[('real','1')]))]
outs=[]
for d in dirs:
    o=col(d+'/out_1.raw'); outs.append(o); tiles.append((os.path.basename(os.path.dirname(d.rstrip('/')))[:22],o))
if len(outs)>=2:
    df=np.abs(outs[0]-outs[1]).max(-1); tiles.append(('|A-B| x4',np.repeat(np.clip(df*4,0,1)[...,None],3,-1)))
dp=dirs[-1]+'/don_1.raw'
if os.path.exists(dp):
    v=np.fromfile(dp,'<u4').reshape(1440,2560); c=v&7
    pal=np.array([[0,0,0],[.5,.5,.5],[0,1,0],[1,0,0],[0,.4,1],[1,1,1],[1,1,1],[1,1,1]])
    im=pal[c]; im[(v&8)>0]=[1,1,0]; tiles.append(('donante B',im))
sc=min(1.0, 640/w)
o=[]
for nm,im in tiles:
    t=Image.fromarray((np.clip(im[y0:y0+h,x0:x0+w],0,1)*255).astype(np.uint8)).resize((int(w*sc),int(h*sc)),Image.NEAREST if sc>=1 else Image.BILINEAR)
    ImageDraw.Draw(t).text((4,4),nm,fill=(255,255,0)); o.append(np.asarray(t))
while len(o)%3: o.append(np.zeros_like(o[0]))
rows=[np.concatenate(o[i:i+3],1) for i in range(0,len(o),3)]
Image.fromarray(np.concatenate(rows,0)).save(out); print(out)
