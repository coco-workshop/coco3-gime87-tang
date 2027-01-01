# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""The scanline effect (SCANLINES, rtl/coco3_dvi.sv) on HDMI, every dot, against the same screens without it: the first row of each pair unchanged, the second 25, 50 or
75 % darker, border included; with 450 and 480 lines, where every row is a row of its own, nothing may change. `scanlines.py build` builds the benches first."""
import os, sys
import numpy as np
import build as B, enhanced as E
from semi import scene
if 'build' in sys.argv: os.makedirs(B.OUT, exist_ok=True); B.rom('still'); B.rundir(); [B.ours('scan%d' % k, 'still', 'still_main.cpp', 1, k) for k in range(4)]
p4 = [(a, v) for a, v in scene(6, 0x8000, 0xf8)]; U = E.UNLOCK; white = ((0x3f,))
S = [('sc_text', E.LOCK + scene(0, 0), 1), ('sc_pmode4', E.LOCK + p4, 1), ('sc_80text', E.LOCK + E.screen(3, 0x15), 1), ('sc_320x16', E.LOCK + E.screen(0x80, 0x1e), 1), ('sc_640x4_225', E.LOCK + E.screen(0x80, 0x7d), 1),
     ('sc_320x256', U + E.screen(0xc0, 0x07), 1), ('sc_640x256', U + E.screen(0xc0, 0x0f), 1), ('sc_full352', U + E.screen(0xc0, 0x52), 1), ('sc_white', E.LOCK + E.screen(0x80, 0x1e, [0x3f]), 1),
     ('sc_320x16_50', E.LOCK + E.screen(0x88, 0x1e), 1), ('sc_450_640x16', U + E.screen(0xc0, 0xe6), 0), ('sc_450_320x256', U + E.screen(0xc0, 0xe7), 0), ('sc_450_text', U + E.screen(3, 0xf5), 0), ('sc_480_352x16', U + E.screen(0xc0, 0xd2), 0), ('sc_480_88x60', U + E.screen(0x43, 0xd1), 0)]
Z = np.zeros((240, 720, 3), np.uint8); got = {}; bad = 0
for k in range(4):
    E.shots([('%s_%d' % (n, k), E.PAL16 + w, Z) for n, w, _ in S], 'scan%d' % k, quiet=True)
    for n, _, _ in S: got[n, k] = [np.fromfile(B.OUT + '/enh/%s_%d%s' % (n, k, e), np.uint8).reshape(-1, 720, 3) for e in ('.rgb', '.low')]
DARK = {1: lambda c: (c >> 1) + (c >> 2), 2: lambda c: c >> 1, 3: lambda c: c >> 2}
for n, _, pairs in S:
    b = got[n, 0][0]; same = (b[::2] == b[1::2]).all(); ok = same == bool(pairs) and len(np.unique(b.reshape(-1, 3), axis=0)) > 1
    for k in DARK:
        for part in range(2 if '_50' in n else 1):
            e = got[n, 0][part].copy()
            if pairs: e[1::2] = DARK[k](e[1::2])
            ok = ok and (got[n, k][part] == e).all()
    bad += not ok; print('%-16s %s %s' % (n, 'pairs of rows' if pairs else 'every row its own', 'ok' if ok else 'WRONG'))
print('%d screens x 3 strengths, %d wrong' % (len(S), bad)); sys.exit(bad > 0)
