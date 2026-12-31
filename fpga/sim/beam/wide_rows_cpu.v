// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// Scripted CPU for wide_rows.py, in place of the 6809: worst-case RAM access patterns at 0.89, 1.79 and 2.86 MHz. Every byte read is checked,
// and everything written is read back.
module mc6809i(input [7:0] D,output [7:0] DOut,output [15:0] ADDR,output RnW,input E,Q,output BS,BA,input nIRQ,nFIRQ,nNMI,output AVMA,BUSY,LIC,input nHALT,nRESET,nDMABREQ);
 reg [15:0] a=16'hffff; reg rw=1; reg [7:0] d=0; assign ADDR=a; assign RnW=rw; assign DOut=d; assign BA=0; assign BS=0; assign AVMA=1; assign BUSY=0; assign LIC=0;
 integer n=0, sp=0, pat=0, bad=0, st=0, wn=0; reg [31:0] r=32'h1234567; reg chk=0; reg [7:0] exp=0; reg run=0; reg allbad=0;
 reg [12:0] ra=0, wa=0; localparam NP=7;
 function [7:0] f(input [15:0] x); f=x[7:0]^{x[10:8],x[12:8]}^8'h5a; endfunction
 function [7:0] g(input [15:0] x, input integer s); g=f(x)+8'd17*s[7:0]+8'd3; endfunction
 task rd(input [15:0] x); begin a<=x; rw<=1; chk<=0; end endtask
 task rr; begin a<=16'h1000+{3'd0,ra}; rw<=1; chk<=1; exp<=f(16'h1000+{3'd0,ra}); ra<=ra+13'd1; end endtask
 task ww; begin a<=16'h3000+{3'd0,wa}; rw<=0; chk<=0; d<=g(16'h3000+{3'd0,wa},sp*NP+pat); wa<=wa+13'd1; if(wn<8192) wn<=wn+1; end endtask
 integer len; always @* len = sp==0 ? 20000 : sp==1 ? 40000 : 64000;
 always @(negedge E) if(nRESET) begin
  r<=r*32'd1664525+32'd1013904223; n<=n+1;
  if(chk && D!==exp) begin bad<=bad+1; if(bad<5) $display("DATA a=%h got %h want %h pat %0d speed %0d",a,D,exp,pat,sp); end
  case(st)
   0: begin rd(16'hffff); if(n==20) begin a<=16'hff90; rw<=0; d<=0; end if(n==22) begin a<=16'hffd9; rw<=0; d<=0; end if(n==30) begin st<=1; n<=0; end end
   1: begin a<=16'h1000+n[15:0]; rw<=0; chk<=0; d<=f(16'h1000+n[15:0]); if(n==8191) begin st<=2; n<=0; end end
   2: begin rd(16'hffff); if(n==4) begin a<=sp==0?16'hffd8:16'hffd9; rw<=0; d<=sp==2?8'h5a:8'h00; end if(n==400) begin st<=3; n<=0; run<=1; wa<=0; wn<=0; bad<=0; end end
   3: begin
      case(pat)
       0: rr;                                         // reads only
       1: ww;                                         // writes only
       2: if(n[0]) ww; else rr;                       // read, write
       3: if(n%15<7) rr; else ww;                     // PULS then PSHS of many registers
       4: case(n%3) 0: rr; 1: rd(16'hffff); default: ww; endcase   // TFM: read, dead, write
       5: if(r[31:28]<5) ww; else if(r[31:28]<8) rd(16'hffff); else rr;   // random mix
       default: rd(16'hffff);                         // no RAM at all
      endcase
      if(n==len) begin st<=4; n<=0; run<=0; end end
   4: if(n<wn) begin a<=16'h3000+n[15:0]; rw<=1; chk<=1; exp<=g(16'h3000+n[15:0],sp*NP+pat); end   // read back everything written
      else begin rd(16'hffff); if(n>wn+2) begin st<=2; n<=0; if(pat==NP-1) begin pat<=0; sp<=sp+1; if(sp==2) st<=5; end else pat<=pat+1; end end
   default: rd(16'hffff);
  endcase
 end
endmodule
