"""instray.py in.hlsl out.hlsl : registra por celda de P lo que hace TRAY (ins0: codigo, ins1: residuo perpendicular y recorrido fuera de su superficie)"""
import sys
from pathlib import Path
s = Path(sys.argv[1]).read_text()
def sub(a, b):
    global s
    assert s.count(a) == 1, a[:70]
    s = s.replace(a, b)
sub('RWTexture2D<uint>  rec[4]', 'RWTexture2D<uint>  ins[2]   : register(u121, space1);   // INSTRUMENTACION\nRWTexture2D<uint>  rec[4]')
sub('''        bool on = true, moved = false;
        [loop] for (uint k = 0; k < 24 && tau < kr; k++) {
            float sp = length(vel);
            if (sp < 1e-3) break;''', '''        bool on = true, moved = false;
        uint endc = 0u, nOn = 0u; float offd = 0;   // INSTRUMENTACION
        [loop] for (uint k = 0; k < 24 && tau < kr; k++) {
            float sp = length(vel);
            if (sp < 1e-3) { endc = 5u; break; }''')
sub('''            if (!on) continue;
            if (any(pos < 0) || any(pos >= float2(size))) { on = false; continue; }''', '''            if (!on) { offd += length(st); continue; }
            if (any(pos < 0) || any(pos >= float2(size))) { on = false; endc = 3u; offd += length(st); continue; }''')
sub('''            if (abs(zn - zprev) > ZSEP * zprev || dot(mn, m) <= 0) { on = false; continue; }   // deja su superficie
            vel = mn; zprev = zn; moved = true;
        }
        if (tau < kr) acc += -vel * (kr - tau);
        float2 km = kr * m;
        float lamT = dot(acc, -km) / max(dot(km, km), 1e-6);''', '''            if (abs(zn - zprev) > ZSEP * zprev) { on = false; endc = 1u; offd += length(st); continue; }
            if (dot(mn, m) <= 0) { on = false; endc = 2u; offd += length(st); continue; }
            vel = mn; zprev = zn; moved = true; nOn++;
        }
        uint exh = (tau < kr && endc != 5u) ? 1u : 0u;
        if (tau < kr) { acc += -vel * (kr - tau); offd += length(vel) * (kr - tau); }
        float2 km = kr * m;
        float lamT = dot(acc, -km) / max(dot(km, km), 1e-6);
        float perp = length(acc + lamT * km);
        uint outc = (moved && abs(lamT - 1) > .05) ? ((lamT < .25 || lamT > 3.2) ? 2u : 3u) : 1u;
        ins[0][uint2(sq)] = 1u | (outc << 1) | (endc << 3) | (exh << 6) | ((nBad > nGood) ? 128u : 0u) | (min(nOn, 31u) << 8) | (uint(clamp(lamT * 1000, 0.0, 65535.0)) << 16);
        ins[1][uint2(sq)] = min(uint(perp), 65535u) | (min(uint(offd), 65535u) << 16);''')
sub('''    if (cls == 0u) return;
    float kt = t * kr * (cal ? lamQ : (1 + float(sc) / 16));''', '''    if ((ins[0][uint2(sq)] & 1u) != 0) ins[0][uint2(sq)] = ins[0][uint2(sq)] | (cls << 13) | 32768u;   // INSTRUMENTACION
    if (cls == 0u) return;
    float kt = t * kr * (cal ? lamQ : (1 + float(sc) / 16));''')
sub("""            lamQ = exp(float(int(lcode) - 73) * (0.693147181 / 32));
        }
    }
    // FG27 (TRAY)""", """            lamQ = exp(float(int(lcode) - 73) * (0.693147181 / 32));
        }
        if (cal && kr * lm >= 32) {   // INSTRUMENTACION: TRAY sobre celdas cuya lambda SI observa C (sin efecto)
            float2 pos2 = sq, vel2 = m, acc2 = float2(0, 0);
            float zp2 = cPq, tau2 = 0;
            bool on2 = true, mv2 = false;
            uint nOn2 = 0u, end2 = 0u;
            [loop] for (uint k2 = 0; k2 < 24 && tau2 < kr; k2++) {
                float sp2 = length(vel2);
                if (sp2 < 1e-3) { end2 = 5u; break; }
                float dt2 = min(kr - tau2, 48 / sp2);
                float2 st2 = -vel2 * dt2;
                pos2 += st2; acc2 += st2; tau2 += dt2;
                if (!on2) continue;
                if (any(pos2 < 0) || any(pos2 >= float2(size))) { on2 = false; end2 = 3u; continue; }
                float zn2 = closeness(prevDepth, pos2);
                float2 mn2 = prevMotionAt(pos2);
                if (abs(zn2 - zp2) > ZSEP * zp2) { on2 = false; end2 = 1u; continue; }
                if (dot(mn2, m) <= 0) { on2 = false; end2 = 2u; continue; }
                vel2 = mn2; zp2 = zn2; mv2 = true; nOn2++;
            }
            if (tau2 < kr) acc2 += -vel2 * (kr - tau2);
            float2 km2 = kr * m;
            float lamT2 = dot(acc2, -km2) / max(dot(km2, km2), 1e-6);
            ins[0][uint2(sq)] = 128u | (mv2 ? 2u : 0u) | (end2 << 3) | ((nL > 0) ? 64u : 0u) | (min(nOn2, 31u) << 8) | (uint(clamp(lam * 1000, 0.0, 65535.0)) << 16);
            ins[1][uint2(sq)] = uint(clamp(lamT2 * 1000, 0.0, 65535.0));
        }
    }
    // FG27 (TRAY)""")
Path(sys.argv[2]).write_text(s)
print('ok')
