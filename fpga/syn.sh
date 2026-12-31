#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
# Open-source fit check, step 1 (yosys). Needs $COCOTANG = CoCoTANG/fpga.
G=$(cd "$(dirname "$0")"; pwd); C=${COCOTANG:-/home/claude/src/CoCoTANG/fpga}; O=${OUT:-/tmp/syn}; mkdir -p $O/work/a; 
COCOTANG=$C/src; . $G/sim/files.sh; ln -sfn $C/src $O/src
# Gowin memory hints: yosys cannot map a ROM marked syn_romstyle "block_rom", so build from a copy marked with yosys's
# rom_style "block"; syn_ramstyle hints are dropped, leaving yosys its own choice as in earlier builds ("distributed"
# made it build 512-byte buffers from flip-flops). The sources stay as written.
fix() { case $1 in /*) p=$1;; *) p=$G/$1;; esac
  if grep -q 'syn_r[oa]mstyle' $p; then mkdir -p $O/fix; sed -e 's/syn_romstyle = "block_rom"/rom_style = "block"/' \
    -e 's/(\* *syn_ramstyle = "distributed_ram" *\*)//' $p > $O/fix/$(basename $p); echo $O/fix/$(basename $p); else echo $p; fi; }
A=""; for f in $FILES; do case $f in rtl/*) A="$A $(fix $f)";; *coco3_hdmi.sv) A="$A $G/rtl/coco3_dvi.sv $G/rtl/hdmi_encoder.v $G/rtl/hdmi_packets.v $C/src/video/hdmi/tmds_channel.sv";; *) A="$A $(fix $f)";; esac; done
cd $O/work/a   # so ../../src finds the font file
${YOSYS:-yosys} -q -p "read_verilog -sv -DSYNTHESIS $A $C/src/gowin_rpll/clk108.v $C/src/gowin_rpll/clk270.v; synth_gowin $YFLAGS -top gime_tang_top -json $O/t.json; tee -o $O/stat stat" > $O/log 2>&1
echo yosys $?
