`timescale 1ns/1ps
// Bus model for the sound test (stands in for the 6809 core in tb_boot): ROM reads, then the writes BASIC or a game
// makes to turn on the CoCo's DAC sound and to drive both Orchestra-90 DACs, then checks the samples that reach the
// HDMI encoder (after the clock crossing) against values worked out by hand from the CoCo and Orchestra-90 formats.
module mc6809i(input [7:0] D,output [7:0] DOut,output [15:0] ADDR,output RnW,input E,Q,output BS,BA,input nIRQ,nFIRQ,nNMI,output AVMA,BUSY,LIC,input nHALT,nRESET,nDMABREQ);
 reg [15:0] a=16'hfffe; reg rw=1; reg [7:0] d=0; integer n=0, bad=0;
 assign ADDR=a; assign RnW=rw; assign DOut=d; assign BA=0; assign BS=0;
 task wr(input [15:0] ad, input [7:0] v); begin a=ad; rw=0; d=v; end endtask
 task check(input signed [15:0] l, input signed [15:0] r, input [8*48-1:0] what); begin
   if ($signed(tb_boot.dut.hdmi_output.audio_l_s)!==l || $signed(tb_boot.dut.hdmi_output.audio_r_s)!==r) begin
     bad=bad+1; $display("FAIL %0s: HDMI got L=%0d R=%0d, want L=%0d R=%0d", what,
       $signed(tb_boot.dut.hdmi_output.audio_l_s), $signed(tb_boot.dut.hdmi_output.audio_r_s), l, r); end
   else $display("ok   %0s: L=%0d R=%0d", what, l, r);
 end endtask
 always @(negedge E) if(nRESET) begin
  n=n+1;
  case(n)
   // silence before anything is written
   150: check(0, 0, "silent at start");
   200: wr(16'hff21, 8'h30);            // PIA1 CRA: select port A direction register
   201: wr(16'hff20, 8'hfc);            // PA7-PA2 outputs (the 6-bit DAC)
   202: wr(16'hff21, 8'h34);            // select port A data
   203: wr(16'hff20, 8'ha8);            // DAC = 42 (0xa8 >> 2)
   250: check(0, 0, "DAC written, sound not yet enabled");
   300: wr(16'hff23, 8'h3c);            // PIA1 CRB: CB2 high = sound on
   350: check(16'sd10240, 16'sd10240, "CoCo DAC 42 = (42-32)*1024 on both");
   400: wr(16'hff7a, 8'hc0);            // Orchestra-90 left  = +64 -> +16384, half gain +8192
   401: wr(16'hff7b, 8'h30);            // Orchestra-90 right = -80 -> -20480, half gain -10240
   450: check(16'sd18432, 16'sd0, "DAC plus Orchestra-90 L +8192, R -10240");
   500: wr(16'hff7a, 8'hff);            // left full scale: 10240 + 16256 = 26496
   501: wr(16'hff7b, 8'h00);            // right full negative: 10240 - 16384 = -6144
   550: check(16'sd26496, -16'sd6144, "Orchestra-90 extremes");
   600: wr(16'hff7c, 8'h12);            // neighbour addresses must not change anything
   601: wr(16'hff79, 8'h34);
   650: check(16'sd26496, -16'sd6144, "writes to $FF79/$FF7C ignored");
   700: begin a=16'hff7a; rw=1; end     // a read of $FF7A must not change the DAC
   750: check(16'sd26496, -16'sd6144, "read of $FF7A ignored");
   800: begin $display("sound test: %0d failures", bad); $finish; end
   default: begin a=16'ha000+(n&16'h0fff); rw=1; end   // ROM reads in between
  endcase
 end
endmodule
