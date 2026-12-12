"""met24.py run1 [run2 ...]: errores (codigos de 10 bits) frente a la referencia exacta del banco24"""
import sys, numpy as np, os
from scipy.ndimage import binary_dilation
B='/home/claude/banco24/'
def rd(p):
    v=np.fromfile(p,'<u4').reshape(1440,2560); return np.stack([v&1023,(v>>10)&1023,(v>>20)&1023],-1).astype(np.float32)
cache={}
print(f"{'run':14s} {'escena':10s} {'nucleo':>7s} {'borde':>7s} {'luz cerca':>9s} {'suelo':>7s} {'malos%':>7s} {'temporal':>8s}")
for run in sys.argv[1:]:
    tot=[]
    for sc in ['recta','curva','rejilla','inclinada','penumbra','mundo','lenta','afin']:
        d=f'/home/claude/runs24/{run}/{sc}'
        if not os.path.exists(d+'/out_1.raw'): continue
        rows=[]
        for i in (1,2,3):
            if not os.path.exists(d+f'/out_{i}.raw'): continue
            ref=rd(B+f'{sc}/ref_{i}.raw'); out=rd(d+f'/out_{i}.raw'); mk=np.load(B+f'{sc}/mask_{i}.npz'); sh=mk['shadow']; ob=mk['object']
            key=(sc,i)
            if key not in cache:
                near=binary_dilation(sh>.01,iterations=60)&~ob
                cache[key]=near
            near=cache[key]
            e=np.abs(out-ref).max(-1); valid=~ob; valid[:400]=False
            core=(sh>.99)&valid; edge=(sh>.01)&(sh<.99)&valid; litn=near&(sh<=.01)&valid
            bad=((sh>.01)&valid)
            # temporal: error con signo de la luminancia en la sombra (lo que parpadea entre real y generada)
            y=((out-ref)@np.array([.3,.59,.11],np.float32))
            rows.append([e[core].mean(),e[edge].mean(),e[litn].mean(),e[valid&(np.arange(1440)[:,None]>500)].mean(),100*(e[bad]>40).mean(),np.abs(y[core|edge]).mean()])
        r=np.mean(rows,0); tot.append(r)
        print(f"{run:14s} {sc:10s} "+' '.join(f'{v:7.2f}' for v in r[:4])+f' {r[4]:7.2f} {r[5]:8.2f}')
    if tot: r=np.mean(tot,0); print(f"{run:14s} {'MEDIA':10s} "+' '.join(f'{v:7.2f}' for v in r[:4])+f' {r[4]:7.2f} {r[5]:8.2f}')
