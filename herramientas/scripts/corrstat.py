"""corrstat.py run id... : cobertura del campo CORR y cambios de donante frente a c0 (FG27)"""
import sys, numpy as np
run=sys.argv[1]
def rd(p):
    v=np.fromfile(p,'<u4').reshape(1440,2560); return np.stack([v&1023,(v>>10)&1023,(v>>20)&1023],-1).astype(np.int32)
for cid in sys.argv[2:]:
    d=f'/home/claude/runs/{run}/{cid}'; c=f'/home/claude/runs/c0/{cid}'
    F=np.fromfile(f'{d}/corrF_1.raw','<f4').reshape(-1,4)
    own=F[:,3]==0; val=F[:,2]>0
    don=np.fromfile(f'{d}/don_1.raw','<u4'); don0=np.fromfile(f'{c}/don_1.raw','<u4')
    k=don&7; k0=don0&7
    o=rd(f'{d}/out_1.raw'); o0=rd(f'{c}/out_1.raw'); dif=np.abs(o-o0).max(-1)
    z=F[val,0]+1j*F[val,1]
    s=f'{cid}: campo: observadas {int((val&own).sum())}, llevadas {int((val&~own).sum())}; |z| mediana {np.median(np.abs(z)):.2f}, giro p90 {np.degrees(np.percentile(np.abs(np.angle(z)),90)):.1f} grados'
    s+=f' | salida cambia >2: {100*(dif>2).mean():.2f}% >16: {100*(dif>16).mean():.2f}%'
    names={0:'nada',1:'C',2:'P',3:'relleno',5:'OCUPA'}
    tab=' '.join(f'{names.get(a,a)}:{100*(k0==a).mean():.1f}->{100*(k==a).mean():.1f}' for a in (1,2,3,5,0))
    ch=(k!=k0).mean()*100
    print(s); print(f'    clases de donante % (FG27 -> {run}): {tab}; pixeles que cambian de clase {ch:.2f}%')
