#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
# DISK=1: with a disk controller, Disk BASIC (/tmp/disk11.hex, bytes as hex) and a disk (vpic <script> +disk=<image as hex bytes>).
cd "$(dirname "$0")/.."; . sim/files.sh; A=""
for f in $FILES; do case $f in *startup_test*) ;; *coco3_hdmi.sv) A="$A rtl/coco3_dvi.sv rtl/hdmi_encoder.v rtl/hdmi_packets.v";; *gime_tang_ide*|*glenside*|*sd_spi*) ;; *) A="$A $f";; esac; done; A="$A sim/ide_stub.v"
grep -v -E '^module (hdmi|serializer|ELVDS)' sim/prims_nopll.sv >/dev/null
verilator --cc --exe --build -O3 -CFLAGS "-O3 -march=native" --no-timing --savable $VDEF ${DISK:+-DDISKSIM} -Irtl --top-module pic -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --Mdir ${VDIR:-/home/claude/vp} -o vpic sim/pic.sv ${DISK:+sim/fdc_sim.sv} sim/pic_prims.v sim/prims_nopll.sv sim/fast_startup.v ${MC6809I:-/tmp/mc6809i.v} $A $PWD/sim/pic_main.cpp > /tmp/vp.log 2>&1; echo build $?; grep -A3 '%Error' /tmp/vp.log | head -20
