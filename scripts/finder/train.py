"""python3 train.py pool   -> makes the training pictures (about 10 min on 4 cores)
python3 train.py fit    -> trains the small network and writes work/net.pt (about 30 min)"""
import os, sys, time, numpy as np
from multiprocessing import Pool
import cv2; cv2.setNumThreads(1)
WORK = os.environ.get('WORK', '/tmp/finder'); os.makedirs(WORK, exist_ok=True)
import synth as S


def pool():
    with Pool(4) as p:
        a = p.map(S.pool_cuts, [(1000+i, 2500) for i in range(int(os.environ.get('CUTS', 136)))], 1)
        b = p.map(S.pool_dash, [(9000+i, 25) for i in range(int(os.environ.get('DASHES', 120)))], 1)
    X = np.concatenate([x for x, _ in a+b]); y = np.concatenate([y for _, y in a+b])
    np.save(f'{WORK}/X.npy', X); np.save(f'{WORK}/y.npy', y); print(len(y), 'pictures,', (y == S.NONE).mean(), 'are not lights')


def net():
    import torch.nn as nn
    def c(i, o, s): return [nn.Conv2d(i, o, 3, s, 1, bias=False), nn.BatchNorm2d(o), nn.ReLU()]
    return nn.Sequential(*c(1, 16, 2), *c(16, 32, 1), *c(32, 48, 2), *c(48, 64, 1), *c(64, 96, 2), *c(96, 96, 1), nn.Flatten(), nn.Dropout(.3), nn.Linear(96*36, 96), nn.ReLU(), nn.Dropout(.2), nn.Linear(96, S.NONE+1))


def fit(epochs=10):
    import torch, torch.nn.functional as T
    torch.manual_seed(0); X = np.load(f'{WORK}/X.npy'); y = torch.tensor(np.load(f'{WORK}/y.npy')); X = torch.tensor(X)
    n = len(y); m = net(); B = 256; steps = epochs*n//B
    opt = torch.optim.AdamW(m.parameters(), 2e-3, weight_decay=2e-2); sch = torch.optim.lr_scheduler.OneCycleLR(opt, 4e-3, total_steps=steps+1, pct_start=.15)
    t = time.time(); k = 0; run = 0
    for ep in range(epochs):
        o = torch.randperm(n)
        for i in range(0, n-B+1, B):
            if k >= steps: break
            j = o[i:i+B]; x = X[j].float().unsqueeze(1)/255
            x = x**(torch.empty(B, 1, 1, 1).uniform_(.6, 1.6)); dx, dy = np.random.randint(-3, 4, 2); x = torch.roll(x, (int(dx), int(dy)), (2, 3))
            loss = T.cross_entropy(m(x), y[j], label_smoothing=.05); opt.zero_grad(); loss.backward(); opt.step(); sch.step(); k += 1; run = .98*run+.02*loss.item()
        torch.save(m.state_dict(), f'{WORK}/net.pt'); print(ep, round(run, 3), int(time.time()-t), 's', flush=True)


if __name__ == '__main__': {'pool': pool, 'fit': fit}[sys.argv[1]]()
