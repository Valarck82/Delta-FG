"""FG21: proveedor (provider.cpp de FG20). Segundo banco de interruptores (nombres 32+ -> options bits 16+), razon de
intervalos dt(P->C)/dt(Q->P) en options bits 0..7, SM 6.6 + Int64 (CheckFeatureSupport, en el log) con camino 6.0 de
respaldo, y los recursos nuevos de BIDIR (3 buffers de 64 bits y el registro de donante) en el espacio 2.
Uso: python3 -I aplicar_fg21_proveedor.py provider.cpp"""
import re, sys
path = sys.argv[1]
s = open(path).read()


def rep(old, new, count=1):
    global s
    n = s.count(old)
    if n != count:
        sys.exit(f'{path}: {n} apariciones (se esperaban {count}) de:\n{old}')
    s = s.replace(old, new)


# shaders 6.0 (respaldo): mismas cabeceras con prefijo pass60_ y simbolos p60_
incs = re.findall(r'#include "(pass_[a-z0-9_]+)\.h"\n', s)
last = '#include "pass_dbg_paint.h"\n'
rep(last, last + ''.join(f'#include "pass60_{i[5:]}.h"\n' for i in incs))
m = re.search(r'    const D3D12_SHADER_BYTECODE code\[PassCount\] = \{\n(.*?)\n    \};\n', s, re.S)
body60 = re.sub(r'\{p_(\w+), sizeof\(p_(\w+)\)\}', r'{p60_\1, sizeof(p60_\2)}', m.group(1))
s = s[:m.end()] + '    const D3D12_SHADER_BYTECODE code60[PassCount] = {\n' + body60 + '\n    };\n' + s[m.end():]
rep('''        desc.CS = code[i];
        if (FAILED(h.device->CreateComputePipelineState(&desc, IID_PPV_ARGS(&h.pso[i])))) {''',
    '''        desc.CS = gSM66 ? code[i] : code60[i];
        if (gSM66 && FAILED(h.device->CreateComputePipelineState(&desc, IID_PPV_ARGS(&h.pso[i])))) {   // FG21: 6.6 falla -> todo en 6.0
            logmsg("FG21: el pase %s no se crea en SM 6.6: se usa el camino 6.0 (FG20, BIDIR apagado)", names[i]);
            for (UINT j = 0; j < i; j++) drop(h.pso[j]);
            gSM66 = false;
            i = UINT(-1);
            continue;
        }
        if (!h.pso[i] && FAILED(h.device->CreateComputePipelineState(&desc, IID_PPV_ARGS(&h.pso[i])))) {''')

# deteccion de SM 6.6 + Int64 al crear la tuberia
rep('''static bool initPipeline(Feature &h) {
''', '''static bool gSM66 = false;   // FG21: camino SM 6.6 (atomicos de 64 bits: BIDIR) o 6.0 (FG20)
static bool initPipeline(Feature &h) {
    {   // FG21: SM 6.6 + Int64ShaderOps (los atomicos de 64 bits en buffers son obligatorios en 6.6); si no, camino 6.0
        D3D12_FEATURE_DATA_SHADER_MODEL sm{D3D_SHADER_MODEL_6_6};
        D3D12_FEATURE_DATA_D3D12_OPTIONS1 o1{};
        const bool smOk = SUCCEEDED(h.device->CheckFeatureSupport(D3D12_FEATURE_SHADER_MODEL, &sm, sizeof(sm))) &&
                          sm.HighestShaderModel >= D3D_SHADER_MODEL_6_6;
        const bool i64 = SUCCEEDED(h.device->CheckFeatureSupport(D3D12_FEATURE_D3D12_OPTIONS1, &o1, sizeof(o1))) && o1.Int64ShaderOps;
        gSM66 = smOk && i64;
        logmsg("FG21: shader model maximo 0x%x (6.6: %s), Int64ShaderOps: %s -> camino %s", UINT(sm.HighestShaderModel),
               smOk ? "si" : "no", i64 ? "si" : "no", gSM66 ? "SM 6.6 (BIDIR disponible)" : "SM 6.0 (FG20; BIDIR apagado)");
    }
''')
# firma raiz: rango del espacio 2
rep('''    D3D12_DESCRIPTOR_RANGE range[3] = {{D3D12_DESCRIPTOR_RANGE_TYPE_SRV, srvCount, 0, 0, 0},
                                       {D3D12_DESCRIPTOR_RANGE_TYPE_UAV, 1, 0, 0, srvCount},
                                       {D3D12_DESCRIPTOR_RANGE_TYPE_UAV, workCount, 0, 1, srvCount + 1}};''',
    '''    D3D12_DESCRIPTOR_RANGE range[4] = {{D3D12_DESCRIPTOR_RANGE_TYPE_SRV, srvCount, 0, 0, 0},
                                       {D3D12_DESCRIPTOR_RANGE_TYPE_UAV, 1, 0, 0, srvCount},
                                       {D3D12_DESCRIPTOR_RANGE_TYPE_UAV, workCount, 0, 1, srvCount + 1},
                                       {D3D12_DESCRIPTOR_RANGE_TYPE_UAV, fg21Count, 0, 2, srvCount + 1 + workCount}};   // FG21''')
