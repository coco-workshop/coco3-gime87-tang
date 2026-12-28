// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop)
// Symphony 12 / Philharmonic 12: four AY-3-8912 (JT49) behind a 6821 at $FF60-$FF63, two chips a side. Port A is their data bus, port B their BC1 and BDIR
// (chip 1: bits 0, 1 ... chip 4: bits 6, 7; BC2 is high). Wiring from the owner's manual and the Philharmonic 12's schematic
// (https://github.com/go4retro/Philharmonic12); chips 1 and 2 are taken as the left side. $FF64-$FF67, where an optional piano keyboard sits, read $FF:
// no key held. The 6821's CA and CB lines and interrupts are not connected on the cartridge, so those flags read 0.
module gime_cart_sym12 (
    input clk, reset_n, e_fall, cycle_open, rw_n, input e_clock,     // e_clock: 0 = 0.895 MHz always (Philharmonic 12), 1 = the CPU's E (Symphony 12)
    input hi_ff, input [7:0] lo, input [7:0] wdata,
    output reg [7:0] rdata=8'hff, output oe, output [10:0] left, right
);
    reg pia=0, block=0; reg [1:0] rs=0;
    always @(posedge clk) begin pia<=hi_ff && lo[7:2]==6'h18; block<=hi_ff && lo[7:3]==5'h0c; rs<=lo[1:0]; end
    reg [7:0] ora=0, orb=0, ddra=0, ddrb=0; reg [5:0] cra=0, crb=0; reg [6:0] div=0; reg cen=0;
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin ora<=0; orb<=0; ddra<=0; ddrb<=0; cra<=0; crb<=0; div<=0; cen<=0; end
        else begin
            div<=div+7'd1; cen<=e_clock ? e_fall : &div;             // clk / 128 = 0.8949 MHz
            if (e_fall && !rw_n && pia) case (rs)
                2'd0: if (cra[2]) ora<=wdata; else ddra<=wdata;
                2'd1: cra<=wdata[5:0];
                2'd2: if (crb[2]) orb<=wdata; else ddrb<=wdata;
                default: crb<=wdata[5:0];
            endcase
        end
    // Port A's lines float high where they are inputs; port B's drive nothing there and the chips see 0 (idle)
    reg [7:0] pa=8'hff, pb=0; always @(posedge clk) begin pa<=(ora&ddra)|~ddra; pb<=orb&ddrb; end
    wire [7:0] q[0:3]; wire [9:0] s[0:3]; reg [7:0] din=8'hff;
    always @(posedge clk) begin
        din<=(pb[1:0]==2'b01 ? q[0]:8'hff)&(pb[3:2]==2'b01 ? q[1]:8'hff)&(pb[5:4]==2'b01 ? q[2]:8'hff)&(pb[7:6]==2'b01 ? q[3]:8'hff);
        case (rs)
            2'd0: rdata<=!pia ? 8'hff : cra[2] ? (ora&ddra)|(din&~ddra) : ddra;
            2'd1: rdata<=!pia ? 8'hff : {2'b00,cra};
            2'd2: rdata<=!pia ? 8'hff : crb[2] ? (orb&ddrb)|~ddrb : ddrb;
            default: rdata<=!pia ? 8'hff : {2'b00,crb};
        endcase
    end
    assign oe=reset_n && cycle_open && rw_n && block;
    genvar gi;
    generate for (gi=0;gi<4;gi=gi+1) begin:chip
        reg [3:0] sel=0; reg wr=0;
        always @(posedge clk or negedge reset_n) if (!reset_n) begin sel<=0; wr<=0; end
            else begin if (pb[2*gi+:2]==2'b11) sel<=pa[3:0]; wr<=pb[2*gi+:2]==2'b10; end
        gime_jt49 #(.AY(1),.MUTE_NULL_PERIOD(0)) ay(.rst_n(reset_n),.clk(clk),.clk_en(cen),.addr(sel),.cs_n(!wr),.wr_n(!wr),.din(pa),.sel(1'b1),.dout(q[gi]),.sound(s[gi]),
            .A(),.B(),.C(),.sample(),.IOA_in(8'hff),.IOA_out(),.IOA_oe(),.IOB_in(8'hff),.IOB_out(),.IOB_oe());
    end endgenerate
    assign left={1'b0,s[0]}+{1'b0,s[1]}; assign right={1'b0,s[2]}+{1'b0,s[3]};
endmodule
