#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
# usage: sim/run_boot.sh <milliseconds>   (FAST=1 for 1.79 MHz from reset)
[ -n "$FAST" ] && VOPT="$VOPT +define+FAST"
# GTEST=1: run test/gtiming GTIMING instead of BASIC; 2: GRASTER; 3: GPHASE; 4: GRASTER2; 5: GZIO; 6: GWIDE; 7: GRACE; 8: GRACEB; 9: GCOCO; 10: GCOCOS; 11: GWIDES; 12: GRACEX; 13: GKEY; 14: GTIMW; 15: GVPOS. MDIR: build directory.
[ -n "$GTEST" ] && VOPT="$VOPT +define+GTEST"
[ "$GTEST" = 2 ] && VOPT="$VOPT +define+GRASTER"
[ "$GTEST" = 3 ] && VOPT="$VOPT +define+GPHASE"
[ "$GTEST" = 4 ] && VOPT="$VOPT +define+GRASTER +define+GRASTER2"
[ "$GTEST" = 5 ] && VOPT="$VOPT +define+GZIO"
[ "$GTEST" = 6 ] && VOPT="$VOPT +define+GWIDE +define+WDBG"
[ "$GTEST" = 7 ] && VOPT="$VOPT +define+GRACE"
[ "$GTEST" = 8 ] && VOPT="$VOPT +define+GRACE +define+GRACEB"
[ "$GTEST" = 9 ] && VOPT="$VOPT +define+GCOCO +define+GWIDE +define+WDBG"
[ "$GTEST" = 10 ] && VOPT="$VOPT +define+GCOCOS +define+GCOCO +define+GWIDE +define+WDBG"   # GCOCO at 0.89 MHz
[ "$GTEST" = 15 ] && VOPT="$VOPT +define+GVPOS +define+GRACE"   # GVPOS
[ "$GTEST" = 14 ] && VOPT="$VOPT +define+GTIMW +define+GRACE"   # GTIMW
[ "$GTEST" = 13 ] && VOPT="$VOPT +define+GKEY +define+GRACE"   # GKEY, /IL1 low 300-600 ms
[ "$GTEST" = 12 ] && VOPT="$VOPT +define+GRACEX"   # GRACEX (gracexgen.py quick: gracexs, 2 trials)
[ "$GTEST" = 11 ] && VOPT="$VOPT +define+GWIDES +define+GWIDE +define+WDBG"   # GWIDE at 0.89 MHz
[ -n "$TURBO" ] && VOPT="$VOPT +define+TURBO"   # TURBO=1: 2.86 MHz turbo
cd "$(dirname "$0")/.."; . sim/files.sh
F="$(echo $FILES | tr ' ' '\n' | grep -v -E "startup_test|scanline_buffer|coco3_char|${OLD_RENDERER:+ntsc_art|}coco3_hdmi.sv|gime_tang_ide|glenside|sd_spi") sim/hdmi_stub.v sim/ide_stub.v"   # no HDMI, no IDE; the picture path runs, the old renderer is a stub
verilator --cc --exe --build -O3 -CFLAGS -O2 --no-timing $VDEF -Irtl $VOPT --top-module boot_sync -Wno-fatal -Wno-lint -Wno-style --Mdir ${MDIR:-/tmp/vs} -o vsync sim/boot_sync.sv sim/prims_nopll.sv sim/fast_startup.v sim/video_stubs.v ${MC6809I:-/tmp/mc6809i.v} $F $PWD/sim/boot_main.cpp > ${MDIR:-/tmp/vs}.log 2>&1 || { grep -A3 '%Error' ${MDIR:-/tmp/vs}.log | head -20; exit 1; }
${MDIR:-/tmp/vs}/vsync $1
