"""zoomcmp.py id x0 y0 w h zoom out runA runB : P, C, A, B, |A-B| ampliado"""
import sys, numpy as np
from PIL import Image, ImageDraw
cid=sys.argv[1]; x0,y0,w,h,z=map(int,sys.argv[2:7]); out=sys.argv[7]; A,B=sys.argv[8:10]
D=f'/home/claude/data/{cid}/'; files={}
for l in open(D+'manifest.txt'):
    if l.startswith('slot'):
        kv=dict(x.split('=',1) for x in l.split()[2:]); files[(kv['kind'],kv['pair'])]=kv['file']
def rd(p):
    v=np.fromfile(p,'<u4').reshape(1440,2560)[y0:y0+h,x0:x0+w]; return np.stack([v&1023,(v>>10)&1023,(v>>20)&1023],-1)/1023
a=rd(f'/home/claude/runs/{A}/{cid}/out_1.raw'); b=rd(f'/home/claude/runs/{B}/{cid}/out_1.raw')
d=np.abs(a-b).max(-1,keepdims=True)*4; d=np.repeat(np.clip(d,0,1),3,-1)
tl=[('P',rd(D+files[('real','0')])),('C',rd(D+files[('real','1')])),(A,a),(B,b),('|A-B|x4',d)]
W=Image.new('RGB',(w*z*len(tl),h*z))
for k,(n,im) in enumerate(tl):
    I=Image.fromarray((np.clip(im,0,1)*255).astype(np.uint8)).resize((w*z,h*z),Image.NEAREST); ImageDraw.Draw(I).text((4,4),n,fill=(255,255,0)); W.paste(I,(k*w*z,0))
W.save(out)
