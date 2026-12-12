"""panel.py id x0 y0 w h z out [runs...] : P, C y las salidas de los runs (por defecto c0 y cTR) en rejilla de 2"""
import sys, numpy as np
from PIL import Image, ImageDraw
def rd(p,x0,y0,w,h):
    v=np.fromfile(p,'<u4').reshape(1440,2560)[y0:y0+h,x0:x0+w]; return (np.stack([v&1023,(v>>10)&1023,(v>>20)&1023],-1)/1023*255).clip(0,255).astype(np.uint8)
cid=sys.argv[1]; x0,y0,w,h,z=map(int,sys.argv[2:7]); out=sys.argv[7]; runs=sys.argv[8:] or ['c0','cTR']
D=f'/home/claude/data/{cid}/'; files={}
for l in open(D+'manifest.txt'):
    if l.startswith('slot'):
        kv=dict(x.split('=',1) for x in l.split()[2:]); files[(kv['kind'],kv['pair'])]=kv['file']
lab={'c0':'FG27 (control)','cTR':'FG28 CORR (transporte+relleno)','cT':'FG28 solo transporte','cR':'FG28 solo relleno'}
tl=[('P (real anterior)',rd(D+files[('real','0')],x0,y0,w,h)),('C (real actual)',rd(D+files[('real','1')],x0,y0,w,h))]+[(lab.get(r,r),rd(f'/home/claude/runs/{r}/{cid}/out_1.raw',x0,y0,w,h)) for r in runs]
W=Image.new('RGB',(w*z*2+6,(h*z+6)*((len(tl)+1)//2)),(0,0,0))
for k,(n,im) in enumerate(tl):
    I=Image.fromarray(im).resize((w*z,h*z),Image.NEAREST); d=ImageDraw.Draw(I); d.rectangle((0,0,len(n)*6+10,14),fill=(0,0,0)); d.text((4,2),n,fill=(255,255,0)); W.paste(I,((k%2)*(w*z+6),(k//2)*(h*z+6)))
W.save(out)
