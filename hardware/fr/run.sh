#!/bin/bash -e
# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
# Main board through the coco-workshop pipeline (neo-private tools/pcb-review): Freerouting 2.1.0 several times (-mt 0),
# clean-up and pours (finish_route), canonical tidy/smooth (pcbkit), review; best run kept. Wrappers copied from
# neo-mem-cpld board/ (cpubuf). usage: fr/run.sh main|plug|plugdbg [runs]; then python3 fr/to_routes.py fr/out/main-fr.kicad_pcb main.routes
# and ./build.sh. Main board routed this way on 2026-12-09 (4 runs, ROUTE_PASSES=250, 25 min each; run 1 kept).
cd "$(dirname "$0")/.."; B=${1:-main}; W=$(mktemp -d)
: "${FREEROUTING_JAR:=/home/claude/tools/freerouting-2.1.0.jar}"; export FREEROUTING_JAR
: "${PCB_TOOLS:=/home/claude/neo-private/tools/pcb-review}"; export PCB_TOOLS
touch $W/none.routes; PRE=1 python3 gen_pcb.py $B $W/none.routes >/dev/null 2>&1
python3 - $B/$B.kicad_pcb $W/pre.kicad_pcb <<'P'
import sys,os,pcbnew
b=pcbnew.LoadBoard(sys.argv[1])
for n in ('In1.Cu','In2.Cu'):
    l=b.GetLayerID(n)
    if l>=0 and b.IsLayerEnabled(l) and any(z.GetLayer()==l for z in b.Zones()): b.SetLayerType(l,pcbnew.LT_POWER)   # planes only; a bare inner layer stays a signal layer (debug socket board In2)
b.Save(sys.argv[2]); os._exit(0)
P
python3 - $B/$B.kicad_pro $W/pre.kicad_pro <<'P'
import sys,json
p=json.load(open(sys.argv[1])); ns=p['net_settings']
if not any(c['name']=='Power' for c in ns['classes']):
    d=dict(ns['classes'][0]); d.update(name='Power',track_width=0.6,clearance=0.15,priority=0); ns['classes'].append(d)
ns['netclass_patterns']=[{'netclass':'Power','pattern':'/+5V'},{'netclass':'Power','pattern':'/TANG_5V'}]+([{'netclass':'Power','pattern':'/+3V3'}] if sys.argv[1].startswith('plug') else [])
json.dump(p,open(sys.argv[2],'w'),indent=2)
P
GND_NET=/GND ROUTE_EDGE=0.45 python3 fr/route_best.py $W/pre.kicad_pcb $W/pre.kicad_pro $B/$B.kicad_sch $W/$B-fr.kicad_pcb ${2:-4}
mkdir -p fr/out; cp $W/$B-fr.kicad_pcb fr/out/; cp $W/pre.kicad_pro fr/out/$B-fr.kicad_pro; echo "best: fr/out/$B-fr.kicad_pcb"
