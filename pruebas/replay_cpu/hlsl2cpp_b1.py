"""Traduccion HLSL -> C++ del Bloque 1 (base: FG17Debug/pruebas/hlsl2cpp.py, mismas reglas) + una correccion:
los literales de coma flotante llevan sufijo f. En HLSL un literal sin sufijo toma el tipo float del otro operando;
en C++ es double y arrastraba a double expresiones y comparaciones de umbral (p.ej. log((c.b + .02) / (c.r + .02)),
peak(...) <= .007 + .012 * peak(...)). Uso: python3 -I hlsl2cpp_b1.py shader.hlsl cabecera.h > salida.cpp"""
import re, sys
s = open(sys.argv[1]).read()
s = re.sub(r'\[(numthreads\([^)]*\)|unroll|loop|branch|flatten)\]', '', s)
s = re.sub(r'cbuffer\s+\w+\s*:\s*register\(\w+\)\s*\{(.*?)\};', r'\1', s, flags=re.S)
s = re.sub(r':\s*register\([^)]*\)', '', s)
s = re.sub(r':\s*SV_\w+', '', s)
s = s.replace('groupshared', 'static')
s = re.sub(r'\b(out|inout)\s+([\w<>]+)\s+(\w+)', r'\2 &\3', s)
def sw(m):
    t = m.group(1).translate(str.maketrans('rgba', 'xyzw'))
    return '.sw_' + t + '()' if len(t) > 1 else '.' + t
s = re.sub(r'(?<=[\w\)\]])\.([xyzw]{1,4}|[rgba]{1,4})\b(?!\()', sw, s)
# intrinsecos con homonimos en la libreria de C -> version del mock (evita sobrecargas ambiguas y double)
s = re.sub(r'(?<![\w.])(log|exp|round|floor|sqrt|abs|pow)\s*\(', r'h\1(', s)
# literales float -> float (fuera de comentarios no importa: tambien se aplica dentro, es inocuo)
n_before = len(re.findall(r'(?<![\w.])(?:\d+\.\d*|\.\d+|\d+(?=[eE][+-]?\d))(?:[eE][+-]?\d+)?(?![\w.])', s))
s = re.sub(r'(?<![\w.])((?:\d+\.\d*|\.\d+|\d+(?=[eE][+-]?\d))(?:[eE][+-]?\d+)?)(?![\w.])', r'\1f', s)
sys.stderr.write(f'literales float con sufijo: {n_before}\n')
# instrumentacion de la carrera de splatV (sin efecto con g_splatJ = -1): permite ejecutar una instruccion de escritura j cada vez
key_line = 'if (all(q >= 0) && all(q < int2(R))) {\n            if (own1)'   # FG27: sin #if FG21_I64
assert s.count(key_line) == 1
s = s.replace(key_line, 'if (g_splatJ >= 0 && j != g_splatJ) continue;\n        ' + key_line)
print('#include "' + (sys.argv[2] if len(sys.argv) > 2 else 'hlslgpu.h') + '"\n' + s)