rep('''    p[0].DescriptorTable = {3, range};''', '''    p[0].DescriptorTable = {4, range};''')
rep('''constexpr UINT srvCount = 26, workCount = 108, tableSize = srvCount + 1 + workCount;''',
    '''//   UAV space2 (FG21): u0..2 propietario de C, propietario de P y cobertura en P (buffers de 64 bits), u3 registro de donante
constexpr UINT srvCount = 26, workCount = 108, fg21Count = 4, tableSize = srvCount + 1 + workCount + fg21Count;''')
# recursos
rep('''    Tex *lppC{}, *lppD{};   // FG16: candidato de la sombra nueva y su cambio respecto a la 14
    UINT hw{}''', '''    Tex *lppC{}, *lppD{};   // FG16: candidato de la sombra nueva y su cambio respecto a la 14
    Tex *own[3]{}, *donR{};   // FG21: ownC, ownP, covP (uint64 por celda de la rejilla) y registro de donante
    UINT hw{}''')
rep('''        for (auto &t : dbg) drop(t);
        drop(output);''', '''        for (auto &t : dbg) drop(t);
        for (auto &t : own) drop(t);
        drop(donR);
        drop(output);''')
rep('''        for (auto &t : a.dbg) if (!make(W,H,DXGI_FORMAT_R32_UINT,&t)) return false;
''', '''        for (auto &t : a.dbg) if (!make(W,H,DXGI_FORMAT_R32_UINT,&t)) return false;
        if (!make(W, H, DXGI_FORMAT_R32_UINT, &a.donR)) return false;   // FG21
        for (auto &t : a.own) {   // FG21: buffers estructurados de uint64 (una celda de la rejilla del render cada uno)
            D3D12_RESOURCE_DESC b{};
            b.Dimension = D3D12_RESOURCE_DIMENSION_BUFFER;
            b.Width = UINT64(a.zw[0]) * a.zh[0] * 8;
            b.Height = b.DepthOrArraySize = b.MipLevels = b.SampleDesc.Count = 1;
            b.Layout = D3D12_TEXTURE_LAYOUT_ROW_MAJOR;
            b.Flags = D3D12_RESOURCE_FLAG_ALLOW_UNORDERED_ACCESS;
            D3D12_HEAP_PROPERTIES props{};
            props.Type = D3D12_HEAP_TYPE_DEFAULT;
            props.CreationNodeMask = props.VisibleNodeMask = 1;
            if (FAILED(h.device->CreateCommittedResource(&props, D3D12_HEAP_FLAG_NONE, &b, D3D12_RESOURCE_STATE_COMMON, nullptr, IID_PPV_ARGS(&t))))
                return false;
        }
''')
rep('''        for (auto t : a.dbg) uav(t, U32);
    }''', '''        for (auto t : a.dbg) uav(t, U32);
        for (auto t : a.own) {   // FG21: space2 u0..u2
            D3D12_UNORDERED_ACCESS_VIEW_DESC u{};
            u.ViewDimension = D3D12_UAV_DIMENSION_BUFFER;
            u.Format = DXGI_FORMAT_UNKNOWN;
            u.Buffer.NumElements = a.zw[0] * a.zh[0];
            u.Buffer.StructureByteStride = 8;
            h.device->CreateUnorderedAccessView(t, nullptr, &u, cpu);
            cpu.ptr += h.step;
            written++;
        }
        uav(a.donR, U32);   // FG21: space2 u3
    }''')
# interruptores: nombres 32+ = segundo banco (options bits 16+)
rep('''"SXDLUZ", "OPTID", "ZIDENT"};''', '''"SXDLUZ", "OPTID", "ZIDENT",
    "BIDIR", "PROPC", "OKMV2", "COMPB2", "PDELANTE", "PBORDE", "PCAJA", "PHUECO", "PACEL"};   // FG21: 32+ = segundo banco (options bits 16+)''')
