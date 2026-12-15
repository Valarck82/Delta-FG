import sys; import os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from dec import *
from PIL import Image
B=sys.argv[1]; x,y,w,h=map(int,sys.argv[2:6]); out=sys.argv[6]; sc=float(sys.argv[7])
rows=[]
for k in range(1,7):
    ims=[u8(rgb(slot(B,s)))[y:y+h,x:x+w] for s in (5*(k-1)+1,5*k+4,5*k+1)]
    rows.append(np.concatenate([np.pad(i,((2,2),(2,2),(0,0)),constant_values=255) for i in ims],1))
S=np.concatenate(rows,0)
Image.fromarray(S).resize((int(S.shape[1]*sc),int(S.shape[0]*sc)),Image.LANCZOS).save(out,quality=90)
