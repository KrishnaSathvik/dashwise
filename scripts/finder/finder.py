"""Reference version of the light finder. LightFinder.swift does the same steps in the same order."""
import json, math, struct
import numpy as np, cv2

WORK = 1920      # longest side while looking
SIDE = 48        # network input
LEVELS = [('local', 25, 1.30, 14), ('local', 61, 1.45, 18), ('global', 95), ('global', 150), ('global', 200)]
GAPS = (0.03, 0.09, 0.18, 0.34)
COLORS = ['red', 'yellow', 'green', 'blue', 'white']


def shrink(img):
    """Area average so the longest side is at most WORK."""
    h, w = img.shape[:2]; s = max(w, h) / WORK
    if s <= 1: return img[..., :3].astype(np.float32), 1.0
    return cv2.resize(img[..., :3], (int(w / s), int(h / s)), interpolation=cv2.INTER_AREA).astype(np.float32), s


def light_map(rgb):
    mx = rgb.max(2); mn = rgb.min(2)
    return 0.5 * mx + rgb.sum(2) / 6, mx - mn, mx


def binaries(L):
    pad = cv2.integral(L, sdepth=cv2.CV_64F); H, W = L.shape
    for lv in LEVELS:
        if lv[0] == 'global': yield L > lv[1]; continue
        r = lv[1] // 2
        y0 = np.maximum(np.arange(H) - r, 0); y1 = np.minimum(np.arange(H) + r + 1, H)
        x0 = np.maximum(np.arange(W) - r, 0); x1 = np.minimum(np.arange(W) + r + 1, W)
        s = pad[y1][:, x1] - pad[y0][:, x1] - pad[y1][:, x0] + pad[y0][:, x0]
        m = s / ((y1 - y0)[:, None] * (x1 - x0)[None])
        yield L > m * lv[2] + lv[3]


def color_of(r, g, b):
    mx, mn = max(r, g, b), min(r, g, b)
    if mx <= 0 or (mx - mn) / mx < 0.28: return 'white'
    d = mx - mn
    h = ((g - b) / d) % 6 if mx == r else (b - r) / d + 2 if mx == g else (r - g) / d + 4
    h *= 60
    if h < 17 or h >= 290: return 'red'
    if h < 72: return 'yellow'
    if h < 172: return 'green'
    return 'blue'


def parts(mask, rgb, chroma, mx):
    """Connected bright pieces that have a color: x0,y0,x1,y1,area,sumR,sumG,sumB"""
    n, lab, st, _ = cv2.connectedComponentsWithStats(mask.astype(np.uint8), connectivity=8)
    H, W = mask.shape; big = max(W, H)
    flat = lab.ravel(); wgt = (chroma + 1).ravel()
    sw = np.bincount(flat, wgt, n)
    sums = [np.bincount(flat, (rgb[..., c].ravel() * wgt), n) / sw for c in range(3)]
    ch = np.bincount(flat, chroma.ravel(), n) / np.maximum(st[:, 4], 1); mv = np.bincount(flat, mx.ravel(), n) / np.maximum(st[:, 4], 1)
    out = []
    for i in range(1, n):
        x, y, w, h, a = st[i]
        if a < 3 or max(w, h) > 0.50 * big: continue
        if mv[i] < 70 or ch[i] < 0.20 * mv[i] or ch[i] < 22: continue
        out.append((int(x), int(y), int(x + w), int(y + h), int(a), float(sums[0][i]), float(sums[1][i]), float(sums[2][i])))
    return out


