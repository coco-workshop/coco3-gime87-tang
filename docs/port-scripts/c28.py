# SPDX-License-Identifier: GPL-3.0-or-later
# GIME-TANG port script; contains parts of CoCoTANG (https://github.com/lfantoniosi/CoCoTANG), Copyright (c)
# lfantoniosi, GPL-3.0-or-later. Written by Daniel Spears, 2026.
import re
U='/home/claude/src/CoCoTANG/fpga/src/'; O='/home/claude/gime-tang/rtl/'
def rep(t,a,b,n=1):
    assert t.count(a)==n,(t.count(a),a); return t.replace(a,b)
# exact E/Q divider
t=open(U+'coco3/gime_timing.v').read()
t=rep(t,"    localparam [31:0] MASTER_STEP = 32'd1138816942;\n    reg [31:0] accumulator = 32'd0;\n","    // GIME-TANG: clk is exactly 4 x 28.63636 MHz, so every fourth clock is\n    // one master step. No accumulator, no E/Q jitter.\n    reg [1:0] step = 2'd0;\n    wire master = &step;\n")
t=rep(t,"    wire [32:0] sum = {1'b0,accumulator} + {1'b0,MASTER_STEP};\n","")
t=rep(t,"            accumulator <= 32'd0;\n","            step <= 2'd0;\n")
t=rep(t,"            accumulator <= sum[31:0];\n","            step <= step + 1'b1;\n")
t=rep(t,"            if (sum[32]) begin\n","            if (master) begin\n")
open(O+'gime_timing.v','w').write(t)
# one raster
t=open(U+'coco3/gime_native_video.v').read()
t=rep(t,"    parameter integer USE_CPU_VIDEO_CLOCK=0\n","    parameter integer USE_CPU_VIDEO_CLOCK=0,\n    // GIME-TANG: 1 = one 912-dot, 262-line raster (57 E cycles a line) in\n    // every mode, as in a real GIME. CoCoTANG's separate HDMI-paced native\n    // raster is the same picture 18 lines later, so it is simply not used.\n    parameter integer SINGLE_RASTER=0\n")
t=rep(t,"    output [8:0] debug_raster_y,\n","    output [8:0] debug_raster_y,\n    output reg frame_mark,   // toggles at raster line 18, dot 0: HDMI line 0\n")
for s in ['hs_n','fs_n','hborder_irq_n','vborder_irq_n','hblank','vblank']:
    t,n=re.subn(r'assign %s=compatibility_mode\?'%s,'assign %s=(SINGLE_RASTER||compatibility_mode)?'%s,t); assert n==1,s
t=rep(t,"assign debug_raster_y=compatibility_mode?","assign debug_raster_y=(SINGLE_RASTER||compatibility_mode)?")
t=rep(t,"    assign red={4{pixel_rgb[5:4]}};","""    initial frame_mark=1'b0;
    always @(posedge clk)
        if(compatibility_clock_started&&compatibility_raster_tick&&
           compatibility_y==9'd18&&compatibility_x==10'd0) frame_mark<=!frame_mark;
    assign red={4{pixel_rgb[5:4]}};""")
open(O+'gime_native_video.v','w').write(t)
