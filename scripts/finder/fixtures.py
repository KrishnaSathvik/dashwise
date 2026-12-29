"""python3 fixtures.py  -> small pictures and the answers of the Python finder, for LightFinderTests.swift"""
import json, os, struct, numpy as np, cv2
import finder as F, synth as S
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(HERE, '../..'); OUT = f'{ROOT}/Packages/DashwiseKit/Tests/DashwiseKitTests/Fixtures'; os.makedirs(OUT, exist_ok=True)
net = F.Net(f'{ROOT}/Dashwise/Resources/Content/finder.bin'); load = lambda f: cv2.imread(f'{ROOT}/Dashwise/Resources/Content/Demo/{f}.jpg')[..., ::-1]
good, bad = load('dash-oil-tire-skid'), load('dash-blurry')
made = next(im for im, tr in (S.dash(np.random.default_rng(777500+i), n=4, W=420, H=270) for i in range(50)) if sum(o[3] == 'clear' for o in F.read(im, net)[0]) >= 2)
pics = {'strip': (good[200:320, 500:860], 1), 'strip-large': (good[200:320, 500:860], 6), 'made': (made, 1), 'blurry': (bad[60:400:2, 300:900:2], 1), 'dark': (np.full((60, 90, 3), 9, np.uint8), 1)}
want = {}
for n, (im, times) in pics.items():
    im = np.ascontiguousarray(im); file = 'strip' if n == 'strip-large' else n
    open(f'{OUT}/{file}.rgb', 'wb').write(struct.pack('<II', im.shape[1], im.shape[0])+im.tobytes())
    out, p = F.read(np.repeat(np.repeat(im, times, 0), times, 1), net)
    want[n] = {'file': file, 'times': times, 'problem': p, 'lights': [{'box': list(o[0]), 'color': o[1], 'art': o[2][0][0], 'score': o[2][0][1], 'certainty': o[3]} for o in out]}
    print(n, im.shape, p, [(l['art'], round(l['score'], 3), l['certainty']) for l in want[n]['lights']])
json.dump(want, open(f'{OUT}/answers.json', 'w'), indent=1)
