"""globlam.py run id... : en celdas con lambda observada por C, prediccion con la mediana global de lo observado (y x TRAY)"""
import sys, numpy as np
run=sys.argv[1]
print(f'{"id":>6s} {"n":>7s} {"kcode":>5s} {"lam_obs med":>11s} {"[p10,p90]":>13s} | err |log| mediana / % dentro de 10%:  recta | TRAY | global | global x TRAY')
for cid in sys.argv[2:]:
    d=f'/home/claude/runs/{run}/{cid}'
    a=np.fromfile(f'{d}/ins0_1.raw','<u4'); b=np.fromfile(f'{d}/ins1_1.raw','<u4')
    kc=open(f'{d}/kcode.txt').read().strip()
    obs=((a&1)==0)&((a>>7)&1==1)
    if obs.sum()<100: print(cid,'pocas'); continue
    lo=(a[obs]>>16)/1000.; lt=(b[obs]&65535)/1000.; mv=((a[obs]>>1)&1)==1
    eff=np.where(mv&(np.abs(lt-1)>.05),lt,1.0)
    g=np.exp(np.median(np.log(lo)))
    preds={'recta':np.ones_like(lo),'TRAY':eff,'global':np.full_like(lo,g),'global x TRAY':g*eff}
    s=' | '.join(f'{k} {np.median(np.abs(np.log(v/lo))):.3f}/{100*np.mean(np.abs(np.log(v/lo))<.0953):.0f}%' for k,v in preds.items())
    print(f'{cid:>6s} {int(obs.sum()):7d} {kc:>5s} {g:11.2f} [{np.percentile(lo,10):5.2f},{np.percentile(lo,90):5.2f}] | {s}')
