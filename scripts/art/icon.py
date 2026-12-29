"""python3 icon.py  - the app icon: one lit light on a dark dash (needs resvg-py and Pillow)"""
import io, json, os, resvg_py
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(HERE, '../../Dashwise/Resources')
a = json.load(open(os.path.join(ROOT, 'Content/art.json')))['engine']
s = 640/a['w']; x, y = 512-a['w']*s/2, 512-a['h']*s/2
p = f'<path transform="translate({x:.1f} {y:.1f}) scale({s:.4f})" d="{a["d"]}" fill="%s"/>'
svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024"><defs>
<radialGradient id="b" cx="50%" cy="48%" r="62%"><stop offset="0" stop-color="#2A1D06"/><stop offset="1" stop-color="#0B0B0D"/></radialGradient>
<filter id="w" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="46"/></filter><filter id="n" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="14"/></filter></defs>
<rect width="1024" height="1024" fill="url(#b)"/><g filter="url(#w)" opacity=".75">{p % '#FF9A00'}</g><g filter="url(#n)" opacity=".7">{p % '#FFB21A'}</g>{p % '#FFC04A'}</svg>'''
Image.open(io.BytesIO(bytes(resvg_py.svg_to_bytes(svg_string=svg)))).convert('RGB').save(os.path.join(ROOT, 'Assets.xcassets/AppIcon.appiconset/icon.png'))
