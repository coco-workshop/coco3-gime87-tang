// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`timescale 1ns/1ps
// Text blink from the timer (gime_registers), against what GBLINK measured on a GIME87 (2026-12-23): it changes on every
// second expiry with the timer's interrupts off, holds still with the timer stopped, a zero write to $FF94 that stops the
// timer counts as one more expiry, and a non-zero write does not.
// iverilog -g2012 -o /tmp/tb sim/tb_blink.v rtl/gime_registers.v rtl/gime_timing.v && vvp /tmp/tb
module tb_blink; reg clk=0; always #4.3651 clk=~clk; reg rn=0; wire e,ef,vt; reg [15:0] a=0; reg rw=1; reg [7:0] d=0; wire blink;
 gime_timing t(.clk(clk),.reset_n(rn),.fast_mode(1'b0),.e(e),.e_fall(ef),.video_tick(vt));
 gime_registers #(.COCO3_SOCKET(1),.GIME87(1)) r(.clk(clk),.reset_n(rn),.e(e),.e_fall(ef),.cpu_addr(a),.cpu_addr_hi_ff(a[15:8]==8'hff),.cpu_addr_hi_fe(a[15:8]==8'hfe),.cpu_slot_rom(1'b0),.cpu_slot_ext(1'b0),.cpu_page(10'd0),.enhanced(1'b0),.cpu_rw_n(rw),.cpu_data(d),.serint_n(1'b1),.keyint_n(1'b1),.cart_n(1'b1),.hs_n(1'b1),.fs_n(1'b1),.master_tick(vt),.blink(blink));
 task w(input [15:0] x,input [7:0] y); begin @(posedge ef); #1 ; @(negedge ef); a=x; d=y; rw=0; @(posedge ef); @(negedge ef); rw=1; a=0; end endtask
 integer ex=0, chg=0, bad=0, i; reg pb=0; reg [1:0] want; reg b0;
 wire expiry = r.timer_expiry;
 always @(posedge clk) if(rn) begin if(expiry) ex=ex+1; if(blink!==pb) begin chg=chg+1; pb=blink; end end
 task ck(input ok, input [8*60:1] s); begin $display("%s  %0s", ok?"ok  ":"FAIL", s); if(!ok) bad=bad+1; end endtask
 task start; begin w(16'hff95,8'hff); w(16'hff94,8'h03); ex=0; chg=0; want={r.blink,r.blink_half}; end endtask
 task expiries(input integer n); begin wait(ex==n); repeat(4) @(posedge clk); end endtask
 initial begin #100 rn=1; w(16'hff90,8'h40); w(16'hff91,8'h20); w(16'hff92,8'h00); w(16'hff93,8'h00);
  ck(blink===0,"no blink after reset");
  start; expiries(20); ck(chg==10,"20 expiries, interrupts off: 10 changes");
  // stop with 0, 1, 2 and 3 expiries since the count began: one more tick each time, then still
  for(i=0;i<4;i=i+1) begin start; expiries(i); want=want+i; w(16'hff95,8'h00); w(16'hff94,8'h00); want=want+1;
    ck({r.blink,r.blink_half}===want,"zero write while running: one more tick"); b0=blink; ex=0; #2000000;
    ck(blink===b0 && ex==0,"stopped: holds still");
    w(16'hff94,8'h00); ck({r.blink,r.blink_half}===want,"zero write while stopped: no tick (not measured)"); end
  start; expiries(1); want={r.blink,r.blink_half}; w(16'hff94,8'h03); w(16'hff94,8'h03);
  ck({r.blink,r.blink_half}===want,"non-zero writes: no tick");
  $display("%0d failed",bad); $finish; end
 initial #200000000 begin $display("timeout"); $finish; end
endmodule
