#!/bin/sh
python3 gen_sch.py && for p in main plug plugdbg; do kicad-cli sch export netlist --format kicadxml -o $p/n.xml $p/$p.kicad_sch >/dev/null; kicad-cli sch erc --severity-all -o $p/erc.rpt $p/$p.kicad_sch|head -1; grep -A3 '^\[' $p/erc.rpt | head -${1:-12}; done
