"""clusters.py dirA dirB : cajas de las zonas que cambian (>16 codigos), de mayor a menor"""
import sys, numpy as np, cv2
def codes(p):
    v=np.fromfile(p,'<u4').reshape(1440,2560); return np.stack([v&1023,(v>>10)&1023,(v>>20)&1023],-1).astype(np.int32)
d=(np.abs(codes(sys.argv[1]+'/out_1.raw')-codes(sys.argv[2]+'/out_1.raw')).max(-1)>16).astype(np.uint8)
n,lab,st,_=cv2.connectedComponentsWithStats(cv2.dilate(d,np.ones((15,15),np.uint8)))
for i in sorted(range(1,n),key=lambda i:-st[i,4])[:6]:
    x,y,w,h,a=st[i]; print(f'x={x} y={y} w={w} h={h} pix={int(d[y:y+h,x:x+w].sum())}')
