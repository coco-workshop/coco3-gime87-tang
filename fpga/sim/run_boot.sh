#!/bin/sh
# usage: sim/run_boot.sh <milliseconds>
cd "$(dirname "$0")/.."; . sim/files.sh
F=$(echo $FILES | tr ' ' '\n' | grep -v -E 'startup_test|scanline_buffer|coco3_char|ntsc_art')
verilator --cc --exe --build -O3 -CFLAGS -O2 --no-timing $VOPT --top-module boot_sync -Wno-fatal -Wno-lint -Wno-style --Mdir /tmp/vs -o vsync sim/boot_sync.sv sim/prims_nopll.sv sim/fast_startup.v sim/video_stubs.v ${MC6809I:-/tmp/mc6809i.v} $F $PWD/sim/boot_main.cpp > /tmp/vs.log 2>&1 || { grep -A3 '%Error' /tmp/vs.log | head -20; exit 1; }
/tmp/vs/vsync $1
