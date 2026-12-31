#!/usr/bin/python3
# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Freerouting result -> routes file for gen_pcb.py (the repo keeps the routing as hardware/main.routes, so build.sh
rebuilds the board, its pours and silkscreen from the generators).
usage (from hardware/): python3 fr/to_routes.py fr/out/main-fr.kicad_pcb main.routes [main]"""
import os, sys, pcbnew
src, dst = sys.argv[1], sys.argv[2]
OX, OY = (180, 150) if (sys.argv[3] if len(sys.argv) > 3 else 'main') == 'main' else (100, 100)   # as gen_pcb.py
b = pcbnew.LoadBoard(src)
L = {pcbnew.F_Cu: 0, pcbnew.B_Cu: 1, pcbnew.In2_Cu: 2}   # In2: debug socket board's inner signal layer
mm = lambda v, o: '%.4f' % (v / 1e6 - o)
out = []
for t in b.GetTracks():
    n = t.GetNetname()
    if t.GetClass() == 'PCB_TRACK':
        s, e = t.GetStart(), t.GetEnd()
        out.append(f'T {n} {L[t.GetLayer()]} {mm(s.x, OX)} {mm(s.y, OY)} {mm(e.x, OX)} {mm(e.y, OY)} {t.GetWidth() / 1e6:.2f}')
    elif t.GetClass() == 'PCB_VIA':
        p = t.GetPosition(); out.append(f'V {n} {mm(p.x, OX)} {mm(p.y, OY)}')
open(dst, 'w').write('\n'.join(out) + '\n')
print(len(out), 'items ->', dst)
os._exit(0)
