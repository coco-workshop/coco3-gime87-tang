#!/bin/sh
# usage: sim/run_pic.sh <script> [vpic binary]   Runs the picture simulator from a directory where the character ROM's
# relative path (../../src/coco3/coco3_char.hex, as in synthesis) resolves; without it text renders with blank glyphs.
C=${COCOTANG:-/home/claude/src/CoCoTANG/fpga}; R=${TMPDIR:-/tmp}/vpic_run
mkdir -p $R/a/b && ln -sfn $C/src $R/src
S=$(cd "$(dirname "$1")"; pwd)/$(basename "$1"); V=${2:-${VDIR:-/home/claude/vp}/vpic}
cd $R/a/b && exec $V $S
