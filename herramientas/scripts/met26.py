"""met26.py escena run...: metricas del banco lateral (FG26) frente a la referencia exacta.
obj: dentro de la moto (falsos negativos: huecos en neumaticos/cuerpo). halo: fondo a <200 px de la moto que ven P y C
(falsos positivos: trozos de moto o fondo fuera de sitio). una: fondo que solo ve una imagen (cobertura de la
desoclusion). nadie: fondo que no ve ninguna. postes: estructuras finas. frag: % de pixeles de fondo cerca de la moto
que salen oscuros como el neumatico sin serlo. dif_t: estabilidad, media |e_i+1 - e_i| (error de luminancia con signo)
en moto + 200 px. Errores en milesimas de luminancia; malos = % con error > 0,1."""
import sys, numpy as np, cv2
B='/home/claude/banco26/'
LW=np.array([.2126,.7152,.0722],np.float32)
def rd(p):
    v=np.fromfile(p,'<u4').reshape(1440,2560); return np.stack([v&1023,(v>>10)&1023,(v>>20)&1023],-1).astype(np.float32)/1023
sc=sys.argv[1]; runs=sys.argv[2:]
import glob, os
n=len(glob.glob(B+sc+'/ref_*.raw'))
print(f'{"":14s} {"obj":>11s} {"halo":>11s} {"una":>11s} {"nadie":>11s} {"postes":>11s} {"frag%":>6s} {"dif_t":>6s}')
for r in runs:
    d=f'/home/claude/runs26/{r}/{sc}'; acc={k:[] for k in ['obj','halo','una','nadie','postes']}; fr=[]; es=[]; near_all=None
    for i in range(1,n+1):
        if not os.path.exists(d+f'/out_{i}.raw'): continue
        ref=rd(B+f'{sc}/ref_{i}.raw'); out=rd(d+f'/out_{i}.raw'); mk=np.load(B+f'{sc}/mask_{i}.npz')
        ob=mk['object']; po=mk['poles']; one=mk['one']; none=mk['none']
        near=cv2.dilate(ob.astype(np.uint8),cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(401,401)))>0
        e=(out-ref)@LW; ea=np.abs(e); bad=np.abs(out-ref).max(-1)>.1
        zones={'obj':ob,'halo':near&~ob&~one&~none,'una':one,'nadie':none,'postes':po&~ob}
        for k,m in zones.items():
            if m.sum(): acc[k].append((ea[m].mean()*1000, bad[m].mean()*100))
        bgn=near&~ob
        fr.append(100*((out@LW<.15)&(ref@LW>.25)&bgn).sum()/bgn.sum())
        es.append(np.where(near|ob,e,np.nan))
    if not fr: continue
    dt=np.nanmean([np.nanmean(np.abs(es[k+1]-es[k])) for k in range(len(es)-1)])*1000 if len(es)>1 else float('nan')
    cells=[]
    for k in ['obj','halo','una','nadie','postes']:
        v=np.array(acc[k]); cells.append(f'{v[:,0].mean():5.1f}/{v[:,1].mean():4.1f}' if len(v) else '   -   ')
    print(f'{r:14s} '+' '.join(f'{c:>11s}' for c in cells)+f' {np.mean(fr):6.2f} {dt:6.1f}')
