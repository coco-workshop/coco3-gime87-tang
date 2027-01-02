// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`timescale 1ns/1ps
// GIME-TANG's registers $FF89 (devices) and $FF8A (control) in the whole core: locked they answer nothing, the key, settings and identification, wrong keys, bits of
// parts that do not exist, and its effect on Orchestra-90. The cartridges' own tests are bfm_psg.v, bfm_gmc.v, bfm_sym12.v and bfm_orch90.v.
module mc6809i(input [7:0] D,output [7:0] DOut,output [15:0] ADDR,output RnW,input E,Q,output BS,BA,input nIRQ,nFIRQ,nNMI,output AVMA,BUSY,LIC,input nHALT,nRESET,nDMABREQ);
`include "bfm_sound.vh"
 // BITS: what this build has (tb_boot's defaults: Orchestra-90, PSG, Game Master, Symphony 12; enhanced modes in the control byte)
 localparam [7:0] BITS=8'hfc;      // the devices built: bit 2 is the sample player's trial since 2027-01-01
 task key; begin wr(16'hff8a,8'h47); wr(16'hff8a,8'h54); end endtask
 task locked(input [8*44-1:0] t); begin st(N,16'hff89,0,7,""); st(N,16'hff8a,0,7,""); st(N,16'hff89,0,7,t); end endtask
 task dev(input [7:0] v); begin key; wr(16'hff89,v); st(R,16'hff8a,8'h00,7,""); st(R,16'hff8a,8'ha5,7,""); end endtask    // as CARTS does it
 task setting(input [7:0] v, input [7:0] k, input [8*44-1:0] t); begin key; st(R,16'hff89,v,7,t); st(R,16'hff8a,k,7,""); st(R,16'hff89,v,7,""); st(R,16'hff8a,8'ha5,7,""); end endtask
 reg good, rst_req=0; always @(posedge rst_req) begin tb_boot.rst_n=0; #200000 tb_boot.rst_n=1; rst_req=0; end
 task check(input [15:0] k); begin
  case(k) 0: good=$signed(tb_boot.dut.hdmi_pcm_left)>=3900; 1: good=tb_boot.dut.orch_left===0; 2: good=tb_boot.dut.machine.beam.enh===1'b0;
   4: begin good=1; rst_req=1; end 5: good=tb_boot.dut.machine.beam.enh===1'b1;
   6: good=tb_boot.dut.machine.beam.fnt===1'b1; 7: good=tb_boot.dut.machine.beam.fnt===1'b0;
   default: begin good=tb_boot.dut.machine.beam.enh===1'b1; rst_req=1; end endcase
  if(!good) begin fail(tx[i]); $display("     left %0d, Orchestra-90 %0d",$signed(tb_boot.dut.hdmi_pcm_left),tb_boot.dut.orch_left); end else if(tx[i]!="") ok(tx[i]); end endtask
 integer j;
 initial begin
  locked("locked at start: no answer"); setting(8'h08&BITS,0,"at power-up: Orchestra-90 only"); locked("locked again after both $FF8A reads");
  wr(16'hff7a,8'hc0); st(T,4,0,0,""); st(C,0,0,0,"Orchestra-90 heard");
  dev(8'h00); locked("locked after a setting"); st(T,4,0,0,""); st(C,1,0,0,"Orchestra-90 off: silent"); setting(8'h00,0,"all off reads back 0");
  for(j=0;j<8;j=j+1) begin dev(8'h01<<j); setting((8'h01<<j)&BITS,0,j==7?"each bit alone; those of absent parts stay 0":""); end
  dev(8'hff); setting(BITS,0,"all on");
  // locked, neither register takes a write
  wr(16'hff89,8'h00); wr(16'hff8a,8'h01); setting(BITS,0,"writes without the key do nothing"); st(C,2,0,0,"");
  wr(16'hff8a,8'h47); wr(16'hff89,8'h00); wr(16'hff8a,8'h00); wr(16'hff89,8'h00); setting(BITS,0,"nor with half a key, nor a wrong one");
  wr(16'hff8a,8'h47); wr(16'hff89,8'h54); wr(16'hff89,8'h00); wr(16'hff8a,8'h00); setting(BITS,0,"nor with half of it at $FF89");
  wr(16'hff8a,8'h47); wr(16'hff8a,8'h47); wr(16'hff8a,8'h54); st(R,16'hff8a,0,7,"first key byte twice"); wr(16'hff8a,8'h01); locked("a $FF8A write after the read only locks"); setting(BITS,0,"and changes nothing");
  // the control byte: each write leaves the devices alone, and the other way round
  st(C,2,0,0,"enhanced modes locked in the picture path"); key; wr(16'hff8a,8'hff); locked("locked after a control byte"); setting(BITS,8'h0f,"control: bits 0 to 3 on, others 0; devices kept");
  key; wr(16'hff89,8'h08); st(R,16'hff8a,8'h0f,7,"devices written, control kept"); st(R,16'hff8a,8'ha5,7,""); setting(8'h08,8'h0f,"");
  key; wr(16'hff89,8'h30); wr(16'hff8a,8'h00); locked("both at once, as STD $FF89"); setting(8'h30,8'h00,"both set"); st(C,2,0,0,"");
  key; wr(16'hff89,8'h08); wr(16'hff8a,8'h01); setting(8'h08,8'h01,""); st(C,3,0,0,"unlocked in the picture path; reset button"); st(T,40,0,0,"");
  setting(8'h08,8'h00,"after the reset: control 0, devices kept"); st(C,2,0,0,"locked in the picture path");
  // the reset button drops a key half or fully entered
  wr(16'hff8a,8'h47); st(C,4,0,0,""); st(T,40,0,0,""); wr(16'hff8a,8'h54); wr(16'hff89,8'h00); wr(16'hff8a,8'h01); setting(8'h08,0,"reset after the first key byte: key gone");
  key; st(C,4,0,0,""); st(T,40,0,0,""); locked("reset after the whole key: locked"); wr(16'hff89,8'h00); setting(8'h08,0,"and a write does nothing");
  // a key left by another program: one read first, then the usual sequence
  key; st(R,16'hff8a,8'h00,7,""); key; wr(16'hff89,8'h00); wr(16'hff8a,8'h01); setting(8'h00,8'h01,"a read first clears a key left entered"); key; wr(16'hff89,8'h08); wr(16'hff8a,8'h00);
  // the text font, bit 2: alone, beside the other two, through a reset only with KEEP
  key; wr(16'hff8a,8'h04); setting(8'h08,8'h04,"the font alone"); st(C,2,0,0,"the video modes stay locked"); st(C,6,0,0,"the font in the picture path"); st(C,4,0,0,""); st(T,40,0,0,""); setting(8'h08,8'h00,"a reset clears it"); st(C,7,0,0,"and in the picture path");
  key; wr(16'hff8a,8'h06); st(C,4,0,0,""); st(T,40,0,0,""); setting(8'h08,8'h06,"with KEEP it stays"); key; wr(16'hff8a,8'h00); setting(8'h08,8'h00,"");
  // KEEP, bit 1: the control byte goes through the reset button; the key does not
  key; wr(16'hff8a,8'h03); st(C,3,0,0,"KEEP: reset button"); st(T,40,0,0,""); locked("locked after it"); st(C,5,0,0,"enhanced modes still on"); setting(8'h08,8'h03,"control kept, devices kept");
  st(C,4,0,0,""); st(T,40,0,0,""); setting(8'h08,8'h03,"and after a second reset");
  // $FFEF: the GIME-X's version byte while unlocked, with the ROM off the bus; its neighbours stay the ROM's; nothing to write
  st(R,16'hffef,8'h21,7,"$FFEF reads $21, no ROM selected"); st(N,16'hffee,0,0,"$FFEE is the ROM's"); st(N,16'hfff0,0,0,"$FFF0 too"); st(N,16'hfffe,0,0,"and $FFFE");
  wr(16'hffef,8'h55); st(R,16'hffef,8'h21,7,"a write changes nothing"); st(R,16'hffef,8'h21,7,"twice in a row");
  key; wr(16'hff8a,8'h02); st(N,16'hffef,0,0,"locked: $FFEF is the ROM's"); st(C,2,0,0,""); setting(8'h08,8'h02,"KEEP without the modes");
  key; wr(16'hff8a,8'h01); st(R,16'hffef,8'h21,7,""); st(C,3,0,0,""); st(T,40,0,0,""); setting(8'h08,8'h00,"without KEEP a reset clears it"); st(N,16'hffef,0,0,"and $FFEF is the ROM's again");
  // $FFF0, the address until 2026-12-29: a ROM vector again
  wr(16'hfff0,8'h47); wr(16'hfff0,8'h54); st(N,16'hfff0,0,0,"$FFF0 is the ROM's after a key there"); wr(16'hfff0,8'h00); setting(8'h08,0,"and changes nothing");
 end
endmodule
