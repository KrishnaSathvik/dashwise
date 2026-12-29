"""Made-up pictures for training and testing: single cuts (fast) and whole dashboards (run through the real finder steps)."""
import math, sys, os, numpy as np, cv2
import finder as F
from variants import library, ARTS
NONE = len(ARTS); IDX = {k: i for i, k in enumerate(ARTS)}
COMMON = set('oil temp charge brake park belt airbag engine tire abs slip slipOff steering high low fog side turn fuel washer door master security'.split())
FONTS = [cv2.FONT_HERSHEY_SIMPLEX, cv2.FONT_HERSHEY_DUPLEX, cv2.FONT_HERSHEY_TRIPLEX, cv2.FONT_HERSHEY_PLAIN]
LIB = None
def lib():
    global LIB
    if LIB is None: LIB = library()
    return LIB


def pick(rng):
    w = np.array([2.2 if k in COMMON else 1 for k in ARTS]); k = ARTS[rng.choice(len(ARTS), p=w/w.sum())]; l = lib()[k]
    return k, l[0] if rng.random() < .35 else l[rng.integers(len(l))]


def junk(rng):
    """Things that glow on a dash and are not a light."""
    m = np.zeros((256, 256), np.uint8); t = rng.integers(9)
    if t <= 2:
        s = ['%d' % rng.integers(0, 260), '%d' % (rng.integers(0, 26)*10), 'km/h', 'mph', 'x1000', 'rpm', 'P', 'R', 'N', 'D', 'E', 'F', 'H', 'C', 'ODO', 'TRIP', '1/2', '%d:%02d' % (rng.integers(1, 13), rng.integers(60)), 'PRND', 'km', '%d' % rng.integers(10)][rng.integers(21)]
        f = FONTS[rng.integers(4)]; th = int(rng.integers(3, 14)); (w, h), _ = cv2.getTextSize(s, f, 4, th); q = 220/max(w, h)*4
        (w, h), _ = cv2.getTextSize(s, f, q, th); cv2.putText(m, s, (int(128-w/2), int(128+h/2)), f, q, 255, th, cv2.LINE_AA)
    elif t == 3:
        a = rng.random()*6.28; c, s = math.cos(a)*115, math.sin(a)*115; w = rng.uniform(4, 26); n = np.array([-s, c])/115*w/2; u = np.array([c, s])
        cv2.fillPoly(m, [np.int32([128-u+n*1.3, 128-u-n*1.3, 128+u-n*rng.uniform(.1, 1), 128+u+n*rng.uniform(.1, 1)])], 255, cv2.LINE_AA)
        if rng.random() < .4: cv2.circle(m, tuple(np.int32(128-u*.8)), int(rng.uniform(14, 40)), 255, -1, cv2.LINE_AA)
    elif t == 4:
        r = rng.uniform(110, 380); a0 = rng.random()*360; sp = min(200, 200/r*57)*rng.uniform(.4, 1); cx = 128-r*math.cos(math.radians(a0+sp/2))*.8; cy = 128-r*math.sin(math.radians(a0+sp/2))*.8
        cv2.ellipse(m, (int(cx), int(cy)), (int(r), int(r)), 0, a0, a0+sp, 255, int(rng.integers(4, 28)), cv2.LINE_AA)
        if rng.random() < .6:
            for a in np.linspace(a0, a0+sp, int(rng.integers(4, 16))):
                q = np.array([math.cos(math.radians(a)), math.sin(math.radians(a))]); cv2.line(m, tuple(np.int32([cx, cy]+q*r*.8)), tuple(np.int32([cx, cy]+q*r)), 255, int(rng.integers(3, 12)), cv2.LINE_AA)
    elif t == 5:
        for _ in range(rng.integers(1, 7)): p = rng.uniform(20, 236, 2); q = p+rng.normal(0, 60, 2); cv2.line(m, tuple(np.int32(p)), tuple(np.int32(q)), 255, int(rng.integers(5, 40)), cv2.LINE_AA)
    elif t == 6:
        for _ in range(rng.integers(1, 4)): cv2.ellipse(m, tuple(int(v) for v in rng.uniform(80, 176, 2)), tuple(int(v) for v in rng.uniform(12, 110, 2)), rng.random()*180, 0, 360, 255, -1, cv2.LINE_AA)
    elif t == 7:
        x, y = rng.uniform(10, 90, 2); X, Y = rng.uniform(160, 246, 2); cv2.rectangle(m, (int(x), int(y)), (int(X), int(Y)), 255, -1 if rng.random() < .6 else int(rng.integers(4, 20)), cv2.LINE_AA)
    else:  # a piece of a real symbol
        _, s = pick(rng); h, w = s.shape; fw, fh = rng.uniform(.25, .62, 2)
        x, y = int(rng.random()*(1-fw)*w), int(rng.random()*(1-fh)*h); c = s[y:y+int(fh*h), x:x+int(fw*w)]
        if (c > 128).mean() > .04: q = 224/max(c.shape); c = cv2.resize(c, None, fx=q, fy=q); m[16:16+c.shape[0], 16:16+c.shape[1]] = c[:240, :240]
        else: cv2.circle(m, (128, 128), 60, 255, -1)
    return m


