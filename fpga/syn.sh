#!/bin/sh
# Open-source fit check, step 1 (yosys). Needs $COCOTANG = CoCoTANG/fpga.
G=$(cd "$(dirname "$0")"; pwd); C=${COCOTANG:-/home/claude/src/CoCoTANG/fpga}; O=${OUT:-/tmp/syn}; mkdir -p $O/work/a; 
COCOTANG=$C/src; . $G/sim/files.sh; ln -sfn $C/src $O/src
A=""; for f in $FILES; do case $f in rtl/*) A="$A $G/$f";; *coco3_hdmi.sv) A="$A $G/rtl/coco3_dvi.sv $G/rtl/hdmi_encoder.v $G/rtl/hdmi_packets.v $C/src/video/hdmi/tmds_channel.sv";; *) A="$A $f";; esac; done
cd $O/work/a   # so ../../src finds the font file
${YOSYS:-yosys} -q -p "read_verilog -sv -DSYNTHESIS $A $C/src/gowin_rpll/clk108.v $C/src/gowin_rpll/clk270.v; synth_gowin $YFLAGS -top gime_tang_top -json $O/t.json; tee -o $O/stat stat" > $O/log 2>&1
echo yosys $?
