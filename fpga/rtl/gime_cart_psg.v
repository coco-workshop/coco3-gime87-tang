// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop)
// The sound part of a CoCo PSG cartridge: a YM2149 (JT49) at $FF5E (register number) and $FF5F (data, read and write); $FF5D bit 0: its clock, 0 = 2 MHz, 1 =
// 1 MHz. No flash, RAM or joystick ports. Registers from the CoCo PSG user's manual. reset_n low (off, or the CoCo's reset) clears it.
module gime_cart_psg (
    input clk, reset_n, e_fall, cycle_open, rw_n,
    input hi_ff, input [7:0] lo, input [7:0] wdata,             // address: hi_ff = $FFxx
    output [7:0] rdata, output oe, output [9:0] sound
);
    // Decoded a clock ahead (timing): the address is complete well before cycle_open and E fall
    reg a5d=0, a5e=0, a5f=0; always @(posedge clk) begin a5d<=hi_ff && lo==8'h5d; a5e<=hi_ff && lo==8'h5e; a5f<=hi_ff && lo==8'h5f; end
    reg [3:0] sel=0; reg slow=0, wr=0; reg [7:0] wd=0;
    reg [9:0] acc=0; reg cen=0;                                  // 2 MHz = clk x 11/630, exact
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin sel<=0; slow<=0; wr<=0; wd<=0; acc<=0; cen<=0; end
        else begin
            cen<=acc>=10'd619; acc<=acc>=10'd619 ? acc-10'd619 : acc+10'd11;
            wr<=e_fall && !rw_n && a5f; wd<=wdata;
            if (e_fall && !rw_n && a5d) slow<=wdata[0];
            if (e_fall && !rw_n && a5e) sel<=wdata[3:0];
        end
    assign oe=reset_n && cycle_open && rw_n && a5f;
    gime_jt49 #(.MUTE_NULL_PERIOD(0)) chip(.rst_n(reset_n),.clk(clk),.clk_en(cen),.addr(sel),.cs_n(!wr),.wr_n(!wr),.din(wd),.sel(!slow),.dout(rdata),.sound(sound),
        .A(),.B(),.C(),.sample(),.IOA_in(8'hff),.IOA_out(),.IOA_oe(),.IOB_in(8'hff),.IOB_out(),.IOB_oe());
endmodule
