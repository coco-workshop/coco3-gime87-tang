// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`timescale 1ns/1ps
// The virtual Game Master in the whole core: off, on, pitch, volumes, noise, never on the bus.
module mc6809i(input [7:0] D,output [7:0] DOut,output [15:0] ADDR,output RnW,input E,Q,output BS,BA,input nIRQ,nFIRQ,nNMI,output AVMA,BUSY,LIC,input nHALT,nRESET,nDMABREQ);
`include "bfm_sound.vh"
 task knock(input [7:0] v); begin wr(16'hff8a,8'h47); wr(16'hff8a,8'h54); wr(16'hff89,v); wr(16'hff8a,8'h00); end endtask
 integer ck=0; always @(posedge tb_boot.dut.clk108) ck=ck+1;      // the core clock
 integer c0,n0,j,v; reg [16:0] seen; integer per; always @(posedge tb_boot.dut.gmc_hardware.gmc.chip.u_tone0.out) begin n0=n0+1; if(n0==1) c0=ck; if(n0==12) c0=ck-c0; end
 // noise: bits shifted out, to find the length of the periodic pattern and check the white one against the register's definition
 reg [16:0] ref_=0; integer nb=0, nbad=0; reg [63:0] bits=0; reg up=0; always @(posedge tb_boot.dut.clk108) begin up<=tb_boot.dut.gmc_hardware.gmc.chip.u_noise.clk_en && tb_boot.dut.gmc_hardware.gmc.chip.u_noise.up;
   if(up) begin nb=nb+1; bits={bits[62:0],tb_boot.dut.gmc_hardware.gmc.chip.u_noise.shift[0]}; ref_={white?ref_[2]^ref_[3]:ref_[2],ref_[16:1]}; if(ref_!==tb_boot.dut.gmc_hardware.gmc.chip.u_noise.shift) nbad=nbad+1; end end
 reg white=0; integer lv[0:15];
 task check(input [15:0] k); case(k)
  0: n0=0;
  1: if(n0<12||c0!=50400) begin fail(tx[i]); $display("     %0d edges, %0d clocks",n0,c0); end else ok(tx[i]);
  2: begin white=0; ref_=17'h10000; nb=0; nbad=0; end
  3: if(nb<62||nbad!=0||bits[59:15]!==bits[44:0]||bits[14:0]==0) begin fail(tx[i]); $display("     %0d steps, %0d wrong, %b",nb,nbad,bits); end else ok(tx[i]);
  4: begin white=1; ref_=17'h10000; nb=0; nbad=0; end
  5: if(nb<62||nbad!=0) begin fail(tx[i]); $display("     %0d steps, %0d wrong",nb,nbad); end else ok(tx[i]);
  6: if(tb_boot.dut.gmc_sound!==0) begin fail(tx[i]); $display("     %0d",tb_boot.dut.gmc_sound); end else ok(tx[i]);
  default: begin v=tb_boot.dut.gmc_hardware.gmc.chip.u_tone0.u_vol.max; if((k==100&&v!=255)||(k==115&&v!=0)||(k>100&&k<115&&(v*1000/lv[k-101]<760||v*1000/lv[k-101]>830))) begin fail("volume step"); $display("     step %0d: %0d",k-100,v); end lv[k-100]=v; if(k==115) ok("volumes: 15 steps of about 2 dB, then off"); end endcase endtask
 initial begin
  st(NW,16'hff41,8'h9f,6,"off: write $FF41 goes to the slot"); knock(8'h20); st(T,2,0,0,""); st(C,6,0,0,"on: silent until written");
  st(NW,16'hff41,8'h85,7,"on: write $FF41 kept from the slot"); st(N,16'hff41,0,6,"read $FF41 goes to the slot, not driven"); st(NW,16'hff40,8'h00,6,"write $FF40 goes to the slot"); st(NW,16'hff42,8'h00,6,"write $FF42 goes to the slot");
  st(N,16'hff5f,0,6,"$FF5F untouched");
  // The counters start at 0, their longest count (4 ms for a tone, 8 ms for the noise), so the first period written takes effect after that
  // tone 0, period 5: 11 periods are 11 x 32 x 5 clocks of 4 MHz = 50400 core clocks
  wr(16'hff41,8'h85); wr(16'hff41,8'h00); wr(16'hff41,8'h90); st(T,430,0,0,""); st(C,0,0,0,""); st(T,30,0,0,""); st(C,1,0,0,"pitch at 4 MHz: exact over 11 periods");
  for(j=0;j<16;j=j+1) begin wr(16'hff41,8'h90+j); st(T,1,0,0,""); st(C,100+j,0,0,""); end
  // noise at the fastest rate, 7812 steps a second: 64 steps take 393 samples
  wr(16'hff41,8'he0); st(C,2,0,0,""); st(T,420,0,0,""); st(C,3,0,0,"periodic noise repeats every 15 steps"); wr(16'hff41,8'he4); st(C,4,0,0,""); st(T,420,0,0,""); st(C,5,0,0,"white noise: 17 bits, feedback from 2 and 3");
  knock(8'h08); st(T,2,0,0,""); st(NW,16'hff41,8'h90,6,"off again: $FF41 to the slot"); st(C,6,0,0,"off: silent");
 end
endmodule
