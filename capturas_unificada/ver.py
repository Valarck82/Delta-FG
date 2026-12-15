"""ver.py id out [pares] [crop x0,y0,x1,y1] [escala]: P | inventada | C de una ráfaga del juego"""
import numpy as np, sys, re
from PIL import Image, ImageDraw
D="/mnt/juegos-linux/SteamLibrary/steamapps/common/Neverness to Everness/Client/WindowsNoEditor/HT/Binaries/Win64/OptiScaler/custom/DeltaFG31_Unificada/dlssg"
rid,out=sys.argv[1],sys.argv[2]
pairs=[int(a) for a in sys.argv[3].split(',')] if len(sys.argv)>3 else [1,2,3,4,5,6]
cr=[int(a) for a in sys.argv[4].split(',')] if len(sys.argv)>4 else [0,0,2560,1440]
sc=float(sys.argv[5]) if len(sys.argv)>5 else 0.25
sl={}
for l in open(f"{D}/DeltaLS_rafaga_{rid}.txt"):
    m=re.match(r"slot \d+ kind=(\S+) pair=(\d+).*file=(\S+)",l)
    if m: sl[(m[1],int(m[2]))]=m[3]
def rgb(k,i):
    v=np.fromfile(f"{D}/{sl[(k,i)]}",'<u4').reshape(1440,2560); return np.stack([(v>>s)&1023 for s in (0,10,20)],-1).astype('f4')/1023
x0,y0,x1,y1=cr; rows=[]
for i in pairs:
    ims=[rgb('real_hud',i-1),rgb('inventada',i),rgb('real_hud',i)]
    r=[]
    for a in ims: r+=[a[y0:y1,x0:x1],np.ones((y1-y0,6,3))]
    rows+=[np.concatenate(r[:-1],1),np.ones((6,3*(x1-x0)+12,3))]
im=(np.clip(np.concatenate(rows[:-1],0),0,1)*255).astype('u1')
I=Image.fromarray(im); I=I.resize((int(I.width*sc),int(I.height*sc)),Image.LANCZOS if sc<1 else Image.NEAREST)
dr=ImageDraw.Draw(I); w=(x1-x0+6)*sc; h=(y1-y0+6)*sc
for j,i in enumerate(pairs):
    for k,n in enumerate(['P','I','C']): dr.text((k*w+4,j*h+2),f"{n}{i}",fill=(255,255,0))
I.save(out)
