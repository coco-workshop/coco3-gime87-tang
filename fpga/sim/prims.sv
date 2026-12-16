`timescale 1ns/1ps
// Simulation stand-ins for Gowin primitives and the HDMI encoder.
module CLK108(output reg clkout=0,output lock,output clkoutp,input reset,clkin);
 always #4.365 clkout=~clkout; assign clkoutp=~clkout; assign lock=!reset; endmodule
module CLK270(output clkout,output lock,output reg clkoutd=0,input reset,clkin);
 always #18.52 clkoutd=~clkoutd; assign clkout=0; assign lock=!reset; endmodule
// DIV_MODE "2": divides by two (rising output edge on a rising input edge), as the core's 57 MHz clock needs;
// other modes pass the clock through (the HDMI pixel divider's timing is not simulated).
module CLKDIV #(parameter DIV_MODE="5",GSREN="false")(input HCLKIN,RESETN,CALIB,output CLKOUT);
 generate if (DIV_MODE=="2") begin : div2
  reg c=1'b0; always @(posedge HCLKIN) c<=RESETN ? ~c : 1'b0; assign CLKOUT=c;
 end else begin : pass
  assign CLKOUT=HCLKIN;
 end endgenerate
endmodule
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
// Behavioural 8 MB SDRAM (CL3) on the inverted clock.
module sdram_model(input clk,ras_n,cas_n,we_n,input [10:0] a,input [1:0] ba,input [3:0] dqm,inout [31:0] dq);
 reg [31:0] mem[0:2097151]; reg [10:0] row[0:3]; reg [31:0] p1,p2; reg v1=0,v2=0,v3=0,v4=0; reg [31:0] p3,p4;
 // One extra stage: CoCoTANG captures DQ a clock later than ideal CL3 because of
 // on-chip clock/DQ delay (confirmed on its hardware; see sdram.v).
 wire [20:0] ad={ba,row[ba],a[7:0]}; integer k;
 assign dq=v4?p4:32'bz;
 always @(posedge clk) begin
  v1<=0; v2<=v1; v3<=v2; v4<=v3; p2<=p1; p3<=p2; p4<=p3;
  case({ras_n,cas_n,we_n}) 3'b011: row[ba]<=a;
   3'b101: begin p1<=mem[ad]; v1<=1; end
   3'b100: for(k=0;k<4;k=k+1) if(!dqm[k]) mem[ad][8*k +: 8]<=dq[8*k +: 8];
  endcase end
endmodule
