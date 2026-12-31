// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`timescale 1ns/1ps
// Bus model for the Glenside IDE test (stands in for the 6809 core in tb_boot; the SD card is sim/sd_card_model.v).
// Talks to $FF50-$FF58 like a CoCo disk driver: status polls, LBA set-up, READ SECTORS ($20) and WRITE SECTORS ($30),
// data words read $FF50 then $FF58 and written $FF58 then $FF50. Checks the bytes against the card, and on every
// $FF5x cycle who drives the bus and the S0-S2 code (6 = cartridge select while the IDE is off, 7 while it is on).
module mc6809i(input [7:0] D,output [7:0] DOut,output [15:0] ADDR,output RnW,input E,Q,output BS,BA,input nIRQ,nFIRQ,nNMI,output AVMA,BUSY,LIC,input nHALT,nRESET,nDMABREQ);
 reg [15:0] a=16'hfffe; reg rw=1; reg [7:0] d=0; integer n=0, bad=0;
 assign ADDR=a; assign RnW=rw; assign DOut=d; assign BA=0; assign BS=0;
 task fail(input [8*64-1:0] m); begin bad=bad+1; $display("FAIL %0s", m); end endtask
 task ok(input [8*64-1:0] m); $display("ok   %0s", m); endtask
 reg drove=0; always @(negedge tb_boot.doe_n) if (tb_boot.RW) drove=1;
 reg [2:0] s_mid=7; always @(negedge Q) s_mid=tb_boot.s_o;   // mid-E at every speed (Q falls while E is high)
 function [7:0] pat(input [31:0] s, input integer i); pat=(s*7 + i*3 + (i>>8)) & 8'hff; endfunction   // as the card model
 function [7:0] wpat(input integer i); wpat=(i*5 + 8'h33) & 8'hff; endfunction                    // what we write
 integer pc=0, w=0, polls=0, errs=0, sdrove=0, swrong=0, j; reg [7:0] lo=0; reg [7:0] sector=0; reg checking=0;
 reg ide_expected_on=0;
 always @(negedge E) if(nRESET) begin
  n=n+1;
  // every $FF5x cycle: S0-S2 and whether the FPGA drove a read
  if (a[15:4]==12'hff5 && n>200) begin
    if (ide_expected_on) begin if (s_mid!==3'd7) swrong=swrong+1; if (rw && !drove) sdrove=sdrove+1; end
    else begin if (s_mid!==3'd6) swrong=swrong+1; if (drove) sdrove=sdrove+1; end
  end
  drove=0;
  if (n<200) begin a=16'ha000; rw=1; end else
  case (pc)
   0: begin a=16'hff57; rw=1; pc=1; end                                            // IDE off: a status read
   1: begin if (swrong||sdrove) fail("IDE off: $FF57 not left to the cartridge port (S=6, FPGA quiet)");
            else ok("IDE off: $FF57 left to the cartridge port (S=6, FPGA quiet)");
            a=16'hff8a; rw=0; d=8'h47; pc=2; end
   2: begin a=16'hff8a; rw=0; d=8'h54; pc=3; end
   3: begin a=16'hff89; rw=0; d=8'h0a; pc=4; ide_expected_on=1; swrong=0; sdrove=0; end   // IDE and Orchestra-90 on
   4: begin a=16'hff57; rw=1; pc=5; polls=0; end                                   // wait for the card: DRDY, not BSY
   5: begin if ((D&8'hc0)==8'h40) begin ok("card ready: status DRDY"); sector=5; pc=10; a=16'ha000; rw=1; end
            else begin polls=polls+1; a=16'hff57; rw=1; if (polls>60000) begin fail("card never ready"); pc=99; end end end
   // ---- READ SECTORS: count 1, LBA = sector, LBA mode
   10: begin a=16'hff52; rw=0; d=8'h01; pc=11; end
   11: begin a=16'hff53; rw=0; d=sector; pc=12; end
   12: begin a=16'hff54; rw=0; d=8'h00; pc=13; end
   13: begin a=16'hff55; rw=0; d=8'h00; pc=14; end
   14: begin a=16'hff56; rw=0; d=8'he0; pc=15; end
   15: begin a=16'hff57; rw=0; d=8'h20; pc=16; polls=0; end
   16: begin a=16'hff57; rw=1; pc=17; end
   17: begin if ((D&8'h89)==8'h08) begin pc=18; w=0; errs=0; a=16'hff50; rw=1; end            // DRQ, not BSY, no ERR
             else if (D[0]) begin fail("read: ERR"); pc=99; end
             else begin polls=polls+1; a=16'hff57; rw=1; if (polls>60000) begin fail("read never ready"); pc=99; end end end
   18: begin lo=D; a=16'hff58; rw=1; pc=19; end                                     // low byte, then the latch
   19: begin
         if (lo!==(checking ? wpat(2*w) : pat(sector,2*w)) || D!==(checking ? wpat(2*w+1) : pat(sector,2*w+1))) begin
           errs=errs+1; if (errs<4) $display("     word %0d: got %h%h", w, D, lo); end
         w=w+1;
         if (w<256) begin a=16'hff50; rw=1; pc=18; end
         else begin
           if (errs) fail("sector data wrong"); else if (checking) ok("sector 7 read back = the 512 bytes written");
           else ok("sector 5 read: all 512 bytes match the card");
           if (checking) pc=40; else begin sector=7; pc=30; end
           a=16'ha000; rw=1;
         end
       end
   // ---- WRITE SECTORS to sector 7
   30: begin a=16'hff52; rw=0; d=8'h01; pc=31; end
   31: begin a=16'hff53; rw=0; d=8'h07; pc=32; end
   32: begin a=16'hff54; rw=0; d=8'h00; pc=33; end
   33: begin a=16'hff55; rw=0; d=8'h00; pc=34; end
   34: begin a=16'hff56; rw=0; d=8'he0; pc=35; end
   35: begin a=16'hff57; rw=0; d=8'h30; pc=36; polls=0; end
   36: begin a=16'hff57; rw=1; pc=37; end
   37: begin if ((D&8'h89)==8'h08) begin pc=38; w=0; a=16'hff58; rw=0; d=wpat(1); end       // DRQ: latch first
             else if (D[0]) begin fail("write: ERR"); pc=99; end
             else begin polls=polls+1; a=16'hff57; rw=1; if (polls>60000) begin fail("write never ready"); pc=99; end end end
   38: begin a=16'hff50; rw=0; d=wpat(2*w); pc=39; end
   39: begin w=w+1; if (w<256) begin a=16'hff58; rw=0; d=wpat(2*w+1); pc=38; end
             else begin a=16'hff57; rw=1; pc=41; polls=0; end end
   41: begin if ((D&8'h80)==0 && n>0) begin
               if (D[0]) fail("write: ERR after data");
               // the card must hold the 512 bytes
               j=tb_boot.sdcard.find(32'd7); errs=0;
               if (j<0) fail("card never received sector 7");
               else begin for (w=0; w<512; w=w+1) if (tb_boot.sdcard.wdata[j*512+w]!==wpat(w)) errs=errs+1;
                 if (errs) begin fail("card's sector 7 differs from what was written"); $display("     %0d bytes differ", errs); end
                 else ok("sector 7 written: the card holds all 512 bytes"); end
               checking=1; sector=7; pc=10; a=16'ha000; rw=1; end
             else begin polls=polls+1; a=16'hff57; rw=1; if (polls>60000) begin fail("write never finished"); pc=99; end end end
   40: begin
         if (swrong) begin fail("S0-S2 not 7 on some $FF5x cycles while the IDE was on"); $display("     %0d cycles", swrong); end
         else ok("S0-S2 = 7 on every $FF5x cycle while the IDE was on");
         if (sdrove) begin fail("FPGA did not drive some $FF5x reads"); $display("     %0d reads", sdrove); end
         else ok("FPGA drove every $FF5x read while the IDE was on");
         $display("     card: %0d block reads, %0d block writes; %0.2f ms", tb_boot.sdcard.reads, tb_boot.sdcard.writes, $realtime/1e6);
         if (114.5454545e6/tb_boot.sdcard.min_init > 400000.0) begin fail("start-up SD clock over 400 kHz"); $display("     %0d clocks", tb_boot.sdcard.min_init); end
         else $display("ok   start-up SD clock %0.1f kHz (%0d clocks; limit 400 kHz), data clock %0.3f MHz (%0d clocks)",
           114.5454545e3/tb_boot.sdcard.min_init, tb_boot.sdcard.min_init, 114.5454545/tb_boot.sdcard.min_data, tb_boot.sdcard.min_data);
         pc=99;
       end
   99: begin $display("IDE test: %0d failures", bad); $finish; end
   default: ;
  endcase
 end
endmodule
