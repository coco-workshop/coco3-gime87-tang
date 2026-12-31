#!/usr/bin/python3
# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Give every PCB pad the net KiCad's schematic gives it (what 'Update PCB from Schematic' does for
nets): label nets ('/NAME', '~{X}' overbars) and the 'unconnected-(...)' nets of no-connect pins.
Renames whole nets, so tracks, vias and zones follow. Also points the Power net class at the supply
nets. KiCad 10.   usage: sch2pcb_nets.py board.kicad_sch board.kicad_pcb board.kicad_pro"""
import json, os, re, subprocess, sys, tempfile
import pcbnew

sch, pcb, pro = sys.argv[1:4]
net_xml = os.path.join(tempfile.mkdtemp(), 'n.net')
subprocess.run(['kicad-cli', 'sch', 'export', 'netlist', '--format', 'kicadsexpr', '-o', net_xml, sch],
               check=True, capture_output=True)
txt = open(net_xml).read()
want = {}
body = txt[txt.index('(nets'):]
for chunk in re.split(r'\(net\s+\(code', body)[1:]:
    nm = re.search(r'\(name\s+"((?:[^"\\]|\\.)*)"\)', chunk).group(1).replace('\\"', '"')
    for r, p_ in re.findall(r'\(ref\s+"([^"]+)"\)\s*\(pin\s+"([^"]+)"\)', chunk):
        want[(r, p_)] = nm
b = pcbnew.LoadBoard(pcb)
renamed, added, clash = {}, 0, []
for fp in b.GetFootprints():
    for pad in fp.Pads():
        new = want.get((fp.GetReference(), pad.GetNumber()))
        if new is None:
            continue
        old = pad.GetNetname()
        if old == new:
            continue
        if old:
            if renamed.get(old, new) != new:
                clash.append((fp.GetReference(), pad.GetNumber(), old, new)); continue
            renamed[old] = new
        else:
            n = pcbnew.NETINFO_ITEM(b, new); b.Add(n); pad.SetNet(n); added += 1
for old, new in renamed.items():
    b.FindNet(old).SetNetname(new)
b.Save(pcb)
p = json.load(open(pro))
p['net_settings']['netclass_patterns'] = [{'netclass': 'Power', 'pattern': n}
                                          for n in sorted({v for v in want.values() if v.lstrip('/') in ('+5V', 'GND')})]
json.dump(p, open(pro, 'w'), indent=2)
print('nets renamed %d, no-connect nets added %d, conflicts %d' % (len(renamed), added, len(clash)))
for c in clash:
    print('  CONFLICT', c)
os._exit(1 if clash else 0)
