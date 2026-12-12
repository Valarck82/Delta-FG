"""Comprueba que cada interruptor del proveedor (gFeatNames, bit = posicion) se usa con ese mismo bit en los dos shaders
y que no hay bits usados sin nombre (el error de SXDLUZ en FG19). FG21: dos bancos: nombres 0..31 -> FON(b) (featOff),
nombres 32.. -> FON2(b - 32) (options bits 16+). Uso: python3 -I comprobar_interruptores.py <carpeta src>"""
import re, sys, os
src = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), '..', 'src')
pv = open(os.path.join(src, 'provider.cpp')).read()
names = [x.strip().strip('"') for x in re.search(r'gFeatNames\[\] = \{([^}]*)\}', pv, re.S).group(1).replace('\n', ' ').split(',')]
names = [n for n in names if n and not n.startswith('//')]
names = [re.sub(r'\s*//.*$', '', n) for n in names]
ok = len(names) <= 48
for fn in ('deltanova.hlsl', 'debug_provenance.hlsl'):
    txt = open(os.path.join(src, fn)).read()
    used = sorted(set(int(x) for x in re.findall(r'\bFON\((\d+)u\)', txt)) | set(32 + int(x) for x in re.findall(r'\bFON2\((\d+)u\)', txt)))
    sin_nombre = [b for b in used if b >= len(names)]; sin_uso = [(i, n) for i, n in enumerate(names) if i not in used]
    print(fn, 'bits', len(used), '(banco 2:', [names[b] if b < len(names) else b for b in used if b >= 32], ') sin nombre', sin_nombre, 'nombres sin uso', sin_uso)
    ok &= not sin_nombre and not sin_uso
print('OK' if ok else 'ERROR: mapa nombre->bit incoherente'); sys.exit(0 if ok else 1)
