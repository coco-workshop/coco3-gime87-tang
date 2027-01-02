// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`timescale 1ns/1ps
// GIME-TANG's function registers (docs/REGISTERS.md): the second key $47 $46 at $FF8A, then $FF89 a function's number and $FF8A its data, one access, locked again. Every cycle here follows the
// one before at once, as STD's two do. What the first key does is bfm_devsw.v's.
module mc6809i(input [7:0] D,output [7:0] DOut,output [15:0] ADDR,output RnW,input E,Q,output BS,BA,input nIRQ,nFIRQ,nNMI,output AVMA,BUSY,LIC,input nHALT,nRESET,nDMABREQ);
`include "bfm_sound.vh"
 localparam [7:0] BITS=8'hfc, ID=8'ha5;                                     // BITS: as in bfm_devsw.v
 task gt; begin wr(16'hff8a,8'h47); wr(16'hff8a,8'h54); end endtask
 task gf; begin wr(16'hff8a,8'h47); wr(16'hff8a,8'h46); end endtask
 task locked(input [8*44-1:0] t); begin st(N,16'hff89,0,7,""); st(N,16'hff8a,0,7,""); st(N,16'hff89,0,7,t); end endtask
 task both(input [7:0] v, input [7:0] k, input [8*44-1:0] t); begin gt; st(R,16'hff89,v,7,t); st(R,16'hff8a,k,7,""); st(R,16'hff8a,ID,7,""); end endtask    // by the first key
 task fset(input [7:0] n, input [7:0] v); begin gf; wr(16'hff89,n); wr(16'hff8a,v); end endtask                                                           // LDD, STD $FF89
 // one entry of the sample player's table: 32,000 a second, the sound at $070600, the loop from its beginning
 task e1(input [7:0] n, input [7:0] k, input [7:0] v); wr(16'h0500+{8'd0,n[3:0],k[3:0]},v); endtask
 task ent(input [7:0] n, input [7:0] f, input [7:0] l); begin e1(n,0,f); e1(n,1,0); e1(n,2,8'haa); e1(n,3,8'hab); e1(n,4,8'h80); e1(n,5,8'h80); e1(n,6,0); e1(n,7,8'h38); e1(n,8,8'h06); e1(n,9,0); e1(n,10,0); e1(n,11,0); e1(n,12,l); e1(n,13,0); e1(n,14,0); e1(n,15,0); end endtask
 task fget(input [7:0] n, input [7:0] v, input [8*44-1:0] t); begin gf; wr(16'hff89,n); st(R,16'hff8a,v,7,t); end endtask
 reg good, rst_req=0; always @(posedge rst_req) begin tb_boot.rst_n=0; #200000 tb_boot.rst_n=1; rst_req=0; end
 task check(input [15:0] k); begin good=1; if(k==4) rst_req=1; else if(k>=10) good=tb_boot.dut.ptr_on===1'b1&&(tb_boot.dut.ptr_on&&tb_boot.dut.enhanced)===k[0]; else good=tb_boot.dut.machine.beam.enh===k[0]; if(!good) fail(tx[i]); else if(tx[i]!="") ok(tx[i]); end endtask
 integer j;
 initial begin
  locked("locked at start"); gf; st(R,16'hff89,0,7,"open: function 0"); st(R,16'hff89,0,7,""); st(R,16'hff8a,ID,7,"function 0 is the identification byte"); locked("locked after a read");
  gf; wr(16'hff8a,8'h00); locked("locked after a write"); both(8'h08&BITS,0,"a write to function 0 changes nothing");
  // 1 and 2 are the registers of the first key, both ways
  fset(1,8'h50); locked("locked after STD"); both(8'h50,0,"function 1 sets the devices"); fget(1,8'h50,"and reads them"); locked("locked after it");
  fset(1,8'hff); both(BITS,0,"bits of absent parts stay 0"); gt; wr(16'hff89,8'h28); wr(16'hff8a,8'h00); fget(1,8'h28,"set by the first key, read as function 1");
  fset(2,8'h01); st(C,1,0,0,"function 2 switches the enhanced modes on"); both(8'h28,8'h01,"the first key reads the same"); fget(2,8'h01,"and function 2");
  fset(2,8'hff); fget(2,8'h0f,"control: bits 0 to 3"); fset(2,8'h00); st(C,0,0,0,"off again"); both(8'h28,0,"devices kept");
  // the number: stays open, any of 256, read back
  gf; for(j=0;j<256;j=j+15) begin wr(16'hff89,j); st(R,16'hff89,j,7,""); end st(R,16'hff8a,0,7,"the number reads back; 255 reads 0"); locked("locked");
  gf; wr(16'hff89,1); wr(16'hff89,2); wr(16'hff89,0); st(R,16'hff8a,ID,7,"the last number counts");
  for(j=3;j<256;j=j+1) if(j!=8'h20&&(j<8'h10||j>8'h13)&&(j<8'h2c||j>8'h2e)&&(j<8'h40||j>8'h42)&&j!=8'h44) begin fset(j,8'hff); fget(j,0,j==255?"numbers not in use: nothing kept, read 0":""); end both(8'h28,0,"and nothing else changed");
  // the sprite trial's: $20 bit 7, and the place, which counts with the write of Y
  fset(8'h20,8'hff); fget(8'h20,8'h80,"$20: bit 7 only"); fset(8'h2c,8'h12); fset(8'h2d,8'h34); fset(8'h2e,8'h56); fget(8'h2c,8'h12,"the pointer's place reads back"); fget(8'h2d,8'h34,""); fget(8'h2e,8'h56,"");
  st(C,10,0,0,"locked modes: not shown"); fset(2,8'h01); st(C,11,0,0,"enhanced modes on: shown"); st(C,4,0,0,""); st(T,40,0,0,""); fget(8'h20,0,"a reset clears them"); fget(8'h2c,0,""); fget(8'h2d,0,""); fget(8'h2e,0,"");
  fset(2,8'h03); fset(8'h20,8'h80); fset(8'h2d,8'h77); st(C,4,0,0,""); st(T,40,0,0,""); fget(8'h20,8'h80,"KEEP holds them"); fget(8'h2d,8'h77,""); st(C,11,0,0,""); fset(8'h20,0); fset(8'h2d,0); fset(2,0);
  // text: $10 colours and fonts, $11 and $12 a font's place, $13 its copy
  fset(8'h10,8'hff); fget(8'h10,8'h0d,"$10: bits 0, 2 and 3"); fset(8'h11,8'hff); fget(8'h11,8'h7f,"$11: seven bits"); fset(8'h12,8'hff); fget(8'h12,8'hf8,"$12: steps of 2,048"); fget(8'h13,0,"no font on its way");
  fset(8'h11,8'h07); fset(8'h12,8'h08); fset(8'h13,8'hff); fget(8'h13,8'h03,"$13: two fonts to copy"); st(T,900,0,0,""); fget(8'h13,0,"copied"); st(C,4,0,0,""); st(T,40,0,0,""); fget(8'h10,0,"a reset clears $10"); fget(8'h11,8'h07,"and leaves the place");
  fset(2,8'h03); fset(8'h10,8'h05); st(C,4,0,0,""); st(T,40,0,0,""); fget(8'h10,8'h05,"KEEP holds $10"); fset(8'h10,0); fset(2,0);
  // the sample player: $40 and $41 its table, here at $070500; $42 start, $43 change, $44 flags. Voice 0 loops, voice 1 is 32 samples long
  fset(8'h40,8'hff); fget(8'h40,8'h7f,"$40: seven bits"); fset(8'h40,8'h07); fset(8'h41,8'h05); fget(8'h40,8'h07,"the table's place reads back"); fget(8'h41,8'h05,"");
  ent(0,8'hc0,8'd100); ent(1,8'h80,8'd32);
  fset(8'h42,8'h03); fget(8'h42,0,"no start while the device is off"); fset(1,8'h2c); fget(8'h42,0,"nor when it comes on"); fget(8'h43,0,""); fset(8'h42,8'h03); st(T,90,0,0,""); fget(8'h42,0,"start: the entries are read"); fget(8'h43,8'h01,"voice 0 plays, voice 1 is over");
  fget(8'h44,8'h02,"and has its flag"); fset(8'h44,8'h01); fget(8'h44,8'h02,"cleared only by its own bit"); fset(8'h44,8'h02); fget(8'h44,0,""); wr(16'h0500,8'h00); fset(8'h43,8'h01); st(T,50,0,0,""); fget(8'h43,0,"a change with bit 7 off stops it"); fget(8'h44,0,"without a flag"); fget(8'h45,0,"none too late");
  wr(16'h0500,8'hc0); fset(8'h42,8'h01); st(T,4,0,0,""); fget(8'h43,8'h01,"again"); fset(1,8'h28); fget(8'h43,0,"device off: stopped"); fset(1,8'h2c); fset(8'h42,8'h01); st(T,4,0,0,""); fget(8'h43,8'h01,""); st(C,4,0,0,""); st(T,40,0,0,""); fget(8'h43,0,"a reset stops it"); fget(1,8'h2c,"and keeps the device"); fget(8'h40,8'h07,"and the table's place"); fset(1,8'h28);
  // key bytes are data here, and the number is 0 at each opening
  fset(1,8'h47); wr(16'hff8a,8'h54); locked("$47 as data starts no key"); both(8'h47&BITS,0,""); gf; wr(16'hff89,1); wr(16'hff8a,8'h28); gf; st(R,16'hff89,0,7,"function 0 at each opening"); st(R,16'hff8a,ID,7,"");
  // wrong and mixed keys
  wr(16'hff8a,8'h46); wr(16'hff8a,8'h47); wr(16'hff8a,8'h00); locked("wrong keys open nothing"); wr(16'hff8a,8'h47); wr(16'hff8a,8'h47); wr(16'hff8a,8'h46); st(R,16'hff8a,ID,7,"first key byte twice");
  wr(16'hff8a,8'h47); wr(16'hff89,8'h46); wr(16'hff89,8'h01); wr(16'hff8a,8'h00); both(8'h28,0,"half a key at $FF89 is none");
  gt; wr(16'hff89,8'h28); wr(16'hff8a,8'h46); locked("$46 after the first key is a control byte"); both(8'h28,8'h06,""); gt; wr(16'hff8a,0);
  // an access elsewhere between does not matter; a read first clears what another program left
  wr(16'hff8a,8'h47); wr(16'h0400,8'h46); wr(16'hff8a,8'h46); wr(16'hff22,8'h00); wr(16'hff89,1); wr(16'hff90,8'h00); wr(16'hff8a,8'h08); both(8'h08,0,"cycles elsewhere between");
  gf; wr(16'hff89,1); st(R,16'hff8a,8'h08,7,""); gt; wr(16'hff89,8'h28); wr(16'hff8a,8'h00); both(8'h28,0,"a read clears an opening left behind, for the first key"); gf; st(R,16'hff8a,ID,7,""); fset(1,8'h30); both(8'h30,0,"and for the second");
  // reset
  gf; wr(16'hff89,1); st(C,4,0,0,""); st(T,40,0,0,""); locked("reset while open: locked"); wr(16'hff8a,8'h00); both(8'h30,0,"and a write does nothing"); wr(16'hff8a,8'h47); st(C,4,0,0,""); st(T,40,0,0,""); wr(16'hff8a,8'h46); locked("reset after half a key");
  fset(2,8'h03); st(C,4,0,0,""); st(T,40,0,0,""); fget(2,8'h03,"KEEP set by function 2 holds through a reset"); fset(2,8'h01); st(C,4,0,0,""); st(T,40,0,0,""); fget(2,8'h00,"without it: 0"); fget(1,8'h30,"devices kept");
 end
endmodule
