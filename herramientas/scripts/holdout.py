"""holdout.py run id... : TRAY frente a la lambda observada por C (celdas calibradas por VELP; TRAY sin efecto alli)"""
import sys, numpy as np
run=sys.argv[1]; tot=[]
for cid in sys.argv[2:]:
    d=f'/home/claude/runs/{run}/{cid}'
    a=np.fromfile(f'{d}/ins0_1.raw','<u4'); b=np.fromfile(f'{d}/ins1_1.raw','<u4')
    obs=((a&1)==0)&((a>>7)&1==1)
    tr=(a&1)==1; trc=tr&(((a>>1)&3)==3)
    nb=int((trc&(((a>>7)&1)==1)).sum())
    n=int(obs.sum())
    line=f'{cid:>6s} TRAY calibradas {int(trc.sum()):7d}, de ellas con nBad>nGood (C contradice la recta; TRAY se lo salta) {nb:6d}'
    if n==0: print(line,'| sin celdas observadas'); continue
    lo=(a[obs]>>16)/1000.; lt=(b[obs]&65535)/1000.; mv=((a[obs]>>1)&1)==1
    eff=np.where(mv&(np.abs(lt-1)>.05),lt,1.0)          # lo que TRAY usaria (1 = recta, como sin calibrar)
    rej=mv&(np.abs(lt-1)>.05)&((lt<.25)|(lt>3.2))
    eT=np.abs(np.log(eff/lo)); e1=np.abs(np.log(1/lo))
    act=mv&(np.abs(lt-1)>.05)&~rej
    print(line)
    print(f'        observadas por C {n:7d}: TRAY actuaria en {100*act.mean():.1f}% (rechazaria {100*rej.mean():.1f}%).'
          f' Error |log| mediana: TRAY {np.median(eT[~rej]):.3f}  recta {np.median(e1[~rej]):.3f};'
          f' dentro de 10%: TRAY {100*np.mean(eT[~rej]<.0953):.1f}%  recta {100*np.mean(e1[~rej]<.0953):.1f}%')
    if act.any():
        print(f'        solo donde TRAY actua ({int(act.sum())}): mediana TRAY {np.median(eT[act]):.3f} recta {np.median(e1[act]):.3f};'
              f' TRAY mejor que la recta {100*np.mean(eT[act]<e1[act]):.1f}%, peor {100*np.mean(eT[act]>e1[act]):.1f}%;'
              f' falso certificado (TRAY lejos >25% de lo observado) {100*np.mean(eT[act]>.223):.1f}%')
