#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
# usage: sim/run_pic.sh <script> [vpic binary]   Runs the picture simulator from a directory where the character ROM's
# relative path (../../src/coco3/coco3_char.hex, as in synthesis) resolves; without it text renders with blank glyphs.
C=${COCOTANG:-/home/claude/src/CoCoTANG/fpga}; C=${C%/}; C=${C%/src}; R=${TMPDIR:-/tmp}/vpic_run   # COCOTANG may be fpga or fpga/src
mkdir -p $R/a/b && ln -sfn $C/src $R/src
S=$(cd "$(dirname "$1")"; pwd)/$(basename "$1"); V=${2:-${VDIR:-/home/claude/vp}/vpic}
shift 2 2>/dev/null || shift $#; cd $R/a/b && exec $V $S "$@"   # more arguments go to vpic (+disk=...)
