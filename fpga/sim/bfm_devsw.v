`timescale 1ns/1ps
// The $FF8A virtual-device switch in the whole core: locked it answers nothing, the key, the setting and the identification read back, wrong keys, bits of
// parts that do not exist, and its effect on Orchestra-90. The cartridges' own tests are bfm_psg.v, bfm_gmc.v, bfm_sym12.v and bfm_orch90.v.
module mc6809i(input [7:0] D,output [7:0] DOut,output [15:0] ADDR,output RnW,input E,Q,output BS,BA,input nIRQ,nFIRQ,nNMI,output AVMA,BUSY,LIC,input nHALT,nRESET,nDMABREQ);
`include "bfm_sound.vh"
 // BITS: what this build has (tb_boot's defaults: Orchestra-90, enhanced modes, PSG, Game Master, Symphony 12)
 localparam [7:0] BITS=8'hfa;
 task key; begin wr(16'hff8a,8'h47); wr(16'hff8a,8'h54); end endtask
 task locked(input [8*44-1:0] t); st(N,16'hff8a,0,7,t); endtask
 task setting(input [7:0] v, input [8*44-1:0] t); begin key; st(R,16'hff8a,v,7,t); st(R,16'hff8a,8'ha2,7,""); end endtask
 reg good, rst_req=0; always @(posedge rst_req) begin tb_boot.rst_n=0; #200000 tb_boot.rst_n=1; rst_req=0; end
 task check(input [15:0] k); begin
  case(k) 0: good=$signed(tb_boot.dut.hdmi_pcm_left)>=3900; 1: good=tb_boot.dut.orch_left===0; 2: good=tb_boot.dut.machine.beam.enh===1'b0;
   4: begin good=1; rst_req=1; end
   default: begin good=tb_boot.dut.machine.beam.enh===1'b1; rst_req=1; end endcase
  if(!good) begin fail(tx[i]); $display("     left %0d, Orchestra-90 %0d",$signed(tb_boot.dut.hdmi_pcm_left),tb_boot.dut.orch_left); end else if(tx[i]!="") ok(tx[i]); end endtask
 integer j;
 initial begin
  locked("locked at start: no answer"); setting(8'h02&BITS,"at power-up: Orchestra-90 only"); locked("locked again after two reads");
  wr(16'hff7a,8'hc0); st(T,4,0,0,""); st(C,0,0,0,"Orchestra-90 heard");
  key; wr(16'hff8a,8'h00); locked("locked after a setting"); st(T,4,0,0,""); st(C,1,0,0,"Orchestra-90 off: silent"); setting(8'h00,"all off reads back 0");
  for(j=0;j<8;j=j+1) begin key; wr(16'hff8a,8'h01<<j); setting((8'h01<<j)&BITS,j==7?"each bit alone; those of absent parts stay 0":""); end
  key; wr(16'hff8a,8'hff); setting(BITS,"all on");
  wr(16'hff8a,8'h47); wr(16'hff8a,8'h00); wr(16'hff8a,8'h00); setting(BITS,"wrong key: no change");
  wr(16'hff8a,8'h47); wr(16'hff8a,8'h47); wr(16'hff8a,8'h54); st(R,16'hff8a,BITS,7,"first key byte twice"); wr(16'hff8a,8'h00); locked("a write after the read only locks"); setting(BITS,"and changes nothing");
  key; wr(16'hff8a,8'h02); setting(8'h02&BITS,"back to the setting at power-up");
  // bit 3, the enhanced modes: off at power-up, set like the others, cleared by the CoCo's reset, the other bits kept
  st(C,2,0,0,"enhanced modes locked in the picture path"); key; wr(16'hff8a,8'h0a); setting(8'h0a,"bit 3 on"); st(C,3,0,0,"unlocked in the picture path; reset button"); st(T,40,0,0,"");
  setting(8'h02,"after the reset: bit 3 off, bit 1 kept"); st(C,2,0,0,"locked in the picture path");
  // the reset button drops a key half or fully entered
  wr(16'hff8a,8'h47); st(C,4,0,0,""); st(T,40,0,0,""); wr(16'hff8a,8'h54); wr(16'hff8a,8'h00); setting(8'h02,"reset after the first key byte: key gone");
  key; st(C,4,0,0,""); st(T,40,0,0,""); locked("reset after the whole key: locked"); wr(16'hff8a,8'h00); setting(8'h02,"and a write does nothing");
  // a key left by another program: one read first, then the usual sequence
  key; st(R,16'hff8a,8'h02,7,""); key; wr(16'hff8a,8'h00); setting(8'h00,"a read first clears a key left entered"); key; wr(16'hff8a,8'h02);
  // $FFF0, the address until 2026-12-29: a ROM vector again
  wr(16'hfff0,8'h47); wr(16'hfff0,8'h54); st(N,16'hfff0,0,0,"$FFF0 is the ROM's after a key there"); wr(16'hfff0,8'h00); setting(8'h02,"and changes nothing");
 end
endmodule
