#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
# Gowin EDA build of a bring-up test design (docs/BRINGUP.md). Usage: test/bringup/build.sh <t1|t2|t3|t5|t6> [out dir]
# T5 also needs lwasm and Greg Miller's mc6809 ($MC6809). Needs $GOWIN (the unpacked IDE folder, default /home/claude/gowin/IDE) and $COCOTANG (CoCoTANG/fpga).
# Output: <out>/<test>/impl/pnr/<test>.fs; timing report <out>/<test>/impl/pnr/<test>.tr.
T=${1:?test name}; B=$(cd "$(dirname "$0")"; pwd); G=$(cd "$B/../.."; pwd)
C=${COCOTANG:-/home/claude/src/CoCoTANG/fpga}; C=${C%/src}; O=${2:-/tmp/bringup_$T}
GW=${GOWIN:-/home/claude/gowin/IDE}
mkdir -p $O
case $T in
  t1) FILES="$B/t1_top.v $C/src/coco_clocks.v $C/src/gowin_rpll/clk108.v $C/src/gowin_rpll/clk270.v
             $G/rtl/hdmi_encoder.v $G/rtl/hdmi_packets.v $C/src/video/hdmi/tmds_channel.sv";;
  t2) FILES="$B/t2_top.v $B/bu_hex.v $C/src/memory/sdram.v $C/src/coco_clocks.v $C/src/gowin_rpll/clk108.v
             $C/src/gowin_rpll/clk270.v $G/rtl/hdmi_encoder.v $G/rtl/hdmi_packets.v $C/src/video/hdmi/tmds_channel.sv";;
  t6) FILES="$B/t6_top.v $B/bu_hex.v $G/rtl/gime_sdram.v $C/src/coco_clocks.v $C/src/gowin_rpll/clk108.v
             $C/src/gowin_rpll/clk270.v $G/rtl/hdmi_encoder.v $G/rtl/hdmi_packets.v $C/src/video/hdmi/tmds_channel.sv";;
  t3) FILES="$B/t3_top.v $B/bu_hex.v $C/src/coco_clocks.v $C/src/gowin_rpll/clk108.v $C/src/gowin_rpll/clk270.v
             $G/rtl/hdmi_encoder.v $G/rtl/hdmi_packets.v $C/src/video/hdmi/tmds_channel.sv";;
  t5) python3 $B/t5_prep.py $O || exit 1; FILES="$(cat $O/files.txt) $C/src/gowin_rpll/clk108.v $C/src/gowin_rpll/clk270.v $C/src/video/hdmi/tmds_channel.sv";;
  *) echo "unknown test $T"; exit 1;;
esac
{ echo "create_project -name $T -dir $O -pn GW2AR-LV18QN88C8/I7 -device_version C -force"
  for f in $FILES; do echo "add_file $f"; done
  cat $B/$T.cst $O/extra.cst > $O/$T.cst 2>/dev/null; echo "add_file $O/$T.cst"; cp $B/$T.sdc $O/$T.sdc
  # CLK_NS=7.93: as in gowin/build.sh, a faster core clock asked for than the real one (T5)
  [ -n "$CLK_NS" ] && sed -i "s/-name clk108 -period 8.730/-name clk108 -period $CLK_NS/; s/-name clk108p -period 8.730 -waveform {4.365 8.730}/-name clk108p -period $CLK_NS -waveform {$(awk "BEGIN{printf \"%.3f\",$CLK_NS/2}") $CLK_NS}/" $O/$T.sdc
  echo "report_timing -setup -max_paths 50 -max_common_paths 1" >> $O/$T.sdc
  echo "add_file $O/$T.sdc"
  echo "set_option -top_module ${T}_top"; echo "set_option -output_base_name $T"
  echo "set_option -place_option ${PLACE:-2}"; echo "set_option -route_option ${ROUTE:-1}"
  echo "set_option -verilog_std sysv2017"
  echo "set_option -use_mspi_as_gpio 1"; echo "set_option -use_sspi_as_gpio 1"
  echo "set_option -use_ready_as_gpio 1"; echo "set_option -use_done_as_gpio 1"
  echo "set_option -gen_text_timing_rpt 1"
  echo "run all"; } > $O/build.tcl
cd $O && QT_QPA_PLATFORM=offscreen $GW/bin/gw_sh $O/build.tcl 2>&1 | tee $O/gowin.log
# A name used before its declaration is a new, empty wire to Gowin and only a warning (2027-01-02: loaded fonts came out blank on the Tang, right in every simulation)
if grep "implicitly declared" $O/gowin.log; then echo "STOPPED: a name is used before its declaration (above)"; rm -f $(find $O -name "*.fs"); exit 1; fi
# The same for a module of ours that Gowin removed as useless (gime_mode_debug is meant to go: its outputs are not connected)
if grep "swept in optimizing" $O/gowin.log | grep "module \"gime_" | grep -v gime_mode_debug; then echo "STOPPED: a module of ours was removed (above)"; rm -f $(find $O -name "*.fs"); exit 1; fi
