#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
# Gowin EDA build of GIME-TANG (Education 1.9.11.03, Linux, command line). Usage: gowin/build.sh [out dir]
# Needs $GOWIN (the unpacked IDE folder) and $COCOTANG (CoCoTANG/fpga). Writes the project to <out>/p (with a src link
# so the font file's ../../src path resolves from impl/gwsynthesis, as in CoCoTANG), then runs synthesis, place and
# route, timing and the bitstream. Reports: <out>/p/impl/pnr/*.tr.html (timing), *.rpt.txt (utilisation).
G=$(cd "$(dirname "$0")/.."; pwd); C=${COCOTANG:-/home/claude/src/CoCoTANG/fpga}; C=${C%/src}; O=${1:-/tmp/gwbuild}
GW=${GOWIN:-/home/claude/gowin/IDE}
mkdir -p $O/p && ln -sfn $C/src $O/p/src
COCOTANG=$C/src; cd $G && . sim/files.sh
# PARAMS="ENABLE_ORCHESTRA90=0 ENABLE_PSG=0 ...": build from a copy of gime_tang_top.v with those defaults changed.
if [ -n "$PARAMS" ]; then cp rtl/gime_tang_top.v $O/gime_tang_top.v
  for kv in $PARAMS; do k=${kv%%=*}; v=${kv#*=}; sed -i -E "s/(parameter integer [^;]*\b$k=)[0-9]+/\1$v/" $O/gime_tang_top.v
    grep -q "$k=$v" $O/gime_tang_top.v || { echo "PARAMS: $k not found"; exit 1; }; done
  FILES=$(echo $FILES | sed "s#rtl/gime_tang_top.v#$O/gime_tang_top.v#"); fi
# OLD_RENDERER=1: the line-cache renderer instead of gime_beam_video.v. The switch is written into copies of the files.
DVI=$G/rtl/coco3_dvi.sv
if [ -n "$OLD_RENDERER" ]; then mkdir -p $O/old
  for f in rtl/coco3.v rtl/gime_native_video.v rtl/coco3_dvi.sv $(echo $FILES | tr ' ' '\n' | grep 'gime_tang_top.v'); do
    { echo '`define OLD_RENDERER'; cat $f; echo '`undef OLD_RENDERER'; } > $O/old/$(basename $f); done
  FILES=$(echo $FILES | tr ' ' '\n' | sed -E "s#.*/(coco3.v|gime_native_video.v|gime_tang_top.v)\$#$O/old/\1#"); DVI=$O/old/coco3_dvi.sv
fi
T=$O/build.tcl
{ echo "create_project -name gime_tang -dir $O -pn GW2AR-LV18QN88C8/I7 -device_version C -force"
  for f in $FILES; do case $f in
    *coco3_hdmi.sv) echo "add_file $DVI"; for h in rtl/hdmi_encoder.v rtl/hdmi_packets.v; do echo "add_file $G/$h"; done
                    echo "add_file $C/src/video/hdmi/tmds_channel.sv";;
    /*) echo "add_file $f";; *) echo "add_file $G/$f";; esac; done
  echo "add_file $C/src/gowin_rpll/clk108.v"; echo "add_file $C/src/gowin_rpll/clk270.v"
  # The constraints, plus a longer path list in the timing report (REPORT_PATHS, default 200).
  cp $G/gime_tang.sdc $O/gime_tang.sdc
  # CLK_NS=7.93: ask the tool for a faster core clock than the real 8.730 ns, which often makes it leave more margin. gowin/margin.py gives the real one.
  [ -n "$CLK_NS" ] && sed -i "s/-name clk108 -period 8.730/-name clk108 -period $CLK_NS/; s/-name clk108p -period 8.730 -waveform {4.365 8.730}/-name clk108p -period $CLK_NS -waveform {$(awk "BEGIN{printf \"%.3f\",$CLK_NS/2}") $CLK_NS}/" $O/gime_tang.sdc
  echo "report_timing -setup -max_paths ${REPORT_PATHS:-200} -max_common_paths 1" >> $O/gime_tang.sdc
  echo "add_file $G/gime_tang.cst"; echo "add_file $O/gime_tang.sdc"
  echo "set_option -top_module gime_tang_top"; echo "set_option -output_base_name gime_tang"
  echo "set_option -verilog_std sysv2017"; echo "set_option -place_option ${PLACE:-2}"; echo "set_option -route_option ${ROUTE:-1}"
  echo "set_option -use_mspi_as_gpio 1"; echo "set_option -use_sspi_as_gpio 1"
  echo "set_option -use_ready_as_gpio 1"; echo "set_option -use_done_as_gpio 1"
  echo "set_option -gen_text_timing_rpt 1"
  [ -n "$GW_OPTS" ] && printf '%s\n' "$GW_OPTS"   # extra set_option lines, e.g. GW_OPTS="set_option -replicate_resources 1"
  echo "run all"; } > $T
cd $O && QT_QPA_PLATFORM=offscreen $GW/bin/gw_sh $T 2>&1 | tee $O/gowin.log
# A name used before its declaration is a new, empty wire to Gowin and only a warning (2027-01-02: loaded fonts came out blank on the Tang, right in every simulation)
if grep "implicitly declared" $O/gowin.log; then echo "STOPPED: a name is used before its declaration (above)"; rm -f $(find $O -name "*.fs"); exit 1; fi
# The same for a module of ours that Gowin removed as useless (gime_mode_debug is meant to go: its outputs are not connected)
if grep "swept in optimizing" $O/gowin.log | grep "module \"gime_" | grep -v gime_mode_debug; then echo "STOPPED: a module of ours was removed (above)"; rm -f $(find $O -name "*.fs"); exit 1; fi
