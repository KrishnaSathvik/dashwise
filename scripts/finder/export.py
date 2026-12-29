"""python3 export.py  -> Dashwise/Resources/Content/finder.bin from work/net.pt"""
import json, os, struct, sys, numpy as np, torch
import synth as S, train
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, '../../Dashwise/Resources/Content/finder.bin')
SET = dict(temperature=1.0, unusual=.30, outside=.35, faint=.30, unsure=.45, clear=.90, gap=.5, small=17, dark=48, white=.45, blurry=.11)
SET.update(json.load(open(os.path.join(HERE, 'limits.json'))) if os.path.exists(os.path.join(HERE, 'limits.json')) else {})

m = train.net(); m.load_state_dict(torch.load(f'{train.WORK}/net.pt')); m.eval()
mods = list(m); layers, blob = [], b''
def put(w, b, k, stride, relu):
    global blob
    w = w.reshape(w.shape[0], w.shape[1], k, k); s = np.abs(w).reshape(len(w), -1).max(1)/127+1e-12; q = np.clip(np.round(w/s[:, None, None, None]), -127, 127).astype('i1')
    blob += s.astype('<f4').tobytes()+b.astype('<f4').tobytes()+q.tobytes(); layers.append({'in': w.shape[1], 'out': w.shape[0], 'k': k, 'stride': stride, 'relu': relu})
i = 0
while i < len(mods):
    x = mods[i]
    if isinstance(x, torch.nn.Conv2d):
        bn = mods[i+1]; f = bn.weight/torch.sqrt(bn.running_var+bn.eps)
        put((x.weight*f[:, None, None, None]).detach().numpy(), (bn.bias-bn.running_mean*f).detach().numpy(), 3, x.stride[0], True); i += 3
    elif isinstance(x, torch.nn.Linear): put(x.weight.detach().numpy(), x.bias.detach().numpy(), 1, 1, i+1 < len(mods)); i += 1
    else: i += 1
usual = {k: sorted(set(v)) for k, v in S.USUAL.items()}
head = json.dumps({'side': 48, 'arts': S.ARTS, 'usual': usual, 'layers': layers, **SET}, separators=(',', ':')).encode(); head += b' '*(-len(head) % 4)
open(OUT, 'wb').write(b'DWF1'+struct.pack('<I', len(head))+head+blob); print(os.path.getsize(OUT)//1024, 'KB')