def group(ps, gap):
    """Join pieces of the same color family that sit close together."""
    n = len(ps); up = list(range(n))
    def find(i):
        while up[i] != i: up[i] = up[up[i]]; i = up[i]
        return i
    fam = [color_of(*p[5:8]) for p in ps]
    order = sorted(range(n), key=lambda i: (ps[i][0], ps[i][1], i))
    sz = [max(p[2] - p[0], p[3] - p[1]) for p in ps]; top = max(sz, default=0)
    for a in range(n):
        i = order[a]
        for b in range(a + 1, n):
            j = order[b]
            if ps[j][0] - ps[i][2] > gap * top: break
            if fam[i] != fam[j]: continue
            dx = max(ps[j][0] - ps[i][2], ps[i][0] - ps[j][2], 0); dy = max(ps[j][1] - ps[i][3], ps[i][1] - ps[j][3], 0)
            if max(dx, dy) <= max(gap * max(sz[i], sz[j]), 1): up[find(i)] = find(j)
    gs = {}
    for i in range(n): gs.setdefault(find(i), []).append(i)
    out = []
    for g in gs.values():
        q = [ps[i] for i in g]; a = sum(p[4] for p in q)
        out.append((min(p[0] for p in q), min(p[1] for p in q), max(p[2] for p in q), max(p[3] for p in q), a) + tuple(sum(p[k] * p[4] for p in q) / a for k in (5, 6, 7)))
    return out


def iou(a, b):
    w = min(a[2], b[2]) - max(a[0], b[0]); h = min(a[3], b[3]) - max(a[1], b[1])
    if w <= 0 or h <= 0: return 0.0
    i = w * h
    return i / ((a[2] - a[0]) * (a[3] - a[1]) + (b[2] - b[0]) * (b[3] - b[1]) - i)


def usable(b, big):
    w, h = b[2] - b[0], b[3] - b[1]; m = max(w, h)
    if m < 11 or m > 0.50 * big or min(w, h) < 5: return False
    if max(w, h) / min(w, h) > 5.2: return False
    fill = b[4] / (w * h)
    return 0.10 < fill < 0.93


def candidates(rgb, limit=120):
    L, ch, mx = light_map(rgb); big = max(L.shape); out = []
    for m in binaries(L):
        ps = parts(m, rgb, ch, mx)
        if len(ps) > 900: ps = sorted(ps, key=lambda p: -p[4])[:900]
        for g in GAPS:
            for b in group(ps, g):
                if usable(b, big) and not any(iou(b, o) > 0.82 for o in out): out.append(b)
    out.sort(key=lambda b: -b[4] ** .5 * (max(b[5:8]) - min(b[5:8]) + 40))
    return L, out[:limit]


def crop(L, b):
    """Square cut around the box, SIDE x SIDE, stretched so the darkest is 0 and the brightest is 1."""
    H, W = L.shape; s = max(b[2] - b[0], b[3] - b[1]) * 1.22
    cx, cy = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2; step = s / SIDE; k = max(1, math.ceil(step - 0.25))
    t = (np.arange(SIDE * k) + .5) / k * step
    xs = np.clip(cx - s / 2 + t - .5, 0, W - 1.001); ys = np.clip(cy - s / 2 + t - .5, 0, H - 1.001)
    xi, yi = xs.astype(int), ys.astype(int); fx, fy = (xs - xi)[None], (ys - yi)[:, None]
    A = L[yi][:, xi] * (1 - fx) + L[yi][:, xi + 1] * fx; B = L[yi + 1][:, xi] * (1 - fx) + L[yi + 1][:, xi + 1] * fx
    v = (A * (1 - fy) + B * fy).reshape(SIDE, k, SIDE, k).mean((1, 3))
    return stretch(v)


def stretch(v):
    o = np.sort(v.ravel()); lo, hi = o[int(.10 * o.size)], o[int(.98 * o.size)]
    return np.clip((v - lo) / max(hi - lo, 8), 0, 1).astype(np.float32)


