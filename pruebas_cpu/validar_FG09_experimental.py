"""Replay de FG09 sobre la ráfaga 803 y pruebas del menú, inicio y cortes."""
import os
from pathlib import Path
import shutil
import subprocess
import sys

HERE = Path(__file__).resolve().parent


def compile_replay(repo, experiment, work):
    base = repo / "pruebas/replay_cpu"
    source = (base/"replay.cpp").read_text()
    prefix = source.split("// ---------------------------------------------------------------- utilidades de prueba",1)[0]
    # FG09 no usa descriptores de LPP, BIDIR ni correspondencia P→C de las versiones posteriores.
    removed = ("    sShK.make", "    sN0.make", "    sOwnC.assign", "    sCS[0].make",
               "    sShK.rw", "    sLppC.rw", "    ownC.data", "    covP.data", "    sCS[0].rw")
    prefix="\n".join(line for line in prefix.splitlines() if not line.startswith(removed)) + "\n"
    prefix=prefix.replace("    for (int s = 0; s < 2; s++) { sColor[s].make",
                          "    sRes.make(W, H);\n    for (int s = 0; s < 2; s++) { sColor[s].make")
    prefix=prefix.replace("static int Zw = 0, Zh = 0, hw, hh, ew, eh, qw, qh, nw, nh;",
                          "static int Zw = 0, Zh = 0, hw, hh, ew, eh;")
    prefix=prefix.replace(" ew = (W + 7) / 8; eh = (H + 7) / 8; qw = (hw + 1) / 2; qh = (hh + 1) / 2;\n    nw = (W + 31) / 32; nh = (H + 31) / 32;",
                          " ew = (W + 7) / 8; eh = (H + 7) / 8;")
    prefix=prefix.replace("static Store<float4> sColor[2], sClean[2], sHalf[2], sLp[2], sRes, sLppC;",
                          "static Store<float4> sColor[2], sClean[2], sHalf[2], sLp[2], sRes;")
    prefix=prefix.replace(", sShK, sQa, sQb, sQc, sQd, sShZ, sShF, sN0, sN1, sShL, sLppD;", ";")
    prefix="\n".join(line for line in prefix.splitlines() if not line.startswith(
        ("static std::vector<uint64_t> sOwn", "static Store<uint> sDonR", "static Store<uint> sCS"))) + "\n"
    prefix=prefix.replace("int g_splatJ = -1;", "")
    prefix=prefix.replace("static void bindAll(int i) {",
                          """#ifdef FG30_FRAME_VOTE
static Store<uint> sFrameDecision;
#endif
static void bindAll(int i) {
#ifdef FG30_FRAME_VOTE
    if (sFrameDecision.v.empty()) sFrameDecision.make(1, 1);
    sFrameDecision.rw(frameDecision);
#endif
""")
    (work/"replay.cpp").write_text(prefix + (HERE/"replay_FG09_main.cpp").read_text())
    shutil.copyfile(base/"hlslgpu.h",work/"hlslgpu.h")
    translator=(base/"hlsl2cpp_b1.py").read_text().split("# instrumentacion de la carrera",1)[0]
    (work/"translate.py").write_text(translator + '\nprint(\'#include "hlslgpu.h"\\n\' + s)\n')
    with (work/"fg17.cpp").open("w") as translated:
        subprocess.run([sys.executable,"-I",work/"translate.py",experiment/"src/deltanova.hlsl"],
                       stdout=translated, check=True)
    binary=work/"replay"
    subprocess.run(["g++","-std=c++20","-O2","-ffp-contract=off","-march=x86-64","-o",binary,work/"replay.cpp"],check=True)
    return binary


def replay(binary, plan, output, mode, z_valid=True, phase=None):
    output.mkdir()
    env=dict(os.environ,FG09_MODE=str(mode),FG09_DEPTH="1" if z_valid else "0")
    if phase is not None:
        env.update(FG09_PHASE=str(phase))
    subprocess.run([binary,plan,output],check=True,env=env)


