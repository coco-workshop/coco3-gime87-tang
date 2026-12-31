// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`timescale 1ns/1ps
// Bus model for the plain sound test (stands in for the 6809 core in tb_boot): the writes BASIC or a game makes to turn on the CoCo's DAC sound
// and to drive both Orchestra-90 DACs, and what reaches the HDMI encoder (after the clock crossing). The mixer (gime_sound_mix.v) takes steady
// levels out, about 0.1 % a sample, so a level is looked at four samples after it is set and may be a little nearer to 0.
module mc6809i(input [7:0] D,output [7:0] DOut,output [15:0] ADDR,output RnW,input E,Q,output BS,BA,input nIRQ,nFIRQ,nNMI,output AVMA,BUSY,LIC,input nHALT,nRESET,nDMABREQ);
`include "bfm_sound.vh"
 integer wl[0:15], wr_[0:15]; integer gl, gr;
 task check(input [15:0] k); begin gl=$signed(tb_boot.dut.hdmi_output.audio_l_s); gr=$signed(tb_boot.dut.hdmi_output.audio_r_s);
  if(gl<wl[k]-800||gl>wl[k]+800||gr<wr_[k]-800||gr>wr_[k]+800) fail(tx[i]); else ok(tx[i]); $display("     L=%0d R=%0d, want %0d %0d",gl,gr,wl[k],wr_[k]); end endtask
 task lev(input integer k, input integer l, input integer r, input [8*44-1:0] t); begin st(T,4,0,0,""); wl[k]=l; wr_[k]=r; st(C,k,0,0,t); end endtask
 initial begin
  lev(0,0,0,"silent at start");
  wr(16'hff21,8'h30); wr(16'hff20,8'hfc); wr(16'hff21,8'h34); wr(16'hff20,8'ha8);      // PA7-PA2 outputs, DAC = 42
  lev(1,0,0,"DAC written, sound not yet enabled");
  wr(16'hff23,8'h3c);                                                                  // PIA1 CB2 high = sound on
  lev(2,3200,3200,"CoCo DAC 42: (42-32)*1024 at 5/16");
  wr(16'hff7a,8'hc0); wr(16'hff7b,8'h30);                                              // +64 and -80, a quarter of full scale
  lev(3,13440,-9600,"with Orchestra-90 left +10240, right -12800");
  wr(16'hff7a,8'hff); wr(16'hff7b,8'h00); lev(4,23520,-17280,"Orchestra-90 extremes");
  wr(16'hff7c,8'h12); wr(16'hff79,8'h34); lev(5,23520,-17280,"writes to $FF79 and $FF7C ignored");
  st(N,16'hff7a,0,7,"read of $FF7A: not driven"); lev(6,23520,-17280,"and no change");
  wr(16'hff23,8'h34); lev(7,20320,-20480,"DAC sound off again");
 end
endmodule
