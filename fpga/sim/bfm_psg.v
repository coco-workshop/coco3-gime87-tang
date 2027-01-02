// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`timescale 1ns/1ps
// The virtual CoCo PSG in the whole core: off, on, registers, the detection the Sierra games use, both clocks, sound on HDMI, reset by switching off.
module mc6809i(input [7:0] D,output [7:0] DOut,output [15:0] ADDR,output RnW,input E,Q,output BS,BA,input nIRQ,nFIRQ,nNMI,output AVMA,BUSY,LIC,input nHALT,nRESET,nDMABREQ);
`include "bfm_sound.vh"
 task knock(input [7:0] v); begin wr(16'hff8a,8'h47); wr(16'hff8a,8'h54); wr(16'hff89,v); wr(16'hff8a,8'h00); end endtask
 integer ck=0; always @(posedge tb_boot.dut.clk108) ck=ck+1;      // the core clock
 integer c0,n0,j; always @(posedge tb_boot.dut.psg_hardware.psg.chip.bitA) begin n0=n0+1; if(n0==1) c0=ck; if(n0==12) c0=ck-c0; end
 integer hi=0; always @(posedge tb_boot.dut.tick48) if($signed(tb_boot.dut.hdmi_pcm_left)>hi) hi=$signed(tb_boot.dut.hdmi_pcm_left);
 reg [7:0] m; task check(input [15:0] k); case(k)
  0: begin n0=0; hi=0; end
  1: begin if(n0<12||c0!=100800) begin fail(tx[i]); $display("     %0d edges, %0d clocks",n0,c0); end else ok(tx[i]); end
  2: begin if(n0<12||c0!=201600) begin fail(tx[i]); $display("     %0d edges, %0d clocks",n0,c0); end else ok(tx[i]); end
  3: if(hi<6700||hi>14360) begin fail(tx[i]); $display("     peak %0d",hi); end else ok(tx[i]);
  4: if(tb_boot.dut.psg_sound!==0) fail(tx[i]); else ok(tx[i]); endcase endtask
 initial begin
  st(N,16'hff5f,0,6,"off: read $FF5F, not driven, /SCS as on a GIME87"); st(NW,16'hff5f,8'h55,6,"off: write $FF5F goes to the slot"); st(NW,16'hff5d,1,6,"off: write $FF5D goes to the slot");
  knock(8'h10); wr(16'hff8a,8'h47); wr(16'hff8a,8'h54); st(R,16'hff89,8'h10,7,"setting reads back $10"); st(R,16'hff8a,8'h00,7,""); st(R,16'hff8a,8'ha5,7,"identification $A5");
  // the Sierra games' detection
  wr(16'hff5e,8); wr(16'hff5f,15); wr(16'hff5e,9); wr(16'hff5f,0); wr(16'hff5e,8); st(R,16'hff5f,15,7,"detection: register 8 reads 15"); wr(16'hff5e,8); wr(16'hff5f,0);
  for(j=0;j<14;j=j+1) begin wr(16'hff5e,j); wr(16'hff5f,8'h50+j*7); end      // STD $FF5E: two writes in consecutive cycles
  for(j=0;j<14;j=j+1) begin m = (j==1||j==3||j==5||j==13)?8'h0f:(j==6||j==8||j==9||j==10)?8'h1f:8'hff; wr(16'hff5e,j); st(R,16'hff5f,(8'h50+j*7)&m,7,j==13?"registers 0-13 written and read back":""); end
  wr(16'hff5e,14); st(R,16'hff5f,8'hff,7,"joystick port: nothing pressed");
  st(NW,16'hff5d,0,7,"on: write $FF5D kept from the slot"); st(NW,16'hff5e,0,7,"on: write $FF5E kept from the slot"); st(N,16'hff5e,0,7,"on: read $FF5E not driven");
  st(N,16'hff5c,0,6,"neighbour $FF5C untouched"); st(NW,16'hff5c,8'h12,6,"write $FF5C goes to the slot"); st(N,16'hff60,0,7,"neighbour $FF60 not driven"); st(N,16'hff40,0,6,"$FF40 untouched"); st(NW,16'hff41,8'h9f,6,"$FF41 goes to the slot");
  // tone A, period 10, alone: 11 periods are 11 x 160 clocks of 2 MHz = 100800 core clocks
  for(j=0;j<14;j=j+1) begin wr(16'hff5e,j); wr(16'hff5f,j==0?10:j==7?8'h3e:0); end
  st(C,0,0,0,""); st(T,60,0,0,""); st(C,1,0,0,"pitch at 2 MHz: exact over 11 periods");
  wr(16'hff5d,1); st(C,0,0,0,""); st(T,110,0,0,""); st(C,2,0,0,"pitch at 1 MHz: exact over 11 periods"); wr(16'hff5d,0);
  wr(16'hff5e,0); wr(16'hff5f,0); wr(16'hff5e,1); wr(16'hff5f,1); wr(16'hff5e,8); wr(16'hff5f,15); st(T,80,0,0,""); st(C,0,0,0,""); st(T,100,0,0,""); st(C,3,0,0,"one voice at full volume on HDMI");
  knock(8'h00); st(T,2,0,0,""); st(C,4,0,0,"off: silent"); st(N,16'hff5f,0,6,"off again: $FF5F to the slot"); knock(8'h10); wr(16'hff5e,8); st(R,16'hff5f,0,7,"on again: cleared");
 end
endmodule
