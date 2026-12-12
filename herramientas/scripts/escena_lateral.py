#!/usr/bin/env python3
"""Banco FG26: moto vista de lado (camara que la sigue), fondo que pasa deprisa, ruedas que giran con vectores de giro,
postes finos delante de una fachada, y velocidad de la camara distinta en cada intervalo (P-1->P no es P->C).
Referencia exacta en t = n - 0.5 (velocidad constante dentro de cada intervalo) y mascaras para las metricas:
objeto (moto), postes, zona de una sola imagen (el fondo que solo ve P o solo ve C) y zona que no ve ninguna.
Uso: escena_lateral.py <dir_raiz> [escena ...]"""
import numpy as np, struct, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / 'scripts24'))
from escena_moto import pack, vnoise, fbits

W, H = 2560, 1440
RW, RH = 1506, 847
YH, F, HC, CX = 420.0, 1500.0, 1.2, 1280.0
ZB, ZWALL, ZPOLE = 2.4, 15.0, 6.0

SCENES = {
    # d: avance de la camara por intervalo (m); la razon entre intervalos es lo que VELP calibra
    'lateral':   dict(d=[.75, .62, .80, .55, .70], poles=True),
    'lat_const': dict(d=[.70, .70, .70, .70, .70], poles=True),
    'lat_lenta': dict(d=[.12, .10, .13, .09, .11], poles=True),
}


def cam(t, sc):
    """posicion de la camara en t (lineal dentro de cada intervalo)"""
    d = sc['d']; i = int(np.floor(t)); f = t - i
    if t < 0: return t * d[0]
    s = sum(d[1:i + 1]) if i >= 1 else 0.0
    return s + f * (d[i + 1] if i + 1 < len(d) else d[-1])


def bike_off(t):
    return np.array([3.0 * np.sin(.9 * t), 1.5 * np.sin(1.3 * t)], np.float32)


WHEELS = [(820.0, 1050.0), (1600.0, 1050.0)]
RT, RR, RHUB = 120.0, 86.0, 24.0


def wheel_angle(t, sc):
    return .7 * cam(t, sc) / .75


def bike(x, y, t, sc):
    """mascara, color y vector (a t-1) de la moto"""
    o = bike_off(t); o1 = bike_off(t - 1)
    th, th1 = wheel_angle(t, sc), wheel_angle(t - 1, sc)
    m = np.zeros(x.shape, bool); col = np.zeros(x.shape + (3,), np.float32); mv = np.zeros(x.shape + (2,), np.float32)
    bx, by = x - o[0], y - o[1]
    body = (bx > 760) & (bx < 1680) & (by > 800) & (by < 960) & ~(((bx - 1210) / 260) ** 2 + ((by - 1000) / 90) ** 2 < 1)
    rider = ((bx - 1180) / 95) ** 2 + ((by - 700) / 135) ** 2 < 1
    fork = (np.abs((bx - 820) - (by - 1050) * -.25) < 16) & (by > 830) & (by < 1050)
    sw = (np.abs((by - 1050) - (bx - 1600) * .12) < 14) & (bx > 1380) & (bx < 1600)
    sh = .5 + .5 * vnoise(bx / 7.0, by / 7.0, 11)
    for mm, c in [(body, (.55, .08, .10)), (rider, (.42, .30, .62)), (fork, (.70, .70, .74)), (sw, (.62, .10, .12))]:
        col[mm] = np.array(c, np.float32) * (.8 + .4 * sh[mm][:, None]); m |= mm
    mv[m] = o1 - o
    for (cx, cy) in WHEELS:
        dx, dy = bx - cx, by - cy
        r = np.hypot(dx, dy); w = r < RT
        if not w.any(): continue
        ph = np.arctan2(dy, dx); a = ph - th   # angulo del material
        tire = w & (r >= RR)
        tread = tire & (r > RT - 18) & (np.sin(14 * a) > .2)
        rim = w & (r < RR) & (r >= RHUB)
        spoke = rim & (np.abs(((a + np.pi / 5) % (2 * np.pi / 5)) - np.pi / 5) * r < 9)
        c = np.zeros(x.shape + (3,), np.float32)
        c[tire] = (.07, .07, .08); c[tread] = (.20, .20, .22)
        c[rim] = (.18, .18, .20); c[spoke] = (.80, .80, .84)
        c[w & (r < RHUB)] = (.55, .55, .58)
        c[w] *= (.85 + .3 * sh[w])[:, None]
        col[w] = c[w]; m |= w
        # vector de giro: el punto del material en t-1 (centro movido por el balanceo)
        xp = cx + o1[0] + r * np.cos(a + th1); yp = cy + o1[1] + r * np.sin(a + th1)
        mv[w] = np.stack([xp - x, yp - y], -1)[w]
    return m, col, mv


def poles_mask(x, y, t, sc):
    s = cam(t, sc)
    Xw = (x - CX) * ZPOLE / F + s
    yb = YH + F * HC / ZPOLE
    return (np.mod(Xw, 4.0) < .14) & (y < yb)


