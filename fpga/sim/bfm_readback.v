// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`timescale 1ns/1ps
// Reading $FF90-$FF9F and the palette back while the enhanced modes are on (docs/ENHANCED-MODES.md, section 9), in the whole core. Switched off, the
// reads are a GIME87's: sim/beam/regs.py empty. Run as bfm_devsw.v.
module mc6809i(input [7:0] D,output [7:0] DOut,output [15:0] ADDR,output RnW,input E,Q,output BS,BA,input nIRQ,nFIRQ,nNMI,output AVMA,BUSY,LIC,input nHALT,nRESET,nDMABREQ);
`include "bfm_sound.vh"
 task ctl(input [7:0] v); begin wr(16'hff8a,8'h47); wr(16'hff8a,8'h54); wr(16'hff8a,v); end endtask
 reg rst_req=0; always @(posedge rst_req) begin tb_boot.rst_n=0; #200000 tb_boot.rst_n=1; rst_req=0; end
 task check(input [15:0] k); rst_req=1; endtask   // the reset button
 integer j; localparam [127:0] VAL=128'h55_C0_D8_0A_00_2D_7E_C3_00_00_A5_09_00_00_20_4C;   // $FF9F down to $FF90
 initial begin
  ctl(8'h01); st(R,16'hff98,8'h00,7,"never written since the reset: 0");
  for(j=0;j<16;j=j+1) if(j!=2&&j!=3&&j!=6&&j!=7) wr(16'hff90+j,VAL[8*j+:8]);
  for(j=0;j<16;j=j+1) if(j!=2&&j!=3&&j!=6&&j!=7) st(R,16'hff90+j,VAL[8*j+:8],7,j==15?"$FF90, 91, 94, 95, 98-9F read as written":"");
  wr(16'hff94,8'hf7); st(R,16'hff94,8'h07,7,"$FF94: four bits");
  wr(16'hff9a,8'h2d); wr(16'hff9a,8'h92); st(R,16'hff9a,8'h2d,7,"border: a write of the extra bits is not kept");
  for(j=0;j<16;j=j+1) wr(16'hffb0+j,8'h03+3*j); for(j=0;j<16;j=j+1) st(R,16'hffb0+j,8'h03+3*j,7,j==15?"the palette":"");
  wr(16'hffb5,8'h6a); st(R,16'hffb5,8'h2a,7,"bits 7-6 read 0"); wr(16'hffb5,8'h95); st(R,16'hffb5,8'h2a,7,"palette: the extra bits are not kept either");
  st(R,16'hffa3,8'h3b,7,"$FFA3 as before");
  // written while off, read when on: the registers keep what they hold
  ctl(8'h00); wr(16'hff9c,8'h06); wr(16'hff9a,8'h92); wr(16'hffb6,8'h95); ctl(8'h01); st(R,16'hff9c,8'h06,7,"written while off, read when on"); st(R,16'hff9a,8'h92,7,""); st(R,16'hffb6,8'h15,7,"off, bit 7 is an ordinary write");
  // the reset button clears the registers; with KEEP the modes stay on and they read 0
  ctl(8'h03); st(C,0,0,7,""); st(T,40,0,7,""); st(R,16'hff98,8'h00,7,"after a reset: 0"); st(R,16'hff9f,8'h00,7,"");
  wr(16'hff9f,8'h81); st(R,16'hff9f,8'h81,7,"and as written again");
 end
endmodule
