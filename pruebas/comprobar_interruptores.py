"""Comprueba que cada interruptor del proveedor (gFeatNames, bit = posicion) se usa con ese mismo bit en los dos shaders
y que no hay bits usados sin nombre (el error de SXDLUZ en FG19). Uso: python3 -I comprobar_interruptores.py <carpeta src>"""
import re, sys, os
src = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), '..', 'src')
pv = open(os.path.join(src, 'provider.cpp')).read()
names = [x.strip().strip('"') for x in re.search(r'gFeatNames\[\] = \{([^}]*)\}', pv).group(1).split(',')]
ok = True
for fn in ('deltanova.hlsl', 'debug_provenance.hlsl'):
    used = sorted(set(int(x) for x in re.findall(r'FON\((\d+)u\)', open(os.path.join(src, fn)).read())))
    sin_nombre = [b for b in used if b >= len(names)]; sin_uso = [(i, n) for i, n in enumerate(names) if i not in used]
    print(fn, 'bits', len(used), 'sin nombre', sin_nombre, 'nombres sin uso', sin_uso)
    ok &= not sin_nombre and not sin_uso
print('OK' if ok else 'ERROR: mapa nombre->bit incoherente'); sys.exit(0 if ok else 1)
