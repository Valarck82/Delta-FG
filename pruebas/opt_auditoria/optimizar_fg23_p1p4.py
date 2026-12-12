from pathlib import Path
import sys
for fn in sys.argv[1:]:
 p=Path(fn);s=p.read_text()
 def sub(a,b):
  global s
  assert s.count(a)==1,(p,a[:80],s.count(a));s=s.replace(a,b)
 # 1. Test cheap predicate before texture reads (OCUPA).
 sub('''    if (bidir() && FON2(14u)) {   // FG22b (OCUPA)
        float zPx''','''    if (bidir() && FON2(14u) && (!got || !(okC || okP)) && !pWin && key != 0 && !exitHole) {   // FG22b (OCUPA)
        float zPx''')
 sub('''        bool same = zm > 1e-6 && abs(zPx - zCx) <= ZSEP * max(zPx, zCx) &&''','''        bool same = D * (1 + 2 * ZSEP) < zm && zm > 1e-6 && abs(zPx - zCx) <= ZSEP * max(zPx, zCx) &&''')
 sub('''        bool weak = (!got || !(okC || okP)) && !pWin;   // P directo ya esta validado (media luna de 23357)
        bool behind = key != 0 && D * (1 + 2 * ZSEP) < zm;   // un donante claramente detras (sin clave: salida, no)
        if (same && weak && behind && !exitHole)''','''        if (same)''')
 # 2. No supX texture reads on ineligible pixels; reuse two depth loads.
 sub('''    bool supX = abs(closeness(prevDepth, x) - D) <= ZSEP * D && abs(closeness(currDepth, x) - D) <= ZSEP * D;   // en x, P y C muestran la superficie del donante
    if (bidir() && FON2(15u) && okP && okC && sstX && donor != 5u && supX) {   // FG22b (GEOLUZ fina)
        float zcx = closeness(currDepth, x), zpx = closeness(prevDepth, x), zpd = closeness(prevDepth, p), zcd = closeness(currDepth, c);''','''    if (bidir() && FON2(15u) && okP && okC && sstX && donor != 5u) {   // FG22b (GEOLUZ fina)
        float zpx = closeness(prevDepth, x), zcx = closeness(currDepth, x);
        if (abs(zpx - D) <= ZSEP * D && abs(zcx - D) <= ZSEP * D) {
        float zpd = closeness(prevDepth, p), zcd = closeness(currDepth, c);''')
 sub('''                fineW = wF; Uraw *= 1 - wF; fineSh = wF > .5; vetoU = vetoU || fineSh;
            }
        }
    }''','''                fineW = wF; Uraw *= 1 - wF; fineSh = wF > .5; vetoU = vetoU || fineSh;
            }
        }
        }
    }''')
 # 3. At window center the depth reference equals itself. Retain original comparison and sum order; no new precision.
 for coord,depth,tex in [('a2','zpx','prevDepth'),('a2','zcx','currDepth'),('bp','zpd','prevDepth'),('bc','zcd','currDepth')]:
  sub(f'abs(closeness({tex}, {coord}) - {depth})',f'abs(((fx == 0 && fy == 0) ? {depth} : closeness({tex}, {coord})) - {depth})')
 # 4. Evaluate shadow ratio only when endpoint consistency holds.  No changes to sums or formulas.
 sub('''            float3 Lx = lerp(mPx, mCx, t), Ld = lerp(mPd, mCd, wb), dl = lg3(Lx) - lg3(Ld);
            bool stX = peak(abs(lg3(mPx) - lg3(mCx))) < SST_T, stD = peak(abs(lg3(mPd) - lg3(mCd))) < SST_T;''','''            bool stX = peak(abs(lg3(mPx) - lg3(mCx))) < SST_T, stD = peak(abs(lg3(mPd) - lg3(mCd))) < SST_T;
            if (stX && stD) {
            float3 Lx = lerp(mPx, mCx, t), Ld = lerp(mPd, mCd, wb), dl = lg3(Lx) - lg3(Ld);''')
 sub('if (stX && stD && wF > 0)', 'if (wF > 0)')
 sub('''                fineW = wF; Uraw *= 1 - wF; fineSh = wF > .5; vetoU = vetoU || fineSh;
            }
        }''','''                fineW = wF; Uraw *= 1 - wF; fineSh = wF > .5; vetoU = vetoU || fineSh;
            }
            }
        }''')
 p.write_text(s)
