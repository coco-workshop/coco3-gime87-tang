#!/bin/sh
# Gowin EDA build of GIME-TANG (Education 1.9.11.03, Linux, command line). Usage: gowin/build.sh [out dir]
# Needs $GOWIN (the unpacked IDE folder) and $COCOTANG (CoCoTANG/fpga). Writes the project to <out>/p (with a src link
# so the font file's ../../src path resolves from impl/gwsynthesis, as in CoCoTANG), then runs synthesis, place and
# route, timing and the bitstream. Reports: <out>/p/impl/pnr/*.tr.html (timing), *.rpt.txt (utilisation).
G=$(cd "$(dirname "$0")/.."; pwd); C=${COCOTANG:-/home/claude/src/CoCoTANG/fpga}; C=${C%/src}; O=${1:-/tmp/gwbuild}
GW=${GOWIN:-/home/claude/gowin/IDE}
mkdir -p $O/p && ln -sfn $C/src $O/p/src
COCOTANG=$C/src; cd $G && . sim/files.sh
# PARAMS="ENABLE_SSC=0 ENABLE_ORCHESTRA90=0 ...": build from a copy of gime_tang_top.v with those defaults changed.
if [ -n "$PARAMS" ]; then cp rtl/gime_tang_top.v $O/gime_tang_top.v
  for kv in $PARAMS; do k=${kv%%=*}; v=${kv#*=}; sed -i -E "s/(parameter integer [^;]*\b$k=)[0-9]+/\1$v/" $O/gime_tang_top.v
    grep -q "$k=$v" $O/gime_tang_top.v || { echo "PARAMS: $k not found"; exit 1; }; done
  FILES=$(echo $FILES | sed "s#rtl/gime_tang_top.v#$O/gime_tang_top.v#"); fi
# BEAM=1: the beam-synchronous picture path (prototype) instead of the old renderer. The switch is written into copies of the files.
if [ -n "$BEAM" ]; then mkdir -p $O/beam; cp rtl/gime87_font.vh $O/beam/; BF=""
  for f in rtl/coco3.v rtl/gime_native_video.v rtl/coco3_dvi.sv $(echo $FILES | tr ' ' '\n' | grep 'gime_tang_top.v'); do
    { echo '`define BEAM_VIDEO'; cat $f; echo '`undef BEAM_VIDEO'; } > $O/beam/$(basename $f); done
  cp rtl/gime_beam_video.v rtl/gime_beam_output.v $O/beam/
  FILES=$(echo $FILES | tr ' ' '\n' | grep -v -E 'scanline_buffer|coco3_char_rom' | sed -E "s#.*/(coco3.v|gime_native_video.v|gime_tang_top.v)\$#$O/beam/\1#"); FILES="$FILES $O/beam/gime_beam_video.v $O/beam/gime_beam_output.v"
fi; DVI=${BEAM:+$O/beam/coco3_dvi.sv}; DVI=${DVI:-$G/rtl/coco3_dvi.sv}
T=$O/build.tcl
{ echo "create_project -name gime_tang -dir $O -pn GW2AR-LV18QN88C8/I7 -device_version C -force"
  for f in $FILES; do case $f in
    *coco3_hdmi.sv) echo "add_file $DVI"; for h in rtl/hdmi_encoder.v rtl/hdmi_packets.v; do echo "add_file $G/$h"; done
                    echo "add_file $C/src/video/hdmi/tmds_channel.sv";;
    /*) echo "add_file $f";; *) echo "add_file $G/$f";; esac; done
  echo "add_file $C/src/gowin_rpll/clk108.v"; echo "add_file $C/src/gowin_rpll/clk270.v"
  # The constraints, plus a longer path list in the timing report (REPORT_PATHS, default 200).
  cp $G/gime_tang.sdc $O/gime_tang.sdc
  echo "report_timing -setup -max_paths ${REPORT_PATHS:-200} -max_common_paths 1" >> $O/gime_tang.sdc
  echo "add_file $G/gime_tang.cst"; echo "add_file $O/gime_tang.sdc"
  echo "set_option -top_module gime_tang_top"; echo "set_option -output_base_name gime_tang"
  echo "set_option -verilog_std sysv2017"; echo "set_option -place_option ${PLACE:-2}"; echo "set_option -route_option ${ROUTE:-1}"
  echo "set_option -use_mspi_as_gpio 1"; echo "set_option -use_sspi_as_gpio 1"
  echo "set_option -use_ready_as_gpio 1"; echo "set_option -use_done_as_gpio 1"
  echo "set_option -gen_text_timing_rpt 1"
  [ -n "$GW_OPTS" ] && printf '%s\n' "$GW_OPTS"   # extra set_option lines, e.g. GW_OPTS="set_option -replicate_resources 1"
  echo "run all"; } > $T
cd $O && QT_QPA_PLATFORM=offscreen $GW/bin/gw_sh $T
