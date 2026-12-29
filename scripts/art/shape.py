"""Small drawing kit: shapes as filled outlines (skia-pathops) with + (join) and - (cut)."""
import json, math, os, re
import xml.etree.ElementTree as ET
import pathops
from fontTools.svgLib.path import parse_path
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
from fontTools.pens.transformPen import TransformPen

HERE = os.path.dirname(os.path.abspath(__file__))
FONT = os.path.join(HERE, '../../Dashwise/Resources/Fonts/Archivo.ttf')
CAP = {'butt': pathops.LineCap.BUTT_CAP, 'round': pathops.LineCap.ROUND_CAP, 'square': pathops.LineCap.SQUARE_CAP}
JOIN = {'miter': pathops.LineJoin.MITER_JOIN, 'round': pathops.LineJoin.ROUND_JOIN, 'bevel': pathops.LineJoin.BEVEL_JOIN}


def mul(a, b):  # apply b first, then a
    return (a[0]*b[0]+a[2]*b[1], a[1]*b[0]+a[3]*b[1], a[0]*b[2]+a[2]*b[3], a[1]*b[2]+a[3]*b[3],
            a[0]*b[4]+a[2]*b[5]+a[4], a[1]*b[4]+a[3]*b[5]+a[5])


class Shape:
    def __init__(self, path=None): self.p = path or pathops.Path()

    def __add__(self, o): return Shape(pathops.op(self.p, o.p, pathops.PathOp.UNION))
    def __sub__(self, o): return Shape(pathops.op(self.p, o.p, pathops.PathOp.DIFFERENCE))
    def __and__(self, o): return Shape(pathops.op(self.p, o.p, pathops.PathOp.INTERSECTION))

    def tf(self, *m):
        out = pathops.Path()
        self.p.draw(TransformPen(out.getPen(), m))
        return Shape(out)

    def move(self, x, y): return self.tf(1, 0, 0, 1, x, y)
    def scale(self, s, sy=None, cx=0, cy=0):
        sy = s if sy is None else sy
        return self.tf(s, 0, 0, sy, cx-cx*s, cy-cy*sy)
    def rot(self, deg, cx=0, cy=0):
        a = math.radians(deg); c, s = math.cos(a), math.sin(a)
        return self.tf(c, s, -s, c, cx-c*cx+s*cy, cy-s*cx-c*cy)
    def flip(self, cx): return self.tf(-1, 0, 0, 1, 2*cx, 0)

    @property
    def box(self): return self.p.bounds

    def fit(self, cx, cy, h=None, w=None):
        x0, y0, x1, y1 = self.box
        s = h/(y1-y0) if h else w/(x1-x0)
        return self.tf(s, 0, 0, s, cx-(x0+x1)/2*s, cy-(y0+y1)/2*s)


def P(d, evenodd=False):
    p = pathops.Path(fillType=pathops.FillType.EVEN_ODD if evenodd else pathops.FillType.WINDING)
    parse_path(d, p.getPen(glyphSet=None))
    p.simplify(fix_winding=True)
    return Shape(p)


def S(d, w, cap='butt', join='miter'):
    p = pathops.Path()
    parse_path(d, p.getPen(glyphSet=None))
    p.stroke(w, CAP[cap], JOIN[join], 6)
    p.convertConicsToQuads()
    p.simplify(fix_winding=True)
    return Shape(p)


def R(x, y, w, h, r=0):
    if not r: return P(f'M{x} {y}H{x+w}V{y+h}H{x}Z')
    r = min(r, w/2, h/2)
    return P(f'M{x+r} {y}H{x+w-r}A{r} {r} 0 0 1 {x+w} {y+r}V{y+h-r}A{r} {r} 0 0 1 {x+w-r} {y+h}H{x+r}A{r} {r} 0 0 1 {x} {y+h-r}V{y+r}A{r} {r} 0 0 1 {x+r} {y}Z')


def E(cx, cy, rx, ry): return P(f'M{cx-rx} {cy}A{rx} {ry} 0 1 1 {cx+rx} {cy}A{rx} {ry} 0 1 1 {cx-rx} {cy}Z')
def C(cx, cy, r): return E(cx, cy, r, r)
def ring(cx, cy, r, w): return C(cx, cy, r+w/2) - C(cx, cy, r-w/2)
def pt(cx, cy, r, deg): a = math.radians(deg); return cx+r*math.cos(a), cy+r*math.sin(a)


