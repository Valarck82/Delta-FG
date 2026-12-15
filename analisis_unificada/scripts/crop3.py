import sys; import os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from dec import *
from PIL import Image
# B k x y w h out [scale]
B,k,x,y,w,h,out=sys.argv[1],int(sys.argv[2]),*map(int,sys.argv[3:7]),sys.argv[7]
sc=float(sys.argv[8]) if len(sys.argv)>8 else 1
hud=int(sys.argv[9]) if len(sys.argv)>9 else 1
ims=[u8(rgb(slot(B,s)))[y:y+h,x:x+w] for s in (5*(k-1)+hud,5*k+4,5*k+hud)]
ims=[Image.fromarray(i).resize((int(w*sc),int(h*sc)),Image.LANCZOS if sc<1 else Image.NEAREST) for i in ims]
W,H=ims[0].size
S=Image.new('RGB',(W,H*3+8),(255,255,255))
for i,im in enumerate(ims): S.paste(im,(0,i*(H+4)))
S.save(out,quality=90)