def scene(x, y, t, sc):
    s, s1 = cam(t, sc), cam(t - 1, sc)
    rgb = np.zeros(x.shape + (3,), np.float32); clo = np.zeros(x.shape, np.float32); mv = np.zeros(x.shape + (2,), np.float32)
    g = y > YH
    Z = np.where(g, F * HC / np.maximum(y - YH, 1e-3), ZWALL)
    Z = np.minimum(Z, ZWALL)
    gr = g & (Z < ZWALL)
    Xw = (x - CX) * Z / F + s
    # suelo: asfalto + paso de cebra (barras en X entre Z 2,7 y 6)
    n = (vnoise(Xw / .03, Z / .03, 1) - .5) * .16 + (vnoise(Xw / .12, Z / .12, 2) - .5) * .10 + (vnoise(Xw / .9, Z / .9, 3) - .5) * .06
    base = .32 + n
    asph = np.stack([base, base, base * 1.05], -1)
    zebra = (np.mod(Xw, 1.0) < .5) & (Z > 2.7) & (Z < 6.0)
    asph[zebra] = (.86, .86, .84) + (n[zebra] * .3)[:, None]
    # fachada a ZWALL (arriba y detras del suelo lejano)
    fw = ~gr
    Xf = (x - CX) * ZWALL / F + s
    wn = (np.mod(Xf, 2.2) < 1.3) & (np.mod(y, 140) < 80) & (y < YH - 20)
    fac = np.stack([.62 + .1 * vnoise(Xf / .5, y / 40.0, 4), .58 + .1 * vnoise(Xf / .5, y / 40.0, 4), .52 + 0 * y], -1)
    fac[wn] = (.20, .26, .34)
    edge = np.mod(Xf, 9.0) < .25
    fac[edge] = (.35, .33, .30)
    rgb = np.where(gr[..., None], asph, fac).astype(np.float32)
    Zs = np.where(gr, Z, ZWALL)
    clo = (.1 / Zs).astype(np.float32)
    mv[..., 0] = F * (s - s1) / Zs
    if sc.get('poles'):
        pm = poles_mask(x, y, t, sc)
        rgb[pm] = (.75, .74, .70)
        clo[pm] = .1 / ZPOLE
        mv[pm, 0] = F * (s - s1) / ZPOLE
        mv[pm, 1] = 0
    else:
        pm = np.zeros(x.shape, bool)
    bm, bcol, bmv = bike(x, y, t, sc)
    rgb[bm] = bcol[bm]; clo[bm] = .1 / ZB; mv[bm] = bmv[bm]
    return rgb, clo, mv, bm, pm


def side_masks(X, Y, t, sc, bmT, pmT):
    """fondo en t: donde esta en P (t-.5) y en C (t+.5) y si la moto lo tapa alli"""
    i0, i1 = np.floor(t), np.ceil(t)
    s, sP, sC = cam(t, sc), cam(i0, sc), cam(i1, sc)
    g = Y > YH
    Z = np.where(g, np.minimum(F * HC / np.maximum(Y - YH, 1e-3), ZWALL), ZWALL)
    Z = np.where(pmT, ZPOLE, Z)
    xP = X + F * (s - sP) / Z; xC = X + F * (s - sC) / Z
    occP = bike(xP, Y, i0, sc)[0]; occC = bike(xC, Y, i1, sc)[0]
    bg = ~bmT
    return bg & (occP ^ occC), bg & occP & occC


def main():
    root = Path(sys.argv[1]); names = sys.argv[2:] or list(SCENES)
    Y, X = np.mgrid[:H, :W].astype(np.float32); X += .5; Y += .5
    yr, xr = np.mgrid[:RH, :RW].astype(np.float32); xr = (xr + .5) * W / RW; yr = (yr + .5) * H / RH
    for name in names:
        sc = SCENES[name]; d = root / name; d.mkdir(parents=True, exist_ok=True)
        n = len(sc['d']); files = []
        for i in range(n):
            rgb = scene(X, Y, float(i), sc)[0]
            _, clo, mv, _, _ = scene(xr, yr, float(i), sc)
            pre = d / str(i)
            pack(rgb).tofile(str(pre) + '.rgb'); clo.astype('<f4').tofile(str(pre) + '.z'); mv.astype('<f2').tofile(str(pre) + '.mv')
            files.append(' '.join(str(pre) + s for s in ['.rgb', '.rgb', '.mv', '.z']))
            if i > 0:
                rgb, _, _, bm, pm = scene(X, Y, i - .5, sc)
                one, none = side_masks(X, Y, i - .5, sc, bm, pm)
                pack(rgb).tofile(d / f'ref_{i}.raw')
                np.savez_compressed(d / f'mask_{i}.npz', object=bm, poles=pm, one=one, none=none)
        konst = [W, H, fbits(1 / W), fbits(1 / H), fbits(1), fbits(1), fbits(1), fbits(1), 0, 1, 0, 2, 1, 1, 1, 0x9140]
        (d / 'plan.txt').write_text(f'{W} {H} {RW} {RH}\n' + ' '.join(f'{k:x}' for k in konst) + f'\n{n}\n' + '\n'.join(files) + '\n')
        (d / 'zdims.txt').write_text(f'{RW}x{RH}')
        print(name, 'ok')


if __name__ == '__main__':
    main()
