// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (GIME-TANG).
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
    (* syn_preserve = 1 *) output reg addr_hi_ffs,      // addr_hi_ff once more, for S0-S2 only, whose registers sit at the chip's edge (timing, 2027-01-01)
    output reg        addr_hi_ff, addr_hi_fe,   // addr[15:8]==$FF / $FE, registered with it (decode timing)
    input       [7:0] slot_rom_tab, slot_ext_tab,  // per-8K-block ROM decode from the registers
    output reg        addr_slot_rom, addr_slot_ext, // the entry for addr[15:13], registered with it (decode timing)
    input      [79:0] slot_page_tab,                 // RAM page per 8K block from the registers
    input             fe_constant,                   // INIT0 MC3: $FE00-$FEFF is always in page $03F
    output reg  [9:0] addr_page,                     // the entry for addr[15:13], registered with it (memory timing)
    output reg        rw_n,
    output            hi_ff_next,       // what addr_hi_ff takes on this clock
    output            rw_next,          // what rw_n takes when it is loaded, a clock ahead
    output            s_load,           // address decode settled
    output reg        address_valid,    // memory may start a speculative read
    output reg        bus_valid,        // transaction frozen
    output reg        cycle_open        // address_valid .. E fall
);
    localparam integer T_HI = HIGH_SETTLE + 2;
    reg [7:0] mp_iob = 8'hff; reg rw_iob = 1'b1, rw_s = 1'b1;
    reg [4:0] t = 5'd31;
    assign rw_next = rw_s, hi_ff_next = t == T_HI ? mp_iob == 8'hff : addr_hi_ff;
    always @(posedge clk) begin mp_iob <= mp; rw_iob <= rw_pin; rw_s <= rw_iob; end
    assign s_load = (t == T_HI + 1);
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin
            t<=31; lo_oe_n<=1; hi_oe_n<=1; addr<=16'hffff; addr_hi_ff<=1; addr_hi_ffs<=1; addr_hi_fe<=0; rw_n<=1;
            addr_slot_rom<=0; addr_slot_ext<=0; addr_page<=10'h3ff;
            address_valid<=0; bus_valid<=0; cycle_open<=0;
        end else begin
            address_valid <= 0; bus_valid <= 0;
            if (scan_go) begin t <= 1; lo_oe_n <= 1; end
            else if (t != 31) t <= t + 1'b1;
            if (t == 1) begin addr[7:0] <= mp_iob; hi_oe_n <= 0; end
            if (t == T_HI) begin addr[15:8] <= mp_iob; addr_hi_ff <= mp_iob == 8'hff; addr_hi_ffs <= mp_iob == 8'hff; addr_hi_fe <= mp_iob == 8'hfe;
                                addr_slot_rom <= slot_rom_tab[mp_iob[7:5]]; addr_slot_ext <= slot_ext_tab[mp_iob[7:5]];
                                addr_page <= fe_constant && mp_iob == 8'hfe ? 10'h03f : slot_page_tab[10*mp_iob[7:5] +: 10];
                                rw_n <= rw_s; hi_oe_n <= 1; end
            if (t == T_HI + 1) lo_oe_n <= 0;
            if (t == 31) lo_oe_n <= scan_go;
            if (t == T_HI + 1) begin address_valid <= 1; cycle_open <= 1; end
            if (t == T_HI + 3) bus_valid <= 1;
            if (e_fall) cycle_open <= 0;
        end
endmodule
