"""etapas.py run escena i: error de og, relit, o15 y salida por zona"""
import sys, numpy as np
from scipy.ndimage import binary_dilation
run, sc, i = sys.argv[1], sys.argv[2], int(sys.argv[3])
B=f'/home/claude/banco24/{sc}/'; D=f'/home/claude/runs24/{run}/{sc}/'
def rd(p):
    v=np.fromfile(p,'<u4').reshape(1440,2560); return np.stack([v&1023,(v>>10)&1023,(v>>20)&1023],-1).astype(np.float32)
ref=rd(B+f'ref_{i}.raw'); mk=np.load(B+f'mask_{i}.npz'); sh=mk['shadow']; ob=mk['object']
valid=~ob; valid[:400]=False
near=binary_dilation(sh>.01,iterations=60)&valid
Z={'nucleo':(sh>.99)&valid,'borde':(sh>.01)&(sh<.99)&valid,'luz cerca':near&(sh<=.01)}
print(f"{'':10s}"+''.join(f'{k:>11s}' for k in Z))
for n in ['og','relit','o15','out']:
    a=rd(D+f'{n}_{i}.raw'); e=np.abs(a-ref).max(-1)
    print(f'{n:10s}'+''.join(f'{e[m].mean():11.2f}' for m in Z.values()))
r0=np.fromfile(D+f'rec0_{i}.raw','<u4'); r1=np.fromfile(D+f'rec1_{i}.raw','<u4'); r3=np.fromfile(D+f'rec3_{i}.raw','<u4').reshape(1440,2560)
def h2(u): 
    return (u&0xffff).astype(np.uint16).view(np.float16).astype(np.float32), (u>>16).astype(np.uint16).view(np.float16).astype(np.float32)
tex,U=h2(r0); U=U.reshape(1440,2560); a1,b1=h2(r1)
for k,m in Z.items(): print(k, 'U medio %.3f'%U[m].mean(), 'fl1 %.3f fl2 %.3f fl4 %.3f'%(((r3&1)>0)[m].mean(),((r3&2)>0)[m].mean(),((r3&4)>0)[m].mean()))
