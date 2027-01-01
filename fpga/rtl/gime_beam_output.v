// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// PROTOTYPE (branch beam-video). From the beam's dots to HDMI: PMODE 4 artifact colours, and two lines of storage.
//
// HDMI shows raster line L while the beam draws L+1, each line twice at double the dot rate, so one line is written while the
// other is read. A stored dot is either a colour (4 bits each of red, green, blue) or an artifact colour number with CSS, expanded at the HDMI side
// (coco3_dvi.sv) with the same table as before.
// in_rgb2 is what HDMI shows on its second pass over the line, rd_addr[11]: the same dot, but in the enhanced modes with 450 lines the row below.
// Artifact colours: the same lookup as the old renderer (ntsc_artifact_decode.v, MAME's table): a pair of PMODE 4 dots takes its
// colours from the six dots around it; outside the picture the dots count as set. That needs the next pair, so every dot is held
// back HOLD dots.
// $FF98 bits 5 and 4 act on the artifact colours as on a GIME87's composite output (gime-die's NOTES.md, Luc Dion's measurements on a 1986 and a 1987): bit 5 turns
// the colour burst round, so the two colours change places; bit 4 takes the burst away, so PMODE 4 is as without artifact colours. Both are taken once a line,
// in the middle of the burst (80 to 120 dots after /HS falls, from the gates): a write later in the line counts from the next. That last point is not measured.
module gime_beam_output (
    input clk, input [1:0] artifact_mode,
    input in_en, input [9:0] in_x, input [8:0] in_y, input [11:0] in_rgb, in_rgb2, input in_inside, in_mono, in_pmode4, in_css, in_bpi, in_moch, in_two,
    input rd_clk, input [11:0] rd_addr, output [13:0] rd_data                 // bit 13: this row repeats the one above (for scanlines)
);
    localparam [9:0] HOLD=10'd8, FIRST=10'd136;                 // dot after /HS shown at HDMI pixel 0
    reg [27:0] dl[0:HOLD-1]; integer i;                          // {two, rgb2, pmode4, css, inside, rgb}
    reg [15:0] m=16'hffff;                                      // the dots themselves, m[0] = newest
    reg bank=0, en1=0; reg [9:0] ox=0;
    reg rev=0, moch=0; always @(posedge clk) if (in_en && in_x==10'd100) begin rev<=(artifact_mode==2'd2)^in_bpi; moch<=in_moch; end
    always @(posedge clk) begin
        en1<=in_en;
        if (in_en) begin
            m<={m[14:0], in_mono || !in_inside};
            dl[0]<={in_two, in_rgb2, in_pmode4 && artifact_mode!=0 && !moch, in_css, in_inside, in_rgb}; for (i=1;i<HOLD;i=i+1) dl[i]<=dl[i-1];
            if (in_x==0) bank<=in_y[0];
            ox<=in_x-(HOLD-1);                                  // the dot now in dl[HOLD-1]
        end
    end
    // Place in the group of 4 dots (two PMODE 4 dots) at dot ox: narrow pictures start at 240, a multiple of 4
    wire [1:0] g=ox[1:0];
    wire [3:0] o=4'd7+{2'b0,g};                                 // age of the pair's first dot
    wire [5:0] near6={m[o+4'd4],m[o+4'd2],m[o],m[o-4'd2],m[o-4'd4],m[o-4'd6]};
    reg [5:0] near_r=0; reg g_r=0; reg [27:0] d_r=0; reg [9:0] wx_r=0; reg en2=0;
    always @(posedge clk) begin en2<=en1; near_r<=near6; g_r<=g[1]; d_r<=dl[HOLD-1]; wx_r<=ox-FIRST; end
    wire [3:0] index; wire [5:0] unused;
    ntsc_artifact_decode decode(.neighborhood(near_r),.odd_pixel(g_r),.reverse_phase(rev),.css(1'b0),.color_index(index),.rgb(unused));
    wire [27:0] d=d_r; wire [9:0] wx=wx_r;
    (* syn_ramstyle = "block_ram", ram_style = "block" *) reg [12:0] line[0:2047];
    (* syn_ramstyle = "block_ram", ram_style = "block" *) reg [13:0] line2[0:2047];
    reg we=0; reg [10:0] wa=0; reg [12:0] wd=0; reg [13:0] wd2=0;
    always @(posedge clk) begin
        we <= en2 && wx<10'd720; wa<={bank,wx};
        wd <= d[14] ? {1'b1,d[13],7'b0, d[12]?index:4'hf} : {1'b0,d[11:0]};
        wd2 <= {!d[27], d[14] ? {1'b1,d[13],7'b0, d[12]?index:4'hf} : {1'b0,d[26:15]}};
        if (we) line[wa]<=wd;
    end
    always @(posedge clk) if (we) line2[wa]<=wd2;
    reg [12:0] r1=0; reg [13:0] r2=0; reg rs=0; assign rd_data = rs ? r2 : {1'b0,r1};
    always @(posedge rd_clk) begin r1<=line[rd_addr[10:0]]; r2<=line2[rd_addr[10:0]]; rs<=rd_addr[11]; end
endmodule
