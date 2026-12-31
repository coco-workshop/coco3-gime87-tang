# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Semigraphics 8, 12 and 24 (docs/ENHANCED-MODES.md, section 5), on HDMI, every dot. The CoCo 1/2 text screen with a new row of 32 bytes every 3, 2 or 1 lines
instead of every 12, so line l of a character shows what that line shows on a text screen (SG4) that holds the bytes of its strip. The expected picture is cut
together from such SG4 screens, taken from the same core, locked; those are checked against the 1987 GIME87 model in stills.py (old). No CoCo 1 or 2 was compared."""
import os, sys
import numpy as np
import enhanced as E
from build import OUT
RAM = E.RAM; BANK = 0x30000; ROWS = 19; SG = {2: 3, 4: 2, 6: 1}                      # V: lines a strip; 19 rows of characters cover 225 lines
where = {}; at = 0x4000                                                              # the strips' SG4 screens, 1 KB apart; the SG data at offset 0 is random
for v, n in SG.items():
    for k in range(12 // n):
        where[v, k] = at
        for r in range(ROWS): a = BANK + (r * (12 // n) + k) * 32; RAM[BANK + at + r * 32:BANK + at + r * 32 + 32] = RAM[a:a + 32]
        at += 0x400
def scene(v, at, ff22=0, ff99=0, speed=((0xffd9, 0),)):
    w = list(speed) + [(0xffde, 0), (0xff23, 0), (0xff22, 0xf8), (0xff23, 4), (0xff22, ff22), (0xff98, 0), (0xff99, ff99), (0xff9a, 9), (0xff9c, 15), (0xff9d, BANK >> 11), (0xff9e, 0), (0xff9f, 0)]
    return w + [(0xffc0 + 2 * i + (v >> i & 1), 0) for i in range(3)] + [(0xffc6 + 2 * i + (at >> 9 + i & 1), 0) for i in range(7)] + [(0xff90, 0x80)]
def run(S, bench='still_calm'): z = np.zeros((240, 720, 3), np.uint8); E.shots([(n, E.PAL16 + w, z) for n, w in S], bench, quiet=True)
def load(n): return np.fromfile(OUT + '/enh/%s.rgb' % n, np.uint8).reshape(480, 720, 3)
bad = 0
def tell(n, ok): global bad; bad += not ok; print('%-24s %s' % (n, 'ok' if ok else 'WRONG'))
if __name__ == '__main__':
    bad = 0; TOP = {0: (192, 26), 0x20: (199, 24), 0x60: (225, 9)}
    look = [('', 0, 0), ('_css', 8, 0), ('_lower', 0x10, 0), ('_225', 0, 0x60), ('_199', 0, 0x20)]
    run([('sg4_%d_%d' % vk + x, E.LOCK + scene(0, a, c, h)) for vk, a in where.items() for x, c, h in look])
    fast = [(0xffd9, 0)]; turbo = [(0xffd9, 0), (0xffd9, 0x5a)]; slow = [(0xffd8, 0)]
    J = [('sg%d%s%s' % (24 // SG[v], x, t), v, x, c, h, sp) for v in SG for x, c, h in look for t, sp in (('', fast), ('_turbo', turbo), ('_slow', slow)) if t == '' or x == '']
    for bench in ('still_calm', 'still_busy'):
        run([(n, sp + E.UNLOCK + scene(v, 0, c, h, ())) for n, v, x, c, h, sp in J], bench)
        for n, v, x, c, h, sp in J:
            want = load('sg4_%d_0' % v + x).copy(); lines, top = TOP[h]
            for y in range(lines): want[2 * (top + y):2 * (top + y) + 2] = load('sg4_%d_%d' % (v, y % 12 // SG[v]) + x)[2 * (top + y):2 * (top + y) + 2]
            tell(n + bench[5:], (load(n) == want).all() and (load(n) != load('sg4_%d_0' % v + x)).any())
    # locked, and with V 0, 1, 3, 5 and 7: as before
    run([('v%d_%s' % (v, k), u + scene(v, 0)) for v in range(8) for k, u in (('open', E.UNLOCK), ('locked', E.LOCK))] + [('cg3_open', E.UNLOCK + scene(4, 0, 0xc0)), ('cg3_locked', E.LOCK + scene(4, 0, 0xc0))])
    for v in range(8):
        tell('V %d %s' % (v, 'changes' if v in SG else 'the same'), (load('v%d_open' % v) == load('v%d_locked' % v)).all() == (v not in SG))
    for v in SG: tell('V %d locked is SG4' % v, (load('v%d_locked' % v) == load('v0_locked')).all())
    tell('graphics, V 4', (load('cg3_open') == load('cg3_locked')).all()); print('%d wrong' % bad); sys.exit(bad > 0)
