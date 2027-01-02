# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Still screens: the same register settings on our core and on gime-die's GIME87, compared dot for dot, border included.
`python3 stills.py modes|old|random [count]` or `stress` (memory reads that arrive late, at three CPU speeds)."""
import os, random, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from build import OUT, DIE, SEAT, rundir
sys.path.insert(0, DIE + '/verilog'); import check_frame86 as F, check_frame87 as G, check_chip87 as K
F.YEAR = 1987
def writes(r):
    coco = r.get('coco', 0); s = [(0xffd9, 0), (0xffde, 0)]
    if coco: s += [(0xff23, 0), (0xff22, 0xf8), (0xff23, 4), (0xff22, r.get('ff22', 0)), (0xff23, 4)]
    s += [(0xffb0 + i, c) for i, c in enumerate(F.PAL)] + [(int(k, 16), r.get(k, 0)) for k in ('ff98', 'ff99', 'ff9a', 'ff9c', 'ff9d', 'ff9e', 'ff9f')]
    s += [(0xffc0 + 2 * i + (r.get('v', 0) >> i & 1), 0) for i in range(3)] + [(0xffc6 + 2 * i + (r.get('f', 0) >> i & 1), 0) for i in range(7)]
    return s + [(0xff90, coco << 7)] + r.get('post', [])
def die(out, n, r, blink):
    w = writes(r); m = bytearray(F.ram.tobytes()); p = 0x77e02
    for a, v in w: m[p:p+3] = bytes((a >> 8, a & 255, v)); p += 3
    m[p:p+2] = b'\0\0'; m[0x77e00] = 0; f = out + '/%s.ram' % n; open(f, 'wb').write(m); o = out + '/d%d_%s' % (blink, n); os.makedirs(o, exist_ok=True)
    s = (['W ff91 20'] + ['W ff95 ff', 'W ff94 f', 'N 20', 'W ff94 0', 'N 20'] * 2 + ['W ff91 0'] if blink else []) + ['W %x %x' % x for x in w] + ['CAP pic', 'WAIT']
    subprocess.run(SEAT + [OUT + '/die/sim', f, K.C.FONT, OUT + '/still.hex', OUT + '/still.hex', o], input='\n'.join(s) + '\n', capture_output=True, text=True, timeout=None if SEAT else 300, check=True); return np.fromfile(o + '/pic.bin', np.uint8).reshape(-1, 912)
def rgb6(f): return ((f >> 5 & 1) * 32 + (f >> 2 & 1) * 16 + (f >> 4 & 1) * 8 + (f >> 1 & 1) * 4 + (f >> 3 & 1) * 2 + (f & 1)).astype(np.uint8)
def compare(f, o, r):                                               # wrong dots in the picture and in the border
    ins = f >> 6 & 1; ys = np.flatnonzero(ins.any(1)); xs = np.flatnonzero(ins.any(0)); w = len(xs); x0 = (720 - w) // 2; n = len(ys)
    top = {192: 53, 201: 49, 225: 36}[n] if r.get('ff98', 0) & 8 else {192: 26, 199: 24, 225: 9}[n]
    c = rgb6(f); k = min(n, 240 - top); wrong = int((c[ys[0]:ys[0]+k, xs[0]:xs[0]+w] != o[top:top+k, x0:x0+w]).sum())
    full = c[ys[0]-top:][:240, xs[0]-x0:xs[0]-x0+720]; m = np.ones(full.shape, bool); m[top:top+n, x0:x0+w] = 0; return wrong, int(((full != o[:len(full)]) & m).sum()), w * n
def run(scenes, bench='still_calm'):
    out = OUT + '/s_' + bench; os.makedirs(out, exist_ok=True); open(out + '/ram', 'wb').write(F.ram.tobytes()); ps = []; log = {}
    N = 2                               # always two: a few random screens (r5, r27, r41) leave a latch as the screen before had it, so the order matters
    for k in range(N):
        q = subprocess.Popen(SEAT + [OUT + '/%s/bench' % bench, out + '/ram', out], cwd=rundir(), stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
        q.stdin.write(''.join(n + ' ' + ' '.join('%x %x' % x for x in writes(r)) + '\n' for n, r in scenes[k::N])); q.stdin.close(); ps.append(q)
    for q in ps:
        t = q.stdout.read(); assert q.wait() == 0; log.update((l.split()[0], l) for l in t.splitlines())
    with ThreadPoolExecutor(int(os.environ.get('PROCS', 2))) as e: H = list(e.map(lambda s: die(out, *s, 0), scenes))
    res = []
    for (n, r), f in zip(scenes, H):
        a = np.fromfile(out + '/%s.rgb' % n, np.uint8).reshape(480, 720, 3)[::2] >> 6; o = (a[..., 0] << 4 | a[..., 1] << 2 | a[..., 2]).astype(np.uint8); c = compare(f, o, r)
        # Text with attributes: our core starts with blinking letters shown, gime-die's model with them hidden (not measured on a chip), so
        # the model is stepped to its other phase first. Only that phase is right: with either accepted, a blink the wrong way round passed.
        if not r.get('coco') and not r.get('ff98', 0) & 128 and r.get('ff99', 0) & 1: c = compare(die(out, n, r, 1), o, r)
        res.append((n, r) + c + (log[n],))
    return res
if __name__ == '__main__':
    what = sys.argv[1] if len(sys.argv) > 1 else 'modes'; random.seed(7)
    if what == 'stress':
        S = [(sp + n, dict(r, ff9d=0x20, post=[p])) for sp, p in (('slow', (0xffd8, 0)), ('fast', (0xffd9, 0)), ('turbo', (0xffd9, 0x5a)))
             for n, r in (('_160', dict(ff98=0x80, ff99=0x1e)), ('_160_x1', dict(ff98=0x80, ff99=0x1e, ff9f=1)), ('_80attr', dict(ff98=3, ff99=0x15, ff9f=1)), ('_128', dict(ff98=0x80, ff99=0x7a, ff9f=1)))]
        for b in ('still_calm', 'still_busy'):
            for n, r, w, bd, t, l in run(S, b): print('%-10s %-14s wrong dots %6d of %d   %s' % (b, n, w, t, ' '.join(re.findall(r'(?:late|refresh)=\d+', l))))
        sys.exit()
    if what == 'modes': S = [(n, r) for n, r in F.jobs if not r.get('ff98', 0) & 8]
    if what == 'old': S = [('v%d_g%x' % (v, g), dict(coco=1, ff22=0x80 | g << 4 | 8 * (v & 1), v=v, f=0x11 + v + 8 * g, ff9c=0xf)) for v in range(8) for g in range(8)]
    if what == 'coco4': S = [('c%d_%x_%x' % (v, g, b >> 4), dict(coco=1, ff22=0x80 | g << 4 | 8 * (g >> 1 & 1), v=v, f=0x11 + v + 8 * g, ff9c=0xf, ff99=b)) for v in (6, 7) for g in range(8) for b in (0, 0x10)]
    if what == 'random':
        S = []
        for i in range(int(sys.argv[2]) if len(sys.argv) > 2 else 80):
            r = dict(ff98=random.choice([0, 0x80]) | random.randrange(8) | (8 if random.random() < .15 else 0), ff99=random.randrange(128) & ~(0x40 if random.random() < .8 else 0), ff9a=random.randrange(64), ff9c=random.randrange(16),
                     ff9d=random.randrange(256), ff9e=random.randrange(256), ff9f=random.choice([0, random.randrange(256)]))
            if r['ff99'] & 0x60 == 0x40: r['ff99'] ^= 0x40
            if i % 2: r.update(coco=1, ff22=random.randrange(32) << 3, v=random.randrange(8), f=random.randrange(128))
            S.append(('r%d' % i, r))
    R = run(S)
    for n, r, w, b, t, l in R:
        if w or b: print(n, 'wrong dots', w, 'border', b, {k: '%x' % v for k, v in r.items()})
    print(what, len(R), 'screens, picture same:', sum(not x[2] for x in R), 'border same:', sum(not x[3] for x in R), 'late reads:', sum(int(re.search(r'late=(\d+)', x[5])[1]) for x in R))
