"""python3 measure.py real FOLDER   photos + labels.py (not in this repo, see README)
python3 measure.py made            fresh made-up dashes, seeds never used for training"""
import glob, importlib.util, os, sys, numpy as np, cv2
import finder as F, synth as S
HERE = os.path.dirname(os.path.abspath(__file__)); NET = F.Net(os.path.join(HERE, '../../Dashwise/Resources/Content/finder.bin'))
# drawings a typical car has: what the app passes as `only`
CAR = set('oil temp charge brake park belt airbag door trunk security steering engine tire abs slip slipOff low high highAuto fog side turn fuel washer master service cruise cruiseFollow cruiseSet lane laneAssist blindSpot emergencyBrake collision passengerAirbag autoStop autoStopOff gearbox awd fourLow hold ice eco keyMissing glow waterFuel'.split())


def score(items, only, show=False):
    """items: name, picture, [(art, x, y)], ignore. Returns counts."""
    t = dict(lights=0, found=0, top1=0, top3=0, clear=0, clear_ok=0, unsure=0, unsure_ok=0, false=0, false_clear=0, photos=0)
    for name, img, lab, ign in items:
        H, W = img.shape[:2]; out, prob = F.read(img, NET, only); used = set(); t['photos'] += 1; t['lights'] += len(lab); miss = []
        for box, c, g, sure in out:
            x, y, w, h = box[0]*W, box[1]*H, box[2]*W, box[3]*H; m = max(w, h)*.62; cx, cy = x+w/2, y+h/2
            near = [i for i, l in enumerate(lab) if abs(l[1]-cx) < m and abs(l[2]-cy) < m and i not in used]
            near.sort(key=lambda i: (lab[i][0] != g[0][0], abs(lab[i][1]-cx)+abs(lab[i][2]-cy)))
            if near:
                i = near[0]; used.add(i); ok = lab[i][0] == g[0][0]; t['found'] += 1; t['top1'] += ok; t['top3'] += lab[i][0] in [a for a, _ in g[:3]]
                if sure in ('clear', 'unsure'): t[sure] += 1; t[sure+'_ok'] += ok
                if show and not ok: miss.append(f'{lab[i][0]}>{g[0][0]} {g[0][1]:.2f} {sure}')
            elif not any(abs(q[0]-cx) < m*1.3 and abs(q[1]-cy) < m*1.3 for q in ign) and sure != 'unreadable':
                t['false'] += 1
                if sure == 'clear': t['false_clear'] += 1; t['clear'] += 1
                if show: miss.append(f'FALSE {g[0][0]} {g[0][1]:.2f} {sure} @{cx:.0f},{cy:.0f}')
        if show: print(name, f'{len(used)}/{len(lab)}', prob or '', '| lost:', [l[0] for i, l in enumerate(lab) if i not in used], '|', miss)
    return t


def line(t):
    r = lambda a, b: f'{100*a/max(b, 1):.0f}% ({a}/{b})'
    return (f"{t['photos']} pictures, {t['lights']} lights | noticed {r(t['found'], t['lights'])} | right first guess {r(t['top1'], t['lights'])} | right in first 3 {r(t['top3'], t['lights'])} | "
            f"\"clear\" right {r(t['clear_ok'], t['clear'])} | \"unsure\" right {r(t['unsure_ok'], t['unsure'])} | false finds {t['false']}, of them clear {t['false_clear']}")


def real(folder, which='TUNE'):
    sp = importlib.util.spec_from_file_location('labels', os.path.join(folder, 'labels.py')); m = importlib.util.module_from_spec(sp); sp.loader.exec_module(m)
    for n, l in getattr(m, which).items():
        f = glob.glob(f'{folder}/*/{n}.jpg')[0]; yield n, cv2.imread(f)[..., ::-1], l, m.IGNORE.get(n, [])


def made(n, seed=777000):
    for i in range(n):
        img, tr = S.dash(np.random.default_rng(seed+i))
        yield str(i), img, [(k, (a+c)/2, (b+d)/2) for a, b, c, d, k, col in tr if col != 'white'], [((a+c)/2, (b+d)/2) for a, b, c, d, k, col in tr if col == 'white']


if __name__ == '__main__':
    if sys.argv[1] == 'real':
        for which in sys.argv[3:] or ['TUNE']:
            print(which, 'car unknown:', line(score(real(sys.argv[2], which), None, True))); print(which, 'car known:  ', line(score(real(sys.argv[2], which), CAR, True)))
    else: print('made up:', line(score(made(int(os.environ.get('N', 150))), None)))
