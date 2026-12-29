"""python3 gallery.py out.png  - every drawing large and 32 px high on a dark dash (needs resvg-py)"""
import json, os, sys, resvg_py
HERE = os.path.dirname(os.path.abspath(__file__))
A = json.load(open(os.path.join(HERE, '../../Dashwise/Resources/Content/art.json')))
RED = 'oil temp charge brake park belt airbag door security brakeWord parkWord trunk hood'.split()
GREEN = 'fog low highAuto turn side hold cruise cruiseFollow eco ready autoStop evMode steeringAssist laneAssist safetyOn plug hillDescent'.split()
BLUE = 'high ice'.split(); WHITE = 'gear fuel lock snow normal individual manualGears shiftUp locationShared noSignal holdLetter keyMissing trailer camera'.split()
col = lambda k: '#FF3B2C' if k in RED else '#38DB72' if k in GREEN else '#4F8FFF' if k in BLUE else '#F2F3F5' if k in WHITE else '#FFB21A'
keys = [k for k in A if 'd' in A[k]]
only = sys.argv[2].split(',') if len(sys.argv) > 2 else None
if only: keys = only
share = {}
for k, v in A.items():
    if 'same' in v: share.setdefault(v['same'], []).append(k)
n, cw, ch = (8, 250, 236) if not only else (4, 480, 420); Z = 1 if not only else 2.1
W, H = n*cw, -(-len(keys)//n)*ch
o = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}"><defs><filter id="g" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="7"/></filter></defs><rect width="{W}" height="{H}" fill="#0B0B0D"/>']
for i, k in enumerate(keys):
    a = A[k]; x, y = i % n*cw, i//n*ch; s = min(128/a['h'], 158/a['w'])*Z
    big = f'<path transform="translate({x+92*Z-a["w"]*s/2:.1f} {y+88*Z-a["h"]*s/2:.1f}) scale({s:.3f})" d="{a["d"]}" fill="{col(k)}"/>'
    t = 32/a['h']; t = min(t, 62/a['w'])
    o.append(f'<g filter="url(#g)" opacity=".45">{big}</g>{big}<path transform="translate({x+(184*Z if only else 180):.1f} {y+88*Z-a["h"]*t/2:.1f}) scale({t:.3f})" d="{a["d"]}" fill="{col(k)}"/>')
    o.append(f'<text x="{x+12}" y="{y+ch-34}" font-family="Archivo" font-size="17" font-weight="600" fill="#fff">{k}</text><text x="{x+12}" y="{y+ch-14}" font-family="Archivo" font-size="12" fill="#9a9ca3">{" ".join(share.get(k, []))}</text>')
open(sys.argv[1], 'wb').write(bytes(resvg_py.svg_to_bytes(svg_string=''.join(o)+'</svg>', font_files=[os.path.join(HERE, '../../Dashwise/Resources/Fonts/Archivo.ttf')])))
