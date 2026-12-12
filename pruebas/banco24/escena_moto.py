#!/usr/bin/env python3
"""Banco FG24: moto vista desde atras sobre asfalto que avanza (camara que la sigue), sombra pegada a la moto.
Referencia exacta en t = n - 0.5. Formato del replay (plan.txt, .rgb RGB10, .mv f16 en pixeles de salida, .z cercania).
Uso: escena_moto.py <dir_raiz> [escena ...]"""
import numpy as np, struct, sys
from pathlib import Path

W, H = 2560, 1440
RW, RH = 1506, 847          # rejilla del render (vectores y profundidad), como NTE a 1440p
YH, F, HC, CX = 360.0, 1500.0, 1.6, 1280.0


def fbits(x): return struct.unpack('<I', struct.pack('<f', x))[0]


def pack(rgb):
    q = np.rint(np.clip(rgb, 0, 1) * 1023).astype(np.uint32)
    return (q[..., 0] | q[..., 1] << 10 | q[..., 2] << 20 | np.uint32(3 << 30)).astype('<u4')


def hash2(ix, iz, seed):
    h = (ix.astype(np.int64) * 374761393 + iz.astype(np.int64) * 668265263 + seed * 2246822519) & 0xffffffff
    h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
    return ((h ^ (h >> 16)) & 0xffff).astype(np.float32) / 65535.0


def vnoise(u, v, seed):
    iu, iv = np.floor(u), np.floor(v)
    fu, fv = u - iu, v - iv
    fu, fv = fu * fu * (3 - 2 * fu), fv * fv * (3 - 2 * fv)
    iu, iv = iu.astype(np.int64), iv.astype(np.int64)
    a, b = hash2(iu, iv, seed), hash2(iu + 1, iv, seed)
    c, d = hash2(iu, iv + 1, seed), hash2(iu + 1, iv + 1, seed)
    return (a + (b - a) * fu) + ((c + (d - c) * fu) - (a + (b - a) * fu)) * fv


SCENES = {
    # nombre: velocidad m/imagen, giro (m lateral/imagen^2), balanceo px, deriva de la sombra px/imagen, rejilla amarilla
    'recta':      dict(v=.45, lat=0.0, sway=4.0, drift=0.0, grid=False, lines=True),
    'curva':      dict(v=.40, lat=.06, sway=6.0, drift=8.0, grid=False, lines=True),
    'rejilla':    dict(v=.35, lat=.02, sway=5.0, drift=4.0, grid=True, lines=False),
    'inclinada':  dict(v=.35, lat=.08, sway=10.0, drift=28.0, grid=True, lines=False),
    'penumbra':   dict(v=.45, lat=0.0, sway=4.0, drift=0.0, grid=False, lines=True, pen=14.0),
    'mundo':      dict(v=.45, lat=.02, sway=4.0, drift=2.0, grid=False, lines=True, poste=True),
    'lenta':      dict(v=.04, lat=0.0, sway=3.0, drift=0.0, grid=True, lines=False),
    'afin':       dict(v=.40, lat=.03, sway=5.0, drift=4.0, grid=True, lines=False, afin=True),
}
KSH = np.array([.40, .45, .58], np.float32)   # atenuacion de la sombra (azulada)


def bike_offset(t, sc):
    return np.array([sc['sway'] * np.sin(.9 * t) + sc['drift'] * t, 1.5 * np.sin(1.3 * t)], np.float32)


