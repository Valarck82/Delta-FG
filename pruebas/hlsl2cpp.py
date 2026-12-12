import re, sys
s=open(sys.argv[1]).read()
s=re.sub(r'\[(numthreads\([^)]*\)|unroll|loop|branch|flatten)\]','',s)
s=re.sub(r'cbuffer\s+\w+\s*:\s*register\(\w+\)\s*\{(.*?)\};',r'\1',s,flags=re.S)
s=re.sub(r':\s*register\([^)]*\)','',s)
s=re.sub(r':\s*SV_\w+','',s)
s=s.replace('groupshared','static')
s=re.sub(r'\b(out|inout)\s+([\w<>]+)\s+(\w+)',r'\2 &\3',s)
def sw(m):
    t=m.group(1).translate(str.maketrans('rgba','xyzw'))
    return '.sw_'+t+'()' if len(t)>1 else '.'+t
s=re.sub(r'(?<=[\w\)\]])\.([xyzw]{1,4}|[rgba]{1,4})\b(?!\()',sw,s)
print('#include "'+(sys.argv[2] if len(sys.argv)>2 else "hlslmock.h")+'"\n'+s)
