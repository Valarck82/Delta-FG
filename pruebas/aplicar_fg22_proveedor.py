"""FG22: proveedor (despues de aplicar_fg21_proveedor.py).
- Nombres del banco 2: IDHUECO IDC VALOPT BORDEID COVP (41..45 = bits 9..13).
- LPP apagado por defecto (hallazgo en el juego, confirmado en el banco: fragmentos/bloques oscuros en la sombra de la
  moto). Se enciende con DeltaFG_interruptores\\LPP.on. Con LPP apagado (sin depuracion ni intermedios) no se lanzan sus
  pases exclusivos: ShQuad, ShBlurH/V, ShNear0/1, ShFill y ShMin (ni ShMin con imagen sin codificar). ShClear (plano del
  suelo: GEOPLT/FRANJA) y ShEvid (historia de KABS) se quedan.
- options bit 15 = la razon de intervalos (bits 0..7) viene del proveedor (0 = no transportar, no "captura antigua").
- kcode y SM 6.6 por instancia (Feature), no globales.
- Tiempos: splatZ y splatV, composeB y ShMin por separado (marcas 15 y 16; mismas etiquetas de antes y una linea nueva).
Uso: python3 -I aplicar_fg22_proveedor.py provider.cpp"""
import sys
path = sys.argv[1]
s = open(path).read()


def rep(old, new, count=1):
    global s
    n = s.count(old)
    if n != count:
        sys.exit(f'{path}: {n} apariciones (se esperaban {count}) de:\n{old}')
    s = s.replace(old, new)


rep('''"PBORDE", "PCAJA", "PHUECO", "PACEL"};''', '''"PBORDE", "PCAJA", "PHUECO", "PACEL",
    "IDHUECO", "IDC", "VALOPT", "BORDEID", "COVP", "OCUPA", "GEOLUZ"};   // FG22: bits 9..15 del banco 2''')
# LPP por defecto apagado
rep('''        if (sidePath(name, path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES) { if (b < 32) off |= 1u << b; else off2 |= 1u << (b - 32); }
    }''', '''        if (sidePath(name, path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES) { if (b < 32) off |= 1u << b; else off2 |= 1u << (b - 32); }
    }
    // FG22: LPP apagado por defecto (fragmentos oscuros en la sombra de la moto); LPP.on lo enciende
    if (!(sidePath("DeltaFG_interruptores\\\\LPP.on", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES)) off |= 1u << 11;
    // FG22: IDC y BORDEID tambien apagados por defecto (en el banco: vallas mas rotas / bordes mas dentados); X.on los enciende
    if (!(sidePath("DeltaFG_interruptores\\\\IDC.on", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES)) off2 |= 1u << 10;
    if (!(sidePath("DeltaFG_interruptores\\\\BORDEID.on", path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES)) off2 |= 1u << 12;''')
# estado por instancia
rep('''struct Feature {
''', '''struct Feature {
    UINT kcodeGroup = 0;   // FG22: razon de intervalos de la pareja (por instancia)
    bool sm66 = false;     // FG22: camino SM 6.6 de esta instancia
''')
rep('''        static UINT kcodeGroup = 0;
''', '')
rep('''            kcodeGroup = kc;''', '''            h->kcodeGroup = kc;''')
rep('''        k.options = (k.options & 0xff00u) | kcodeGroup | ((gFeatOff2 | (gSM66 ? 0u : 1u)) << 16);   // sin SM 6.6: BIDIR apagado''',
    '''        k.options = (k.options & 0x7f00u) | 0x8000u | h->kcodeGroup | ((gFeatOff2 | (h->sm66 ? 0u : 1u)) << 16);   // sin SM 6.6: BIDIR apagado; bit 15: razon presente''')
