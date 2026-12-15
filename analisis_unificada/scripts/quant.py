import sys; import os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
SAL=os.environ.get("SALIDA",".")
from dec import *
from scipy.ndimage import label
# HUD mask: where real_hud differs from real in P or C
boxes={'5654':(1100,840,260,300),'5676':(1180,780,360,330),'5792':(1100,820,320,330),'5866':(1100,560,450,560),'5879':(1100,820,320,330)}
for B in boxes:
    x,y,w,h=boxes[B]
    band=[];rest=[];comp=[]
    for k in range(1,7):
        bad=np.unpackbits(np.load(f'{SAL}/bad_{B}_{k}.npy'))[:1440*2560].reshape(1440,2560).astype(bool)
        hud=(np.abs(rgb(slot(B,5*k+1)).astype(int)-rgb(slot(B,5*k)).astype(int)).max(-1)>8)|(np.abs(rgb(slot(B,5*(k-1)+1)).astype(int)-rgb(slot(B,5*(k-1))).astype(int)).max(-1)>8)
        bad&=~hud
        band.append(bad[1240:].mean()*100); rest.append(bad[:1240].mean()*100)
        c=[]
        for s in (5*(k-1)+1,5*k+4,5*k+1):
            a=rgb(slot(B,s)).astype(int)[y:y+h,x:x+w]
            red=(a[...,0]>500)&(a[...,1]<300)&(a[...,0]>2*a[...,2])
            n=label(red)[1]; c.append(n)
        comp.append(c)
    comp=np.array(comp)
    print(B,'roto franja inferior %.2f%% resto %.2f%%'%(np.mean(band),np.mean(rest)),'| trozos rojos P/G/C media',comp.mean(0).round(1))
