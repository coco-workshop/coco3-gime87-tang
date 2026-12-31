// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// Leaving turbo at every place of the normal clock's phase: E fall to Q rise must stay at least T_SCAN (15) clocks.
// iverilog -g2012 -o /tmp/tq sim/tb_turbo_exit.v rtl/gime_timing.v && /tmp/tq    Before 2026-12-26: 39 of 400 switches under 15.
module tb; reg clk=0; always #1 clk=~clk; reg rst=0,fast=1,turbo=0; wire e,q,ta; integer t=0,lf=0,mn=999,mx=0,bad=0,n=0,i,nn=0,normbad=0; reg qd=0,ed=0; reg since=0; integer k=99;
 gime_timing d(.clk(clk),.reset_n(rst),.fast_mode(fast),.turbo(turbo),.acc_ready(1'b1),.e(e),.q(q),.turbo_active(ta));
 always @(posedge clk) begin t<=t+1; qd<=q; ed<=e; if(ed&!e) begin if(k==3&&!ta) begin nn=nn+1; if(t-lf!=(fast?64:128)) normbad=normbad+1; end lf<=t; if(ta) k=0; else k=k+1; end
  if(q&!qd&&!ta) begin n=n+1; if(t-lf<mn) mn=t-lf; if(t-lf>mx) mx=t-lf; if(t-lf<15) bad=bad+1; end end
 initial begin #20 rst=1; repeat(500) @(posedge clk); for(i=0;i<400;i=i+1) begin fast=i[0]; turbo=1; repeat(300+i*7) @(posedge clk); turbo=0; repeat(1500) @(posedge clk); end $display("Q rises %0d, E fall to Q rise %0d..%0d clocks, under 15: %0d; steady cycles checked %0d, wrong %0d",n,mn,mx,bad,nn,normbad); $finish; end
endmodule