rep('''static bool initPipeline(Feature &h) {
''', '''static bool initPipeline(Feature &h) {
    struct Sm66Out { Feature &f; ~Sm66Out() { f.sm66 = gSM66; } } sm66Out{h};   // FG22: se guarda en la instancia al salir
''')
# pases exclusivos de LPP
rep('''        auto TS = [&](UINT q) { if (timed) cmd->EndQuery(h->timerHeap, D3D12_QUERY_TYPE_TIMESTAMP, q); };''',
    '''        auto TS = [&](UINT q) { if (timed) cmd->EndQuery(h->timerHeap, D3D12_QUERY_TYPE_TIMESTAMP, q); };
        UINT offNow = 0;
        memcpy(&offNow, &k.ratio, sizeof(offNow));
        const bool lppSkip = ((offNow >> 11) & 1u) != 0 && !gInter && !gDebugProvenance;   // FG22: LPP apagado: sin sus pases''')
rep('''                run(ShQuad, a.qw, a.qh);
                run(ShBlurH, a.qw, a.qh);
                run(ShBlurV, a.qw, a.qh);
                run(ShNear0, a.nw, a.nh);
                run(ShNear1, a.nw, a.nh);
                run(ShFill, a.qw, a.qh);''', '''                if (!lppSkip) {   // FG22: solo los lee lppApply (LPP)
                    run(ShQuad, a.qw, a.qh);
                    run(ShBlurH, a.qw, a.qh);
                    run(ShBlurV, a.qw, a.qh);
                    run(ShNear0, a.nw, a.nh);
                    run(ShNear1, a.nw, a.nh);
                    run(ShFill, a.qw, a.qh);
                }''')
rep('''        if (zpass && !k.reset) run(gDebugProvenance ? DebugShMin : ShMin, k.w, k.h);''',
    '''        TS(16);   // FG22: composeB sin ShMin
        if (zpass && !k.reset && !lppSkip && k.transfer != 0) run(gDebugProvenance ? DebugShMin : ShMin, k.w, k.h);''')
# tiempos separados
rep('''constexpr UINT NTS = 15;''', '''constexpr UINT NTS = 17;   // FG22: + 15 (tras splatZ) y 16 (tras composeB, antes de ShMin)''')
rep('''            cmd->SetPipelineState(h->pso[SplatV]);''', '''            TS(15);
            cmd->SetPipelineState(h->pso[SplatV]);''')
rep('''        else { TS(7); TS(8); }''', '''        else { TS(7); TS(15); TS(8); }''')
rep('''        double ms[4] = {span(0, 1), span(1, 6), span(6, 13), span(13, 14)};''',
    '''        double ms[4] = {span(0, 1), span(1, 6), span(6, 13), span(13, 14)};''')
rep('''        for (UINT q = 0; q + 1 < NTS; q++) fm[q] = span(int(q), int(q + 1));''',
    '''        for (UINT q = 0; q + 1 < NTS; q++) fm[q] = span(int(q), int(q + 1));
        // FG22: huecos libres de fm (0, 13, 14, 15; no se imprimian): clearZ+splatZ, splatV, composeB solo, ShMin
        double xs[4] = {span(7, 15), span(15, 8), span(12, 16), span(16, 13)};
        fm[0] = xs[0]; fm[13] = xs[1]; fm[14] = xs[2]; fm[15] = xs[3];''')
rep('''                       fm[9], fm[10], fm[11], fm[12]);''', '''                       fm[9], fm[10], fm[11], fm[12]);
            if (h.timerLogs < 400)
                logmsg("gpuMs separado frame=%u fase=%u/%u splatZ=%.3f splatV=%.3f composeB_solo=%.3f shMin=%.3f",
                       h.timerFrame, h.timerPhase, h.timerCount, fm[0], fm[13], fm[14], fm[15]);''')
rep('''                   fp[9] / n, fp[10] / n, fp[11] / n, fp[12] / n);''', '''                   fp[9] / n, fp[10] / n, fp[11] / n, fp[12] / n);
            logmsg("media separada (fase con busqueda, n=%u): splatZ=%.3f splatV=%.3f composeB_solo=%.3f shMin=%.3f",
                   h.sumPairN, fp[0] / n, fp[13] / n, fp[14] / n, fp[15] / n);''')
open(path, 'w').write(s)
print(path, 'FG22 aplicado al proveedor')
