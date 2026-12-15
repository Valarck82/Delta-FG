import numpy as np
import os
D=os.environ.get('RAFAGAS','capturas_unificada')+'/'
def rgb(name):
    v=np.fromfile(D+name,np.uint32).reshape(1440,2560)
    r=(v&1023);g=(v>>10)&1023;b=(v>>20)&1023
    return np.stack([r,g,b],-1)  # uint32 0..1023
def u8(a): return (a>>2).astype(np.uint8)
def slot(burst,i): return f'DeltaLS_rafaga_{burst}_{i:02d}.raw'
def mv(name):
    return np.fromfile(D+name,np.float16).reshape(720,1280,2).astype(np.float32)
def depth(name):
    return np.fromfile(D+name,np.float32).reshape(720,1280)
