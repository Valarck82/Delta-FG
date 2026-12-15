import sys; import os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
SAL=os.environ.get("SALIDA",".")
from warp import *
from PIL import Image
from scipy.ndimage import minimum_filter, maximum_filter, binary_opening
B=sys.argv[1]
rows=[]
for k in range(1,7):
    P=rgb(slot(B,5*(k-1)+1)).astype(np.float32); C=rgb(slot(B,5*k+1)).astype(np.float32)  # con HUD
    G=rgb(slot(B,5*k+4)).astype(np.float32)
    m=up(mv(slot(B,5*k+2)))
    rC=warp(C,-.5*m[...,0],-.5*m[...,1]); rP=warp(P,.5*m[...,0],.5*m[...,1])
    agree=np.abs(rC-rP).max(-1)<60
    lo=np.minimum(rC,rP); hi=np.maximum(rC,rP)
    # tolerance: min/max over 5x5 neighbourhood of refs
    lo=np.stack([minimum_filter(lo[...,c],5) for c in range(3)],-1); hi=np.stack([maximum_filter(hi[...,c],5) for c in range(3)],-1)
    e=np.maximum(lo-G,G-hi).max(-1)
    bad=agree&(e>120); bad=binary_opening(bad,np.ones((3,3)))
    dark=agree&((lo-G).max(-1)>120)
    print(B,k,'agree%',round(agree.mean()*100,1),'bad px',int(bad.sum()),'dark',int(binary_opening(dark,np.ones((3,3))).sum()))
    np.save(f'{SAL}/bad_{B}_{k}.npy',np.packbits(bad))
    vis=(G/4).astype(np.uint8); vis[bad]=[255,0,255]
    Image.fromarray(vis).resize((1280,720)).save(f'{SAL}/bad_{B}_{k}.jpg',quality=80)
