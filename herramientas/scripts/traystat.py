"""traystat.py run id... : estadistica por celda de P de TRAY (instray.py)"""
import sys, numpy as np
run=sys.argv[1]
END=['tau','prof','sentido','pantalla','?','vel0']
for cid in sys.argv[2:]:
    d=f'/home/claude/runs/{run}/{cid}'
    a=np.fromfile(f'{d}/ins0_1.raw','<u4'); b=np.fromfile(f'{d}/ins1_1.raw','<u4')
    same=(np.fromfile(f'{d}/out_1.raw','<u4')!=np.fromfile(f'/home/claude/runs/k27s/{cid}/out_1.raw','<u4')).sum()
    e=(a&1)==1; n=int(e.sum())
    if n==0: print(cid,'sin celdas TRAY', 'difs vs k27s',same); continue
    oc=(a>>1)&3; en=(a>>3)&7; ex=(a>>6)&1; non=(a>>8)&31; cls=(a>>13)&3; st=(a>>15)&1; lam=(a>>16)/1000.
    perp=(b&65535).astype(float); offd=(b>>16).astype(float)
    print(f'== {cid}: {n} celdas entran en TRAY (difs instrumentado vs k27s: {same})')
    for o,name in [(1,'sin cambio'),(2,'rechazada (return)'),(3,'calibrada')]:
        m=e&(oc==o); k=int(m.sum())
        if k==0: continue
        ends=' '.join(f'{END[j]}:{100*np.mean(en[m]==j):.0f}%' for j in range(6) if np.any(en[m]==j))
        s=f'  {name:18s} {k:7d} ({100*k/n:5.1f}%)  fin[{ends}] pasos agotados {100*ex[m].mean():.0f}%  pasos en su superficie med {np.median(non[m]):.0f}'
        if o!=1: s+=f'  lambda med {np.median(lam[m]):.2f} [{np.percentile(lam[m],5):.2f},{np.percentile(lam[m],95):.2f}]'
        s+=f'  resid.perp med {np.median(perp[m]):.0f} p95 {np.percentile(perp[m],95):.0f} px  fuera de superficie med {np.median(offd[m]):.0f} p95 {np.percentile(offd[m],95):.0f} px'
        print(s)
        if o==3:
            mm=m&(st==1)
            print(f'    calibradas que llegan a la prueba de destino {int(mm.sum())}: clase1 {int((mm&(cls==1)).sum())} clase2 {int((mm&(cls==2)).sum())} rechazadas(0) {int((mm&(cls==0)).sum())}')
            for lo,hi in [(0,10),(10,50),(50,200),(200,1e9)]:
                q=m&(perp>=lo)&(perp<hi); print(f'    resid.perp [{lo},{hi}) px: {int(q.sum())}')
