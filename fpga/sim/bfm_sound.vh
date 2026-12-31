// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// Shared by the sound cartridges' bus models (bfm_orch90.v, bfm_psg.v, bfm_gmc.v, bfm_sym12.v): a script of bus cycles in place of the 6809 of tb_boot.
// W write; R read and compare, FPGA driving, S0-S2 = the code given; N read or write, FPGA not driving, S0-S2 = the code given; T wait for
// that many 48 kHz ticks (ROM reads meanwhile); C a check of its own, task check(k) in the file that includes this.
 reg [15:0] a=16'hfffe; reg rw=1; reg [7:0] d=0; integer bad=0;
 assign ADDR=a; assign RnW=rw; assign DOut=d; assign BA=0; assign BS=0;
 localparam W=0,R=1,N=2,T=3,C=4,NW=5; reg [2:0] op[0:4095]; reg [15:0] ad[0:4095]; reg [7:0] dv[0:4095]; reg [2:0] sv[0:4095]; reg [8*44-1:0] tx[0:4095]; integer ns=0;
 task st(input [2:0] o, input [15:0] x, input [7:0] v, input [2:0] s, input [8*44-1:0] t); begin op[ns]=o; ad[ns]=x; dv[ns]=v; sv[ns]=s; tx[ns]=t; ns=ns+1; end endtask
 task wr(input [15:0] x, input [7:0] v); st(W,x,v,7,""); endtask
 task fail(input [8*44-1:0] m); begin bad=bad+1; $display("FAIL %0s",m); end endtask
 task ok(input [8*44-1:0] m); $display("ok   %0s",m); endtask
 reg drove=0; always @(negedge tb_boot.doe_n) if(tb_boot.RW) drove=1;      // the FPGA drove the bus in this read
 reg [2:0] s_mid=7; always @(negedge Q) s_mid=tb_boot.s_o;                 // the code while E is high
 integer tk=0; always @(posedge tb_boot.dut.tick48) tk=tk+1;
 integer i=0, last=-1, until_t=0, idle=0;
 always @(negedge E) if(nRESET) begin
  if(last>=0) begin
   if(op[last]==R) begin if(D!==dv[last]||!drove||s_mid!==sv[last]) begin fail(tx[last]); $display("     $%h: D=%h want %h, driven=%0d, S=%0d want %0d",ad[last],D,dv[last],drove,s_mid,sv[last]); end else if(tx[last]!="") ok(tx[last]); end
   if(op[last]==N||op[last]==NW) begin if((op[last]==N&&drove)||s_mid!==sv[last]) begin fail(tx[last]); $display("     $%h: driven=%0d, S=%0d want %0d",ad[last],drove,s_mid,sv[last]); end else if(tx[last]!="") ok(tx[last]); end
  end
  last=-1; drove=0; idle=idle+1; a=16'ha000+(idle&16'h0fff); rw=1;
  if(idle>60) begin
   while(i<ns&&(op[i]==C||(op[i]==T&&until_t!=0&&tk>=until_t))) begin if(op[i]==C) check(ad[i]); else until_t=0; i=i+1; end
   if(i>=ns) begin $display("%0d wrong",bad); $finish; end
   else if(op[i]==T) begin if(until_t==0) until_t=tk+ad[i]; end
   else begin a=ad[i]; d=dv[i]; rw=!(op[i]==W||op[i]==NW); last=i; i=i+1; end
  end end
