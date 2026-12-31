#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
# Speech/Sound Cartridge: the working copy of rtl/coco_ssc_psg.v against another commit's, on the same bytes.
# Usage: sim/ssc/run.sh <commit> [runs] [seed]. O: work folder. NEW: another file for the new side.
G=$(cd "$(dirname "$0")/../.."; pwd); cd $G; O=${O:-/tmp/ssc_cmp}; mkdir -p $O; . sim/files.sh
git show $1:fpga/rtl/coco_ssc_psg.v | sed 's/module coco_ssc_psg\b/module coco_ssc_psg_old/' > $O/old.v || exit 1
F=$(for f in $FILES; do case $f in *ssc*|*jt49*|*[sS][pP][eE][eE][cC][hH]*) echo $f;; esac; done | grep -v 'coco_ssc_psg.v')
verilator --cc --exe --build -j 2 -O3 --x-assign fast --Wno-fatal -Wno-lint -Wno-style --top-module bench --Mdir $O/obj sim/ssc/bench.sv $O/old.v ${NEW:-rtl/coco_ssc_psg.v} $F $EXTRA $G/sim/ssc/main.cpp -CFLAGS "-O2" > $O/log 2>&1 || { grep -A3 "%Error\|error:\|No rule" $O/log | head -30; exit 1; }
$O/obj/Vbench ${2:-40} ${3:-1}