def ground(x, y, t, sc):
    """color, cercania, mv (px de salida) del suelo en (x, y) al tiempo t; y > YH."""
    yy = np.maximum(y - YH, 1e-3)
    Zc = F * HC / yy
    Xc = (x - CX) * Zc / F
    lat = .5 * sc['lat'] * t * t
    Xw, Zw = Xc + lat, Zc + sc['v'] * t
    # asfalto: grano fino + manchas; se desvanece lejos (sin aliasing extremo)
    fade = np.clip(1.6 - Zc / 18.0, 0, 1)
    g = (vnoise(Xw / .022, Zw / .022, 1) - .5) * .16 * fade + (vnoise(Xw / .09, Zw / .09, 2) - .5) * .10 * fade \
        + (vnoise(Xw / .7, Zw / .7, 3) - .5) * .06
    base = .30 + g
    rgb = np.stack([base, base * 1.0, base * 1.06], -1).astype(np.float32)
    if sc['lines']:
        dash = (np.abs(Xw + 1.9) < .07) & (np.mod(Zw, 9.0) < 3.0)
        edge = np.abs(Xw - 3.4) < .09
        m = dash | edge
        rgb[m] = np.array([.88, .88, .86], np.float32)
    if sc['grid']:
        a = np.mod(Xw * .8 + Zw * .6, 2.6) < .22
        b = np.mod(-Xw * .8 + Zw * .6, 2.6) < .22
        m = a | b
        rgb[m] = np.array([.86, .70, .12], np.float32)
    clo = (.1 / Zc).astype(np.float32)
    # mv: donde estaba este punto del suelo en t-1
    latp = .5 * sc['lat'] * (t - 1) ** 2
    Zp = Zw - sc['v'] * (t - 1)          # distancia a la camara en t-1 (la camara iba atras)
    Zp = Zc + sc['v']
    Xp = Xw - latp
    xp = CX + F * Xp / Zp
    yp = YH + F * HC / Zp
    mv = np.stack([xp - x, yp - y], -1).astype(np.float32)
    return rgb, clo, mv


def bike_mask(x, y, t, sc):
    """moto (rueda trasera ancha y cuerpo) en pantalla; devuelve mascara suave y color."""
    o = bike_offset(t, sc)
    cxb, cyb = 1250 + o[0], 1060 + o[1]
    wheel = ((x - cxb) / 120) ** 2 + ((y - cyb) / 210) ** 2 < 1
    body = (np.abs(x - cxb) < 95) & (y > cyb - 470) & (y < cyb - 120)
    rider = ((x - cxb) / 80) ** 2 + ((y - (cyb - 560)) / 120) ** 2 < 1
    m = wheel | body | rider
    col = np.where(wheel[..., None], np.array([.06, .06, .07], np.float32), np.array([.35, .12, .14], np.float32))
    stripe = wheel & (np.abs(x - cxb) < 6)
    col = np.where(stripe[..., None], np.array([.9, .08, .06], np.float32), col)
    shade = .5 + .5 * vnoise(x / 9.0, y / 9.0, 7)
    col = col * (.8 + .4 * shade[..., None])
    return m, col.astype(np.float32), o


