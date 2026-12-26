// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop). Simulation only: a CoCo disk controller with one drive, for pic.sv (DISKSIM).
//
// $FF40 drive register and the WD1773's $FF48-$FF4B, as much as Disk BASIC's DSKCON uses: restore, seek, step, read and write
// sector, force interrupt; HALT until a byte is ready, NMI at the end of a command. 35 tracks of 18 sectors of 256 bytes, kept in
// memory (writes are kept until the run ends). Faster than a real drive: the next byte is ready before the CPU asks, no head movement time.
module fdc_sim(input clk, fall, sel, rw, input [15:0] a, input [7:0] wd, output reg [7:0] q, output nhalt, nnmi);
 reg [7:0] img[0:161279]; reg [1023:0] fn; initial if($value$plusargs("disk=%s",fn)) $readmemh(fn,img);
 reg [7:0] ctl=0, trk=0, sec=1, dat=0, head=0; reg busy=0, drq=0, intrq=0, t1=1, rnf=0, wr=0; integer w=0, n=0; reg [31:0] reads=0, writes=0;
 wire [17:0] base=(head*18+sec-1)*256;
 assign nhalt=!(ctl[7]&&!drq&&!intrq), nnmi=!(intrq&&ctl[5]);
 always @* case(a[3:0]) 4'h8: q={2'b0,1'b0,rnf,1'b0,t1&&head==0,t1?1'b0:drq,busy}; 4'h9: q=trk; 4'ha: q=sec; 4'hb: q=dat; default: q=8'hff; endcase
 always @(posedge clk) if(fall) begin
  if(w!=0) begin w<=w-1; if(w==1) begin
    if(t1) begin busy<=0; intrq<=1; end
    else if(rnf||n==256) begin busy<=0; intrq<=1; drq<=0; ctl[7]<=0; end
    else begin if(!wr) dat<=img[base+n]; drq<=1; end end end
  if(sel) begin
   if(rw) begin if(a[3:0]==8) intrq<=0; if(a[3:0]==11&&drq&&!wr) begin drq<=0; n<=n+1; w<=2; end end
   else case(a[3:0])
    4'h0: ctl<=wd;
    4'h9: trk<=wd; 4'ha: sec<=wd;
    4'hb: begin dat<=wd; if(drq&&wr) begin img[base+n]<=wd; drq<=0; n<=n+1; w<=2; end end
    4'h8: begin intrq<=0; rnf<=0; drq<=0; n<=0;
      if(wd[7:4]==4'hd) begin busy<=0; w<=0; t1<=1; end
      else if(!wd[7]) begin t1<=1; busy<=1; w<=60; case(wd[6:5]) 2'd0: begin head<=wd[4]?dat:0; trk<=wd[4]?dat:0; end 2'd2: head<=head+1; 2'd3: if(head!=0) head<=head-1; default: ; endcase end
      else begin t1<=0; busy<=1; wr<=wd[5]; w<=60; rnf<=sec==0||sec>18||head>34||trk!=head; if(wd[5]) writes<=writes+1; else reads<=reads+1; end end
    default: ; endcase end end
endmodule
