# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Semigraphics 6 ($FF8A bit 3; docs/ENHANCED-MODES.md, section 5), on HDMI, every dot. A character of SG6 has three strips of four lines, each two blocks wide
in one of two colours. The expected picture is cut together, as in semi.py, from three text screens of the same core, locked: in each, every byte from $80 up is
the SG4 byte with that strip's two blocks, above and below, in SG6's colour, and every letter is itself. Then: off, and on without $FF22 bit 4, it is SG4."""
import sys
import enhanced as E
from semi import scene, run, load, BANK, RAM
import semi
at = {}; a = 0xa000
for css in (0, 1):
    for k in range(3):
        at[css, k] = a
        for i in range(19 * 32):
            b = int(RAM[BANK + i])
            if b & 128: two = b >> (4 - 2 * k) & 3; b = 128 | (css << 2 | 2 | b >> 6 & 1) << 4 | two << 2 | two
            RAM[BANK + a + i] = b
        a += 0x400
TOP = {0: (192, 26), 0x20: (199, 24), 0x60: (225, 9)}
fast = [(0xffd9, 0)]; turbo = [(0xffd9, 0), (0xffd9, 0x5a)]; slow = [(0xffd8, 0)]
G = 0x10; look = [('', G, 0), ('_css', G | 8, 0), ('_225', G, 0x60), ('_199', G, 0x20), ('_gm', 0x70, 0)]; S = E.KNOCK(8)
run([('cut%d%s' % (k, x), E.LOCK + scene(0, at[c >> 3 & 1, k], c, h)) for k in range(3) for x, c, h in look] + [('sg4' + x, E.LOCK + scene(0, 0, c, h)) for x, c, h in look + [('_plain', 0, 0)]])
J = [('sg6%s%s%s' % (x, t, o), u, x, c, h, sp) for x, c, h in look for t, sp in (('', fast), ('_turbo', turbo), ('_slow', slow)) for o, u in (('', S), ('_enh', E.KNOCK(9)), ('_all', E.KNOCK(15))) if x == '' or t + o == '']
for bench in ('still_calm', 'still_busy'):
    run([(n, sp + u + scene(0, 0, c, h, ())) for n, u, x, c, h, sp in J], bench)
    for n, u, x, c, h, sp in J:
        want = load('cut0' + x).copy(); lines, top = TOP[h]
        for y in range(lines): r = slice(2 * (top + y), 2 * (top + y) + 2); want[r] = load('cut%d%s' % (y % 12 // 4, x))[r]
        semi.tell(n + bench[5:], (load(n) == want).all() and (load(n) != load('sg4' + x)).any())
run([('no_gm', S + scene(0, 0, 0, 0)), ('off', S + E.LOCK + scene(0, 0, G, 0)), ('others', E.KNOCK(7) + scene(0, 0, G, 0)), ('cg3', S + scene(4, 0, 0xc0 | G, 0)), ('cg3_lock', E.LOCK + scene(4, 0, 0xc0 | G, 0))])
semi.tell('$FF22 bit 4 off: SG4', (load('no_gm') == load('sg4_plain')).all()); semi.tell('bit 3 off: SG4', (load('off') == load('sg4')).all())
semi.tell('bits 0-2 on, 3 off: SG4', (load('others') == load('sg4')).all()); semi.tell('graphics', (load('cg3') == load('cg3_lock')).all())
print('%d wrong' % semi.bad); sys.exit(semi.bad > 0)
