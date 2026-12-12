"""verb.py escena i x0 y0 w h out.png [dir ...]: P, C, ref y salidas del banco24 (fase i)"""
import sys, numpy as np
from PIL import Image, ImageDraw
sc, i = sys.argv[1], int(sys.argv[2]); x0,y0,w,h = map(int, sys.argv[3:7]); out = sys.argv[7]; dirs = sys.argv[8:]
B = f'/home/claude/banco24/{sc}/'
def rd(p):
    v = np.fromfile(p, '<u4').reshape(1440, 2560)[y0:y0+h, x0:x0+w]
    return np.stack([v & 1023, (v >> 10) & 1023, (v >> 20) & 1023], -1) / 1023
tl = [('P', rd(B + f'{i-1}.rgb')), ('C', rd(B + f'{i}.rgb')), ('ref t', rd(B + f'ref_{i}.raw'))]
for d in dirs: tl.append((d.rstrip('/').split('/')[-2][:20], rd(d + f'/out_{i}.raw')))
if len(dirs): tl.append(('|err| x4', np.repeat(np.clip(np.abs(tl[-1][1] - tl[2][1]).max(-1) * 4, 0, 1)[..., None], 3, -1)))
s = 640 / w; tw, th = 640, int(h * s); cols = 3; rows = (len(tl) + cols - 1) // cols
Wm = Image.new('RGB', (tw * cols, th * rows))
for k, (n, a) in enumerate(tl):
    im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).resize((tw, th), Image.BILINEAR)
    ImageDraw.Draw(im).text((4, 4), n, fill=(255, 255, 0)); Wm.paste(im, ((k % cols) * tw, (k // cols) * th))
Wm.save(out)
