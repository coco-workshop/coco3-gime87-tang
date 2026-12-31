// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`timescale 1ns/1ps
// The memory window $FFE0-$FFE9 (docs/ENHANCED-MODES.md, section 6) in the whole core, against the same RAM seen through the MMU. Every line is one bus
// cycle after the other, as in a 6809's LDD and STD. Run as bfm_devsw.v.
module mc6809i(input [7:0] D,output [7:0] DOut,output [15:0] ADDR,output RnW,input E,Q,output BS,BA,input nIRQ,nFIRQ,nNMI,output AVMA,BUSY,LIC,input nHALT,nRESET,nDMABREQ);
`include "bfm_sound.vh"
 task ctl(input [7:0] v); begin wr(16'hff8a,8'h47); wr(16'hff8a,8'h54); wr(16'hff8a,v); end endtask
 task dst(input [22:0] x); begin wr(16'hffe1,{1'b0,x[22:16]}); wr(16'hffe2,x[15:8]); wr(16'hffe3,x[7:0]); end endtask
 task src(input [22:0] x); begin wr(16'hffe4,{1'b0,x[22:16]}); wr(16'hffe5,x[15:8]); wr(16'hffe6,x[7:0]); end endtask
 reg rst_req=0; always @(posedge rst_req) begin tb_boot.rst_n=0; #200000 tb_boot.rst_n=1; rst_req=0; end
 task check(input [15:0] k); rst_req=1; endtask   // the reset button
 integer j;
 initial begin
  wr(16'hff90,8'h40); wr(16'hffa2,8'h30); wr(16'hffa3,8'h2f);                // MMU on; $60000 at $4000, $5E000 at $6000
  // off: the ROM's addresses, and nothing reaches the RAM
  for(j=0;j<16;j=j+1) wr(16'h4000+j,8'hc0+j);
  st(N,16'hffe8,0,0,"off: $FFE8 is the ROM's"); wr(16'hffe1,8'h06); wr(16'hffe2,0); wr(16'hffe3,0); wr(16'hffe8,8'h11); wr(16'hffe9,8'h22); st(R,16'h4000,8'hc0,7,"off: a write changes no RAM");
  ctl(8'h01); st(R,16'hffe1,8'h00,7,""); st(R,16'hffe2,8'h00,7,"nor the registers");
  // writes, one after the other, with and without adding 1
  dst(23'h060010); wr(16'hffe7,8'h01); for(j=0;j<16;j=j+1) wr(16'hffe8+(j&1),8'h30+7*j);
  for(j=0;j<16;j=j+1) st(R,16'h4010+j,8'h30+7*j,7,j==15?"16 bytes written, the address counting up":"");
  st(R,16'hffe1,8'h06,7,""); st(R,16'hffe2,8'h00,7,""); st(R,16'hffe3,8'h20,7,"the address reads back, 16 on"); st(R,16'hffe4,8'h00,7,""); st(R,16'hffe6,8'h00,7,"the other one untouched");
  wr(16'hffe7,8'h00); wr(16'h4021,8'h99); wr(16'hffe8,8'h5a); wr(16'hffe9,8'ha5); st(R,16'h4020,8'ha5,7,"not counting: both at one address"); st(R,16'h4021,8'h99,7,"");
  // reads
  src(23'h060010); wr(16'hffe7,8'h02); for(j=0;j<16;j=j+1) st(R,16'hffe8+(j&1),8'h30+7*j,7,j==15?"16 bytes read, the address counting up":"");
  st(R,16'hffe4,8'h06,7,""); st(R,16'hffe6,8'h20,7,""); st(R,16'hffe3,8'h20,7,"a read leaves the write address"); st(R,16'hffe7,8'h02,7,"");
  wr(16'hffe7,8'h01); st(R,16'hffe8,8'ha5,7,""); st(R,16'hffe8,8'ha5,7,"not counting: the same byte again");
  // a copy, and each way straight after the other: a write is seen by the next read
  src(23'h060010); dst(23'h05fff8); wr(16'hffe7,8'h03);
  wr(16'hffe8,8'h77); src(23'h05fff8); st(R,16'hffe8,8'h77,7,"read back through the window at once"); wr(16'hffe8,8'h78); st(R,16'h7ff9,8'h78,7,"and through the MMU at once");
  wr(16'h7ffa,8'h79); src(23'h05fffa); st(R,16'hffe8,8'h79,7,"a CPU write seen in the window at once");
  dst(23'h05ffff); wr(16'hffe8,8'h81); wr(16'hffe9,8'h82); st(R,16'h7fff,8'h81,7,""); st(R,16'h4000,8'h82,7,"counting across a 64K line");
  // the whole 8 MB
  dst(23'h7fffff); wr(16'hffe8,8'h91); wr(16'hffe9,8'h92); dst(23'h200000); wr(16'hffe8,8'h93); src(23'h7fffff); st(R,16'hffe8,8'h91,7,"the last byte of 8 MB"); st(R,16'hffe9,8'h92,7,"and on to the first");
  src(23'h200000); st(R,16'hffe8,8'h93,7,"2 MB is not 0 again");
  // the neighbours
  wr(16'hffe0,8'hc7); st(R,16'hffe0,8'hc7,7,"$FFE0 reads back"); for(j=10;j<15;j=j+1) st(N,16'hffe0+j,0,0,j==14?"$FFEA-$FFEE are the ROM's":""); st(R,16'hffef,8'h21,7,""); st(N,16'hfff8,0,0,"$FFF8 too");
  ctl(8'h00); st(N,16'hffe8,0,0,"off again: the ROM's"); st(N,16'hffe1,0,0,"");
  ctl(8'h03); st(C,0,0,0,""); st(T,40,0,0,""); st(R,16'hffe4,8'h00,7,""); st(R,16'hffe7,8'h00,7,"the reset button clears the registers");
 end
endmodule
