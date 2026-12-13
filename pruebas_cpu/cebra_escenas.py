"""Genera los cuadros reales de las maquetas de paso de cebra."""
import numpy as np

def make_fixture(path, dx, spacing, offset):
    w, h = 512, 288
    x, y = np.meshgrid(np.arange(w, dtype=np.float32), np.arange(h, dtype=np.float32))
    shift = dx + (y / h - .5) * 13

    def road(world):
        bars = abs((world + .16 * y + offset) % spacing - .5 * spacing)
        paint = np.clip(.26*spacing + .5 - bars, 0, 1)
        grain = 4 * np.sin(world*.32+y*1.06) + 3 * np.cos(world*.87-y*.81)
        pavement = np.array([255, 268, 326], dtype=np.float32) + grain[...,None]
        stripes = np.array([716, 725, 764], dtype=np.float32)
        values = np.round(pavement * (1-paint[...,None]) + stripes * paint[...,None]).astype("<u4")
        return (values[...,0] | (values[...,1]<<10) | (values[...,2]<<20) | 0xc0000000).astype("<u4")

    depth = (0.010 + y*.00004).astype("<f4")
    motion = np.stack((shift / w, np.zeros_like(x)),axis=-1).astype("<f2")
    depth.tofile(path/"depth")
    motion.tofile(path/"motion")
    for name,frame in (("p",road(x)),("c",road(x+shift))):
        frame.tofile(path/name)
    constants = [f"{w:08x}", f"{h:08x}"] + ["3f800000"]*6 + [0,1,0,1,1,1,1,0]
    words = [f"{a:08x}" if isinstance(a,int) else a for a in constants]
    plan = path/"plan.txt"
    with plan.open("w") as out:
        print(w,h,w,h,file=out)
        print(*words,file=out)
        print(2,file=out)
        for name in ("p","c"):
            print(path/name,path/name,path/"motion",path/"depth",file=out)
    return plan,road(x+.5*shift)