rep('''static UINT gFeatOff = 0;''', '''static UINT gFeatOff = 0, gFeatOff2 = 0;   // FG21: segundo banco''')
rep('''    UINT off = 0; wchar_t path[MAX_PATH]; char name[96];
    for (UINT b = 0; b < sizeof(gFeatNames) / sizeof(gFeatNames[0]); b++) {
        snprintf(name, sizeof(name), "DeltaFG_interruptores\\\\%s.off", gFeatNames[b]);
        if (sidePath(name, path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES) off |= 1u << b;
    }''', '''    UINT off = 0, off2 = 0; wchar_t path[MAX_PATH]; char name[96];
    for (UINT b = 0; b < sizeof(gFeatNames) / sizeof(gFeatNames[0]); b++) {
        snprintf(name, sizeof(name), "DeltaFG_interruptores\\\\%s.off", gFeatNames[b]);
        if (sidePath(name, path) && GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES) { if (b < 32) off |= 1u << b; else off2 |= 1u << (b - 32); }
    }''')
rep('''    if (off != gFeatOff || inter != gInter || tick == 1) {
        char list[512] = ""; for (UINT b = 0; b < sizeof(gFeatNames) / sizeof(gFeatNames[0]); b++) if (off >> b & 1u) { strcat(list, " "); strcat(list, gFeatNames[b]); }
        logmsg("interruptores: apagadas:%s (mascara %05x); intermedios en la captura: %s", off ? list : " ninguna", off, inter ? "si" : "no");
    }
    gFeatOff = off; gInter = inter;''', '''    if (off != gFeatOff || off2 != gFeatOff2 || inter != gInter || tick == 1) {
        char list[768] = ""; for (UINT b = 0; b < sizeof(gFeatNames) / sizeof(gFeatNames[0]); b++) if ((b < 32 ? off >> b : off2 >> (b - 32)) & 1u) { strcat(list, " "); strcat(list, gFeatNames[b]); }
        logmsg("interruptores: apagadas:%s (mascara %08x, banco 2 %04x); intermedios en la captura: %s", (off | off2) ? list : " ninguna", off, off2, inter ? "si" : "no");
    }
    gFeatOff = off; gFeatOff2 = off2 & 0xffffu; gInter = inter;''')
# intervalos: el anterior y si hubo tiron
rep('''static UINT gIvN = 0, gStutters = 0;
static bool gStutterNow = false;
static void realFrameTick(UINT frame) {
    LARGE_INTEGER now{};''', '''static UINT gIvN = 0, gStutters = 0;
static bool gStutterNow = false;
static float gPrevIv = 0;            // FG21: intervalo de la pareja anterior (Q->P)
static bool gPrevStutter = false;
static void realFrameTick(UINT frame) {
    gPrevIv = gLastIv; gPrevStutter = gStutterNow;
    LARGE_INTEGER now{};''')
rep('''    if (enabled && phase == 1) realFrameTick(h->frames + 1);   // Nova13: antes de la rafaga (el cazador lo usa)
''', '''    if (enabled && phase == 1) realFrameTick(h->frames + 1);   // Nova13: antes de la rafaga (el cazador lo usa)
    if (enabled) {   // FG21: segundo banco (options 16..31) y dt(P->C)/dt(Q->P) en options 0..7 (codigo/64; 0 = sin transporte de P)
        static UINT kcodeGroup = 0;
        if (phase == 1) {
            UINT kc = 0;
            if (gLastIv > 0 && gPrevIv > 0 && !gStutterNow && !gPrevStutter && h->valid && !k.reset) {
                const float r = gLastIv / gPrevIv;
                if (r >= .25f && r <= 3.9f) kc = UINT(r * 64.f + .5f);
            }
            kcodeGroup = kc;
        }
        k.options = (k.options & 0xff00u) | kcodeGroup | ((gFeatOff2 | (gSM66 ? 0u : 1u)) << 16);   // sin SM 6.6: BIDIR apagado
    }
''')
# intermedios de la captura: + registro de donante (clase 0-2, veto 3, D f16 16-31), hueco 23
rep('''"vecH", "shK", "shF", "trT"};
constexpr UINT nInter = 14;''', '''"vecH", "shK", "shF", "trT", "donante"};   // FG21: + registro de donante
constexpr UINT nInter = 15;''')
rep('''a.lz[0], a.lv[0], a.la[0], a.vecH, a.sh[0], a.sh[6], a.trT};''', '''a.lz[0], a.lv[0], a.la[0], a.vecH, a.sh[0], a.sh[6], a.trT, a.donR};''')
open(path, 'w').write(s)
print(path, 'FG21 aplicado al proveedor')
