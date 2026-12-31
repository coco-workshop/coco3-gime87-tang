#!/bin/sh
# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
# Gerber and drill files for the three boards, one zip each, in build/fab. Run build.sh first. KiCad 10.
# No --subtract-soldermask: it draws the pads into the silkscreen layer in clear polarity, which some viewers show as solid ink;
#   the lettering already stays off the pads (DRC). No drill maps: a board house could take them for a layer.
cd "$(dirname "$0")" && rm -rf build/fab && mkdir -p build/fab
fab(){ b=$1; n=$2; d=build/fab/$n; mkdir -p $d
  kicad-cli pcb export gerbers --check-zones -l $3,F.Mask,B.Mask,F.SilkS,B.SilkS,Edge.Cuts -o $d/ $b/$b.kicad_pcb >/dev/null
  kicad-cli pcb export drill --excellon-separate-th -o $d/ $b/$b.kicad_pcb >/dev/null; rm -f $d/*.gbrjob
  for f in $d/*-NPTH.drl; do grep -q '^X' $f || rm -f $f; done          # the carrier has no unplated holes
  (cd $d && zip -q ../GIME-TANG_$n.zip *); ls $d | wc -l; }
fab main CARRIER F.Cu,In1.Cu,In2.Cu,B.Cu
fab plug SOCKET_BOARD F.Cu,B.Cu
fab plugdbg DEBUG_SOCKET_BOARD F.Cu,In1.Cu,In2.Cu,B.Cu
