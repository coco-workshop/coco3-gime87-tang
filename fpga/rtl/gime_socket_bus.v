// GIME-TANG CoCo 3 bus front end (one clock domain, 108 MHz).
// Two 74LVC245s share mp[7:0]: the low bank (A7-A0) is enabled at rest, the
// high bank (A15-A8) only while it is read. R/W has its own pin.
// Edges after internal Q rises: 1 sample low, 2 high bank on,
// 2+HIGH_SETTLE sample high, +1 address ready, +2 S0-S2 load.
module gime_socket_bus #(
    parameter integer HIGH_SETTLE = 3   // clocks from high-bank enable to sample
) (
    input             clk, reset_n,
    input             scan_go, e_fall,   // scan_go: with Q rise, or later in turbo
    input       [7:0] mp,
    input             rw_pin,
    output reg        lo_oe_n, hi_oe_n,
    output reg [15:0] addr,
    output reg        rw_n,
    output            s_load,           // address decode settled
    output reg        address_valid,    // memory may start a speculative read
    output reg        bus_valid,        // transaction frozen
    output reg        cycle_open        // address_valid .. E fall
);
    localparam integer T_HI = HIGH_SETTLE + 2;
    reg [7:0] mp_iob = 8'hff; reg rw_iob = 1'b1, rw_s = 1'b1;
    reg [4:0] t = 5'd31;
    always @(posedge clk) begin mp_iob <= mp; rw_iob <= rw_pin; rw_s <= rw_iob; end
    assign s_load = (t == T_HI + 1);
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin
            t<=31; lo_oe_n<=1; hi_oe_n<=1; addr<=16'hffff; rw_n<=1;
            address_valid<=0; bus_valid<=0; cycle_open<=0;
        end else begin
            address_valid <= 0; bus_valid <= 0;
            if (scan_go) begin t <= 1; lo_oe_n <= 1; end
            else if (t != 31) t <= t + 1'b1;
            if (t == 1) begin addr[7:0] <= mp_iob; hi_oe_n <= 0; end
            if (t == T_HI) begin addr[15:8] <= mp_iob; rw_n <= rw_s; hi_oe_n <= 1; end
            if (t == T_HI + 1) lo_oe_n <= 0;
            if (t == 31) lo_oe_n <= scan_go;
            if (t == T_HI + 1) begin address_valid <= 1; cycle_open <= 1; end
            if (t == T_HI + 3) bus_valid <= 1;
            if (e_fall) cycle_open <= 0;
        end
endmodule
