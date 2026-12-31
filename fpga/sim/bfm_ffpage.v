// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`timescale 1ns/1ps
// CPU writes to $FF00-$FFFF never reach the RAM, as on a GIME87 (the gates, gime-die: no RAM cycle anywhere in $FFxx; $FFE0 measured on CoCo3 System-1,
// 2026-12-29). First, as the BASIC test did it: the RAM under $FFE0-$FFFF seen at $5FE0 through the MMU, all-RAM mode; and the page below, $FExx, whose writes
// do reach it. Then every address of the page is written while the SDRAM's write commands are counted.
module mc6809i(input [7:0] D,output [7:0] DOut,output [15:0] ADDR,output RnW,input E,Q,output BS,BA,input nIRQ,nFIRQ,nNMI,output AVMA,BUSY,LIC,input nHALT,nRESET,nDMABREQ);
`include "bfm_sound.vh"
 integer nwr=0, n0=0; always @(posedge tb_boot.sck) if({tb_boot.ras,tb_boot.cas,tb_boot.we}===3'b100) nwr=nwr+1;
 task check(input [15:0] k); begin
  case(k) 0: begin n0=nwr; ok(tx[i]); end
   default: begin if(nwr-n0!==k-1) begin fail(tx[i]); $display("     %0d RAM writes, want %0d",nwr-n0,k-1); end else ok(tx[i]); n0=nwr; end endcase end endtask
 integer j;
 initial begin
  wr(16'hffdf,0); wr(16'hff90,8'h48); wr(16'hffa2,8'h3f);                                       // all RAM; MMU on, $FExx constant; block $3F at $4000
  for(j=0;j<32;j=j+1) wr(16'h5fe0+j,8'h51^j);
  for(j=0;j<32;j=j+1) st(R,16'h5fe0+j,8'h51^j,7,j==31?"the RAM under $FFE0-$FFFF, seen at $5FE0":"");
  for(j=0;j<32;j=j+1) begin wr(16'hffe0+j,8'haa^j); st(R,16'h5fe0+j,8'h51^j,7,j==31?"unchanged by a write to each of $FFE0-$FFFF":""); end
  for(j=0;j<32;j=j+1) begin wr(16'hfee0+j,8'haa^j); st(R,16'h5ee0+j,8'haa^j,7,j==31?"$FEE0-$FEFF: written through":""); end
  st(T,4,0,0,""); st(C,0,0,0,"count starts");
  for(j=0;j<256;j=j+1) wr(16'hff00+j,8'h00);
  st(T,4,0,0,""); st(C,1,0,0,"every address $FF00-$FFFF: no RAM write");
  wr(16'h2000,8'h11); wr(16'hfe00,8'h22); wr(16'hfeff,8'h33); st(T,4,0,0,""); st(C,4,0,0,"$2000, $FE00, $FEFF: three RAM writes");
 end
endmodule
