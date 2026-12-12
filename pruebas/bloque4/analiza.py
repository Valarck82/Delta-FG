"""Bloque 4: que hace cada interruptor (banco CPU, shader real de la Debug4) y si las parejas chocan.
Para cada captura: salida con todo encendido = referencia. Por configuracion: pixeles que cambian (> 2 codigos, fuera del
HUD), cambio medio, y calidad con la medida independiente de P y C (E: error de luz donde la pareja se explica; V: luz
fuera del rango legitimo). Comprobaciones:
  - MENU y CUT: sin menu ni corte en la captura -> no deben cambiar nada.
  - protecciones (AGREE, MINCH, LPPPLANO, KABS, FOLPLANO de LPP; SXDSUAVE de SXD; EXHRA de EXH): con la funcion
    principal apagada, apagar tambien la proteccion no debe cambiar nada (pareja == principal sola).
  - parejas que actuan en la misma zona: interaccion = pixeles donde (pareja - A - B + todo) > 2 codigos.
Uso: analiza.py <captura> [...]"""
import sys, os, json
import numpy as np
sys.path.insert(0, '/home/claude/bloque3/scripts')
import b3_flicker as FL

B = '/home/claude/bloque4/runs'
W, H = 2560, 1440
PROT = {'SXD+SXDSUAVE': 'SXD', 'LPP+AGREE': 'LPP', 'LPP+MINCH': 'LPP', 'LPP+LPPPLANO': 'LPP', 'LPP+KABS': 'LPP',
        'LPP+FOLPLANO': 'LPP', 'EXH+EXHRA': 'EXH'}


def codes(p):
    v = np.fromfile(p, '<u4').reshape(H, W)
    return np.stack([v & 1023, (v >> 10) & 1023, (v >> 20) & 1023], -1).astype(np.int32)


def run(cap):
    names = [l.split()[0] for l in open('/home/claude/bloque4/configs.txt') if l.strip()]
    ref = FL.reference(cap, 1)
    hud = np.repeat(np.repeat(ref['hud'], 2, 0), 2, 1)
    out = {}
    imgs = {}
    for n in names:
        p = f'{B}/{n}/{cap}/out_1.raw'
        if not os.path.exists(p): continue
        imgs[n] = codes(p)
    base = imgs['todo']
    m0 = FL.measure(B + '/todo', cap, 1, f'{B}/todo/{cap}/out_1.raw')
    for n, im in imgs.items():
        d = np.abs(im - base).max(-1)
        ch = (d > 2) & ~hud
        r = dict(cambia=float(ch.mean()), media=float(d[ch].mean()) if ch.any() else 0.)
        if n != 'todo':
            m = FL.measure(B + '/' + n, cap, 1, f'{B}/{n}/{cap}/out_1.raw')
            r['E'] = 100 * (m['ok_E'] / m0['ok_E'] - 1); r['V'] = 100 * (m['V'] / m0['V'] - 1)
        if n in PROT:
            q = imgs.get(PROT[n])
            if q is not None: r['igual_a_' + PROT[n]] = float((np.abs(im - q).max(-1) > 0).mean())
        elif '+' in n:
            a, b = n.split('+')
            if a in imgs and b in imgs:
                inter = np.abs(im - imgs[a] - imgs[b] + base).max(-1) > 2
                r['interaccion'] = float((inter & ~hud).mean())
                r['solape'] = float(((np.abs(imgs[a] - base).max(-1) > 2) & (np.abs(imgs[b] - base).max(-1) > 2) & ~hud).mean())
        out[n] = r
    return out


if __name__ == '__main__':
    res = {c: run(c) for c in sys.argv[1:]}
    json.dump(res, open('/home/claude/bloque4/resultados.json', 'w'), indent=1)
    caps = sys.argv[1:]
    print('| interruptor(es) apagados | ' + ' | '.join(f'{c}: cambia % / E % / V %' for c in caps) + ' | comprobacion |')
    print('|---|' + '---|' * len(caps) + '---|')
    for n in res[caps[0]]:
        if n == 'todo': continue
        cells = []
        chk = ''
        for c in caps:
            r = res[c].get(n)
            if not r: cells.append('-'); continue
            cells.append(f"{100 * r['cambia']:.2f} / {r['E']:+.1f} / {r['V']:+.1f}")
            for k, v in r.items():
                if k.startswith('igual_a_'): chk += f"{c}: {'IDENTICO' if v == 0 else f'DIFIERE {100 * v:.3f}%'} a {k[8:]} solo; "
            if 'interaccion' in r: chk += f"{c}: interaccion {100 * r['interaccion']:.3f}% (solape {100 * r['solape']:.3f}%); "
            if n in ('MENU', 'CUT'): chk += f"{c}: {'sin efecto (bien)' if r['cambia'] == 0 else 'CAMBIA sin menu/corte'}; "
        print(f'| {n} | ' + ' | '.join(cells) + f' | {chk} |')
