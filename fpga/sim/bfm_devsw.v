`timescale 1ns/1ps
// Bus model for the $FFF0 virtual-device switch (stands in for the 6809 core in tb_boot). Every step is separated by ROM
// reads, as a BASIC POKE sequence would be. Checks, at each $FFF0/$FF7E cycle: who drives the data bus (doe_n) and the
// S0-S2 code, plus the setting read back and its effect on the SSC and Orchestra-90.
module mc6809i(input [7:0] D,output [7:0] DOut,output [15:0] ADDR,output RnW,input E,Q,output BS,BA,input nIRQ,nFIRQ,nNMI,output AVMA,BUSY,LIC,input nHALT,nRESET,nDMABREQ);
 reg [15:0] a=16'hfffe; reg rw=1; reg [7:0] d=0; integer n=0, bad=0, k=0, gap=0;
 assign ADDR=a; assign RnW=rw; assign DOut=d; assign BA=0; assign BS=0;
 task fail(input [8*64-1:0] m); begin bad=bad+1; $display("FAIL %0s", m); end endtask
 task ok(input [8*64-1:0] m); $display("ok   %0s", m); endtask
 // FPGA drove the data bus at some point in the cycle that just ended (doe_n low with R/W high)
 reg drove=0; always @(negedge tb_boot.doe_n) if (tb_boot.RW) drove=1;
 // S0-S2 sampled in the middle of E high (at E fall the FPGA may already have released them to 7)
 reg [2:0] s_mid=7; always @(negedge Q) s_mid=tb_boot.s_o;   // mid-E at every speed (Q falls while E is high)
 integer pend=-1;
 // step list: op 0 read, 1 write, 2 check; the check number says what to look at after the access
 reg [1:0] op [0:63]; reg [15:0] ad [0:63]; reg [7:0] dv [0:63]; reg [7:0] ck [0:63]; integer ns=0;
 task st(input [1:0] o, input [15:0] x, input [7:0] v, input [7:0] c); begin op[ns]=o; ad[ns]=x; dv[ns]=v; ck[ns]=c; ns=ns+1; end endtask
 initial begin
  st(0,16'hfff0,0,1);                                   // 1: locked read of $FFF0 is a ROM read
  st(0,16'hff7e,0,2);                                   // 2: SSC off: the FPGA does not answer $FF7E
  st(1,16'hff7a,8'hc0,0);                               // Orchestra-90 on by default: left DAC +64
  st(0,16'ha000,0,3);                                   // 3: HDMI left = +8192 (CoCo DAC silent)
  st(1,16'hfff0,8'h47,0); st(1,16'hfff0,8'h54,0); st(1,16'hfff0,8'h01,0);   // knock, SSC on, Orchestra-90 off
  st(0,16'ha000,0,4);                                   // 4: Orchestra-90 off: HDMI left back to 0
  st(0,16'hff7e,0,5);                                   // 5: wait out the SSC start-up, then status $FF, driven, S=7
  st(1,16'hfff0,8'h47,0); st(1,16'hfff0,8'h54,0); st(0,16'hfff0,0,6);       // 6: read-back = $01, driven, S=7
  st(0,16'hfff0,0,7);                                   // 7: second read = ID $A1, driven, S=7
  st(0,16'hfff0,0,1);                                   // locked again: ROM read
  st(1,16'hfff0,8'h47,0); st(1,16'hfff0,8'h54,0); st(0,16'hfff0,0,6);       // setting read, then a write: no change
  st(1,16'hfff0,8'h03,0); st(0,16'hfff0,0,1);           // and locked: ROM read
  st(1,16'hfff0,8'h47,0); st(1,16'hfff0,8'h00,0); st(1,16'hfff0,8'h03,0);   // wrong key: no change
  st(1,16'hfff0,8'h47,0); st(1,16'hfff0,8'h54,0); st(0,16'hfff0,0,6);       // 6: still $01
  st(1,16'hfff0,8'h47,0); st(1,16'hfff0,8'h54,0); st(1,16'hfff0,8'h02,0);   // SSC off, Orchestra-90 on
  st(0,16'hff7e,0,2);                                   // 2: SSC off again: not answered
  st(1,16'hff7a,8'hc0,0); st(0,16'ha000,0,3);           // 3: Orchestra-90 back: +8192
  // bit 3, the enhanced modes: off at power-up, set by the knock, cleared by the CoCo's reset, the other bits kept
  st(0,16'ha000,0,10);                                  // 10: not unlocked so far
  st(1,16'hfff0,8'h47,0); st(1,16'hfff0,8'h54,0); st(1,16'hfff0,8'hfb,0);   // every bit but 2: the reserved ones stay 0
  st(1,16'hfff0,8'h47,0); st(1,16'hfff0,8'h54,0); st(0,16'hfff0,0,11);      // 11: read-back = $0B
  st(0,16'ha000,0,12);                                  // 12: unlocked in the picture path; then the reset button
  st(1,16'hfff0,8'h47,0); st(1,16'hfff0,8'h54,0); st(0,16'hfff0,0,13);      // 13: read-back = $03
  st(0,16'ha000,0,14);                                  // 14: locked in the picture path
  st(0,16'ha000,0,9);
 end
 reg rst_req=0; always @(posedge rst_req) begin tb_boot.rst_n=0; #200000 tb_boot.rst_n=1; rst_req=0; end
 reg [7:0] want6=8'h01; reg waiting=0;
 always @(negedge E) if(nRESET && !rst_req) begin
  n=n+1;
  // check the step whose access just ended
  if (pend>=0) begin
    case (ck[pend])
      1: if (s_mid!==3'd0 || drove) fail("locked $FFF0 read not a plain ROM read (S=0, FPGA quiet)"); else ok("$FFF0 read when locked: ROM read, S=0, FPGA not driving");
      2: if (drove) fail("SSC off but the FPGA drove $FF7E"); else ok("SSC off: $FF7E not answered");
      3: if ($signed(tb_boot.dut.hdmi_output.audio_l_s)!==16'sd8192) begin fail("Orchestra-90 on: left not +8192"); $display("     %0d",$signed(tb_boot.dut.hdmi_output.audio_l_s)); end else ok("Orchestra-90 on: HDMI left +8192");
      4: if ($signed(tb_boot.dut.hdmi_output.audio_l_s)!==16'sd0) begin fail("Orchestra-90 off: left not 0"); $display("     %0d",$signed(tb_boot.dut.hdmi_output.audio_l_s)); end else ok("Orchestra-90 off: HDMI left 0 (CoCo sound only)");
      5: if (D!==8'hff || !drove || s_mid!==3'd7) begin fail("SSC on: status not $FF driven with S=7"); $display("     D=%h drove=%b S=%0d",D,drove,s_mid); end else ok("SSC on: $FF7E = $FF, FPGA driving, S=7");
      7: if (D!==8'ha1 || !drove || s_mid!==3'd7) begin fail("ID read wrong"); $display("     D=%h drove=%b S=%0d",D,drove,s_mid); end else ok("second read $FFF0 = ID $A1, FPGA driving, S=7");
      6: if (D!==want6 || !drove || s_mid!==3'd7) begin fail("read-back wrong"); $display("     D=%h drove=%b S=%0d",D,drove,s_mid); end else ok("knock + read $FFF0 = setting, FPGA driving, S=7");
      10: if (tb_boot.dut.machine.beam.enh!==1'b0) fail("enhanced modes not locked at power-up"); else ok("enhanced modes locked at power-up");
      11: if (D!==8'h0b) begin fail("setting $FB: read-back not $0B"); $display("     D=%h",D); end else ok("setting $FB: read-back $0B, reserved bits 0");
      12: begin if (tb_boot.dut.machine.beam.enh!==1'b1) fail("bit 3 set but the picture path is locked"); else ok("bit 3: enhanced modes unlocked");
                rst_req=1; end
      13: if (D!==8'h03) begin fail("after the reset button: read-back not $03"); $display("     D=%h",D); end else ok("reset button: bit 3 off, bits 0 and 1 kept");
      14: if (tb_boot.dut.machine.beam.enh!==1'b0) fail("unlocked after the reset button"); else ok("reset button: enhanced modes locked");
      9: begin $display("device switch test: %0d failures", bad); $finish; end
      default: ;
    endcase
    pend=-1;
  end
  if (n>200 && k<ns && gap==0) begin
    if (ad[k]==16'hff7e && ck[k]==5 && !waiting) begin waiting=1; gap=1200; a=16'ha000; rw=1; end   // SSC start-up (1 ms)
    else begin waiting=0; a=ad[k]; rw=(op[k]==2'd0); d=dv[k]; pend=k; k=k+1; gap=3; end            // then 3 ROM reads
  end else begin
    if (gap>0) gap=gap-1;
    a=16'ha000+(n&16'h0fff); rw=1;
  end
  drove=0;
 end
endmodule
