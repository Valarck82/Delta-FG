"""Mide las salidas del banco GPU de cada variante contra la referencia del juego.

Entrada: la carpeta del banco (label_k.raw) y, en el entorno, MANIFIESTO (txt de la ráfaga) y SALIDA.
Salida: SALIDA/<ráfaga>.csv y recortes JPG. Memoria: una pareja a la vez, ~0,6 GB.
"""
import csv, os, sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates, minimum_filter, maximum_filter, binary_opening

W, H = 2560, 1440
work = Path(sys.argv[1]); man = Path(os.environ["MANIFIESTO"]); out = Path(os.environ["SALIDA"])
burst = man.stem.split("_")[-1]
slots = {}
for line in man.read_text().splitlines():
    if line.startswith("slot "):
        info = dict(it.split("=", 1) for it in line.split()[2:])
        slots[(int(info["pair"]), info["kind"])] = man.parent / info["file"]

def rgb(path):
    v = np.fromfile(path, np.uint32, W * H).reshape(H, W)
    return np.stack([v & 1023, (v >> 10) & 1023, (v >> 20) & 1023], -1).astype(np.float32)

def mv(path):
    m = np.fromfile(path, np.float16).reshape(720, 1280, 2).astype(np.float32)
    return np.repeat(np.repeat(m, 2, 0), 2, 1) * 2

yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
def warp(img, dx, dy):
    return np.stack([map_coordinates(img[..., c], [yy + dy, xx + dx], order=1, mode="nearest") for c in range(3)], -1)

# Aro holográfico del manillar y franja roja del neumático (cajas medidas en las ráfagas de la Unificada).
ARO = {"5654": (1440, 680, 200, 170), "5866": (1440, 620, 200, 170)}
FRANJA = {"5654": (1140, 840, 200, 280), "5792": (1100, 820, 320, 330), "5879": (1100, 820, 320, 330)}
BANDAS = [(720, 1240), (1240, 1440)]
def red(a): return (a[..., 0] > 450) & (a[..., 1] < 350) & (a[..., 0] > 1.8 * a[..., 2])

labels = sorted({p.name.rsplit("_", 1)[0] for p in work.glob("*_*.raw")})
pairs = sorted({int(p.stem.rsplit("_", 1)[1]) for p in work.glob("base_*.raw")})
rows = []
out.mkdir(parents=True, exist_ok=True)
for k in pairs:
    P = rgb(slots[(k - 1, "real_hud")]); C = rgb(slots[(k, "real_hud")])
    hud = (np.abs(C - rgb(slots[(k, "real")])).max(-1) > 8) | (np.abs(P - rgb(slots[(k - 1, "real")])).max(-1) > 8)
    m = mv(slots[(k, "movimiento")])
    rC = warp(C, -.5 * m[..., 0], -.5 * m[..., 1]); rP = warp(P, .5 * m[..., 0], .5 * m[..., 1])
    agree = np.abs(rC - rP).max(-1) < 60
    lo = np.minimum(rC, rP); hi = np.maximum(rC, rP); del rC, rP
    lo = np.stack([minimum_filter(lo[..., c], 5) for c in range(3)], -1)
    hi = np.stack([maximum_filter(hi[..., c], 5) for c in range(3)], -1)
    st = (P + C) / 2
    coin = np.abs(P - C).max(-1) < 60   # P y C iguales en el mismo sitio: raya que avanzó justo una separación
    # Banda de salida: el punto de C sale por el borde (C no sirve de referencia, la ventana de C se recorta).
    # Ahí solo vale P llevado por su movimiento.
    yC = yy - .5 * m[..., 1]; xC = xx - .5 * m[..., 0]; yP = yy + .5 * m[..., 1]; xP = xx + .5 * m[..., 0]
    inC = (yC >= 0) & (yC <= H - 1) & (xC >= 0) & (xC <= W - 1)
    inP = (yP >= 0) & (yP <= H - 1) & (xP >= 0) & (xP <= W - 1)
    salida = ~inC & inP
    rPs = warp(P, .5 * m[..., 0], .5 * m[..., 1])
    loP = np.stack([minimum_filter(rPs[..., c], 5) for c in range(3)], -1)
    hiP = np.stack([maximum_filter(rPs[..., c], 5) for c in range(3)], -1); del rPs
    base = rgb(work / f"base_{k}.raw")
    juego = slots.get((k, "inventada"))
    sanity = float(np.abs(base - rgb(juego)).mean()) if juego and juego.is_file() else -1
    for lab in labels:
        G = base if lab == "base" else rgb(work / f"{lab}_{k}.raw")
        bad = agree & (np.maximum(lo - G, G - hi).max(-1) > 120)
        bad = binary_opening(bad, np.ones((3, 3))) & ~hud
        quieto = bad & (np.minimum.reduce([np.abs(G - st).max(-1), np.abs(G - P).max(-1), np.abs(G - C).max(-1)]) < 60)
        row = {"rafaga": burst, "pareja": k, "variante": lab, "base_vs_juego": round(sanity, 2),
               "cambia_vs_base": int((np.abs(G - base).max(-1) > 24).sum())}
        for y0, y1 in BANDAS:
            row[f"rotos_{y0}_{y1}"] = int(bad[y0:y1].sum()); row[f"quietos_{y0}_{y1}"] = int(quieto[y0:y1].sum())
        # Mismas bandas sin la banda de salida, y la banda de salida medida solo contra P.
        dentro = bad & inC & inP
        for y0, y1 in BANDAS:
            row[f"rotos_dentro_{y0}_{y1}"] = int(dentro[y0:y1].sum())
        row["rotos_coinc_abajo"] = int((dentro & coin)[720:].sum())
        row["rotos_nocoinc_abajo"] = int((dentro & ~coin)[720:].sum())
        badx = salida & (np.maximum(loP - G, G - hiP).max(-1) > 120)
        badx = binary_opening(badx, np.ones((3, 3))) & ~hud
        row["salida_px"] = int((salida & ~hud).sum())
        row["rotos_salida"] = int(badx.sum())
        row["quietos_salida"] = int((badx & (np.minimum(np.abs(G - P).max(-1), np.abs(G - C).max(-1)) < 60)).sum())
        for name, boxes in (("aro", ARO), ("franja", FRANJA)):
            if burst in boxes:
                x, y, w, h = boxes[burst]; sl = (slice(y, y + h), slice(x, x + w))
                fixed = red(P[sl]) & red(C[sl])
                row[f"{name}_quieto_px"] = int(fixed.sum())
                row[f"{name}_conservado"] = int((fixed & (np.abs(G[sl] - st[sl]).max(-1) < 80)).sum())
                row[f"{name}_rojo_fuera"] = int((red(G[sl]) & ~red(P[sl]) & ~red(C[sl])).sum())
        rows.append(row)
        if k in (2, 4):
            Image.fromarray((G[1000:1440, 0:2560] / 4).astype(np.uint8)).resize((1280, 220)).save(
                out / f"{burst}_p{k}_{lab}_abajo.jpg", quality=80)
            for name, boxes in (("aro", ARO), ("franja", FRANJA)):
                if burst in boxes:
                    x, y, w, h = boxes[burst]
                    Image.fromarray((G[y:y + h, x:x + w] / 4).astype(np.uint8)).resize((w * 2, h * 2), Image.NEAREST).save(
                        out / f"{burst}_p{k}_{lab}_{name}.png")
        if G is not base: del G
keys = list(dict.fromkeys(key for r in rows for key in r))
with open(out / f"{burst}.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=keys); w.writeheader(); w.writerows(rows)
print("medido", burst, "->", out / f"{burst}.csv")
