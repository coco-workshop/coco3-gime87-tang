`timescale 1ns/1ps
// The $FFF0 virtual-device switch in the whole core: locked it is ROM, the key, the setting and the identification read back, wrong keys, bits of
// parts that do not exist, and its effect on Orchestra-90. The cartridges' own tests are bfm_psg.v, bfm_gmc.v, bfm_sym12.v and bfm_orch90.v.
module mc6809i(input [7:0] D,output [7:0] DOut,output [15:0] ADDR,output RnW,input E,Q,output BS,BA,input nIRQ,nFIRQ,nNMI,output AVMA,BUSY,LIC,input nHALT,nRESET,nDMABREQ);
`include "bfm_sound.vh"
 // BITS: what this build has (tb_boot's defaults: Orchestra-90, PSG, Game Master, Symphony 12)
 localparam [7:0] BITS=8'hf2;
 task key; begin wr(16'hfff0,8'h47); wr(16'hfff0,8'h54); end endtask
 task locked(input [8*44-1:0] t); st(N,16'hfff0,0,0,t); endtask
 task setting(input [7:0] v, input [8*44-1:0] t); begin key; st(R,16'hfff0,v,7,t); st(R,16'hfff0,8'ha2,7,""); end endtask
 task check(input [15:0] k); if(k==0?$signed(tb_boot.dut.hdmi_pcm_left)<3900:tb_boot.dut.orch_left!==0) begin fail(tx[i]); $display("     %0d %0d",$signed(tb_boot.dut.hdmi_pcm_left),tb_boot.dut.orch_left); end else ok(tx[i]); endtask
 integer j;
 initial begin
  locked("locked at start: a ROM read"); setting(8'h02&BITS,"at power-up: Orchestra-90 only"); locked("locked again after two reads");
  wr(16'hff7a,8'hc0); st(T,4,0,0,""); st(C,0,0,0,"Orchestra-90 heard");
  key; wr(16'hfff0,8'h00); locked("locked after a setting"); st(T,4,0,0,""); st(C,1,0,0,"Orchestra-90 off: silent"); setting(8'h00,"all off reads back 0");
  for(j=0;j<8;j=j+1) begin key; wr(16'hfff0,8'h01<<j); setting((8'h01<<j)&BITS,j==7?"each bit alone; those of absent parts stay 0":""); end
  key; wr(16'hfff0,8'hff); setting(BITS,"all on");
  wr(16'hfff0,8'h47); wr(16'hfff0,8'h00); wr(16'hfff0,8'h00); setting(BITS,"wrong key: no change");
  wr(16'hfff0,8'h47); wr(16'hfff0,8'h47); wr(16'hfff0,8'h54); st(R,16'hfff0,BITS,7,"first key byte twice"); wr(16'hfff0,8'h00); locked("a write after the read only locks"); setting(BITS,"and changes nothing");
  key; wr(16'hfff0,8'h02); setting(8'h02&BITS,"back to the setting at power-up");
 end
endmodule
