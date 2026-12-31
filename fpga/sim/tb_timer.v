// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`timescale 1ns/1ps
module tb_timer; reg clk=0; always #4.3651 clk=~clk; /* 114.545 MHz = 4 x 28.636 MHz */ reg rn=0; wire e,ef,vt; reg [15:0] a=0; reg rw=1; reg [7:0] d=0; wire irq;
 gime_timing t(.clk(clk),.reset_n(rn),.fast_mode(1'b0),.e(e),.e_fall(ef),.video_tick(vt));
 gime_registers #(.COCO3_SOCKET(1),.GIME87(1)) r(.clk(clk),.reset_n(rn),.e(e),.e_fall(ef),.cpu_addr(a),.cpu_addr_hi_ff(a[15:8]==8'hff),.cpu_addr_hi_fe(a[15:8]==8'hfe),.cpu_slot_rom(1'b0),.cpu_slot_ext(1'b0),.cpu_page(10'd0),.enhanced(1'b0),.cpu_rw_n(rw),.cpu_data(d),.serint_n(1'b1),.keyint_n(1'b1),.cart_n(1'b1),.hs_n(1'b1),.fs_n(1'b1),.master_tick(vt),.irq_assert(irq));
 task w(input [15:0] x,input [7:0] y); begin @(posedge ef); #1 ; @(negedge ef); a=x; d=y; rw=0; @(posedge ef); @(negedge ef); rw=1; a=0; end endtask
 real t0; integer n=0; wire p=r.irq_pending[5]; integer k; real te; integer ec=0; always @(posedge ef) ec=ec+1; integer e0;
 integer cnt=0; always @(posedge clk) if(r.timer_expiry) begin if(cnt==0) begin t0=$realtime; e0=ec; end cnt=cnt+1;
   if(cnt==101) begin te=($realtime-t0)/100; $display("N=100: period %0.2f ns = %0.3f ticks of 279.365 ns (want 101); E cycles per 100 periods %0d (want %0d)",te,te/279.3651,ec-e0,(101*100)/4); $finish; end end
 initial begin #100 rn=1; w(16'hff90,8'h60); w(16'hff91,8'h20); w(16'hff92,8'h20); w(16'hff95,100); w(16'hff94,0); #20000000 $display("timeout"); $finish; end
endmodule
