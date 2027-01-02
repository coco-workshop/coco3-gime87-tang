# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""The sprite trial (rtl/gime_sprites.v), on HDMI, every dot: each screen once without the pointer and once with it. The second must be the first with the pointer laid over it, drawn here from its
picture (menu/mkpointer.py), at the place asked for, cut off at the picture's edges, and nothing else changed. Runs need build.py first. `pointer.py quick`: one place for each screen."""
import sys
import numpy as np
import enhanced as E
from build import FPGA, OUT
sys.path.insert(0, FPGA + '/menu'); from mkpointer import ROWS
IMG = np.array(ROWS); COL = {1: (0, 0, 0), 2: (255, 255, 255)}; NONE = np.zeros((240, 720, 3), np.uint8)
FN = lambda n, v: [(0xff8a, 0x47), (0xff8a, 0x46), (0xff89, n), (0xff8a, v)]
def place(x, y): return FN(0x2c, x >> 8 & 255) + FN(0x2d, x & 255) + FN(0x2e, y)
OFF, ON = FN(0x20, 0), FN(0x20, 0x80)
fast, slow, turbo = [(0xffd9, 0)], [(0xffd8, 0)], [(0xffd9, 0), (0xffd9, 0x5a)]
def coco(ff22, v, ff98=0, ff99=0):                                       # a CoCo 1/2 screen, as stills.py writes it
    return E.PAL16 + E.KNOCK(1) + [(a, d) for a, d in E.S.writes(dict(coco=1, ff22=ff22, v=v, f=0x11, ff9c=15, ff98=ff98, ff99=ff99)) if a != 0xffd9 and not 0xffb0 <= a < 0xffc0]
def coco3(a, b): return E.PAL16 + E.KNOCK(1) + E.screen(a, b)[1:]
# name, writes, width in half dots, first line, lines
S = [('320x16', coco3(0x80, 0x1e), 640, 26, 192), ('640x4', coco3(0x80, 0x1d), 640, 26, 192), ('512x2', coco3(0x80, 0x10), 512, 26, 192), ('160x256c', coco3(0x80, 0x1f), 640, 26, 192), ('320x225', coco3(0x80, 0x7e), 640, 9, 225),
     ('320x199', coco3(0x80, 0x3e), 640, 24, 199), ('320x210', coco3(0x80, 0x5e), 640, 18, 210), ('320x256c', coco3(0xc0, 0x07), 640, 26, 192), ('256x256c', coco3(0xc0, 0x03), 512, 26, 192), ('640x256c', coco3(0xc0, 0x0f), 640, 26, 192),
     ('640x450', coco3(0xc0, 0xe6), 640, 9, 225), ('320x450', coco3(0xc0, 0xe7), 640, 9, 225), ('704x240', coco3(0xc0, 0x5f), 704, 0, 240), ('704x480', coco3(0xc0, 0xd6), 704, 0, 240), ('352x480', coco3(0xc0, 0xd7), 704, 0, 240),
     ('80col', coco3(3, 0x14), 640, 26, 192), ('32col', coco3(3, 0x00), 512, 26, 192), ('80x56', coco3(3, 0xf4), 640, 9, 225), ('88x60', coco3(0x43, 0xd0), 704, 0, 240),
     ('pmode4', coco(0xf8, 6), 512, 26, 192), ('pmode3', coco(0xe8, 6), 512, 26, 192), ('coco_text', coco(0x00, 0), 512, 26, 192)]
W = lambda w: w
def places(w, n):
    return [(0, 0), (1, 1), (37, 50), (w // 2, n // 2), (w - 16, n - 16), (w - 1, n - 1), (w - 7, 3), (-15, 20), (-1, n - 5), (w, 10), (w + 40, 11), (-16, 12), (-32768, 5), (32767, 6), (10, n), (20, 255), (0x300, 9), (0x400, 9)]
def laid(off, w, top, n, x, y):
    im = off.copy(); x0 = 360 - w // 2
    for r in range(16):
        for c in range(16):
            if IMG[r, c] and 0 <= x + c < w and y + r < n:
                l = top + y + r
                if l < 240: im[2 * l:2 * l + 2, x0 + x + c] = COL[IMG[r, c]]
    return im
def shot(name): return np.fromfile(OUT + '/enh/%s.rgb' % name, np.uint8).reshape(480, 720, 3)
if __name__ == '__main__':
    bad = late = count = 0; J = []; K = []
    for i, (n, w, wd, top, h) in enumerate(S):
        J.append(('p_%s_off' % n, fast + w + OFF, NONE)); P = places(wd, h); P = [P[(5 * i + j) % len(P)] for j in range(1)] + [(37, 50)] if 'quick' in sys.argv else P
        for j, (x, y) in enumerate(P):
            t = 'p_%s_%d' % (n, j); J.append((t, [fast, slow, turbo][(i + j) % 3] + w + ON + place(x, y), NONE)); K.append((t, 'p_%s_off' % n, wd, top, h, x, y))
    # off with a place set; on, but the enhanced modes locked; on again in the same place
    w = S[0][1]; J += [('p_off_placed', fast + w + place(37, 50) + OFF, NONE), ('p_locked', fast + w + ON + E.KNOCK(0), NONE), ('p_unlocked', fast + w + ON + place(37, 50) + E.KNOCK(0) + E.KNOCK(1), NONE)]   # each scene sets all it needs: they are shared out over several simulators
    for bench in ('still_calm', 'still_busy'):
        E.shots(J, bench, quiet=True); late += E.LATE; offs = {}
        for t, o, wd, top, h, x, y in K:
            want = laid(shot(o), wd, top, h, x, y); d = (shot(t) != want).any(2); count += 1
            if d.any(): bad += 1; print(bench, t, 'at', (x, y), 'WRONG dots', int(d.sum()), 'first', tuple(int(v) for v in np.argwhere(d)[0]))
            if t.endswith('_0') and (want == shot(o)).all() and 0 <= x < wd - 1 and y < h: bad += 1; print(t, 'WRONG: no pointer expected?')
        for t, same in (('p_off_placed', 1), ('p_locked', 1)):
            if (shot(t) != shot('p_320x16_off')).any(): bad += 1; print(bench, t, 'WRONG: not the screen without it')
        if (shot('p_unlocked') != laid(shot('p_320x16_off'), 640, 26, 192, 37, 50)).any(): bad += 1; print(bench, 'p_unlocked WRONG')
    print(count, 'screens with the pointer,', bad, 'wrong, late memory reads', late); sys.exit(bad > 0 or late > 0)