class Net:
    """The small network, read from finder.bin (see export.py). Plain arithmetic, like the Swift one."""
    def __init__(self, path):
        d = open(path, 'rb').read(); assert d[:4] == b'DWF1'
        n = struct.unpack('<I', d[4:8])[0]; self.head = json.loads(d[8:8+n]); p = 8+n; self.layers = []
        for l in self.head['layers']:
            o, i, k = l['out'], l['in'], l['k']; c = o*i*k*k
            sc = np.frombuffer(d, '<f4', o, p); p += 4*o; b = np.frombuffer(d, '<f4', o, p); p += 4*o
            w = np.frombuffer(d, 'i1', c, p).reshape(o, i, k, k).astype(np.float32)*sc[:, None, None, None]; p += c
            self.layers.append((l, w, b))
        assert p == len(d)

    def __call__(self, X):
        import torch, torch.nn.functional as T
        x = torch.tensor(np.asarray(X, np.float32)).reshape(-1, 1, SIDE, SIDE)
        for l, w, b in self.layers:
            w, b = torch.tensor(w), torch.tensor(b)
            if l['k'] == 3: x = T.conv2d(x, w, b, l['stride'], 1)
            else: x = x.flatten(1) @ w[:, :, 0, 0].T + b
            if l['relu']: x = x.relu()
        x = (x/self.head['temperature']).numpy(); x = np.exp(x-x.max(1, keepdims=True)); return x/x.sum(1, keepdims=True)


def sharpness(L):
    """How steep the steepest edges are, compared with how much light and dark there is. Blurred pictures are near 0."""
    g = np.abs(L[:, 2:]-L[:, :-2])[::2, ::2].ravel()/2; q = L[::2, ::2].ravel()
    top = lambda v, f: np.partition(v, int(f*(v.size-1)))[int(f*(v.size-1))]
    return float(top(g, .9985)/max(top(q, .9985)-top(q, .5), 12))


def read(img, net, only=None):
    """[(box 0...1, color, [(art, score)...], certainty)], problem"""
    h = net.head; arts = h['arts']; rgb, _ = shrink(img); L, cs = candidates(rgb); H, W = L.shape; big = max(H, W)
    P = net(np.stack([crop(L, b) for b in cs])) if cs else []
    hits = []
    for b, p in zip(cs, P):
        c = color_of(*b[5:8]); s = {}; rest = float(p[len(arts)])
        for i, a in enumerate(arts):
            v = float(p[i])*(1.0 if c in h['usual'][a] else h['unusual'])
            if only is not None and a not in only: rest += v*h['outside']
            else: s[a] = v
        t = sum(s.values())+rest; g = sorted(((v/t, a) for a, v in s.items()), key=lambda x: (-x[0], x[1]))[:5]
        if g: hits.append((g[0][0], b, c, [(a, v) for v, a in g if v >= .02], rest/t))
    # best first. A bigger cut that is nearly as sure wins over a smaller one inside it.
    hits.sort(key=lambda x: (-(x[0]+.10*min(max(x[1][2]-x[1][0], x[1][3]-x[1][1])/big/.05, 1)), x[1][0], x[1][1]))
    out = []
    for sc, b, c, g, none in hits:
        if sc < h['faint'] or not g: continue
        a = (b[2]-b[0])*(b[3]-b[1]); clash = False
        for o in out:
            q = o[0]; w = min(b[2], q[2])-max(b[0], q[0]); e = min(b[3], q[3])-max(b[1], q[1])
            if w > 0 and e > 0 and w*e > .35*min(a, (q[2]-q[0])*(q[3]-q[1])): clash = True; break
        if clash: continue
        m = max(b[2]-b[0], b[3]-b[1]); second = g[1][1] if len(g) > 1 else 0
        drawn = c == 'white' and 'white' not in h['usual'][g[0][0]]   # white pictures beside a gauge are not warnings
        sure = 'clear' if not drawn and sc >= h['clear'] and sc-second >= h['gap'] and m >= h['small'] else 'unsure' if sc >= h['unsure'] else 'unreadable'
        out.append((b, c, g, sure))
        if len(out) == 24: break
    mx = rgb.max(2); sharp = sharpness(L); problem = None
    if not any(o[3] != 'unreadable' for o in out):
        v = np.sort(mx[::3, ::3].ravel()); top = v[int(.998*(v.size-1))]
        if top < h['dark']: problem = 'tooDark'
        elif (L[::3, ::3] > 240).mean() > h['white']: problem = 'tooBright'
        elif sharp < h['blurry']: problem = 'tooBlurry'
        elif not out: problem = 'nothingLit'
    return [((o[0][0]/W, o[0][1]/H, (o[0][2]-o[0][0])/W, (o[0][3]-o[0][1])/H),)+o[1:] for o in out], problem
