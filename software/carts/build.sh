#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
# Builds CARTS.BIN (needs lwasm; with decb also CARTS.DSK). Usage: software/carts/build.sh [out dir]
D=$(cd "$(dirname "$0")"; pwd); O=${1:-/tmp/carts}; mkdir -p "$O"
lwasm --6809 --format=decb -o "$O/CARTS.BIN" "$D/carts.asm" || exit 1
if command -v decb >/dev/null; then rm -f "$O/CARTS.DSK"; decb dskini "$O/CARTS.DSK" && decb copy -2 -b "$O/CARTS.BIN" "$O/CARTS.DSK,CARTS.BIN"; fi
ls -l "$O"
