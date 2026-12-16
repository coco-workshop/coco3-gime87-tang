// GIME-TANG: CPU bus cycles handed from the 114.5 MHz core clock (clk108) to its half, clk57 (2026-12-15).
// At e_fall the address, data and R/W are held, and the strobe is high for exactly two clk108 clocks starting one
// clock later. clk57 rises on every other clk108 rising edge, so exactly one clk57 edge sees each strobe: every bus
// cycle reaches the clk57 side once, about 2-3 clk108 clocks (17-26 ns) after the E fall that ended it. For
// write-only devices; nothing here answers reads.
// Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.
module gime_tang_bus57(
    input clk108,
    input e_fall,input rw_n,input [15:0] addr,input [7:0] wdata,
    output reg [15:0] addr57=16'd0,output reg [7:0] wdata57=8'd0,output reg rw57=1'b1,
    output strobe57
);
    reg s1=1'b0,s2=1'b0;
    always @(posedge clk108) begin
        if (e_fall) begin addr57<=addr; wdata57<=wdata; rw57<=rw_n; end
        s1<=e_fall; s2<=s1;
    end
    assign strobe57=s1|s2;
endmodule