def arc(cx, cy, r, a0, a1, w, cap='butt'):
    """Clockwise on screen from a0 to a1, degrees, 0 = right, 90 = down."""
    x0, y0 = pt(cx, cy, r, a0); x1, y1 = pt(cx, cy, r, a1)
    return S(f'M{x0} {y0}A{r} {r} 0 {int((a1-a0) % 360 > 180)} 1 {x1} {y1}', w, cap)


def poly(pts): return P('M' + 'L'.join(f'{x} {y}' for x, y in pts) + 'Z')


def join(*s):
    out = s[0]
    for x in s[1:]: out = out + x
    return out


_fonts = {}
def T(text, h=100, wght=800, wdth=100, gap=0):
    """Bold letters from Archivo, cap height h, top left at 0,0."""
    key = (wght, wdth)
    if key not in _fonts: _fonts[key] = instancer.instantiateVariableFont(TTFont(FONT), {'wght': wght, 'wdth': wdth})
    f = _fonts[key]; gs = f.getGlyphSet(); cm = f.getBestCmap(); cap = f['OS/2'].sCapHeight; k = h/cap
    p = pathops.Path(); x = 0
    for ch in text:
        g = cm[ord(ch)]
        gs[g].draw(TransformPen(p.getPen(glyphSet=gs), (k, 0, 0, -k, x*k, h)))
        x += gs[g].width + gap
    p.simplify(fix_winding=True)
    s = Shape(p); return s.move(-s.box[0], 0)


# --- the approved drawings are stored as small SVG bodies
def from_svg(body):
    root = ET.fromstring(f'<g xmlns:x="x">{body}</g>')
    def mat(t):
        m = (1, 0, 0, 1, 0, 0)
        for n, a in re.findall(r'(\w+)\(([^)]*)\)', t or ''):
            v = [float(x) for x in re.split(r'[ ,]+', a.strip())]
            m = mul(m, (1, 0, 0, 1, v[0], v[1] if len(v) > 1 else 0) if n == 'translate' else (v[0], 0, 0, v[1] if len(v) > 1 else v[0], 0, 0))
        return m
    out = [Shape()]
    def walk(e, m):
        m = mul(m, mat(e.get('transform'))); g = lambda k, d=0: float(e.get(k, d))
        for c in e: walk(c, m)
        if e.tag == 'g': return
        stroke = e.get('stroke') == 'currentColor'; w = g('stroke-width')
        if e.tag == 'path': s = S(e.get('d'), w, e.get('stroke-linecap', 'butt'), e.get('stroke-linejoin', 'miter')) if stroke else P(e.get('d'), e.get('fill-rule') == 'evenodd')
        elif e.tag == 'rect': s = R(g('x'), g('y'), g('width'), g('height'), g('rx'))
        else:
            rx = g('r') or g('rx'); ry = g('r') or g('ry'); cx, cy = g('cx'), g('cy')
            s = E(cx, cy, rx+w/2, ry+w/2) - E(cx, cy, rx-w/2, ry-w/2) if stroke else E(cx, cy, rx, ry)
        out[0] = out[0] + s.tf(*m)
    walk(root, (1, 0, 0, 1, 0, 0))
    return out[0]


def emit(s, box=None):
    """One nonzero outline, absolute M L Q C Z, starting at 0,0."""
    x0, y0, x1, y1 = box or s.box
    p = pathops.Path(); s.move(-x0, -y0).p.draw(p.getPen()); p.convertConicsToQuads(); p.simplify(fix_winding=True)
    w, h = x1-x0, y1-y0
    def n(v, top): v = min(max(v, 0), top); t = f'{v:.1f}'; return t[:-2] if t.endswith('.0') else t
    o = []; last = None
    from fontTools.pens.recordingPen import RecordingPen
    rec = RecordingPen(); p.draw(rec)
    for op, pts in rec.value:
        if op in ('closePath', 'endPath'): o.append('Z'); continue
        c = {'moveTo': 'M', 'lineTo': 'L', 'curveTo': 'C'}.get(op)
        xy = [(n(x, w), n(y, h)) for x, y in pts]
        if op == 'qCurveTo':
            for i in range(len(pts)-1):
                a = pts[i]; b = pts[-1] if i == len(pts)-2 else ((pts[i][0]+pts[i+1][0])/2, (pts[i][1]+pts[i+1][1])/2)
                o.append(f'Q{n(a[0],w)} {n(a[1],h)} {n(b[0],w)} {n(b[1],h)}')
        else: o.append(c + ' '.join(f'{a} {b}' for a, b in xy))
    return {'w': round(w, 1), 'h': round(h, 1), 'd': ''.join(o)}
