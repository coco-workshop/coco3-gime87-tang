#!/usr/bin/python3
# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Pipeline finish for a routed board (neo-private/tools/pcb-review README, steps 1-2), using the canonical
pcbkit copied into ../../tools: tidy() and smooth() repeated until a pass changes nothing, then
match_schematic() against the schematic netlist, then a zone fill. Each step runs in its own process on the
saved board (pcbnew's track list goes stale after removals).
usage: polish.py board.kicad_pcb netlist.xml [clearance_mm]"""
import os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.environ.get('PCB_TOOLS', os.path.normpath(os.path.join(HERE, '..', 'tools')))

def step(code, *args):
    r = subprocess.run([sys.executable, '-c', code, *args], capture_output=True, text=True)
    out = [l for l in r.stdout.splitlines() if l.strip()]
    if r.returncode not in (0,):
        sys.exit('step failed:\n' + r.stdout + r.stderr)
    return out[-1] if out else ''

PRE = ("import sys, os; sys.path.insert(0, %r); import pcbnew, pcbkit; b = pcbnew.LoadBoard(sys.argv[1]);" % TOOLS)
if __name__ == '__main__':
    pcb, net = sys.argv[1], sys.argv[2]
    clr = sys.argv[3] if len(sys.argv) > 3 else '0.15'
    for i in range(6):
        t = step(PRE + "r = pcbkit.tidy(b); b.Save(sys.argv[1]); print(r); os._exit(0)", pcb)
        s = step(PRE + "r = pcbkit.smooth(b, clearance_mm=float(sys.argv[2])); b.Save(sys.argv[1]); print(r); os._exit(0)", pcb, clr)
        print('pass %d: tidy %s, smooth %s' % (i + 1, t, s))
        if t.startswith('(0, 0') and s.startswith('(0,'):
            break
    if net != '-':
        print('match_schematic', step(PRE + "r = pcbkit.match_schematic(b, sys.argv[2]); b.Save(sys.argv[1]); print(r); os._exit(0)", pcb, net))
    step(PRE + "pcbnew.ZONE_FILLER(b).Fill(b.Zones()); b.Save(sys.argv[1]); os._exit(0)", pcb)
