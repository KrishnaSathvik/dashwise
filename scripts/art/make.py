"""python3 make.py -> Dashwise/Resources/Content/art.json  (needs skia-pathops and fonttools)"""
import json, os
from shape import HERE, emit
from signs import art, same
out = {k: emit(s, b) for k, (s, b) in art.items()} | {k: {'same': v} for k, v in same.items()}
assert all(v in art for v in same.values())
p = os.path.join(HERE, '../../Dashwise/Resources/Content/art.json')
os.makedirs(os.path.dirname(p), exist_ok=True)
open(p, 'w').write('{\n' + ',\n'.join(f'{json.dumps(k)}: {json.dumps(out[k], separators=(",", ":"))}' for k in sorted(out)) + '\n}\n')
print(len(art), 'drawings,', len(same), 'shared,', os.path.getsize(p)//1024, 'KB')
