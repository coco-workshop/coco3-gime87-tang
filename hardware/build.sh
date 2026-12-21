#!/bin/sh
# Both boards and every check, from the generators. KiCad 10.
# Re-placing: place_opt.py. Re-routing: g++ -O2 -std=c++17 -o build/router router.cpp; gen_pcb.py main; build/router 1 300 .16 .3 <build/main.in >main.routes
#   (plug: 18 800 .2 .25, best of 30 seeds 2026-12-21). TWO=1 gen_pcb.py main makes the two-layer trial of the main board.
cd "$(dirname "$0")" && mkdir -p build && python3 gen_fp.py && ./sch.sh
for b in main plug; do python3 gen_pcb.py $b $b.routes >/dev/null 2>&1; kicad-cli pcb drc --severity-all --schematic-parity --all-track-errors -o $b/drc.rpt $b/$b.kicad_pcb | tail -4; done
python3 netcheck.py 2>/dev/null
