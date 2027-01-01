// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`timescale 1ns/1ps
// Simulation stand-ins for Gowin primitives and the HDMI encoder.
module CLK108(output reg clkout=0,output lock,output clkoutp,input reset,clkin);
 always #4.365 clkout=~clkout; assign clkoutp=~clkout; assign lock=!reset; endmodule
module CLK270(output clkout,output lock,output reg clkoutd=0,input reset,clkin);
 always #18.52 clkoutd=~clkoutd; assign clkout=0; assign lock=!reset; endmodule
module CLKDIV #(parameter DIV_MODE="5",GSREN="false")(input HCLKIN,RESETN,CALIB,output CLKOUT); assign CLKOUT=HCLKIN; endmodule
module ODDR(output reg Q0=1,output reg Q1=1,input D0,D1,TX,CLK); parameter INIT=0; parameter TXCLK_POL=0;
 always @(posedge CLK) begin Q0<=D0; Q1<=TX; end endmodule
module IOBUF(output O,inout IO,input I,OEN); assign O=IO; assign IO=OEN?1'bz:I; endmodule
module ELVDS_OBUF(input I,output O,OB); assign O=I; assign OB=~I; endmodule
module serializer #(parameter NUM_CHANNELS=3,VIDEO_RATE=0)(input clk_pixel,clk_pixel_x5,reset,input [9:0] tmds_internal[2:0],output [2:0] tmds,output tmds_clock); assign tmds=0; assign tmds_clock=0; endmodule
module hdmi #(parameter VIDEO_ID_CODE=2,DYNAMIC_480_576=1,DVI_OUTPUT=0,VIDEO_REFRESH_RATE=60,AUDIO_RATE=48000,AUDIO_BIT_WIDTH=16,NUM_CHANNELS=3,START_X=0,START_Y=0)(
 input clk_pixel_x5,clk_pixel,clk_audio,reset,video_50hz,input [23:0] rgb,input [15:0] audio_sample_word[1:0],output reg [9:0] cx=0,cy=0,
 output [9:0] frame_width,frame_height,screen_width,screen_height,output active_video_50hz,output [9:0] tmds_internal[2:0]);
 assign active_video_50hz=0;
 always @(posedge clk_pixel) if(cx==857) begin cx<=0; cy<=cy==524?0:cy+1; end else cx<=cx+1;
endmodule
// Behavioural 8 MB SDRAM (CL3) on the inverted clock. It takes the burst length (1 or 2) from the mode register, and counts and reports broken rules (since 2026-12-31): a bank opened while open or
// before tRC or the precharge is over, a read or write in a closed row, a write while read data is still on its way, a refresh with a bank open.
module sdram_model(input clk,ras_n,cas_n,we_n,input [10:0] a,input [1:0] ba,input [3:0] dqm,inout [31:0] dq);
 reg [31:0] mem[0:2097151]; reg [10:0] row[0:3]; reg [31:0] p1,p2; reg v1=0,v2=0,v3=0,v4=0; reg [31:0] p3,p4;
 // One extra stage: CoCoTANG captures DQ a clock later than ideal CL3 because of
 // on-chip clock/DQ delay (confirmed on its hardware; see sdram.v).
 reg [10:0] mode=0; reg more=0; reg [20:0] na=0; integer broken=0,now=0,ready[0:3]; reg [3:0] open=0;
 wire [20:0] ad={ba,row[ba],a[7:0]}; wire b2=mode[2:0]==1; integer k; initial for(k=0;k<4;k=k+1) ready[k]=0;
 task rule; begin broken<=broken+1; if(broken<5) $display("SDRAM: rule broken, command %b bank %0d at clock %0d",{ras_n,cas_n,we_n},ba,now); end endtask
 assign dq=v4?p4:32'bz;
 always @(posedge clk) begin now<=now+1;
  v1<=0; v2<=v1; v3<=v2; v4<=v3; p2<=p1; p3<=p2; p4<=p3; more<=0; if(more) begin p1<=mem[na]; v1<=1; end
  case({ras_n,cas_n,we_n}) 3'b000: mode<=a;
   3'b011: begin row[ba]<=a; if(open[ba]||now<ready[ba]) rule; open[ba]<=1; ready[ba]<=now+8; end
   3'b101: begin p1<=mem[ad]; v1<=1; if(b2) begin more<=1; na<={ad[20:1],!ad[0]}; end if(!open[ba]) rule;
      if(a[10]) begin open[ba]<=0; if(now+(b2?5:4)>ready[ba]) ready[ba]<=now+(b2?5:4); end end
   3'b100: begin for(k=0;k<4;k=k+1) if(!dqm[k]) mem[ad][8*k +: 8]<=dq[8*k +: 8]; if(v1||v2||v3||v4||more||!open[ba]||(b2&&!mode[9])) rule;
      if(a[10]) begin open[ba]<=0; if(now+5>ready[ba]) ready[ba]<=now+5; end end
   3'b001: if(open!=0||now<ready[0]||now<ready[1]||now<ready[2]||now<ready[3]) rule;
  endcase end
endmodule
