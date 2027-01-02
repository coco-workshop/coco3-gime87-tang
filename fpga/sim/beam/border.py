# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""The full-border modes (docs/ENHANCED-MODES.md, section 10), on HDMI, every dot, against pictures worked out from RAM (enhanced.py, picture)."""
import sys
import numpy as np
import enhanced as E
from enhanced import UNLOCK, LOCK, PAL16, POWER_UP, OUT, colour, screen, picture, split
G16 = [colour(c) for c in E.S.F.PAL]; bd = colour(0x09); NONE = np.zeros((240, 720, 3), np.uint8)
def txt(a, b, h=0, vs=0, **k): return E.text(a, b, G16, bd, h, vs, **k)
def pic(a, b, h=0, vs=0): return picture(a, b, POWER_UP if b & 3 == 3 else G16, bd, b & 3 == 3, h, vs)
def shifted(p):                                                             # the picture from 8 * p bytes further on, with $FF9F = 1
    b, E.BASE = E.BASE, E.BASE + 8 * p; r = pic(0xc0, 0x5f, 1); E.BASE = b; return r
if __name__ == '__main__':
    fast = [(0xffd9, 0)]; F = [(0xffd9, 0), (0xffd9, 0x5a)]; slow = [(0xffd8, 0)]; U = PAL16 + UNLOCK
    T = [('fb%s_%02x' % (t, v), sp + U + screen(0xc0, v)[1:], pic(0xc0, v)) for t, sp in (('', fast), ('_turbo', F), ('_slow', slow)) for v in (0x52, 0x53, 0x72, 0x73, 0x32, 0x12, 0x56, 0x57, 0x76, 0x17, 0x51, 0x59, 0x58, 0x71, 0x18, 0xd2, 0xd1, 0xd3, 0xd8, 0xd9, 0xf2, 0x91)]
    N = len(T)
    L = [('fb%s_%02x' % (t, v), sp + U + screen(0xc0, v)[1:], pic(0xc0, v)) for t, sp in (('', fast), ('_turbo', F), ('_slow', slow)) for v in (0x5f, 0x7f, 0x3f, 0x1f)]; NL = len(L)      # rows of 704 bytes, read four words at a time
    L += [('fb_lpr%d_5f' % l, U + screen(0xc0 | l, 0x5f), pic(0xc0 | l, 0x5f)) for l in range(1, 7)] + [('fb_x%02x_5f%s' % (h, t), sp + U + screen(0xc0, 0x5f, hoff=h)[1:], pic(0xc0, 0x5f, h)) for h in (1, 2, 3, 4, 5, 6, 7, 8, 0x7e, 0x7f, 0x81, 0xd5) for t, sp in (('', F), ('_s', slow))]
    at = lambda p: [x if x[0] != 0xff9e else (0xff9e, x[1] + p) for x in screen(0xc0, 0x5f, hoff=1)]                            # a start that is not on a multiple of 16 bytes
    L += [('fb_at%d_5f' % p, U + at(p), np.concatenate([shifted(p)], 0)) for p in (1, 2, 3)]
    L += [('fb_vs%d_5f' % n, U + [x if x[0] != 0xff9c else (0xff9c, n) for x in screen(0xc3, 0x5f)], pic(0xc3, 0x5f, 0, n)) for n in (1, 5)] + [('fb_bit7_5f', U + screen(0xc0, 0xdf), pic(0xc0, 0x5f)), ('fb_lock_5f', LOCK + PAL16 + screen(0xc0, 0x1f), picture(0x80, 0x1f, [G16[0]] * 256, bd, 1)), ('fb_no_bit6_5f', U + screen(0x80, 0x5f), pic(0x80, 0x5f))]
    L += [('fb_from_%02x%02x_5f' % o, U + screen(*o) + screen(0xc0, 0x5f), pic(0xc0, 0x5f)) for o in ((0x80, 0x1e), (0xc0, 0x07), (0xc0, 0x4f), (0xc0, 0xe7), (0xc0, 0x57), (0xc0, 0x52), (0xc0, 0xd2))] + [('fb_5f_to_%02x%02x' % o, U + screen(0xc0, 0x5f) + screen(*o), pic(*o)) for o in ((0x80, 0x1e), (0xc0, 0x07), (0xc0, 0x4f), (0xc0, 0xe7), (0xc0, 0x57), (0xc0, 0x52), (0xc0, 0xd2))]
    # two rows of 352 bytes a line, read four words at a time: 704 x 480 in 16 colours, 352 x 480 in 256
    D = [('fb%s_%02x' % (t, v), sp + U + screen(0xc0, v)[1:], pic(0xc0, v)) for t, sp in (('', fast), ('_turbo', F), ('_slow', slow)) for v in (0xd6, 0xd7, 0xf6, 0xf7, 0xb6, 0x97)]; ND = len(D)
    D += [('fb_lpr%d_%02x' % (l, v), U + screen(0xc0 | l, v), pic(0xc0 | l, v)) for l in range(1, 7) for v in (0xd6, 0xd7)]
    D += [('fb_x%02x_%02x%s' % (h, v, t), sp + U + screen(0xc0, v, hoff=h)[1:], pic(0xc0, v, h)) for h in (1, 2, 3, 4, 5, 6, 7, 8, 0x7f, 0x81, 0xd5) for v, t, sp in ((0xd6, '', F), (0xd7, '_s', slow))]
    D += [('fb_vs%d_%02x' % (n, v), U + [x if x[0] != 0xff9c else (0xff9c, n) for x in screen(0xc3, v)], pic(0xc3, v, 0, n)) for n in (1, 2, 5) for v in (0xd6, 0xd7)]
    D += [('fb_from_%02x%02x_%02x' % (o + (v,)), U + screen(*o) + screen(0xc0, v), pic(0xc0, v)) for o in ((0x80, 0x1e), (0xc0, 0x4f), (0xc0, 0x87), (0xc0, 0x5f), (0xc0, 0x56), (0xc0, 0xd2)) for v in (0xd6, 0xd7)]
    D += [('fb_%02x_to_%02x%02x' % ((v,) + o), U + screen(0xc0, v) + screen(*o), pic(*o)) for o in ((0x80, 0x1e), (0xc0, 0x4f), (0xc0, 0x87), (0xc0, 0x5f), (0xc0, 0x56), (0xc0, 0xd2)) for v in (0xd6, 0xd7)]
    if 'double' in sys.argv: b = E.shots(D) + E.shots(D[:ND], 'still_busy'); print(b, 'wrong'); sys.exit(b > 0)
    L += D
    if 'long' in sys.argv: b = E.shots(L) + E.shots(L[:NL], 'still_busy'); print(b, 'wrong'); sys.exit(b > 0)
    T += [('fb_lpr%d_%02x' % (l, v), U + screen(0xc0 | l, v), pic(0xc0 | l, v)) for l in range(1, 7) for v in (0x52, 0x53, 0x56, 0x57, 0x51, 0x58, 0xd2, 0xd1)]
    T += [('fb_x%02x_%02x' % (h, v), sp + U + screen(0xc0, v, hoff=h)[1:], pic(0xc0, v, h)) for sp in (F,) for h in (1, 6, 0x7f, 0x81, 0xd5) for v in (0x52, 0x53, 0x56, 0x57, 0x51, 0x59, 0x58, 0xd2, 0xd1)]
    T += [('fb_vs%d' % n, U + [x if x[0] != 0xff9c else (0xff9c, n) for x in screen(0xc3, 0x52)], pic(0xc3, 0x52, 0, n)) for n in (1, 5)]
    C = [tuple(int(x) for x in E.rng.integers(0, 16, 3)) for _ in range(17)]; W = [(0xffb0 + i, v) for i, c in enumerate(C[:16]) for v in split(c)]
    T += [('fb_12bit', UNLOCK + W + screen(0xc0, 0x52, split(C[16])), picture(0xc0, 0x52, C[:16], C[16], 0)), ('fb_12bit_4', UNLOCK + W + screen(0xc0, 0x51, split(C[16])), picture(0xc0, 0x51, C[:16], C[16], 0))]
    # to and from the other kinds of row and heights; both kinds of step in one frame
    O = [(0x80, 0x1e), (0x80, 0x1a), (0x80, 0x5e), (0x80, 0x7e), (0xc0, 0x07), (0xc0, 0x02), (0xc0, 0x4f), (0xc0, 0xe7), (0x80, 0x9e), (0xc0, 0x56), (0xc0, 0x57), (0xc0, 0x51), (0xc0, 0x58), (0xc0, 0xd2)]
    T += [('fb_from_%02x%02x' % o, U + screen(*o) + screen(0xc0, 0x52), pic(0xc0, 0x52)) for o in O] + [('fb_to_%02x%02x' % o, U + screen(0xc0, 0x52) + screen(*o), pic(*o)) for o in O]
    # what must not change: without bit 6, with CRES 00 and 01, and locked. $FF99 bit 7 does nothing with these rows
    T += [('fb_no_bit6', U + screen(0x80, 0x52), pic(0x80, 0x52)), ('fb_2col', U + screen(0xc0, 0x50), pic(0x80, 0x50)), ('fb_352_4col', U + screen(0xc0, 0x55), pic(0x80, 0x55)), ('fb_160', U + screen(0xc0, 0x5e), pic(0x80, 0x5e)),
          ('fb_80', U + screen(0xc0, 0x55), pic(0x80, 0x55)), ('fb_128', U + screen(0xc0, 0x5a), pic(0x80, 0x5a)), ('fb_locked', LOCK + PAL16 + screen(0xc0, 0x12), pic(0x80, 0x12))]
    # text, 44 and 88 columns: $FF98 bit 6 without bit 7. Attribute bytes with the blink bit are compared with both states
    X = []; tx = lambda n, a, b, sp=fast, h=0, vs=0, k=1, **o: X.append((n, sp + PAL16 + E.KNOCK(k) + [x if x[0] != 0xff9c else (0xff9c, vs) for x in screen(a, b, hoff=h)[1:]], [txt(a, b, h, vs, hide=q, new=k >> 2 & 1, **o) for q in ((0, 1) if b & 1 else (0,))]))
    for t, sp in (('', fast), ('_turbo', F), ('_slow', slow)):
        for v in (0x50, 0x51, 0x40, 0x41, 0xd0, 0xd1, 0xc0, 0xc1): tx('ft%s_%02x' % (t, v), 0x43, v, sp)
    M = len(X)
    for v in (0x11, 0x31, 0x71, 0x91, 0xf1, 0x10, 0x00, 0x01, 0x5b, 0x59): tx('ft_h_%02x' % v, 0x43, v)
    for a in (0x40, 0x41, 0x42, 0x44, 0x45, 0x46): tx('ft_lpr_%02x' % a, a, 0x51); tx('ft_lpr2_%02x' % a, a, 0xd1)
    for h in (1, 6, 0x7f, 0x81, 0xd5):
        for v in (0x51, 0x50, 0x41, 0x40, 0xd1): tx('ft_x%02x_%02x' % (h, v), 0x43, v, F, h)
    for n in (1, 5, 7): tx('ft_vs%d' % n, 0x43, 0x51, vs=n); tx('ft_vs%d_2' % n, 0x43, 0xd1, vs=n)
    for v in (0x50, 0x51, 0x41, 0xd1, 0xc0): tx('ft_font_%02x' % v, 0x43, v, k=5)
    tx('ft_font_lpr', 0x46, 0x51, k=5)
    O2 = [((0xc0, 0x52), pic), ((0xc0, 0xd1), pic), ((0x80, 0x1e), pic), ((3, 0x15), txt), ((3, 0xf5), txt), ((0x43, 0x41), txt), ((0x43, 0xd1), txt)]
    for (a, b), f in O2:
        two = [txt(a, b, hide=q) for q in (0, 1)] if f is txt else [f(a, b)]
        X.append(('ft_from_%02x%02x' % (a, b), U + screen(a, b) + screen(0x43, 0x51), [txt(0x43, 0x51, hide=q) for q in (0, 1)])); X.append(('ft_to_%02x%02x' % (a, b), U + screen(0x43, 0x51) + screen(a, b), two))
    # what must not change: 40 and 80 columns with bit 6, and everything locked
    for n, pre, a, b, c in (('ft_cols80', U, 0x43, 0x15, 3), ('ft_cols40', U, 0x43, 0x05, 3), ('ft_cols80_450', U, 0x43, 0xf5, 3), ('ft_locked_64', LOCK + PAL16, 0x43, 0x11, 3), ('ft_locked_32', LOCK + PAL16, 0x43, 0x00, 3)):
        X.append((n, pre + screen(a, b), [txt(c, b, hide=q) for q in (0, 1)]))
    def texts(L, bench):
        E.shots([(n, w, p[0]) for n, w, p in L], bench, quiet=True); n = E.LATE > 0
        for name, _, p in L:
            g = np.fromfile(OUT + '/enh/' + name + '.rgb', np.uint8).reshape(480, 720, 3)
            full = [q if len(q) == 480 else np.repeat(q, 2, 0) for q in p]; hit = [i for i, q in enumerate(full) if q.shape == g.shape and (q == g).all()]
            if not hit: n += 1; w = np.argwhere((g != full[0]).any(2)) if g.shape == full[0].shape else []; print('%-22s WRONG: %d dots, first at %s' % (name, len(w), w[0] if len(w) else '-'))
        print('text: %d screens, %d wrong, late memory reads %d (%s)' % (len(L), n, E.LATE, bench)); return n
    if 'text' in sys.argv: b = texts(X, 'still_calm') + texts(X[:M], 'still_busy'); print(b, 'wrong'); sys.exit(b > 0)
    bad = E.shots(T + L) + E.shots(T[:N] + L[:NL], 'still_busy') + texts(X, 'still_calm') + texts(X[:M], 'still_busy')
    # 50 Hz: the same rows, 27 lines lower than at 60 Hz (18 of HDMI's 576, 50 Hz having 27 more above). Each scene twice, as in enhanced.py
    E.shots([('fb50_%02x' % v, U + screen(0xc8, v), NONE) for v in (0x52, 0x72, 0x53, 0x5f) for _ in (0, 1)], procs=1, quiet=True)
    for v in (0x52, 0x72, 0x53, 0x5f):
        a = np.concatenate([np.fromfile(OUT + '/enh/fb50_%02x' % v + e, np.uint8) for e in ('.rgb', '.low')]).reshape(-1, 720, 3); w = pic(0xc0, v); t = np.flatnonzero((a[:, 100:600] != a[0, 0]).any((1, 2))); n = 480 if v & 0x60 == 0x40 else 450
        ok = len(t) and t[-1] - t[0] + 1 == n and (a[t[0]:t[0] + n:2] == w[0 if n == 480 else 9:][:n // 2]).all(); bad += not ok; print('fb50_%02x                %s, on HDMI lines %s' % (v, 'ok' if ok else 'WRONG', (t[0], t[-1]) if len(t) else t))
    E.shots([('fb50t_%02x' % v, U + screen(0x4b, v), NONE) for v in (0x51, 0xd1) for _ in (0, 1)], procs=1, quiet=True)
    for v in (0x51, 0xd1):
        a = np.concatenate([np.fromfile(OUT + '/enh/fb50t_%02x' % v + e, np.uint8) for e in ('.rgb', '.low')]).reshape(-1, 720, 3); t = np.flatnonzero((a[:, 100:600] != a[0, 0]).any((1, 2))); w = [txt(0x43, v, hide=q) for q in (0, 1)]
        ok = any((a[54:534] == (np.repeat(q, 2, 0) if len(q) == 240 else q)).all() for q in w); bad += not ok; print('fb50t_%02x               %s, on HDMI lines %s' % (v, 'ok' if ok else 'WRONG', (t[0], t[-1]) if len(t) else t))
    print(bad, 'wrong'); sys.exit(bad > 0)
