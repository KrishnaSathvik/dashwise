"""python3 demo.py PHOTO.png  -> the two pictures the simulator shows instead of the camera.
PHOTO.png is our own drawing of a dash (look-v1/source/photo.png)."""
import os, sys, numpy as np, cv2
from variants import mask, S0
import finder as F
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, '../../Dashwise/Resources/Content/Demo'); os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(3)
im = cv2.imread(sys.argv[1]); soft = float(os.environ.get('SOFT', 3.2))
# the skid light, a little out of focus, in place of the smudge in the original drawing
x, y, w, h = 1238, 395, 88, 98
hole = np.zeros(im.shape[:2], np.uint8); hole[y:y+h, x:x+w] = 255
im = cv2.inpaint(im, hole, 5, cv2.INPAINT_TELEA).astype(np.float32)
im[y:y+h, x:x+w] += rng.normal(0, 2.2, (h, w, 1)).astype(np.float32)
m = mask(S0.art['slip'][0]).astype(np.float32)/255; k = 80/224; a = np.radians(-4)
M = np.float32([[k*np.cos(a), -k*np.sin(a), 0], [k*np.sin(a), k*np.cos(a), 0]]); M[:, 2] = np.array([1282, 441])-M[:, :2]@np.array([m.shape[1]/2, m.shape[0]/2])
lit = cv2.warpAffine(cv2.GaussianBlur(m, (0, 0), 1.2), M, (im.shape[1], im.shape[0]), flags=cv2.INTER_AREA)
lit = cv2.GaussianBlur(lit, (0, 0), soft); glow = cv2.GaussianBlur(lit, (0, 0), 13)
col = np.float32([24, 176, 250])
im = np.maximum(im, lit[..., None]*col*1.05)+glow[..., None]*col*.16
im = np.clip(im, 0, 255).astype(np.uint8); H = round(im.shape[0]*1200/im.shape[1])
good = cv2.resize(im, (1200, H), interpolation=cv2.INTER_AREA)
cv2.imwrite(f'{OUT}/dash-oil-tire-skid.jpg', good, [1, 88])
# the same dash, badly out of focus and shaken
b = cv2.GaussianBlur(good, (0, 0), 15).astype(np.float32); n = 41; ker = np.zeros((n, n), np.float32); cv2.line(ker, (0, 27), (n-1, 13), 1, 2); b = cv2.filter2D(b, -1, ker/ker.sum())
b = np.clip(b*.9+rng.normal(0, 3, b.shape), 0, 255).astype(np.uint8); cv2.imwrite(f'{OUT}/dash-blurry.jpg', b, [1, 82])
net = F.Net(os.path.join(OUT, '../finder.bin'))
for f in ('dash-oil-tire-skid', 'dash-blurry'):
    r, p = F.read(cv2.imread(f'{OUT}/{f}.jpg')[..., ::-1], net); print(f, os.path.getsize(f'{OUT}/{f}.jpg')//1024, 'KB', p, [(o[1], o[3], [(q, round(v, 2)) for q, v in o[2]]) for o in r])
# the good dash with only the skid light out of focus, so the app has to ask which one it is
o = np.array(next(q[0] for q in F.read(good[..., ::-1], net)[0] if q[2][0][0] == 'slip'))*[1200, H, 1200, H]; x, y, w, h = o.astype(int)
m = np.zeros(good.shape[:2], np.float32); cv2.rectangle(m, (int(x-3), int(y-14)), (int(x+w+22), int(y+h+14)), 1, -1); m = cv2.GaussianBlur(m, (0, 0), 3)[..., None]
cv2.imwrite(f'{OUT}/dash-one-unsure.jpg', (cv2.GaussianBlur(good, (0, 0), 4)*m+good*(1-m)).astype(np.uint8), [1, 88])
