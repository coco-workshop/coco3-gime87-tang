# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Text in the enhanced modes worked through the function registers ($10 on; docs/REGISTERS.md), on HDMI, every dot against text() of enhanced.py, which knows nothing of the core:
16 colours (function $10 bit 0). RAM is random, so every attribute byte comes up many times on every screen; the last check makes sure of it."""
import sys
import enhanced as E
FN = lambda n, v: [(0xff8a, 0x47), (0xff8a, 0x46), (0xff89, n), (0xff8a, v)]
fast, turbo, slow = [(0xffd9, 0)], [(0xffd9, 0), (0xffd9, 0x5a)], [(0xffd8, 0)]
G16 = [E.colour(c) for c in E.S.F.PAL]; bd = E.colour(0x09); assert len(set(G16)) >= 15
C = [tuple(int(x) for x in E.rng.integers(0, 16, 3)) for _ in range(17)]; W = [(0xffb0 + i, v) for i, c in enumerate(C[:16]) for v in E.split(c)]
def regs(v98, v99, h=0, vs=0, b=(0x09,)): return [x if x[0] != 0xff9c else (0xff9c, vs) for x in E.screen(v98, v99, b, h)[1:]]
def T(n, v98, v99, h=0, vs=0, sp=fast, k=1, c=1, pre=()):
    return ('%s_%02x%02x' % (n, v98, v99) + ('_x%02x' % h if h else '') + ('_v%d' % vs if vs else ''), sp + E.PAL16 + E.KNOCK(k) + list(pre) + regs(v98, v99, h, vs) + FN(0x10, c), E.text(v98, v99, G16, bd, h, vs, new=k >> 2 & 1, c16=c & 1))
def main():
    s = [T('c16' + n, v98, v99, sp=sp, k=k) for n, sp in (('', fast), ('_turbo', turbo), ('_slow', slow)) for k in (1, 5) for v98, v99 in ((3, 0x15), (4, 0xf5), (0x43, 0xd1)) for n in [n + ('_font' if k == 5 else '')]]
    s += [T('c16', l, v) for l in (0, 2, 3, 4, 5, 6) for v in (0x75, 0xf5)] + [T('c16', 3, v) for v in (0x15, 0x05, 0x11, 0x01, 0x95, 0x85, 0x91, 0x81, 0x35, 0x55, 0x17, 0x1d)]
    s += [T('c16', b, v) for b in (0x43, 0x44, 0x46) for v in (0x51, 0x41, 0xd1, 0xc1, 0x71)] + [T('c16', 3, 0x15, h=h) for h in (1, 6, 0x7f, 0x81)] + [T('c16', 4, 0xf5, h=h) for h in (1, 0x81)] + [T('c16', l, v, vs=n) for l, v, n in ((4, 0x75, 3), (3, 0x75, 12), (4, 0xf5, 4))]
    # nothing in text without attributes, in graphics, and off: each the same as ever
    s += [T('c16_noattr', 3, v) for v in (0x14, 0x04, 0x94)] + [T('off', 3, 0x15, c=0), T('off', 4, 0xf5, c=0), ('on_off', fast + E.PAL16 + E.KNOCK(1) + regs(3, 0x15) + FN(0x10, 1) + FN(0x10, 0), E.text(3, 0x15, G16, bd))]
    s += [('gfx_%02x%02x' % (a, b), fast + E.PAL16 + E.KNOCK(1) + FN(0x10, 1) + regs(a, b), E.picture(a, b, E.POWER_UP if b & 3 == 3 else G16, bd, b & 3 == 3)) for a, b in ((0x80, 0x1e), (0x80, 0x1d), (0xc0, 0x1f), (0xc0, 0xe6), (0xc0, 0x56))]
    s += [('locked', fast + E.PAL16 + FN(0x10, 1) + E.LOCK + regs(3, 0x15), E.text(3, 0x15, G16, bd))]
    s += [('c16_12bit', fast + E.UNLOCK + W + FN(0x10, 1) + regs(3, 0x15, b=E.split(C[16])), E.text(3, 0x15, C[:16], C[16], c16=1))]
    bad = E.shots(s) + E.shots(s[:6], 'still_busy')
    at = {E.RAM[E.BASE + y * 160 + 2 * i + 1] for y in range(24) for i in range(80)}; print('attribute bytes on the first screen:', len(at)); bad += len(at) < 255
    # CoCo 1/2 text and semigraphics: the two are compared
    import numpy as np; cc = [('c16_coco%d' % k, fast + E.PAL16 + E.KNOCK(1) + FN(0x10, k) + E.screen(0, 0)[1:] + [(0xff90, 0x80), (0xff9c, 15), (0xff9a, 9)], np.zeros((240, 720, 3), np.uint8)) for k in (0, 1)]; E.shots(cc, procs=1, quiet=True)
    a, b = (np.fromfile(E.OUT + '/enh/c16_coco%d.rgb' % k, np.uint8) for k in (0, 1)); ok = (a == b).all() and len(np.unique(a)) > 2; print('CoCo 1/2 text the same:', ok); bad += not ok
    print('late memory reads', E.LATE, ' wrong', bad); sys.exit(int(bad > 0))
if __name__ == '__main__': main()
