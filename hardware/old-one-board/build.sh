#!/bin/sh
# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
# Schematic, board and checks from the generators. KiCad 10. Routes come from route.out (router.cpp made them).
cd "$(dirname "$0")" && mkdir -p build && python3 gen_fp.py && python3 gen_sch.py && kicad-cli sch export netlist --format kicadxml -o n.xml gime_tang.kicad_sch >/dev/null && python3 netcheck.py | tail -1
python3 gen_pcb.py >/dev/null 2>&1; python3 add_routes.py route.out 2>/dev/null
kicad-cli sch erc --severity-all -o erc.rpt gime_tang.kicad_sch | head -1
kicad-cli pcb drc --severity-all --schematic-parity --all-track-errors -o drc.rpt gime_tang.kicad_pcb | tail -4
