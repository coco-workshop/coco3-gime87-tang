// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`timescale 1ns/1ps
// Bus pattern of an HD6309 in native mode: writes directly after reads, no idle cycle.
// Stands in for the 6809 core in tb_boot.
module mc6809i(input [7:0] D,output [7:0] DOut,output [15:0] ADDR,output RnW,input E,Q,output BS,BA,input nIRQ,nFIRQ,nNMI,output AVMA,BUSY,LIC,input nHALT,nRESET,nDMABREQ);
 reg [15:0] a=16'hffff; reg rw=1; reg [7:0] d=0; integer n=0,bad=0,rd=0; reg [7:0] seed=8'h3c; reg [15:0] w=16'h1000;
 assign ADDR=a; assign RnW=rw; assign DOut=d; assign BA=0; assign BS=0;
 always @(negedge E) if(nRESET) begin
  // check the byte just read
  if(n>60) case(n%12)
   3: begin rd=rd+1; if(D!==(seed)) begin bad=bad+1; if(bad<6) $display("RAM read %h got %h want %h",a,D,seed); end end
   7: begin rd=rd+1; if(D!==(seed^8'hff)) begin bad=bad+1; if(bad<6) $display("RAM read %h got %h want %h",a,D,seed^8'hff); end end
   1: if(a[15]&&D!==tb_boot.rom[a[14:0]]) begin bad=bad+1; if(bad<6) $display("ROM read %h got %h",a,D); end
  endcase
  n=n+1;
  case(n%12)
   0: begin seed=seed*5+8'h11; w=16'h1000+((n*37)&16'h1fff); end
   default:;
  endcase
  case(n%12)
   0,1: begin a=16'ha000+(n*7&16'h1fff); rw=1; end                 // ROM opcode, operand
   2: begin a=w; rw=0; d=seed; end                                  // write straight after ROM read
   3: begin a=w; rw=1; end                                          // read back
   4: begin a=w+1; rw=0; d=~seed; end                               // write straight after RAM read
   5: begin a=16'hb000+(n&16'hff); rw=1; end                        // ROM
   6: begin a=w+2; rw=0; d=8'h55; end                               // write after ROM read
   7: begin a=w+1; rw=1; end
   8: begin a=16'hff03; rw=1; end                                   // PIA read
   9: begin a=w+3; rw=0; d=8'haa; end                               // write after PIA read
   10: begin a=16'hffa5; rw=1; end                                  // GIME register read
   11: begin a=w+4; rw=0; d=8'h66; end                              // write after register read
  endcase
  if(n==4000) begin tb_boot.report; $display("  native-mode pattern: %0d checked reads, %0d wrong",rd,bad); $finish; end
 end
endmodule
