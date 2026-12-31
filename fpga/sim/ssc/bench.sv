// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// Two copies of the Speech/Sound Cartridge on the same bus: coco_ssc_psg_old (another commit's) and coco_ssc_psg. See run.sh.
module bench(input clk,input rst_n,input sel,input e,input e_fall,input a0,input rw,input [7:0] d,input tick,
 output [7:0] st0,st1,output [1:0] pw,output [11:0] p0,p1,output [1:0] al,output [5:0] a_0,a_1,output [1:0] bs,be,bp,output [16:0] b0,b1,
 output [23:0] fin0,fin1,output signed [15:0] s0,s1,m0,m1);
 wire o0,o1; wire [15:0] ad={15'h7fbe,1'b0}|{14'd0,~a0,a0}; // $FF7D: a0=1, $FF7E: a0=0
 coco_ssc_psg_old #(.ENABLE_SPEECH(1),.DECODE_ADDRESS(0)) x(.clk(clk),.reset_n(rst_n),.cpu_enable(sel),.e(e),.e_fall(e_fall),.cpu_addr(ad),.cpu_rw_n(rw),.cpu_wdata(d),.audio_clk(tick),.cpu_rdata(st0),.cpu_data_oe(o0),.speech_pcm(s0),.psg_pcm(m0));
 coco_ssc_psg     #(.ENABLE_SPEECH(1),.DECODE_ADDRESS(0)) y(.clk(clk),.reset_n(rst_n),.cpu_enable(sel),.e(e),.e_fall(e_fall),.cpu_addr(ad),.cpu_rw_n(rw),.cpu_wdata(d),.audio_clk(tick),.cpu_rdata(st1),.cpu_data_oe(o1),.speech_pcm(s1),.psg_pcm(m1));
 assign pw={y.psg_write,x.psg_write}, p0={x.psg_addr,x.psg_data}, p1={y.psg_addr,y.psg_data};
 reg sx=0,sy=0; always @(posedge clk) begin sx<=x.speech_enabled.speech.strobe; sy<=y.speech_enabled.speech.strobe; end
 assign al={y.speech_enabled.speech.strobe&&!sy,x.speech_enabled.speech.strobe&&!sx}, a_0=x.speech_enabled.speech.allophone, a_1=y.speech_enabled.speech.allophone;
 assign bp={y.speech_enabled.speech.buffer_write,x.speech_enabled.speech.buffer_write};
 // everything the parser keeps
 `define F(u) {u.mixer_shadow^u.timer_base,u.volume_a^{u.volume_b[2:0],u.volume_b[4:3]}^u.volume_c,u.load_kind,u.direct_psg,u.direct_data_next,u.timer_byte_next,u.play_stream,u.speech_loading,u.reset_command,u.effect_state==0,1'b0}
 assign fin0=`F(x), fin1=`F(y);
 // stored bytes, read back at the end of a run through the same port: {bank set, address, data}
 reg [8:0] ra=0; always @(posedge clk) ra<=ra+1;
 assign b0={x.sound_buffer[ra],x.effect_buffer[ra]}+17'd0, b1={y.sound_buffer[ra],y.effect_buffer[ra]}+17'd0;
 assign bs={2{x.speech_enabled.speech.buffer[ra]!=y.speech_enabled.speech.buffer[ra]}}, be=0;
endmodule
