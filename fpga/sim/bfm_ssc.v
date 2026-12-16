`timescale 1ns/1ps
// Bus model for the Speech/Sound Cartridge test (stands in for the 6809 core in tb_boot): the CPU talks to the virtual
// SSC at $FF7D/$FF7E the way SSC software does, polling the status before each byte, and checks what comes back over the
// real data-bus path. Also measured inside the FPGA: the sound chip's tone period (AY clock = 114.545 MHz / 64), the
// speech chip's 2.56 MHz enable, the 48 kHz tick, and that S0-S2 stay at 7 (nothing selected) on $FF7D/$FF7E cycles.
module mc6809i(input [7:0] D,output [7:0] DOut,output [15:0] ADDR,output RnW,input E,Q,output BS,BA,input nIRQ,nFIRQ,nNMI,output AVMA,BUSY,LIC,input nHALT,nRESET,nDMABREQ);
 reg [15:0] a=16'hfffe; reg rw=1; reg [7:0] d=0; integer n=0, bad=0;
 assign ADDR=a; assign RnW=rw; assign DOut=d; assign BA=0; assign BS=0;
 task fail(input [8*64-1:0] m); begin bad=bad+1; $display("FAIL %0s", m); end endtask
 // Byte stream: direct sound-chip mode, tone A period 254 (440.4 Hz), mixer: tone A only, volume 15, end direct mode;
 // then the text "HI" and a carriage return.
 reg [7:0] q [0:31]; integer qn=0, qi=0;
 initial begin
  q[0]=8'haf; q[1]=8'h00; q[2]=8'hfe; q[3]=8'h01; q[4]=8'h00; q[5]=8'h07; q[6]=8'h3e; q[7]=8'h08; q[8]=8'h0f; q[9]=8'hff;
  // load register-pair bank 0 ($B8): 01 02 03 04, FF ends it; load sound-event bank 0 ($98): header 80 (two more bytes)
  // 11 22, FF ends it. Both land in the buffers whose writes GIME-TANG moved out of the reset block.
  q[10]=8'hb8; q[11]=8'h01; q[12]=8'h02; q[13]=8'h03; q[14]=8'h04; q[15]=8'hff;
  q[16]=8'h98; q[17]=8'h80; q[18]=8'h11; q[19]=8'h22; q[20]=8'hff;
  q[21]="H"; q[22]="I"; q[23]=8'h0d; qn=24;
 end
 reg [2:0] s_mid=7; always @(negedge Q) s_mid=tb_boot.s_o;   // mid-E at every speed (Q falls while E is high)
 integer st=0, polls=0; reg [7:0] status=0; reg checked_idle=0, saw_speech_busy=0;
 always @(negedge E) if(nRESET) begin
  n=n+1;
  // S0-S2 for the cycle that just ended: $FF7D/$FF7E must select nothing on the motherboard
  if (a==16'hff7d || a==16'hff7e) if (s_mid!==3'd7) begin fail("S0-S2 not 7 on a $FF7D/$FF7E cycle"); $display("     S=%0d", s_mid); end
  case (st)
   0: begin a=16'ha000+(n&16'h0fff); rw=1;
        if (n==100) begin a=16'hfff0; rw=0; d=8'h47; end                         // SSC is off at power-up: knock, then
        if (n==104) begin a=16'hfff0; rw=0; d=8'h54; end                         // switch on SSC and Orchestra-90
        if (n==108) begin a=16'hfff0; rw=0; d=8'h03; end
        if (n>3000) begin st=1; end end      // past the speech start-up window
   1: begin a=16'hff7e; rw=1; st=2; polls=polls+1; end
   2: begin
        status=D;                                                                 // the $FF7E read that just ended
        if (!checked_idle) begin
          checked_idle=1;
          if (status!==8'hff) begin fail("status after start-up is not $FF"); $display("     got %h", status); end
          else $display("ok   status after start-up = $FF (ready, speech idle, sound idle), read through the bus");
        end
        if (!status[6]) saw_speech_busy=1;
        if (qi>=qn) begin a=16'hff7e; rw=1; st=10; end
        else if (status[7]) begin a=16'hff7e; rw=0; d=q[qi]; qi=qi+1; st=3; end    // ready: send the next byte
        else begin a=16'hff7e; rw=1; polls=polls+1; end                            // busy: poll again
        if (polls>20000) begin fail("SSC never became ready"); st=13; end
      end
   3: begin a=16'ha000+(n&16'h0fff); rw=1; st=1; end
   10: begin
        status=D; if (!status[6]) saw_speech_busy=1;
        if ({tb_boot.dut.ssc_hardware.ssc.sound_buffer[0],tb_boot.dut.ssc_hardware.ssc.sound_buffer[1],
             tb_boot.dut.ssc_hardware.ssc.sound_buffer[2],tb_boot.dut.ssc_hardware.ssc.sound_buffer[3],
             tb_boot.dut.ssc_hardware.ssc.sound_buffer[4],tb_boot.dut.ssc_hardware.ssc.sound_buffer[5]}!==48'h01020304ffff)
          fail("register-pair bank 0 not 01 02 03 04 FF (FF after)");
        else $display("ok   register-pair bank 0 holds 01 02 03 04 FF");
        if ({tb_boot.dut.ssc_hardware.ssc.effect_buffer[0],tb_boot.dut.ssc_hardware.ssc.effect_buffer[1],
             tb_boot.dut.ssc_hardware.ssc.effect_buffer[2],tb_boot.dut.ssc_hardware.ssc.effect_buffer[3]}!==32'h801122ff)
          fail("sound-event bank 0 not 80 11 22 FF");
        else $display("ok   sound-event bank 0 holds 80 11 22 FF");
        if (status[5]) fail("sound-idle bit still 1 with tone A at volume 15");
        else $display("ok   status bit 5 = 0 (sound playing): $%h", status);
        if (!saw_speech_busy) fail("speech never showed busy after the text");
        else $display("ok   speech busy seen after the text");
        a=16'hff7d; rw=1; st=11;
      end
   11: begin
        if (D!==8'hff) begin fail("$FF7D read is not $FF"); $display("     got %h", D); end else $display("ok   $FF7D reads $FF");
        a=16'ha000; rw=1; st=13;
      end
   13: begin a=16'ha000+(n&16'h0fff); rw=1; if (n>20000 && t>1317000) report; end   // and >= 11.5 ms, at any speed
   default: ;
  endcase
 end
 // ---- measurements inside the FPGA
 wire clk=tb_boot.dut.clk108;
 wire [9:0] snd=tb_boot.dut.ssc_hardware.ssc.psg_sound;
 reg [9:0] snd_d=0; integer t=0, last_rise=-1, periods=0, pmin=1<<30, pmax=0;
 integer cen_n=0, cen_t=0, tick_n=0, spk_n=0; reg cen_d=0; reg [15:0] spk_d=0;
 always @(posedge clk) begin
   t=t+1; snd_d<=snd;
   if (snd>snd_d && snd_d==0) begin           // tone A rising edge (only A is on)
     if (last_rise>=0) begin periods=periods+1; if (t-last_rise<pmin) pmin=t-last_rise; if (t-last_rise>pmax) pmax=t-last_rise; end
     last_rise=t;
   end
   if (tb_boot.dut.ssc_reset_n) begin cen_t=cen_t+1;        // time the enable only while out of reset
     // count enable pulses, not clocks: the SSC runs on clk57, so one enable lasts two clk108 clocks
     if (tb_boot.dut.ssc_hardware.ssc.speech_enabled.speech.cen && !cen_d) cen_n=cen_n+1; end
   cen_d = tb_boot.dut.ssc_hardware.ssc.speech_enabled.speech.cen;
   if (tb_boot.dut.tick48) tick_n=tick_n+1;
   spk_d<=tb_boot.dut.ssc_speech_pcm; if (tb_boot.dut.ssc_speech_pcm!==spk_d) spk_n=spk_n+1;
 end
 task report; real sec; begin
   sec = t/114.5454545e6;
   $display("     %0.2f ms at 114.545 MHz", sec*1e3);
   // AY tone period = 16 x 254 AY clocks = 4064 x 64 clocks = 260096
   if (periods<3) fail("too few tone periods measured");
   else if (pmin<260096-64 || pmax>260096+64) begin fail("tone period wrong"); $display("     %0d-%0d clocks, want 260096", pmin, pmax); end
   else $display("ok   tone period %0d-%0d clocks = %0.2f Hz (want 260096 = 440.40 Hz), %0d periods", pmin, pmax, 114.5454545e6/pmin, periods);
   if (cen_n*114.5454545e6/cen_t < 2.559e6 || cen_n*114.5454545e6/cen_t > 2.561e6) begin fail("speech enable not 2.56 MHz"); $display("     %0.0f Hz", cen_n*114.5454545e6/cen_t); end
   else $display("ok   speech enable %0.0f Hz (want 2,560,000; %0d pulses in %0d clocks)", cen_n*114.5454545e6/cen_t, cen_n, cen_t);
   if (tick_n/sec < 47904 || tick_n/sec > 48096) begin fail("tick not 48 kHz"); $display("     %0.1f Hz", tick_n/sec); end
   else $display("ok   48 kHz tick %0.1f Hz (%0d ticks; +-0.2 %% = one tick in this window)", tick_n/sec, tick_n);
   if (spk_n<100) fail("speech output never moved"); else $display("ok   speech output changed %0d times", spk_n);
   $display("SSC test: %0d failures", bad); $finish;
 end endtask
endmodule
