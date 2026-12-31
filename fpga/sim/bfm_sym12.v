// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`timescale 1ns/1ps
// The virtual Symphony 12 in the whole core: off, on, the 6821, the detection the Sierra games use, four chips apart, sides, both clocks.
module mc6809i(input [7:0] D,output [7:0] DOut,output [15:0] ADDR,output RnW,input E,Q,output BS,BA,input nIRQ,nFIRQ,nNMI,output AVMA,BUSY,LIC,input nHALT,nRESET,nDMABREQ);
`include "bfm_sound.vh"
 task knock(input [7:0] v); begin wr(16'hff8a,8'h47); wr(16'hff8a,8'h54); wr(16'hff89,v); wr(16'hff8a,8'h00); end endtask
 integer ck=0; always @(posedge tb_boot.dut.clk108) ck=ck+1;      // the core clock
 integer n1=0,n2=0,n3=0,n4=0,c0,j; reg on=0; genvar g; `define AY(x) tb_boot.dut.sym12_hardware.sym12.chip[x].ay
 always @(posedge `AY(0).bitA) begin n1=n1+1; if(n1==1) c0=ck; if(n1==5) c0=ck-c0; end always @(posedge `AY(1).bitA) n2=n2+1; always @(posedge `AY(2).bitA) n3=n3+1; always @(posedge `AY(3).bitA) n4=n4+1;
 integer hl=0,hr=0; always @(posedge tb_boot.dut.tick48) begin if($signed(tb_boot.dut.hdmi_pcm_left)>hl) hl=$signed(tb_boot.dut.hdmi_pcm_left); if($signed(tb_boot.dut.hdmi_pcm_right)>hr) hr=$signed(tb_boot.dut.hdmi_pcm_right); end
 task check(input [15:0] k); case(k)
  0: begin n1=0; n2=0; n3=0; n4=0; hl=0; hr=0; end
  1: if(n1<5||c0!=4*16*8*128) begin fail(tx[i]); $display("     %0d edges, %0d clocks",n1,c0); end else ok(tx[i]);
  2: if(!(n1>n2&&n2>n3&&n3>n4&&n4>0)) begin fail(tx[i]); $display("     %0d %0d %0d %0d",n1,n2,n3,n4); end else ok(tx[i]);
  3: if(hl<2500||hr>100) begin fail(tx[i]); $display("     left %0d right %0d",hl,hr); end else ok(tx[i]);
  4: if(hr<2500||hl>100) begin fail(tx[i]); $display("     left %0d right %0d",hl,hr); end else ok(tx[i]);
  5: if(n1<5||c0<4*16*8*efast*99/100||c0>4*16*8*efast*101/100) begin fail(tx[i]); $display("     %0d edges, %0d clocks, E %0d",n1,c0,efast); end else ok(tx[i]);
  6: if(tb_boot.dut.sym_left!==0||tb_boot.dut.sym_right!==0) fail(tx[i]); else ok(tx[i]); endcase endtask
 integer efast=0,el=0; always @(negedge E) begin efast=ck-el; el=ck; end                    // core clocks in an E cycle
 // a chip register: $C0-style number latch, idle, data, write, idle
 task ay(input integer c, input [7:0] r, input [7:0] v); begin wr(16'hff62,3<<(2*c)); wr(16'hff60,r); wr(16'hff62,0); wr(16'hff60,v); wr(16'hff62,2<<(2*c)); wr(16'hff62,0); end endtask
 initial begin
  st(N,16'hff60,0,7,"off: read $FF60 not driven"); knock(8'h40);
  st(R,16'hff60,0,7,"on: $FF60 answers"); st(R,16'hff61,0,7,"control A 0"); st(R,16'hff64,8'hff,7,"$FF64: no piano key"); st(R,16'hff67,8'hff,7,"$FF67: no piano key"); st(N,16'hff68,0,7,"$FF68 not driven"); st(N,16'hff5f,0,6,"$FF5F untouched");
  wr(16'hff60,8'ha5); st(R,16'hff60,8'ha5,7,"direction A reads back"); wr(16'hff60,8'hff); wr(16'hff62,8'hff); wr(16'hff61,8'h04); wr(16'hff63,8'h04); wr(16'hff60,0); wr(16'hff62,0);
  st(R,16'hff60,0,7,"detection: 00"); st(R,16'hff61,4,7,"detection: 04"); st(R,16'hff62,0,7,"detection: 00"); st(R,16'hff63,4,7,"detection: 04"); wr(16'hff61,8'hff); st(R,16'hff61,8'h3f,7,"control flags read 0"); wr(16'hff61,4);
  for(j=0;j<4;j=j+1) begin ay(j,0,8+j*5); ay(j,1,0); ay(j,7,8'h3e); ay(j,8,0); ay(j,11,8'h30+j); end
  // register 11 of each chip through port A as an input
  for(j=0;j<4;j=j+1) begin wr(16'hff62,3<<(2*j)); wr(16'hff60,11); wr(16'hff62,0); wr(16'hff61,0); wr(16'hff60,0); wr(16'hff61,4); wr(16'hff62,1<<(2*j)); st(R,16'hff60,8'h30+j,7,j==3?"a register of each chip reads back":""); wr(16'hff62,0); wr(16'hff61,0); wr(16'hff60,8'hff); wr(16'hff61,4); end
  st(T,2,0,0,""); st(C,0,0,0,""); st(T,40,0,0,""); st(C,1,0,0,"pitch, fixed clock: exact over 4 periods"); st(C,2,0,0,"four chips, four pitches");
  ay(0,8,15); st(T,60,0,0,""); st(C,0,0,0,""); st(T,60,0,0,""); st(C,3,0,0,"chip 1 on the left only"); ay(0,8,0); ay(3,8,15); st(T,60,0,0,""); st(C,0,0,0,""); st(T,60,0,0,""); st(C,4,0,0,"chip 4 on the right only"); ay(3,8,0);
  knock(8'hc0); st(T,4,0,0,""); st(C,0,0,0,""); st(T,60,0,0,""); st(C,5,0,0,"clock from E");
  knock(8'h00); st(T,2,0,0,""); st(C,6,0,0,"off: silent"); st(N,16'hff60,0,7,"off again: not driven");
 end
endmodule
