// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// TRIAL (branch sprites; docs/proposals/sprites.md, step 2): one sprite, a mouse pointer with a fixed image, over any screen. It sits between the beam's dots (gime_beam_video.v) and what stores
// them for HDMI (gime_beam_output.v) and hands every dot on LAG clocks later; off, unchanged. 16 x 16 dots, a dot as wide as one of a 640-dot screen, a row as high as a CoCo line in every mode.
//
// It is made the way 32 sprites would be: a line ahead, into a buffer of two lines, 9 bits a dot ({behind, palette, colour}; colour 0 = nothing there), one line shown while the other is drawn.
// Which line of the picture comes next is known once this line's first picture dot has come, or none by dot LATEST: then the other half is cleared (768 clocks) and drawn. A line has 7,296 clocks,
// and from LATEST on 4,900 are left. X and Y count from the first picture dot of a line and the first picture line of a frame, whatever mode made them.
module gime_sprites (
    input clk, input reset_n,
    input on,                                                // shown at all
    input [15:0] new_x, input [7:0] new_y, input new_xy,     // new_xy: one clock, takes both; they count from the next frame
    input in_en, input [9:0] in_x, input [8:0] in_y, input [11:0] in_rgb, in_rgb2, input in_inside, in_mono, in_pmode4, in_css, in_bpi, in_moch, in_two,
    output reg out_en, output reg [9:0] out_x, output reg [8:0] out_y, output reg [11:0] out_rgb, out_rgb2, output reg out_inside, out_mono, out_pmode4, out_css, out_bpi, out_moch, out_two
);
    localparam [9:0] LATEST=10'd300, WIDTH=10'd768;          // the narrowest picture opens at dot 240; the widest has 704 dots
    // ---- where the beam is in the picture
    reg seen=0, bank=0; reg [9:0] px=0; reg [8:0] line=0; reg go=0, set=0;     // seen: this line has had picture dots; line: the picture line in the half now shown, or being waited for
    wire first = in_en && in_inside && !seen && in_x!=0;
    wire [9:0] here = seen ? px : 10'd0;                     // this dot's place in the picture
    reg [15:0] hx=0, x=0; reg [7:0] hy=0, y=0; reg pend=0;
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin seen<=0; bank<=0; px<=0; line<=0; go<=0; set<=0; pend<=0; end
        else begin
            go<=0;
            if (new_xy) begin hx<=new_x; hy<=new_y; pend<=1; end
            if (in_en) begin
                if (in_x==0) begin seen<=0; set<=0; bank<=!bank; line<=seen ? line+9'd1 : 9'd0; end
                else begin
                    if (first) begin seen<=1; px<=10'd1; end else if (seen) px<=px+10'd1;
                    if (!set && (first || in_x==LATEST)) begin set<=1; go<=1; end
                    // the first line without picture after the last one: a new place counts from here on
                    if (in_x==LATEST-10'd2 && !seen && pend) begin x<=hx; y<=hy; if (!new_xy) pend<=0; end
                end
            end
        end
    // ---- drawing the line after this one into the other half
    wire [8:0] next = seen ? line+9'd1 : 9'd0;
    reg [1:0] st=0; reg [9:0] n=0; reg [8:0] r=0; reg [16:0] at=0;
    reg we=0; reg [10:0] wa=0; reg [8:0] wd=0;
    wire [1:0] dot;
    // Two blocks: the values without a reset stand apart, or the reset would hold them through their clock enables (timing, 2027-01-01)
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin st<=0; we<=0; end
        else begin
            we<= st==2'd1 || (st[1] && n!=0 && dot!=0 && at<{7'd0,WIDTH});
            case (st)
                2'd0: if (go) st<=2'd1;
                2'd1: if (n==WIDTH-10'd1) st<=on && r<9'd16 ? 2'd2 : 2'd0;
                default: if (n==10'd16) st<=2'd0;            // 16 dots; dot is the image's, a clock behind n
            endcase
        end
    always @(posedge clk) case (st)
        2'd0: if (go) begin n<=0; r<=next-{1'b0,y}; end
        2'd1: begin wa<={!bank,n}; wd<=0; n<=n+10'd1; if (n==WIDTH-10'd1) begin n<=0; at<={x[15],x}; end end
        default: begin n<=n+10'd1; if (n!=0) at<=at+17'd1; wa<={!bank,at[9:0]}; wd<={7'd0,dot}; end
    endcase
    gime_pointer_image image(.clk(clk),.row(r[3:0]),.col(n[3:0]),.dot(dot));
    (* syn_ramstyle = "block_ram", ram_style = "block" *) reg [8:0] buffer[0:2047]; reg [8:0] rd=0; reg [10:0] ra=0;
    always @(posedge clk) begin if (we) buffer[wa]<=wd; rd<=buffer[ra]; end
    // ---- mixing. The dot comes in with in_en, every 8 clocks, and its values stand still in between
    localparam LAG=4;
    reg [LAG-1:0] en=0; reg hit=0; reg [11:0] c=0;
    always @(posedge clk) begin
        en<={en[LAG-2:0],in_en}; out_en<=en[LAG-2];
        if (in_en) ra<={bank,here};
        hit<=rd[3:0]!=0 && in_inside; c<=rd[3:0]==4'd1 ? 12'h000 : 12'hfff;           // the trial's two colours: 1 black, 2 white
        if (en[LAG-2]) begin
            out_x<=in_x; out_y<=in_y; out_rgb<=hit ? c : in_rgb; out_rgb2<=hit ? c : in_rgb2; out_inside<=in_inside; out_mono<=in_mono;
            out_pmode4<=in_pmode4 && !hit;                   // or it would be coloured as a PMODE 4 dot. Its neighbours keep the colours they have without it
            out_css<=in_css; out_bpi<=in_bpi; out_moch<=in_moch; out_two<=in_two;
        end
    end
endmodule

// The pointer, drawn for dots half as wide as high: 0 nothing, 1 black, 2 white. Our own drawing. The tip is row 0, column 0.
module gime_pointer_image (input clk, input [3:0] row, col, output reg [1:0] dot);
    reg [31:0] bits;
    always @* case (row)
`include "gime_pointer.vh"
    endcase
    always @(posedge clk) dot<=bits[31-{col,1'b0}-:2];
endmodule
