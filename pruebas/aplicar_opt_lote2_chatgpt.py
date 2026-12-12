"""Exact conditional/reuse changes for pristine FG21b. No quality changes. Apply to a copy."""
import pathlib, sys
for fn in sys.argv[1:]:
 p=pathlib.Path(fn); s=p.read_text()
 def rep(a,b,n=1):
  global s
  assert s.count(a)==n,(fn,a[:100],s.count(a));s=s.replace(a,b)
 # O21b-01 reuse source results (same floating point values, no new storage)
 rep('out float2 target, out float al) {\n    float best;\n    float2 sC;', 'out float2 target, out float al, out float best, out float2 sC) {')
 rep('    sourceT(int2(id.xy), R, v, key, tp, al);','    float best; float2 sC;\n    sourceT(int2(id.xy), R, v, key, tp, al, best, sC);',2)
 rep('''        float2 vv, sC;
        uint kk;
        float best;
        source(int2(id.xy), R, vv, kk, best, sC);
        float2 toScreen = float2(size) / float2(R);
        int2 bp = int2(floor((sC + vv) / toScreen - .5));''','''        float2 toScreen = float2(size) / float2(R);
        int2 bp = int2(floor((sC + v) / toScreen - .5));''')
 # O21b-02 owner equality implies depth equality, same completed set of writes in SplatZ
 rep('''        if (all(q >= 0) && all(q < int2(R)) && lvZ[0][uint2(q)] == key) {
#if FG21_I64
            if (own1 && ownC[uint(q.y) * R.x + uint(q.x)] != me) continue;   // FG21 (PROPC): solo el propietario (carrera lvV/lvA)
#endif''','''        if (all(q >= 0) && all(q < int2(R))) {
#if FG21_I64
            if (own1) { if (ownC[uint(q.y) * R.x + uint(q.x)] != me) continue; }
            else
#endif
            { if (lvZ[0][uint2(q)] != key) continue; }''')
 # O21b-03 defer color sampling until final geometry coordinates known
 a=s.index('void geoResolve('); b=s.index('// pase A:',a); geo=s[a:b]
 assert geo.count('gC = srcC(useHUD, c);')==1 and geo.count('gP = srcP(useHUD, p);')==1
 geo=geo.replace('    gC = srcC(useHUD, c);\n    gP = srcP(useHUD, p);\n','')
 for v in ['pe','p2']:
  assert geo.count('gP = srcP(useHUD, '+v+');')==(2 if v=='pe' else 1)
  import re
  geo=re.sub(r'^\s*gP = srcP\(useHUD, '+v+r'\);\n','\n',geo,flags=re.M)
 geo=geo.replace('if (pWin) { gP = srcP(useHUD, pPd); p = pPd;', 'if (pWin) { p = pPd;')
 assert geo.count('srcP(')==0 and geo.count('srcC(')==0
 geo=geo.replace('        gP = loadP(useHUD, int2(x));\n    }','        gP = loadP(useHUD, int2(x));\n    } else {\n        gC = srcC(useHUD, c);\n        gP = srcP(useHUD, p);\n    }')
 assert geo.count('srcP(')==1
 # O21b-04 PHUECO.off should not scan neighborhood
 geo=geo.replace('if (ok && !got) {   // hueco de muestreo','if (ok && !got && FON2(7u)) {   // hueco de muestreo')
 s=s[:a]+geo+s[b:]
 # O21b-05 no legacy smoothing if COMPB2 wins; keep exact accumulation order
 a=s.index('    [unroll] for (int ey = 0; ey <= 2; ey++)',s.index('void composeB(')); b=s.index('    if (bidir() && FON2(3u))',a); c=s.index('    float4 og = loadColor(0, id.xy)',b)
 old=s[a:b]; new=s[b:c]; assert new.rstrip().endswith('}')
 s=s[:a]+new.rstrip()+' else {\n'+''.join('    '+l+'\n' for l in old.splitlines())+'    }\n'+s[c:]
 # O21b-06 only load record when filtered smoothing consumes it
 rep('bDon[k2] = bidir() ? donR[q2] : 0u;', 'bDon[k2] = (bidir() && FON2(3u)) ? donR[q2] : 0u;')
 # O21b-07 no LPP read when candidate impossible (composeA still clears state, including debug)
 rep('''    float4 lc = lppC[id.xy];   // FG16: cuanto cambiaria la sombra nueva respecto a la 14
    if (lc.a >= 0) lppD[id.xy] = asuint(peak(abs(lc.rgb - outc.rgb)));''','''    if (FON(11u) && transfer != 0) {
        float4 lc = lppC[id.xy];
        if (lc.a >= 0) lppD[id.xy] = asuint(peak(abs(lc.rgb - outc.rgb)));
    }''')
 p.write_text(s)
