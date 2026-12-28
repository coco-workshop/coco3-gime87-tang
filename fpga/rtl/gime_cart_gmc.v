// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop)
// The sound part of the Game Master Cartridge: an SN76489AN (JT89, changed: rtl/jt89) written at $FF41. Never read. No flash. Its 4 MHz clock is from
// MAME's source, not checked against a real cartridge. Silent after reset.
module gime_cart_gmc (
    input clk, reset_n, e_fall, rw_n, input hi_ff, input [7:0] lo, input [7:0] wdata, output signed [10:0] sound
);
    reg a41=0; always @(posedge clk) a41<=hi_ff && lo==8'h41;
    reg wr=0; reg [7:0] wd=0; reg [8:0] acc=0; reg cen=0;        // 4 MHz = clk x 11/315, exact
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin wr<=0; wd<=0; acc<=0; cen<=0; end
        else begin cen<=acc>=9'd304; acc<=acc>=9'd304 ? acc-9'd304 : acc+9'd11; wr<=e_fall && !rw_n && a41; wd<=wdata; end
    jt89 chip(.rst(!reset_n),.clk(clk),.clk_en(cen),.wr_n(!wr),.cs_n(1'b0),.din(wd),.sound(sound),.ready());
endmodule
