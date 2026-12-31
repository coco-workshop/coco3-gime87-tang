// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`timescale 1ns/1ps
// HBORD in the full-border modes: where on the line the interrupt side's picture latch opens and closes, in counts of 8 dots, against that of the picture itself
// (16 dots later in time, the same counts). And what a change of mode while the picture is open does. Run as bfm_devsw.v.
module mc6809i(input [7:0] D,output [7:0] DOut,output [15:0] ADDR,output RnW,input E,Q,output BS,BA,input nIRQ,nFIRQ,nNMI,output AVMA,BUSY,LIC,input nHALT,nRESET,nDMABREQ);
`include "bfm_sound.vh"
 task ctl(input [7:0] v); begin wr(16'hff8a,8'h47); wr(16'hff8a,8'h54); wr(16'hff8a,v); end endtask
 reg [6:0] io=0, ic=0, bo=0, bc=0;
 always @(tb_boot.dut.machine.native_video.p_open) if (tb_boot.dut.machine.native_video.p_open) io=tb_boot.dut.machine.native_video.ph; else ic=tb_boot.dut.machine.native_video.ph;
 always @(tb_boot.dut.machine.beam.pic) if (tb_boot.dut.machine.beam.pic) bo=tb_boot.dut.machine.beam.h; else bc=tb_boot.dut.machine.beam.h;
 task check(input [15:0] k); begin                                            // k = {open, close}
  if (io!==k[14:8] || ic!==k[6:0] || bo!==k[14:8] || bc!==k[6:0]) begin fail(tx[i]); $display("     interrupts %0d-%0d, picture %0d-%0d, want %0d-%0d",io,ic,bo,bc,k[14:8],k[6:0]); end else ok(tx[i]); end endtask
 task look(input [7:0] a, b, input [6:0] o, c, input [8*70:1] t); begin wr(16'hff98,a); wr(16'hff99,b); st(T,6,0,0,""); st(C,{1'b0,o,1'b0,c},0,0,t); end endtask
 initial begin
  wr(16'hff90,8'h00); ctl(8'h01);
  look(8'h80,8'h1e,21,101,"320 dots, for comparison"); look(8'h80,8'h1a,29,93,"256 dots"); look(8'hc0,8'h07,21,101,"rows of 320 bytes");
  look(8'hc0,8'h52,17,105,"full border, 16 colours, 240 lines"); look(8'hc0,8'h73,17,105,"full border, 256 colours, 225 lines");
  look(8'h80,8'h52,29,93,"without $FF98 bit 6: as on a GIME87"); look(8'hc0,8'h52,17,105,"and back"); ctl(8'h00); look(8'hc0,8'h12,29,93,"locked: as on a GIME87");
 end
endmodule
