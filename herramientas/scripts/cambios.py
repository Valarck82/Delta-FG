"""cambios.py runA runB id out: imagen B oscurecida con los cambios >16 codigos (rojo) y 3..16 (amarillo)"""
import sys, numpy as np
from PIL import Image
A,B,cid,out=sys.argv[1:5]
def rd(p):
    v=np.fromfile(p,'<u4').reshape(1440,2560); return np.stack([v&1023,(v>>10)&1023,(v>>20)&1023],-1).astype(np.float32)/1023
a=rd(f'/home/claude/runs/{A}/{cid}/out_1.raw'); b=rd(f'/home/claude/runs/{B}/{cid}/out_1.raw')
d=np.abs(a-b).max(-1)
im=(np.clip(b*.5,0,1)*255).astype(np.uint8); im[d>16/1023]=[255,0,0]; im[(d>2/1023)&(d<=16/1023)]=[255,200,0]
Image.fromarray(im[::3,::3]).save(out)
