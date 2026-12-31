# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""wide_rows.py with the reader changed to read as a tilemap would: for each layer a run of map words one after
the other, then one word for each tile from a scattered address, asked for GAP clocks later than a plain row would (time to work the address out).
For docs/proposals/tilemap.md. Changes only wide_rows.py's own scratch copy. usage: OUT=... GAP=2 MAP=21 IMG=41 python3 tile_rows.py words ...   (0 = as many as it gets, all scattered)"""
import os, sys
import wide_rows as W
G = int(os.environ.get('GAP', '2')); M = int(os.environ.get('MAP', '21')); I = int(os.environ.get('IMG', '41'))
c = W.copy(); p = c + '/rtl/gime_beam_video.v'
W.put(p, [("reg xline=0; assign mem_addr={4'd7,xa,2'b00};",
 "reg xline=0; reg [31:0] lf=32'h1; reg [3:0] gap=0; wire [9:0] xm = xn>=%d ? xn-10'd%d : xn; wire img = `WORDS==0 || xm>=%d; assign mem_addr={4'd7,img?lf[20:4]:xa,2'b00};" % (M+I, M+I, M)),
 ("xline<=0; xt<=xt+1'b1;", "xline<=0; xt<=xt+1'b1; if (gap!=0) gap<=gap-1'b1;"),
 ("xa<=xa+1'b1; end", "xa<=xa+1'b1; lf<=lf*32'd1664525+32'd1013904223; gap<=%d; end" % G),
 ("&& !rdue) mem_req<=1;", "&& !rdue && (gap==0 || !img)) mem_req<=1;")])
print('GAP %d MAP %d IMG %d' % (G, M, I), flush=True)
for w in [int(x) for x in sys.argv[1:]]: W.measure(c, w)
