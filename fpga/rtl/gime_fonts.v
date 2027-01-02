// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// Fonts loaded by the program (docs/proposals/loadable-fonts.md, docs/REGISTERS.md functions $10-$13): copies one or two fonts of 2,048 bytes from RAM into the two font memories of gime_beam_video.v.
// 128 reads of four words a font, only while `open` says that no letters are being drawn, so a picture never shows half of a new font.
module gime_font_copy (
    input clk, input reset_n,
    input [22:11] from, input go, input [1:0] which,         // go, one clock: copy font 1 (bit 0), font 2 (bit 1); with both, font 2 is the 2,048 bytes after font 1
    output [1:0] left,                                       // fonts still to be copied
    input open,
    output want, output [22:4] addr, input got, input got_lwe, input [31:0] data,
    output reg [1:0] we=0, output reg [8:0] wa=0, output reg [31:0] wd=0
);
    reg [1:0] todo=0, next=0; reg [11:0] src=0; reg [6:0] g=0; reg f=0, ask=0; reg [1:0] w=0;
    assign left=todo|next, want=ask && open, addr={src,g};   // a wish that the memory has not taken up yet may be taken back (gime_mem_share)
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin todo<=0; next<=0; ask<=0; w<=0; we<=0; end
        else begin
            we<=0;
            if (got_lwe) begin w<=w+2'd1; we<={f,!f}; end
            if (got) begin
                ask<=0; g<=g+7'd1;
                if (&g) begin todo[f]<=0; f<=1; src<=src+12'd1; end
            end else if (!ask) begin
                if (next!=0) begin todo<=next; next<=0; f<=!next[0]; src<=from; g<=0; end    // a new order takes the place of one under way
                else ask<=todo!=0;
            end
            if (go) next<=which;
        end
    always @(posedge clk) begin wa<={g,w}; wd<=data; end
endmodule

// Two that want to read beside the picture, at one gime_mem_share: a, the sample player, goes first. `who` stands from the clock the share takes the wish up until the read is over.
module gime_mem_two (
    input clk, input busy,
    input a_want, input [22:4] a_addr, output a_got, output a_lwe,
    input b_want, input [22:4] b_addr, output b_got, output b_lwe,
    output want, output [22:4] addr, input got, input lwe
);
    reg who=0; wire b = !a_want;
    always @(posedge clk) if (!busy) who<=b;
    assign want = a_want || b_want, addr = b ? b_addr : a_addr;
    assign a_got = got && !who, a_lwe = lwe && !who, b_got = got && who, b_lwe = lwe && who;
endmodule
