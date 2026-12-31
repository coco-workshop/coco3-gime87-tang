// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`timescale 1ns/1ps
// Where the interrupt and /HS pins change within a CPU cycle, for every value of $FF99 bits 4-0 in graphics and text: the time after the last fall of E in
// 14.318 MHz clocks (69.8 ns), as in gime-die's notes (2026-12-29, simulated there without gate delays). Run as bfm_devsw.v; prints, checks nothing.
module mc6809i(input [7:0] D,output [7:0] DOut,output [15:0] ADDR,output RnW,input E,Q,output BS,BA,input nIRQ,nFIRQ,nNMI,output AVMA,BUSY,LIC,input nHALT,nRESET,nDMABREQ);
 reg [15:0] a=16'ha000; reg rw=1; reg [7:0] d=0; assign ADDR=a,RnW=rw,DOut=d,BA=0,BS=0;
 realtime te=0,tq=0; always @(negedge tb_boot.e_o) te=$realtime; always @(negedge tb_boot.q_o) tq=$realtime;
 realtime irq_f=-1,hs_f=-1,hs_r=-1;
 always @(posedge tb_boot.irqd) irq_f=($realtime-te)/69.841; always @(negedge tb_boot.hs_n) hs_f=($realtime-te)/69.841; always @(posedge tb_boot.hs_n) hs_r=($realtime-te)/69.841;
 task cyc(input [15:0] x, input r, input [7:0] v); begin @(negedge E); #30 a=x; rw=r; d=v; end endtask
 task wr(input [15:0] x, input [7:0] v); begin cyc(x,0,v); cyc(16'ha000,1,0); end endtask
 integer s,m,k;
 initial begin
  wait(nRESET===1); repeat(40) @(negedge E);
  for(s=0;s<2;s=s+1) begin
   wr(16'hffd8+s,0); wr(16'hff90,8'h6c); wr(16'hff92,8'h10);
   for(m=0;m<64;m=m+1) begin
    wr(16'hff98,m[5]?8'h00:8'h80); wr(16'hff99,m[4:0]); repeat(s?400:200) @(negedge E);
    for(k=0;k<3;k=k+1) begin cyc(16'hff92,1,0); cyc(16'ha000,1,0); @(posedge tb_boot.irqd); repeat(s?60:30) @(negedge E); end
    $display("pins %s %s %02h irq %5.2f hs fall %5.2f rise %5.2f",s?"1.79":"0.89",m[5]?"text":"gfx ",m[4:0],irq_f,hs_f,hs_r);
   end
  end
  $finish;
 end
endmodule
