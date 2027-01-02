#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
# Proves with yosys that two versions of rtl/gime_sdram.v give the same outputs at every clock, whatever is asked of them. Usage: sim/sdram_same.sh <old gime_sdram.v> <scratch folder>
# The step from any state to the next is proved by induction, with the link between the old state and counter and the new bits (the asserts below) as part of what is proved; start: from reset.
# Clock timings as in the core. The wait of 200 us after power-up is cut to 10 clocks. The data pins are split into in and out.
G=$(cd "$(dirname "$0")/.."; pwd); OLD=${1:?old file}; O=${2:?scratch folder}; mkdir -p $O
for v in old new; do f=$OLD; [ $v = new ] && f=$G/rtl/gime_sdram.v
  sed -e "s/^module gime_sdram/module sdram_$v/" -e 's/^    inout \[DATA_WIDTH-1:0\]      SDRAM_DQ,/    input [DATA_WIDTH-1:0] dq_in, output [DATA_WIDTH-1:0] o_dq, output o_oen, output [2:0] o_state, output [4:0] o_cycle, output o_long, output o_off, output [18:0] o_rst, output [31:0] o_r, output [31:0] o_w, output [31:0] o_f,/' \
    -e 's/^assign SDRAM_DQ = .*/assign o_dq = dq_out; assign o_oen = dq_oen; assign o_state = state; assign o_cycle = cycle; assign o_long = is_long; assign o_off = off; assign o_rst = {rst_done, rst_done_p1, cfg_now, cfg_busy, rst_cnt};/' \
    -e '/^wire \[DATA_WIDTH-1:0\] dq_in = /d' $f > $O/$v.v; done
sed -i 's/^reg \[RL:1\] rs;/assign o_r = {rs, 1'"'"'b0}; assign o_w = {ws, 1'"'"'b0}; assign o_f = {fs, 1'"'"'b0};\n&/' $O/new.v
sed -i 's/^reg \[2:0\] state;/assign o_r = 0; assign o_w = 0; assign o_f = 0;\n&/' $O/old.v
cat > $O/top.sv <<'V'
module top(input clk, rd, long_rd, wr, refresh, input [22:0] addr, input [15:0] din, input [1:0] wdm, input [31:0] dq_in);
  reg [1:0] n = 0; always @(posedge clk) if (n != 3) n <= n + 1; wire resetn = n == 3;
  `define P(x) .dq_in(dq_in), .o_dq(x``dq), .o_oen(x``oen), .o_state(x``st), .o_cycle(x``cy), .o_long(x``lg), .o_off(x``off), .o_rst(x``rst), .o_r(x``r), .o_w(x``w), .o_f(x``f), .SDRAM_A(x``a), .SDRAM_BA(x``ba), .SDRAM_nWE(x``we), .SDRAM_nRAS(x``ras), .SDRAM_nCAS(x``cas), .SDRAM_DQM(x``dqm), .clk(clk), .clk_sdram(clk), .resetn(resetn), .rd(rd), .long_rd(long_rd), .long_data(x``ld), .long_we(x``lw), .wr(wr), .refresh(refresh), .addr(addr), .din(din), .wdm(wdm), .dout(x``do), .dout32(x``do32), .data_ready(x``rdy), .busy(x``busy), .enabled(x``en)
  `define D(x) wire [31:0] x``dq, x``do32, x``r, x``w, x``f; wire [127:0] x``ld; wire [2:0] x``st; wire [4:0] x``cy; wire [18:0] x``rst; wire [15:0] x``do; wire [10:0] x``a; wire [1:0] x``ba; wire [3:0] x``dqm; wire x``oen, x``lg, x``off, x``we, x``ras, x``cas, x``lw, x``rdy, x``busy, x``en;
  `D(a_) `D(b_)
  sdram_old #(.FREQ(50_000), .T_RCD(5'd3), .T_RP(5'd3), .T_RC(5'd8)) a(`P(a_)); sdram_new #(.FREQ(50_000), .T_RCD(5'd3), .T_RP(5'd3), .T_RC(5'd8)) b(`P(b_));
  always @* begin assert (a_ld == b_ld); assert (a_lw == b_lw); end      // not reset: 0 from power-up on
  integer i; always @* if (n == 3) begin
    assert (a_dq == b_dq);
    assert (a_oen == b_oen);
    assert (a_a == b_a);
    assert (a_ba == b_ba);
    assert (a_we == b_we);
    assert (a_ras == b_ras);
    assert (a_cas == b_cas);
    assert (a_dqm == b_dqm);
    assert (a_ld == b_ld);
    assert (a_lw == b_lw);
    assert (a_do == b_do);
    assert (a_do32 == b_do32);
    assert (a_rdy == b_rdy);
    assert (a_busy == b_busy);
    assert (a_en == b_en);
    assert (a_lg == b_lg);
    assert (a_off == b_off);
    assert (a_rst == b_rst);
    assert (b_st == (a_st > 3'd2 ? 3'd3 : a_st)); if (a_st < 2) assert (a_cy == b_cy);
    for (i = 0; i < 32; i = i + 1) begin assert (b_r[i] == (a_st == 3 && a_cy == i)); assert (b_w[i] == (a_st == 4 && a_cy == i)); assert (b_f[i] == (a_st == 5 && a_cy == i)); end
    assert (a_st <= 5); if (a_st >= 3) assert (a_cy >= 1 && a_cy <= (a_st == 3 ? (a_lg ? 11 : 8) : a_st == 4 ? 9 : 8));
  end
endmodule
V
yosys -q -p "read_verilog -sv $O/old.v $O/new.v; read_verilog -sv -formal $O/top.sv; prep -top top -flatten; async2sync; dffunmap; opt -full; tee -o $O/proof.txt sat -tempinduct -seq 1 -set-init-zero -maxsteps 14 -prove-asserts -verify -show-inputs top" > $O/log.txt 2>&1
if grep -q "Induction step proven: SUCCESS!" $O/proof.txt; then echo "SAME at every clock: proved"; else echo "NOT proved, see $O/log.txt and proof.txt"; exit 1; fi
