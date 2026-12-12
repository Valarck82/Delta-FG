import sys, numpy as np, os
def ld(d,k,i): return np.fromfile(f'{d}/ins{k}_{i}.raw','<u4').reshape(1440,2560)
rutas=['-','mezcla','FRANJA','HOLES','fl&4','silueta','SXDSUAVE','HUD24','LPP']
def rd(p):
    v=np.fromfile(p,'<u4').reshape(1440,2560); return np.stack([v&1023,(v>>10)&1023,(v>>20)&1023],-1).astype(np.float32)
def stats(name,d,i,ref=None):
    a=ld(d,0,i); b=ld(d,1,i); full=(a>>31)==0; n=full.sum()
    T=b&15; W=((b>>8)&255)/255; U=((b>>16)&255)/255; I=((b>>24)&255)/255
    luz=(a&1)>0; hud=(a&2)>0; hole=(a&4)>0; vo=(a&8)>0; vu=(a&16)>0; geo=(a&32)>0; fine=(a&64)>0
    r={k:100*((T==j)&full).sum()/n for j,k in enumerate(rutas) if j>0 and ((T==j)&full).sum()>0}
    line=f'{name:18s} ruta final %: '+' '.join(f'{k} {v:.2f}' for k,v in r.items())
    line+=f' | LUZ24 {100*(luz&full).mean()/max(full.mean(),1e-9):.2f}% HUD24 {100*hud.mean():.2f}%'
    line+=f' | LUZ24∩hueco {(luz&hole).sum()} (final HOLES {(luz&(T==3)).sum()})'
    c1=vo&~luz&full&(U*I>1/255); line+=f' | C1 vetoO sin LUZ24 con U·inner>0: {c1.sum()}'
    line+=f' | geoOnly {100*(geo&full).sum()/n:.2f}% con U>0 tras suavizado {(geo&(U>0)).sum()} | fina {(fine&full).sum()}'
    print(line)
    if ref is not None:
        out=rd(f'{d}/out_{i}.raw'); e=np.abs(out-ref).max(-1)
        for j,k in enumerate(rutas):
            m=(T==j)&full
            if j>0 and m.sum()>200: print(f'{"":18s}   error medio en ruta {k}: {e[m].mean():.2f} ({m.sum()} px)')
        m=luz&full; print(f'{"":18s}   error LUZ24 {e[m].mean():.2f}  resto {e[full&~luz&(np.arange(1440)[:,None]>400)].mean():.2f}')
        m=luz&hole
        if m.sum(): print(f'{"":18s}   error LUZ24∩hueco {e[m].mean():.2f} ({m.sum()} px)')
for arg in sys.argv[1:]:
    if arg.startswith('B:'):
        sc=arg[2:]
        for i in (1,2,3):
            ref=rd(f'/home/claude/banco24/{sc}/ref_{i}.raw'); stats(f'{sc}{i}',f'/home/claude/runs24/ins24/{sc}',i,ref)
    else:
        stats(arg,f'/home/claude/runs/ins24/{arg}',1)