def guard_fixtures(session, binary):
    import numpy as np
    work=session/"guard_fixtures"
    work.mkdir()
    w,h=320,192
    x,y=np.meshgrid(np.arange(w),np.arange(h))
    encode=lambda r,g,b: (r|(g<<10)|(b<<20)|0xc0000000).astype("<u4")
    clean=encode(120+x//4,150+y//4,190+x//3)
    hud1=encode(400+x%51,420+y%49,330+(x+y)%59)
    hud2=encode(530+(x+y)%71,460+x%55,510+y%73)
    base_motion=np.zeros((h,w,2),dtype="<f2")
    sharp=base_motion.copy()
    sharp[...,0]=np.float16(.59)
    depth=np.full((h,w),.016,dtype="<f4")
    for name,a in (("clean",clean),("hud1",hud1),("hud2",hud2),("still",base_motion),("cut",sharp),("depth",depth)):
        a.tofile(work/f"{name}.bin")

    def plan(name, lines):
        constants=["00000000"]*16
        constants[:8]=[f"{w:08x}",f"{h:08x}","3f800000","3f800000"] + ["3f800000"]*4
        constants[9]="00000001"  # Profundidad invertida.
        constants[11]="00000001" # RGB10 de prueba.
        path=work/f"{name}.txt"
        path.write_text(f"{w} {h} {w} {h}\n"+" ".join(constants)+"\n2\n"
                        +"\n".join(" ".join(str(work/f"{i}.bin") for i in row) for row in lines)+"\n")
        return path

    plain=(("hud1","clean","still","depth"),("hud2","clean","still","depth"))
    for name, frames, z_valid, expected in (
        ("menu_con_profundidad",plain,True,hud2),
        ("inicio_sin_profundidad",plain,False,hud2),
        ("corte_sin_reset",(("clean","clean","still","depth"),("hud2","hud2","cut","depth")),True,hud2),
    ):
        out=work/name
        replay(binary, plan(name,frames), out, 6,z_valid)
        returned=np.fromfile(out/"out_1.raw","<u4").reshape(h,w)
        assert np.array_equal(returned,expected), name
        assert not np.fromfile(out/"mask_1.raw","u1").any(), name
        print(f"{name}: imagen real idéntica, sin marca de diagnóstico.",flush=True)


def figures(capture, base, fixed, output):
    import numpy as np
    from PIL import Image, ImageDraw, ImageFont
    from io_803 import raw, draw_panels, gradient_error
    gray = np.float32(round(.51 * 1023))   # RGB10 PQ de la ráfaga 803, como en paintSilhouetteDebug.
    zones=(
        ("Contorno delantero",(630,860,850,1040),((645,905),(651,925),(670,948),(699,965),(730,970),(760,963),(791,947))),
        ("Contorno trasero",(1080,975,1300,1155),((1101,1030),(1114,1047),(1142,1065),(1177,1076),(1212,1074),(1243,1062),(1270,1046))),
    )
    rows=[]
    mask=np.memmap(fixed/"mask_2.raw",dtype="u1",mode="r",shape=(1440,2560))
    for name,box,points in zones:
        p,c=[raw(capture/f"DeltaLS_rafaga_803_{i:02}.raw",box) for i in (4,9)]
        old,new=(raw(folder/"out_2.raw",box) for folder in (base,fixed))
        x0,y0,x1,y1=box
        selected=np.asarray(mask[y0:y1,x0:x1],dtype=bool)
        mark=Image.new("1",(x1-x0,y1-y0))
        ImageDraw.Draw(mark).line([(x-x0,y-y0) for x,y in points],fill=1,width=32)
        compare=np.array(mark)&(np.max(np.abs(p-c),axis=2)<=100)
        ref=.5*(p+c)
        before,after=(gradient_error(frame,ref,compare) for frame in (old,new))
        assert after < before, (name, before, after)
        print(f"{name}: error de borde RGB10 {before:.3f} → {after:.3f}. "
              f"Zona protegida {np.count_nonzero(selected)}/{selected.size} px.",flush=True)
        rows.append((name,(("FG11 original",old),("FG11 experimental",new),
                           ("Vista 7",np.where(selected[...,None],gray,new)))))
    draw_panels(rows,output/"FG11_contornos_803.png",2)
    rows=[]
    saved=[]
    box=(530,760,1670,1160)
    for i,slot in enumerate((4,9,14,19),1):
        old,new=(raw(folder/f"out_{i}.raw",box) for folder in (base,fixed))
        real=raw(capture/f"DeltaLS_rafaga_803_{slot:02}.raw",box)
        x0,y0,x1,y1=box
        full_mask=np.memmap(fixed/f"mask_{i}.raw",dtype="u1",mode="r",shape=(1440,2560))
        selected=np.asarray(full_mask[y0:y1,x0:x1], dtype=bool)
        if i==2:
            demo=np.where(selected[...,None],gray,new)
            draw_panels([("Cobertura de silueta / interpolado 2",(
                ("FG11 experimental",new),("Vista 7",demo)))],output/"FG11_cobertura_803.png",1)
        rows.append((f"Captura 803 / interpolado {i}", tuple((label,pixels[::2,::2]) for label,pixels in (
            ("Fotograma real",real),("FG11 original",old),("FG11 experimental",new)))))
        saved.append(str(int(np.count_nonzero(full_mask))))
    draw_panels(rows,output/"FG11_secuencia_803.png",1)
    print("Píxeles marcados por la vista 7 en cada interpolado:",", ".join(saved),flush=True)


def main(repo, experiment, capture, output):
    session=Path(os.environ["TMPDIR"])
    assert session.parent==Path("/mnt/juegos-linux/DeltaFG-temp")
    work=session/"bin"
    work.mkdir()
    output.mkdir(parents=True,exist_ok=True)
    binary=compile_replay(repo,experiment,work)
    guard_fixtures(session,binary)
    from io_803 import make_plan
    plan=make_plan(session,capture,output)
    base,fixed=(session/name for name in ("base","amplia"))
    replay(binary,plan,base,0)
    replay(binary,plan,fixed,6)
    figures(capture,base,fixed,output)
    # Verifica dos salidas de la fase 1/4 con historia de movimiento válida.
    phase=session/"fase1de4"
    brief=session/"plan_corto.txt"
    lines=plan.read_text().splitlines()
    brief.write_text("\n".join([*lines[:2], "3", *lines[3:6]]) + "\n")
    replay(binary,brief,phase,6,phase=1)
    assert len(list(phase.glob("out_*.raw")))==2
    print("Dos interpolados válidos también en la fase 1/4.",flush=True)


if __name__=="__main__":
    main(*(Path(p).resolve() for p in sys.argv[1:]))
