"""FG17Debug2: convierte las funciones con interruptor de compilacion en interruptores en tiempo de ejecucion.
Mascara 'featOff' (bit = funcion APAGADA) en el campo nearOverFar de las constantes (el shader no lo usaba; FG17 lo dejaba en 0).
Con featOff = 0 el resultado es FG17 bit a bit (comprobado en CPU con el replay F)."""
import sys, re
BITS = dict(SSTQ=0, SXD=1, SSTS=2, SSTA=3, GSH=4, OKMV=5, MENU=6, EXH=7, EXW=8, EXHRA=9, CUT=10, LPP=11, GEOPLT=12, AGREE=13, KABS=14, MINCH=15, LPPPLANO=16)
RT = {'SSTQ_ON': 'SSTQ', 'SXD_ON': 'SXD', 'SSTS_ON': 'SSTS', 'SSTA_ON': 'SSTA', 'GSH_ON': 'GSH', 'OKMV_ON': 'OKMV', 'MENU_ON': 'MENU',
      'EXW_ON': 'EXW', 'EXH_RA': 'EXHRA', 'CUT_ON': 'CUT', 'LPP_ON': 'LPP'}
for fn in sys.argv[1:]:
    s = open(fn).read()
    def rep(a, b):
        global s
        n = s.count(a); assert n >= 1, (fn, a[:70]); s = s.replace(a, b)
    rep('    float nearOverFar;', '    uint featOff;    // FG17Debug2: funciones apagadas en tiempo de ejecucion (bit = apagada)')
    rep('float peak(float3 v) {', 'bool FON(uint b) { return ((featOff >> b) & 1u) == 0; }   // FG17Debug2: funcion encendida\nfloat peak(float3 v) {')
    out, stack = [], []
    for line in s.split('\n'):
        m = re.match(r'\s*#if\s+(\w+)\s*$', line)
        if m and m.group(1) in RT:
            stack.append('rt'); out.append(f'    if (FON({BITS[RT[m.group(1)]]}u)) {{   // {m.group(1)} (interruptor)'); continue
        if re.match(r'\s*#if', line): stack.append('pp')
        if re.match(r'\s*#else', line): assert stack[-1] == 'pp', (fn, line)
        if re.match(r'\s*#endif', line):
            if stack.pop() == 'rt': out.append('    }'); continue
        out.append(line)
    s = '\n'.join(out)
    rep('if (key != 0 && !got && dot(v, v) > 64) {', f'if (key != 0 && !got && dot(v, v) > 64 && FON({BITS["EXH"]}u)) {{')
    rep('bool geoOnly = okP && okC &&', f'bool geoOnly = FON({BITS["GEOPLT"]}u) && okP && okC &&')
    rep('if (kp && kc && (sp > .5) != (sc > .5)) ', f'if (FON({BITS["AGREE"]}u) && kp && kc && (sp > .5) != (sc > .5)) ')
    rep('int kP = lppKabs(rP, vP, Lk), kC = lppKabs(rC, vC, Lk);',
        f'int kP = FON({BITS["KABS"]}u) ? lppKabs(rP, vP, Lk) : lppK(rP, vP), kC = FON({BITS["KABS"]}u) ? lppKabs(rC, vC, Lk) : lppK(rC, vC);')
    rep('if (s / 25 >= LPP_MINCH)', f'if (s / 25 >= LPP_MINCH || !FON({BITS["MINCH"]}u))')
    rep('if (!lppPlane3(x) || !lppPlane3(c)) ', f'if (FON({BITS["LPPPLANO"]}u) && (!lppPlane3(x) || !lppPlane3(c))) ')
    assert not stack
    open(fn, 'w').write(s)
    print(fn, 'ok')