def shadow_field(x, y, t, sc):
    """sombra de la moto sobre el suelo (pantalla), con partes finas; 0 luz .. 1 sombra, penumbra ~3 px."""
    o = bike_offset(t, sc)
    sx, sy = 1250 + o[0] * 1.15, 1060 + o[1]
    def ell(cx, cy, rx, ry):
        return np.sqrt(((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2)
    d = []
    pen = sc.get('pen', 3.0)
    r = ell(sx + 330, sy + 170, 260, 95); d.append((1 - r) * 95)              # rueda
    r = ell(sx + 520, sy + 40, 230, 60); d.append((1 - r) * 60)               # cuerpo
    r = ell(sx + 700, sy - 30, 120, 45); d.append((1 - r) * 45)               # piloto
    # partes finas: manillar y brazo (barras de 10-14 px), espejo
    for (x0, y0, x1, y1, w) in [(sx + 560, sy - 10, sx + 860, sy - 70, 7), (sx + 600, sy + 30, sx + 830, sy + 5, 6),
                                (sx + 860, sy - 70, sx + 900, sy - 95, 9)]:
        vx, vy = x1 - x0, y1 - y0
        L2 = vx * vx + vy * vy
        u = np.clip(((x - x0) * vx + (y - y0) * vy) / L2, 0, 1)
        dist = np.hypot(x - (x0 + u * vx), y - (y0 + u * vy))
        d.append(w - dist)
    dd = np.max(np.stack(d, 0), 0)
    return np.clip(dd / pen + .5, 0, 1).astype(np.float32)


def world_shadow(xs, ys, t, sc):
    yy = np.maximum(ys - YH, 1e-3); Zc = F * HC / yy; Xc = (xs - CX) * Zc / F
    Xw, Zw = Xc + .5 * sc['lat'] * t * t, Zc + sc['v'] * t
    d = np.abs(np.mod(Zw + .8 * Xw, 7.0) - 3.5)   # bandas oblicuas de 0,5 m cada 7 m (postes)
    return np.clip((.25 - d) / .03 + .5, 0, 1).astype(np.float32)


def render(xs, ys, t, sc):
    rgb, clo, mv = ground(xs, ys, t, sc)
    sh = shadow_field(xs, ys, t, sc)
    if sc.get('poste'):
        sh = np.maximum(sh, world_shadow(xs, ys, t, sc))
    if sc.get('afin'):   # modelo medido en NTE (23908): la sombra multiplica (I + 0,03)
        rgb = (rgb + .03) * np.exp(sh[..., None] * np.log(KSH)) - .03
    else:
        rgb = rgb * np.exp(sh[..., None] * np.log(KSH))
    m, bcol, o = bike_mask(xs, ys, t, sc)
    o1 = bike_offset(t - 1, sc)
    rgb = np.where(m[..., None], bcol, rgb)
    clo = np.where(m, np.float32(.1 / 3.0), clo)
    bmv = (o1 - o).astype(np.float32)
    mv = np.where(m[..., None], bmv, mv)
    sky = ys <= YH + 2
    rgb = np.where(sky[..., None], np.array([.55, .70, .92], np.float32), rgb)
    clo = np.where(sky, np.float32(1e-5), clo)
    mv = np.where(sky[..., None], np.float32(0), mv)
    return rgb.astype(np.float32), clo.astype(np.float32), mv.astype(np.float32), sh * (~m), m


def main():
    root = Path(sys.argv[1]); names = sys.argv[2:] or list(SCENES)
    Y, X = np.mgrid[:H, :W].astype(np.float32); X += .5; Y += .5
    yr, xr = np.mgrid[:RH, :RW].astype(np.float32); xr = (xr + .5) * W / RW; yr = (yr + .5) * H / RH
    for name in names:
        sc = SCENES[name]; d = root / name; d.mkdir(parents=True, exist_ok=True)
        n = 4; files = []
        for i in range(n):
            rgb, _, _, _, _ = render(X, Y, float(i), sc)
            _, clo, mv, _, _ = render(xr, yr, float(i), sc)
            pre = d / str(i)
            pack(rgb).tofile(str(pre) + '.rgb'); clo.astype('<f4').tofile(str(pre) + '.z'); mv.astype('<f2').tofile(str(pre) + '.mv')
            files.append(' '.join(str(pre) + s for s in ['.rgb', '.rgb', '.mv', '.z']))
            if i > 0:
                rgb, _, _, sh, m = render(X, Y, i - .5, sc)
                pack(rgb).tofile(d / f'ref_{i}.raw'); np.savez_compressed(d / f'mask_{i}.npz', shadow=sh, object=m)
        konst = [W, H, fbits(1 / W), fbits(1 / H), fbits(1), fbits(1), fbits(1), fbits(1), 0, 1, 0, 2, 1, 1, 1, 0x9140]
        (d / 'plan.txt').write_text(f'{W} {H} {RW} {RH}\n' + ' '.join(f'{k:x}' for k in konst) + f'\n{n}\n' + '\n'.join(files) + '\n')
        (d / 'zdims.txt').write_text(f'{RW}x{RH}')
        print(name, 'ok')


if __name__ == '__main__':
    main()
