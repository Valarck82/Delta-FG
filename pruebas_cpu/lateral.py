"""Prueba a 2× con trayectoria conocida, oclusiones laterales y pintura móvil."""
import json
import os
from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import binary_dilation, binary_erosion
from cebra_escenas import make_fixture
from validar_FG09_experimental import compile_replay, guard_fixtures, replay

W, H = 400, 240
Y, X = np.indices((H, W), dtype=np.float32)
SCENES = {
    'paso_derecha': (74, -26, 20, 20),
    'paso_izquierda': (-74, 26, -20, -20),
    'giro_derecha': (94, -44, 8, -12),
    'giro_izquierda': (-94, 44, -8, 12),
    'lateral_derecha': (0, 0, 44, 44),
    'lateral_izquierda': (0, 0, -44, -44),
    'cambio_sentido': (0, 0, -40, 40),
    'seguimiento': (66, -20, 0, 0),
}

def layers(t, scene):
    vx, vy, dx, history = scene
    x = X - W/2 + (t-.5)*dx
    y = Y - H/2
    head = x*x + (y+64)**2 < 28**2
    torso = (abs(x) < 21+.15*(y+12)) & (y>-42) & (y<51)
    limbs = ((abs(abs(x)-14)<7) & (y>40) & (y<96)) | ((abs(abs(x)-36-y*.17)<5) & (y>-36) & (y<20))
    actor = head | torso | limbs
    body = np.where(head[...,None], (735,790,920), (795,105,165)).astype('f4')
    body[limbs]=(126,114,179)
    body += (9*np.sin(x*.6+y*.09))[...,None]
    u, v = X+(t-.5)*vx, Y+(t-.5)*vy
    stripes = np.abs((u+v*.35)%51-25.5) < 13
    yellow = np.abs((v-.55*u)%83-41.5) < 5
    pavement = np.array([302,338,392])+ (7*np.sin(.62*u+.53*v))[...,None]
    road = np.where(stripes[...,None],(889,882,913),pavement)
    road[yellow]=(956,745,265)
    depth = np.where(actor,.026,.011).astype('<f4')
    motion = np.stack([np.where(actor,history if t==0 else dx,vx)/W,np.where(actor,0,vy)/H],axis=2).astype('<f2')
    return np.rint(np.where(actor[...,None],body,road)).astype('i4'), motion, depth, actor

def pack(rgb):
    rgb = rgb.astype('<u4')
    return (rgb[...,0] | (rgb[...,1]<<10) | (rgb[...,2]<<20) | 0xc0000000).astype('<u4')

def unpack(raw):
    return np.stack([(raw >> i)&1023 for i in (0,10,20)],-1).astype('i4')

def generate(folder, scene):
    plan=folder/'plan.txt'
    with plan.open('w') as handle:
        print(W,H,W,H,file=handle)
        words=[W,H]+[0x3f800000]*6+[0,1,0,2,1,0,1,0x1100]
        print(*(f'{n:08x}' for n in words),file=handle)
        print(2,file=handle)
        for i in (0,1):
            image, motion, depth, _ = layers(i,scene)
            paths=[folder/f'{i}_{k}.raw' for k in ('color','vector','z')]
            for data,path in zip((pack(image),motion,depth),paths):
                data.tofile(path)
            print(paths[0],*paths,file=handle)
    return plan

def run(repo, control, out):
    tmp=Path(os.environ['TMPDIR'])
    assert tmp.parent == Path('/mnt/juegos-linux/DeltaFG-temp')
    source=Path(__file__).resolve().parents[1]
    out.mkdir(exist_ok=True)
    binaries={}
    for key,root in [('control',control),('variante',source)]:
        build=tmp/key
        build.mkdir()
        binaries[key]=compile_replay(repo,root,build)
    guard_fixtures(tmp,binaries['variante'])
    def compare(plan, mode):
        results=[]
        for key,exe in binaries.items():
            folder=plan.parent/f'{key}-{mode}'
            replay(exe,plan,folder,mode)
            results.append(np.fromfile(folder/'out_1.raw','<u4'))
        return results
    stats={}
    for i,args in enumerate(((45,48,3),(-51,52,23),(35,42,16),(-63,62,4),(72,63,14),(-22,44,19))):
        work=tmp/f'cebra{i}'
        work.mkdir()
        plan, expected=make_fixture(work,*args)
        for mode in (0,6):
            a,b=compare(plan,mode)
            # La cobertura geométrica también se usa al apagar Silueta. Mide ambos modos contra el centro real.
            stats[f'cebra_{i}_{mode}']={'cambios':int((a!=b).sum()),'error':[float(abs(unpack(q)-unpack(expected.ravel())).mean()) for q in (a,b)]}
    image=Image.new('RGB',(3*W,4*(H+24)),'#14181c')
    draw=ImageDraw.Draw(image)
    for i,(name,scene) in enumerate(SCENES.items()):
        folder=tmp/name
        folder.mkdir()
        plan=generate(folder,scene)
        reference,_,_,actor=layers(.5,scene)
        before,after=[unpack(v.reshape(H,W)) for v in compare(plan,6)]
        core=binary_erosion(actor,iterations=2)
        road=binary_dilation(actor,iterations=42) & ~binary_dilation(actor,iterations=2)
        edge=~core & binary_dilation(actor,iterations=2)
        stats[name]={}
        for zone,group in [('personaje',core),('asfalto',road),('contorno',edge)]:
            errors=[abs(img-reference).max(2)[group] for img in (before,after)]
            stats[name][zone]=[{'media':round(float(e.mean()),3),'fuertes':int((e>120).sum())} for e in errors]
        print(name,stats[name],flush=True)
        if i in (0,2,4,6):
            for j,(label,pixels) in enumerate(zip(('Control','Variante','Referencia'),(before,after,reference))):
                y=(i//2)*(H+24)
                draw.text((j*W+8,y+4),name+' / '+label,fill='white')
                image.paste(Image.fromarray(np.rint(pixels*255./1023).clip(0,255).astype('u1')),(j*W,y+24))
    image.save(out/'lateral.png')
    (out/'lateral.json').write_text(json.dumps(stats,indent=2)+'\n')

if __name__=='__main__':
    run(*(Path(a).resolve() for a in sys.argv[1:]))
