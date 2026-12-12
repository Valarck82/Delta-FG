#!/usr/bin/env python3
"""A/B CPU con el ZIP original de Debug6: normal, 32 vistas y buffers.
Uso: python3 VALIDAR_AB.py /ruta/DeltaFG17Debug6.zip
No es certificación GPU ni benchmark de rendimiento.
"""
import sys, os, shutil, subprocess, tempfile, zipfile, pathlib, concurrent.futures
P=pathlib.Path
here=P(__file__).resolve().parent
cases=[('static','static',0,False),('moving','moving',0,False),('no_depth','moving',0,True),('moving_minch_off','moving',1<<15,False)]
with tempfile.TemporaryDirectory(prefix='fg18_ab_') as td:
 root=P(td)
 with zipfile.ZipFile(sys.argv[1]) as z:
  for n in ['deltanova.hlsl','debug_provenance.hlsl']:
   (root/n).write_bytes(z.read('DeltaFG17Debug6_src/src/'+n))
 def run(v):
  d=root/v; d.mkdir()
  for n in ['hlslrun.h','run_debug.cpp','run17.cpp']: shutil.copyfile(here/'pruebas'/n,d/n)
  for n,gen in [('deltanova.hlsl','fg17_run.cpp'),('debug_provenance.hlsl','fg17_debug.cpp')]:
   with (d/gen).open('wb') as f: subprocess.run([sys.executable,str(here/'pruebas/hlsl2cpp.py'),str((root if v=='base' else here/'src')/n),'hlslrun.h'],stdout=f,check=True)
  for n,exe in [('run17.cpp','run_base'),('run_debug.cpp','run_debug')]: subprocess.run([os.getenv('CXX','g++'),'-std=c++20','-O2','-pthread',n,'-o',exe],cwd=d,check=True)
  for case,fixture,mask,nd in cases:
   p=d/case; shutil.copytree(here/'pruebas/fixtures'/fixture,p)
   env=dict(os.environ,FG_OFF=str(mask),NOVA_DUMP='1')
   for key in ['NOVA_NOGEO','NOVA_NOLPP']: env.pop(key,None)
   if nd: env['NOVA_NOGEO']='1'
   for exe in ['run_base','run_debug']:
    subprocess.run([str(d/exe),str(p)],env=env,check=True)
    if exe=='run_base': shutil.copyfile(p/'out.bin',p/'normal.bin')
 with concurrent.futures.ThreadPoolExecutor(max_workers=2) as ex: list(ex.map(run,['base','new']))
 for case,*_ in cases:
  a=root/'base'/case; b=root/'new'/case
  names=sorted(x.name for x in a.glob('*.bin') if x.name not in ['P.bin','C.bin','MV.bin','MVP.bin','ZP.bin','ZC.bin'])
  changes=[n for n in names if (a/n).read_bytes()!=(b/n).read_bytes()]
  print(f'{case}: {len(names)-len(changes)}/{len(names)} iguales; diferencias: {changes}')
  assert not changes and len(names)==56
  assert (a/'normal.bin').read_bytes()==(a/'out.bin').read_bytes()
  assert (b/'normal.bin').read_bytes()==(b/'out.bin').read_bytes()
