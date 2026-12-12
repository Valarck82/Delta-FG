"""zoom.py <id> x0 y0 w h escala out.png dir1 dir2 ... : P, C y cada replay ampliados (vecino mas cercano)"""
import sys, os, numpy as np
from PIL import Image, ImageDraw
cid=sys.argv[1]; x0,y0,w,h,k=map(int,sys.argv[2:7]); out=sys.argv[7]; dirs=sys.argv[8:]
D=f'/home/claude/data/{cid}/'; files={}
for l in open(D+'manifest.txt'):
    if l.startswith('slot'):
        kv=dict(x.split('=',1) for x in l.split()[2:]); files[(kv['kind'],kv['pair'])]=kv['file']
def col(p):
    v=np.fromfile(p,'<u4').reshape(1440,2560); return np.stack([v&1023,(v>>10)&1023,(v>>20)&1023],-1)/1023
tiles=[('P',col(D+files[('real','0')])),('C',col(D+files[('real','1')]))]+[(d.rstrip('/').split('/')[-2],col(d+'/out_1.raw')) for d in dirs]
o=[]
for nm,im in tiles:
    t=Image.fromarray((np.clip(im[y0:y0+h,x0:x0+w],0,1)*255).astype(np.uint8)).resize((w*k,h*k),Image.NEAREST)
    ImageDraw.Draw(t).text((4,4),nm,fill=(255,255,0)); o.append(np.asarray(t))
n=len(o); cols=min(n,3)
while len(o)%cols: o.append(np.zeros_like(o[0]))
Image.fromarray(np.concatenate([np.concatenate(o[i:i+cols],1) for i in range(0,len(o),cols)],0)).save(out); print(out)