def shape_noise(m, rng):
    """Thicker, thinner, softer versions of the same drawing."""
    r = rng.integers(-4, 7)
    if r > 0: m = cv2.dilate(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (r+1, r+1)))
    elif r < 0:
        e = cv2.erode(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (1-r, 1-r)))
        if e.sum() > .45*m.sum(): m = e
    return m


def place(m, cx, cy, size, shape, rng, tilt=8):
    """Warp a 256 px drawing onto a canvas. Longest side becomes size."""
    h, w = m.shape; ink = max(h, w)-32; s = size/ink
    lv = max(1, int(1/s/1.6)); 
    if lv > 1: m = cv2.resize(m, (max(w//lv, 4), max(h//lv, 4)), interpolation=cv2.INTER_AREA)
    a = math.radians(rng.normal(0, tilt)); sq = min(max(math.exp(rng.normal(0, .16)), .62), 1.4); ax = s*rng.uniform(.8, 1.1)*min(sq, 1); ay = s*rng.uniform(.8, 1.1)/max(sq, 1); sh = rng.normal(0, .07)
    M = np.array([[math.cos(a)*ax, -math.sin(a)*ay+sh*ay, 0], [math.sin(a)*ax, math.cos(a)*ay, 0], [0, 0, 1]])
    pr = np.eye(3); pr[2, :2] = rng.normal(0, .06, 2)/max(size, 1)
    T0 = np.array([[w/m.shape[1], 0, -w/2], [0, h/m.shape[0], -h/2], [0, 0, 1.0]]); T1 = np.array([[1, 0, cx], [0, 1, cy], [0, 0, 1.0]])
    return cv2.warpPerspective(m, T1@pr@M@T0, (shape[1], shape[0]), flags=cv2.INTER_LINEAR).astype(np.float32)/255


def optics(L, rng, size, hard=1.0):
    q = rng.random()
    if q < .75: L = cv2.GaussianBlur(L, (0, 0), max(.3, size*rng.uniform(.004, .045*hard)))
    if rng.random() < .10:
        n = max(3, int(size*rng.uniform(.05, .13)))|1; k = np.zeros((n, n), np.float32); a = rng.random()*6.28; c = n//2
        cv2.line(k, (int(c-c*math.cos(a)), int(c-c*math.sin(a))), (int(c+c*math.cos(a)), int(c+c*math.sin(a))), 1, 1); L = cv2.filter2D(L, -1, k/k.sum())
    L = L + rng.normal(0, rng.uniform(0, 9), L.shape).astype(np.float32)
    L = np.clip(L, 0, 255)
    if rng.random() < .55: L = cv2.imdecode(cv2.imencode('.jpg', L.astype(np.uint8), [1, int(rng.integers(25, 92))])[1], 0).astype(np.float32)
    return L


def cut(rng):
    """One training example: (48x48 picture, class)."""
    none = rng.random() < .24
    if none: k, m = None, junk(rng)
    else: k, m = pick(rng); m = shape_noise(m, rng)
    size = math.exp(rng.uniform(math.log(15), math.log(110))); N = int(size*2.1)+10
    a = place(m, N/2+rng.normal(0, 1), N/2+rng.normal(0, 1), size, (N, N), rng, 8 if rng.random() < .85 else 20)
    if a.max() < .3: return cut(rng)
    ys, xs = np.where(a > .35*a.max()); box = [xs.min(), ys.min(), xs.max()+1, ys.max()+1]
    lit = a*rng.uniform(80, 250)
    if rng.random() < .55: lit = np.minimum(lit*rng.uniform(1, 1.7), 255)
    others = np.zeros_like(a)
    for _ in range(rng.choice([0, 0, 1, 2])):
        n = shape_noise(pick(rng)[1], rng) if rng.random() < .6 else junk(rng); an = rng.random()*6.28; d = size*rng.uniform(.85, 1.25)
        others = np.maximum(others, place(n, N/2+math.cos(an)*d, N/2+math.sin(an)*d, size*rng.uniform(.5, 1), (N, N), rng)*rng.uniform(60, 250))
    if rng.random() < .1: others = np.maximum(others, place(junk(rng), *rng.uniform(0, N, 2), size*rng.uniform(.6, 2), (N, N), rng)*rng.uniform(30, 160))
    bg = np.full((N, N), rng.uniform(2, 75), np.float32)+np.linspace(-1, 1, N, dtype=np.float32)[None]*rng.normal(0, 14)+np.linspace(-1, 1, N, dtype=np.float32)[:, None]*rng.normal(0, 14)
    L = np.maximum(np.maximum(lit, others), bg)
    if rng.random() < .75: L = L+cv2.GaussianBlur(lit, (0, 0), size*rng.uniform(.05, .35))*rng.uniform(0, .9)
    if rng.random() < .06:  # white picture on a glowing colored panel
        L = np.maximum(L, cv2.GaussianBlur((a > .2).astype(np.float32), (0, 0), size*.18)*rng.uniform(80, 170))
    L = optics(L, rng, size)
    j = rng.normal(0, .045, 4)*size+np.array([-1, -1, 1, 1])*size*max(0, rng.normal(.0, .05))
    if rng.random() < .10: j += np.array([-1, -1, 1, 1])*size*rng.uniform(.05, .28)
    b = tuple(np.array(box)+j)+(1,)
    if min(b[2]-b[0], b[3]-b[1]) < 4: return cut(rng)
    if not none and rng.random() < .05: k = None if (b := (b[0]-size*.5, b[1]-size*.4, b[2]+size*.6, b[3]+size*.5, 1)) else k   # far too wide a box
    return (F.crop(L, b)*255).astype(np.uint8), NONE if k is None else IDX[k]


HUE = {'red': (0, 9), 'yellow': (34, 48), 'green': (118, 150), 'blue': (212, 226), 'white': (0, 360)}
USUAL = {}
for c, l in {'red': 'collision emergencyBrake oil temp charge brake park belt airbag door trunk hood security steering batteryHeat beltRear parkBrakeOff plug trailer', 'green': 'fog low side turn highAuto hold cruise cruiseFollow cruiseSet eco ready evMode laneAssist lane steeringAssist autoStop safetyOn hillDescent key plug blindSpotOn awd fourLow trailer glow',
             'blue': 'high highAuto temp steeringAssist lane trailer ice plug batteryLow proPilot', 'white': 'snow mudSand rockDirt sport hold cruise lane steeringAssist autoStop trailer ice',
             'yellow': 'brake park airbag steering abs slip slipOff tire engine fuel washer master service gearbox awd fourLow glow waterFuel exhaustFilter exhaustFluid limited electric lane laneAssist safetyOn emergencyBrake emergencyBrakeOff collision rearBrake blindSpot handsOn attention headlightFault bulb fogRear passengerAirbag autoStop autoStopOff batteryLow batteryHeat pedals parkSensors parkBrakeOff rearCrossOff parkingSensor keyMissing key security ice belt hold cruise cruiseFollow seatRear regenLimited trailer charge oil temp sport fuel cruiseSet hillDescent plug'}.items():
    for k in l.split():
        if k in IDX: USUAL.setdefault(k, []).append(c)
for k in ARTS: USUAL.setdefault(k, ['yellow'])


def rgb(color, rng):
    h = (rng.uniform(*HUE[color]) % 360)/2; s = 0 if color == 'white' else rng.uniform(195, 255)
    return cv2.cvtColor(np.uint8([[[int(h), int(s), 255]]]), cv2.COLOR_HSV2RGB)[0, 0].astype(np.float32)/255


def dash(rng, n=None, W=1100, H=700, hard=1.0):
    """A whole picture of a dash. Returns RGB and the true lights [(x0,y0,x1,y1,art,color)]."""
    img = np.zeros((H, W, 3), np.float32)+rng.uniform(3, 60)*np.array([1, 1, rng.uniform(1, 1.25)], np.float32)
    img += cv2.resize(rng.normal(0, 14, (4, 5, 3)).astype(np.float32), (W, H), interpolation=cv2.INTER_CUBIC)
    ink = rgb(['white', 'white', 'white', 'red', 'blue', 'green'][rng.integers(6)], rng); needle = rgb(['red', 'red', 'white', 'yellow'][rng.integers(4)], rng)
    f = FONTS[rng.integers(3)]
    for cx in (W*.24, W*.76):
        r = H*rng.uniform(.34, .44); cy = H*.52; a0, a1, n0 = 140, 400, int(rng.integers(7, 14))
        lay = np.zeros((H, W), np.uint8)
        if rng.random() < .7: cv2.circle(lay, (int(cx), int(cy)), int(r), 255, int(rng.integers(2, 7)), cv2.LINE_AA)
        for i in range(n0*4+1):
            a = math.radians(a0+(a1-a0)*i/(n0*4)); q = np.array([math.cos(a), math.sin(a)]); L = .12 if i % 4 == 0 else .06
            cv2.line(lay, tuple(np.int32([cx, cy]+q*r*.95)), tuple(np.int32([cx, cy]+q*r*(.95-L))), 255, 5 if i % 4 == 0 else 2, cv2.LINE_AA)
            if i % 4 == 0:
                s = str(i//4*(20 if cx > W/2 else 1)); sc = r/300; (tw, th), _ = cv2.getTextSize(s, f, sc, 2); p = np.array([cx, cy])+q*r*.70; cv2.putText(lay, s, (int(p[0]-tw/2), int(p[1]+th/2)), f, sc, 255, 2, cv2.LINE_AA)
        img = np.maximum(img, lay[..., None]/255*ink*rng.uniform(90, 240))
        nl = np.zeros((H, W), np.uint8); a = math.radians(rng.uniform(a0, a1)); cv2.line(nl, (int(cx), int(cy)), (int(cx+r*.85*math.cos(a)), int(cy+r*.85*math.sin(a))), 255, int(rng.integers(4, 11)), cv2.LINE_AA)
        img = np.maximum(img, nl[..., None]/255*needle*255)
        if rng.random() < .6: z = np.zeros((H, W), np.uint8); cv2.ellipse(z, (int(cx), int(cy)), (int(r*.97), int(r*.97)), 0, 345, 400, 255, int(rng.integers(4, 12)), cv2.LINE_AA); img = np.maximum(img, z[..., None]/255*rgb('red', rng)*rng.uniform(120, 255))
    size = H*rng.uniform(.035, .11); truth = []; spots = []
    glow = np.zeros_like(img); lit = np.zeros_like(img)
    for _ in range(int(rng.integers(1, 9)) if n is None else n):
        for _t in range(40):
            p = np.array([rng.uniform(.06, .94)*W, rng.uniform(.08, .92)*H])
            if all(np.abs(p-q).max() > size*1.45 for q in spots) and all(abs(math.hypot(p[0]-cx, p[1]-H*.52)-H*.36) > size*1.6 for cx in (W*.24, W*.76)): break
        else: continue
        spots.append(p); k, m = pick(rng); a = place(shape_noise(m, rng), *p, size*rng.uniform(.85, 1.15), (H, W), rng, 5)
        if a.max() < .3: continue
        c = USUAL[k][rng.integers(len(USUAL[k]))]; v = a[..., None]*rgb(c, rng)*rng.uniform(150, 400)
        lit = np.maximum(lit, v); ys, xs = np.where(a > .3); truth.append((xs.min(), ys.min(), xs.max()+1, ys.max()+1, k, c))
    img = np.where(lit.max(2, keepdims=True) > 14, np.maximum(lit, img*.3), img)
    img = img+cv2.GaussianBlur(np.minimum(lit, 255), (0, 0), size*rng.uniform(.08, .4))*rng.uniform(0, .8)
    over = np.maximum(img-255, 0).sum(2, keepdims=True); img = np.minimum(img, 255)+over*.35   # bright cores go white
    img = cv2.GaussianBlur(np.minimum(img, 255), (0, 0), max(.3, size*rng.uniform(.004, .035*hard)))*rng.uniform(.7, 1.05)+rng.normal(0, rng.uniform(0, 8), img.shape).astype(np.float32)
    if rng.random() < .4: img = img+rng.uniform(5, 55)*np.clip(1-np.abs(np.linspace(-3, 3, W)[None]+np.linspace(-1, 1, H)[:, None]-rng.uniform(-2, 2)), 0, 1)[..., None]
    img = np.clip(img, 0, 255).astype(np.uint8)
    img = cv2.imdecode(cv2.imencode('.jpg', img[..., ::-1], [1, int(rng.integers(45, 95))])[1], 1)[..., ::-1]
    return img, truth


def pool_cuts(a):
    seed, n = a; rng = np.random.default_rng(seed); X = np.zeros((n, F.SIDE, F.SIDE), np.uint8); y = np.zeros(n, np.int64)
    for i in range(n): X[i], y[i] = cut(rng)
    return X, y


def pool_dash(a):
    """What the finder really cuts out of made-up dashes, right and wrong ones."""
    seed, n = a; rng = np.random.default_rng(seed); X, y = [], []
    for _ in range(n):
        img, tr = dash(rng, hard=1.4); L, cs = F.candidates(img.astype(np.float32))
        for b in cs:
            o = max(((F.iou(b, t), t[4]) for t in tr), default=(0, None))
            if o[0] > .62: X.append(F.crop(L, b)); y.append(IDX[o[1]])
            elif o[0] < .33 and rng.random() < .5: X.append(F.crop(L, b)); y.append(NONE)
    return (np.array(X)*255).astype(np.uint8), np.array(y, np.int64)
