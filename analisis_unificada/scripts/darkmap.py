import sys; import os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
SAL=os.environ.get("SALIDA",".")
from warp import *
from PIL import Image
from scipy.ndimage import minimum_filter
B=sys.argv[1]; x0,y0,w,h=map(int,sys.argv[2:6])
out=[]
for k in range(1,7):
    P=rgb(slot(B,5*(k-1)+1)).astype(np.float32); C=rgb(slot(B,5*k+1)).astype(np.float32)
    G=rgb(slot(B,5*k+4)).astype(np.float32)
    m=up(mv(slot(B,5*k+2)))
    rC=warp(C,-.5*m[...,0],-.5*m[...,1]); rP=warp(P,.5*m[...,0],.5*m[...,1])
    L=lambda a: a.mean(-1)
    cand=np.minimum.reduce([L(rC),L(rP),L(P),L(C)])
    cand=minimum_filter(cand,7)
    dark=(cand-L(G))>40
    vis=(G/4).astype(np.uint8); vis[dark]=[0,255,0]
    out.append(np.concatenate([(G/4).astype(np.uint8)[y0:y0+h,x0:x0+w],vis[y0:y0+h,x0:x0+w]],1))
    print(k,int(dark[y0:y0+h,x0:x0+w].sum()))
S=np.concatenate(out[:3],0)
Image.fromarray(S).save(f'{SAL}/dark_{B}.jpg',quality=88)
