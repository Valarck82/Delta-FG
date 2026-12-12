#!/usr/bin/env python3
# Optional exact candidate; preserve history and GEOPLT. Normal capture/debug retains full shK.
from pathlib import Path
import sys
root=Path(sys.argv[1]);
for name in ('deltanova.hlsl','debug_provenance.hlsl'):
 p=root/'src'/name;s=p.read_text(); start=s.index('void shEvid('); end=s.index('uint lppLogC(',start); t=s[start:end];
 a='if (fol) shK[id.xy] = 0x0010ffffu;';b='if (fol) { if (iter == 0) shK[id.xy] = 0x0010ffffu; }';assert t.count(a)==1;t=t.replace(a,b)
 a='        float Lk = lppLprev();';assert t.count(a)==1;t=t.replace(a,'        if (iter == 0) {\n'+a)
 a='(uint(kC + 1) << 18);';assert t.count(a)==1;t=t.replace(a,a+'\n        }')
 p.write_text(s[:start]+t+s[end:])
# Provider: reuse pass constants, no layout/descriptor changes.
p=root/'src/provider.cpp';s=p.read_text();a='                run(ShEvid, a.hw, a.hh);';assert s.count(a)==1;s=s.replace(a,'''                if (lppSkip) {
                    PassConst c{0, 1, 0, 0};
                    cmd->SetPipelineState(h->pso[ShEvid]);
                    cmd->SetComputeRoot32BitConstants(2, 4, &c, 0);
                    cmd->Dispatch((a.hw + 7) / 8, (a.hh + 7) / 8, 1);
                    uavBarrier(cmd);
                } else run(ShEvid, a.hw, a.hh);''');p.write_text(s)
# Replay: optionally match provider's skip behavior, and test a hot enable.
p=root/'pruebas/replay_cpu/replay.cpp';s=p.read_text();a='        dispatchFib(shEvid, (hw + 7) / 8, (hh + 7) / 8, 8, 8);\n        dispatchPlain(shQuad';assert s.count(a)==1;s=s.replace(a,'''        pc(0, FON(11u) ? 0 : 1, 0, 0);
        dispatchFib(shEvid, (hw + 7) / 8, (hh + 7) / 8, 8, 8);
        pc(0, 0, 0, 0);
        if (FON(11u)) {
        dispatchPlain(shQuad''');a='dispatchPlain(shNear0, nw, nh); dispatchPlain(shNear1, nw, nh); dispatchPlain(shFill, qw, qh);';assert s.count(a)==1;s=s.replace(a,a+'\n        }');p.write_text(s)
