#!/bin/sh
# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
# All three boards and every check, from the generators. KiCad 10.
# Re-placing: place_opt.py. Re-routing: g++ -O2 -std=c++17 -o build/router router.cpp; gen_pcb.py main; build/router 1 300 .16 .3 <build/main.in >main.routes
#   (plug: 18 800 .2 .25, best of 30 seeds 2026-12-21). TWO=1 gen_pcb.py main makes the two-layer trial of the main board.
# plugdbg (debug socket board, 4 layers): Freerouting through fr/run.sh plugdbg 4, then fr/to_routes.py fr/out/plugdbg-fr.kicad_pcb
#   plugdbg.routes plugdbg (2026-12-22: run 1 of 4 kept, the only one complete; our own router and 2-layer Freerouting did not
#   finish this board). Its project gives +5V 0.3 mm clearance; gen_pcb's fill doesn't apply project net classes, so its DRC
#   refills the pours first (--refill-zones --save-board). The pipeline's own run scores count GND (put in the Power class by
#   sch2pcb_nets.py) against that 0.3 mm: its DRC error counts for this board are not meaningful, this build's DRC is.
cd "$(dirname "$0")" && mkdir -p build && python3 gen_fp.py && ./sch.sh
for b in main plug plugdbg; do python3 gen_pcb.py $b $b.routes >/dev/null 2>&1; kicad-cli pcb drc --severity-all --schematic-parity --all-track-errors $([ $b = plugdbg ] && echo --refill-zones --save-board) -o $b/drc.rpt $b/$b.kicad_pcb | tail -4; done
python3 netcheck.py 2>/dev/null
