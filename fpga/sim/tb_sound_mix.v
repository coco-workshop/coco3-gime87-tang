// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`timescale 1ns/1ps
// gime_sound_mix.v alone: levels, sides, a parked DAC, averaging, limiting. Prints ok or FAIL for each.
module tb_sound_mix;
 reg clk=0; always #4.365 clk=~clk; reg rst=0; reg [14:0] acc=0; reg tick=0;
 always @(posedge clk) begin tick<=acc>=26239; acc<=acc>=26239?acc-26239:acc+11; end
 reg signed [15:0] dac=0,ol=0,o2=0; reg signed [17:0] pl=0,pr=0; reg [9:0] psg=0; reg signed [10:0] gmc=0; reg [10:0] sl=0,sr=0; wire signed [15:0] l,r;
 gime_sound_mix m(clk,rst,tick,dac,ol,o2,psg,gmc,sl,sr,pl,pr,l,r);
 integer bad=0,n=0,lmin,lmax,rmin,rmax,k,at; reg [1:0] mode=0;
 always @(posedge tick) begin n=n+1; if(l<lmin) lmin=l; if(l>lmax) lmax=l; if(r<rmin) rmin=r; if(r>rmax) rmax=r; if((l==32767||l==-32768)) at=at+1; end
 task clr; begin lmin=99999; lmax=-99999; rmin=99999; rmax=-99999; at=0; end endtask
 task ticks(input integer c); begin k=n+c; wait(n>=k); end endtask
 task near(input integer got,input integer want,input integer tol,input [8*56-1:0] what);
  if(got<want-tol||got>want+tol) begin bad=bad+1; $display("FAIL %0s: %0d, want %0d +-%0d",what,got,want,tol); end else $display("ok   %0s: %0d (%0d)",what,got,want); endtask
 // a square wave of 500 Hz on what 'mode' says
 reg sq=0; always #1000000 sq=~sq;
 always @* begin psg = mode==1 ? (sq?765:0) : 0; gmc = mode==2 ? (sq?1020:-1020) : 0; sl = mode==3 ? (sq?1530:0) : 0; end
 initial begin #100 rst=1; clr; ticks(3);
  near(l,0,0,"silent at start");
  dac=16'sd31744; ticks(3); near(l,9920,60,"DAC step 0 to +31744 at 5/16, left"); near(r,9920,60,"the same, right");
  ticks(7000); near(l,0,40,"steady DAC level is taken out");
  dac=0; ticks(8000); ol=16'sd16256; ticks(3); near(l,20320,100,"Orchestra-90 left step"); near(r,0,20,"nothing of it on the right");
  ol=0; ticks(8000); o2=-16'sd16384; ticks(3); near(r,-20480,100,"Orchestra-90 right step"); near(l,0,20,"nothing of it on the left"); o2=0; ticks(8000);
  mode=1; ticks(8000); clr; ticks(480); near(lmax,21420,870,"PSG at full volume, top"); near(lmin,-21420,870,"PSG, bottom"); near(rmax,lmax,8,"PSG on both sides");
  dac=-16'sd32768; ticks(8000); clr; ticks(480); near(lmin,-21420,870,"PSG with the DAC parked at 0, bottom"); near(lmax,21420,870,"PSG with the DAC parked at 0, top"); near(at,0,0,"samples at the limit");
  mode=2; ticks(8000); clr; ticks(480); near(lmax,20400,830,"Game Master at full volume, top"); near(lmin,-20400,830,"Game Master, bottom");
  mode=3; ticks(8000); clr; ticks(480); near(lmax,21420,870,"Symphony 12 left, top"); near(rmax,0,5,"nothing on the right");
  mode=0; dac=0; ticks(8000);
  pl=18'sd32640; ticks(3); near(l,32640,120,"sample player left step, four full voices"); near(r,0,20,"nothing of it on the right"); pl=0; ticks(8000);
  pr=-18'sd65280; ticks(3); near(r,-32768,0,"right, eight full voices: limited"); near(l,0,20,"nothing of it on the left"); pr=0; ticks(8000);
  // everything pushed one way at once from rest: limits, does not wrap
  dac=-16'sd32768; ol=-16'sd16384; o2=-16'sd16384; pl=-18'sd65280; pr=-18'sd65280; ticks(3); near(l,-32768,0,"all sources at the bottom: limited"); near(r,-32768,0,"the same, right");
  dac=16'sd31744; ol=16'sd16256; o2=16'sd16256; pl=18'sd65280; pr=18'sd65280; ticks(3); near(l,32767,0,"all sources at the top: limited"); near(r,32767,0,"the same, right");
  $display("%0d wrong",bad); $finish; end
endmodule
