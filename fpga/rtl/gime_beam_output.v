// SPDX-License-Identifier: GPL-3.0-or-later
// PROTOTYPE (branch beam-video). From the beam's dots to HDMI: PMODE 4 artifact colours, and two lines of storage.
//
// HDMI shows raster line L while the beam draws L+1, each line twice at double the dot rate, so one line is written while the
// other is read. A stored dot is either a colour (RGB222) or an artifact colour number with CSS, expanded at the HDMI side
// (coco3_dvi.sv) with the same table as before.
// Artifact colours: the same lookup as the old renderer (ntsc_artifact_decode.v, MAME's table): a pair of PMODE 4 dots takes its
// colours from the six dots around it; outside the picture the dots count as set. That needs the next pair, so every dot is held
// back HOLD dots.
module gime_beam_output (
    input clk, input [1:0] artifact_mode,
    input in_en, input [9:0] in_x, input [8:0] in_y, input [5:0] in_rgb, input in_inside, in_mono, in_pmode4, in_css,
    input rd_clk, input [10:0] rd_addr, output reg [8:0] rd_data
);
    localparam [9:0] HOLD=10'd8, FIRST=10'd136;                 // dot after /HS shown at HDMI pixel 0
    reg [8:0] dl[0:HOLD-1]; integer i;                          // {pmode4, css, inside, rgb}
    reg [15:0] m=16'hffff;                                      // the dots themselves, m[0] = newest
    reg bank=0, en1=0; reg [9:0] ox=0;
    always @(posedge clk) begin
        en1<=in_en;
        if (in_en) begin
            m<={m[14:0], in_mono || !in_inside};
            dl[0]<={in_pmode4 && artifact_mode!=0, in_css, in_inside, in_rgb}; for (i=1;i<HOLD;i=i+1) dl[i]<=dl[i-1];
            if (in_x==0) bank<=in_y[0];
            ox<=in_x-(HOLD-1);                                  // the dot now in dl[HOLD-1]
        end
    end
    // Place in the group of 4 dots (two PMODE 4 dots) at dot ox: narrow pictures start at 240, a multiple of 4
    wire [1:0] g=ox[1:0];
    wire [3:0] o=4'd7+{2'b0,g};                                 // age of the pair's first dot
    wire [5:0] near6={m[o+4'd4],m[o+4'd2],m[o],m[o-4'd2],m[o-4'd4],m[o-4'd6]};
    reg [5:0] near_r=0; reg g_r=0; reg [8:0] d_r=0; reg [9:0] wx_r=0; reg en2=0;
    always @(posedge clk) begin en2<=en1; near_r<=near6; g_r<=g[1]; d_r<=dl[HOLD-1]; wx_r<=ox-FIRST; end
    wire [3:0] index; wire [5:0] unused;
    ntsc_artifact_decode decode(.neighborhood(near_r),.odd_pixel(g_r),.reverse_phase(artifact_mode==2'd2),.css(1'b0),.color_index(index),.rgb(unused));
    wire [8:0] d=d_r; wire [9:0] wx=wx_r;
    (* syn_ramstyle = "block_ram", ram_style = "block" *) reg [8:0] line[0:2047];
    reg we=0; reg [10:0] wa=0; reg [8:0] wd=0;
    always @(posedge clk) begin
        we <= en2 && wx<10'd720; wa<={bank,wx};
        wd <= d[8] ? {1'b1,d[7],3'b0, d[6]?index:4'hf} : {3'b0,d[5],d[2],d[4],d[1],d[3],d[0]};   // GIME order RGBRGB to R, G, B pairs
        if (we) line[wa]<=wd;
    end
    always @(posedge rd_clk) rd_data<=line[rd_addr];
endmodule
