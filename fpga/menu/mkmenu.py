#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""The setup menu's fixed pages (docs/proposals/setup-menu.md, step 1): writes rtl/gime_menu_pages.vh. `python3 mkmenu.py` writes it, `python3 mkmenu.py check`
tells whether it is up to date. overlay() draws a page over a picture as the core must, for the checks (needs numpy).
Four pages of 16 rows of 32 characters: 0 Sound, 1 Video, 2 System, 3 the message while reset is held (5 rows). Nothing in them works yet."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); RTL = os.path.join(HERE, '..', 'rtl'); sys.path.insert(0, os.path.join(HERE, '..', 'font'))
import mkfont
NAVY = 0x000046                                      # colours: letter, ground; the same table is in rtl/gime_menu_overlay.v
COLOURS = [(0xffffff, NAVY), (0xffdd55, NAVY), (0x78d2ff, NAVY), (0x96a0c8, NAVY), (NAVY, 0xffffff), (NAVY, 0x78d2ff)]
TEXT, TITLE, LINE, INFO, CHOSEN, TAB = range(6)
OWN = {'↑': 0x80, '←': 0x81, '→': 0x82, '↓': 0x83, '◄': 0x8a, '►': 0x8b}
code = lambda c: OWN[c] if c in OWN else c.encode('cp437')[0]
def row(s, kind): assert len(s) == 32, s; return [(code(c), kind) for c in s]
def inside(s, kind): r = row('║' + s.ljust(30) + '║', kind); r[0] = r[31] = (code('║'), LINE); return r
TOP, BOTTOM, RULE = (row(a + b * 30 + c, LINE) for a, b, c in ('╔═╗', '╚═╝', '╟─╢'))
def page(n, items):
    """items: (name, setting), or a text, or None for an empty row; the first is the chosen one"""
    tabs = inside('', LINE); x = 2
    for i, t in enumerate(('Sound', 'Video', 'System')):
        for c in ' %d %s ' % (i + 1, t): tabs[x] = (code(c), TAB if i == n else LINE); x += 1
    P = [TOP, inside('GIME-TANG SETUP'.center(30), TITLE), tabs, RULE]
    for k, it in enumerate(items):
        if it is None: P.append(inside('', TEXT))
        elif isinstance(it, str): P.append(inside(' ' + it, INFO))
        else: P.append(inside(' ' + it[0] + ('◄%s►' % it[1] if k == 0 else it[1] + ' ').rjust(29 - len(it[0])), CHOSEN if k == 0 else TEXT))
    P += [inside('', TEXT)] * (12 - len(P)) + [RULE, inside(' ↑↓ choose ←→ change 1-3 page', LINE), inside(' ENTER done      BREAK cancel', LINE), BOTTOM]; assert len(P) == 16; return P
def pages():
    v = open(os.path.join(HERE, '..', '..', 'VERSION')).read().strip()
    return [page(0, [('Orchestra-90', 'On'), ('CoCo PSG', 'Off'), ('Game Master', 'Off'), ('Symphony 12', 'Off'), None, ('Card clock', 'Fixed')]),
            page(1, [('Artifact colors', 'Blue first'), ('Enhanced modes', 'By program'), ('Enhanced font', 'Off'), ('Semigraphics 6', 'Off')]),
            page(2, [('Memory', '8 MB'), ('Turbo 2.86 MHz', 'By program'), None, ('Plain GIME87', 'Set →'), ('Power-up settings', 'Set →'), None, ('v' + v).ljust(17) + 'RAM test --', 'ID $A4'.ljust(22) + 'ROM --']),
            [TOP, inside('', TEXT), inside('RELEASE RESET FOR SETUP'.center(30), TITLE), inside('', TEXT), BOTTOM] + [row(' ' * 32, TEXT)] * 11]
TOPLINE = [80, 80, 80, 190]; ROWS = [16, 16, 16, 5]   # first HDMI line at 60 Hz (48 more at 50 Hz), and rows
def overlay(pic, n, hz50=False):
    """pic: an HDMI picture, 720 dots wide; page n drawn over it"""
    import numpy as np
    g = mkfont.font(); im = pic.copy(); P = pages()[n]; rgb = lambda v: (v >> 16, v >> 8 & 255, v & 255)
    for y in range(ROWS[n] * 20):
        r, l = y // 20, y % 20 // 2
        for c, (ch, a) in enumerate(P[r]):
            b = g[ch][l - 1] if 1 <= l <= 8 else g[ch][0 if l == 0 else 7] if ch in mkfont.JOIN else 0       # 10 lines: the character from the second on; lines and boxes reach the next row
            for d in range(8): im[TOPLINE[n] + 48 * hz50 + y, 104 + c * 16 + d * 2:106 + c * 16 + d * 2] = rgb(COLOURS[a][0 if b >> 7 - d & 1 else 1])
    return im
def text():
    P = [c for p in pages() for r in p for c in r]; out = ['// Made by fpga/menu/mkmenu.py: do not edit. The setup menu\'s pages, entry {page,row,column}: 2048 characters and their colours.',
        '// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang). GPL-3.0-or-later.']
    for name, k, w in (('MENU_CHARS', 0, 8), ('MENU_COLOURS', 1, 4)):
        v = [c[k] for c in P]; out.append('localparam [%d:0] %s = {' % (2048 * w - 1, name))
        L = ["  %d'h%s" % (64 * w, ''.join('%0*x' % (w // 4, x) for x in reversed(v[i:i + 64]))) for i in range(0, 2048, 64)]; out.append(',\n'.join(reversed(L)) + '};')
    return '\n'.join(out) + '\n'
if __name__ == '__main__':
    f = RTL + '/gime_menu_pages.vh'
    if 'check' in sys.argv: ok = os.path.exists(f) and open(f).read() == text(); print('up to date' if ok else 'OUT OF DATE'); sys.exit(not ok)
    open(f, 'w').write(text())
