import sys; import os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from dec import *
import numpy as np
from scipy.ndimage import map_coordinates
def up(m):  # 720x1280x2 -> 1440x2560x2 full-res px
    return np.repeat(np.repeat(m,2,0),2,1)*2
def warp(img,dx,dy):
    H,W=img.shape[:2]; yy,xx=np.mgrid[0:H,0:W].astype(np.float32)
    out=np.empty(img.shape,np.float32)
    for ch in range(img.shape[2]):
        out[...,ch]=map_coordinates(img[...,ch].astype(np.float32),[yy+dy,xx+dx],order=1,mode='nearest')
    return out
