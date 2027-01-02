// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// TRIAL (branch sample-player; docs/proposals/sample-player.md, step 2): one voice that plays 8-bit samples from RAM by itself, 32,000 a second, over and over. No pitch, volume or table yet.
//
// Two parts. gime_mem_share lets a second reader use the picture's entrance to the memory (coco3_memory.v), only while the picture says that it can wait (gime_beam_video.v, mem_free) and no
// refresh is due; the arbiter between CPU and picture does not know of it. gime_samples holds 32 samples a voice, two blocks of 16, each one read of four words, and asks for the next block when one is used up:
// at 32,000 a second it then has 16 samples left, 7.8 lines.
module gime_mem_share (
    input clk, input reset_n,
    input pic_req, input [22:0] pic_addr, input pic_long, input pic_free, output pic_ack, output pic_lwe,      // the picture. Nobody else asks: as if this module were not there
    input want, input [22:4] addr, output got, output got_lwe,                                                 // the other: want stands until got, then falls or stands for the next one
    input refresh_due,
    output req, output [22:0] req_addr, output req_long, input ack, input lwe                                  // to the memory
);
    // own: the entrance is the other's, from the clock its request goes out until the clock after its answer. The request is low for at least one clock before and after, as between two of the picture's.
    reg own=0, go=0; reg [22:4] a=0;
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin own<=0; go<=0; end
        else if (!own) begin if (want && pic_free && !pic_req && !ack && !refresh_due) begin own<=1; go<=1; end end
        else if (ack) go<=0;
        else if (!go) own<=0;
    always @(posedge clk) if (!own) a<=addr;
    assign req = own ? go : pic_req, req_addr = own ? {a,4'd0} : pic_addr, req_long = own || pic_long;
    assign pic_ack = ack && !own, pic_lwe = lwe && !own, got = ack && own && go, got_lwe = lwe && own;
endmodule

module gime_samples #(parameter integer VOICES=1) (          // more than one (up to 8): only for the simulation of their reads; all play the same sound and the first is heard
    input clk, input reset_n, input tick48,
    input start, input [22:8] from,                          // start: one clock. The sound: 32,768 samples from a multiple of 256, unsigned, then from the beginning again
    output playing, output reg [7:0] late=0,                 // late: times a sample was wanted and not there, up to 255, since the start
    output want, output [22:4] addr, input got, input got_lwe, input [31:0] data,
    output reg signed [15:0] sound=0
);
    localparam [15:0] RATE=16'd43691;                        // 32,000 x 65,536 / 48,000
    integer i;
    reg on=0, begin_=0; assign playing=on; reg [22:8] base=0;
    // ---- a voice: acc says when its next sample is due, at which of the block's 16, held blocks are in the buffer, rh the half played from, wh the half filled next, next the block asked for next,
    // live once its first block has come, set from the tick after that on: until then acc and at are put back to the start
    reg [19:0] st[0:7]; reg [1:0] held[0:7]; reg [7:0] rh=0, wh=0, live=0, set=0; reg [10:0] next[0:7];      // st: acc and at, together
    initial for (i=0;i<8;i=i+1) begin st[i]=0; held[i]=0; next[i]=0; end
    reg [2:0] q=0; reg ask=0; reg [1:0] w=0; reg [22:4] qa=0; reg look=0, full=0; reg [10:0] nx=0; assign want=ask, addr=qa;      // q: the voice that asks, one at a time
    (* syn_ramstyle = "block_ram", ram_style = "block" *) reg [31:0] buffer[0:63]; reg [31:0] rd=0; reg [5:0] ra=0;
    always @(posedge clk) begin if (got_lwe) buffer[{q,wh[q],w}]<=data; rd<=buffer[ra]; end
    // ---- after each tick the voices in turn, eight clocks each, one small step a clock (timing)
    reg run=0; reg [2:0] v=0, c=0; reg step=0, have=0, alive=0, r=0, end_=0; reg [15:0] sum=0; reg [3:0] a=0; reg [7:0] b=0, s=8'h80;
    reg used=0;                                              // one clock: voice v has played its block out
    wire [2:0] q_next= q==VOICES-1 ? 3'd0 : q+3'd1;
    wire due=step && have, look2=on && !begin_ && !ask && look;
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin on<=0; begin_<=0; run<=0; v<=0; c<=0; ask<=0; late<=0; w<=0; q<=0; look<=0; used<=0; s<=8'h80; live<=0; set<=0; rh<=0; wh<=0; for (i=0;i<8;i=i+1) held[i]<=0; end
        else if (start) begin begin_<=1; on<=0; run<=0; if (got) ask<=0; end
        else if (begin_) begin                               // a read under way is let in first
            if (got) ask<=0;
            if (!ask) begin begin_<=0; on<=1; look<=0; used<=0; late<=0; w<=0; q<=0; live<=0; set<=0; rh<=0; wh<=0; for (i=0;i<8;i=i+1) held[i]<=0; end      // next starts from 0 while live is off
        end else begin
            for (i=0;i<VOICES;i=i+1) held[i]<=held[i]+{1'b0,got && ask && q==i}-{1'b0,used && v==i};
            used<=run && c==3'd6 && due && end_;
            if (got_lwe) w<=w+2'd1;
            if (got && ask) begin ask<=0; wh[q]<=!wh[q]; live[q]<=1; q<=q_next; end
            else if (on && !ask) begin look<=!look; if (look) begin if (!full) ask<=1; else q<=q_next; end end
            if (tick48 && on) begin run<=1; v<=0; c<=0; end
            else if (run) begin
                c<=c+3'd1;
                if (c==3'd5) set[v]<=live[v];
                if (c==3'd5 && due) begin if (end_) rh[v]<=!r; if (v==0) s<=b; end
                if (c==3'd6 && step && !have && late!=8'hff) late<=late+8'd1;                        // the last sample stays
                if (c==3'd7) begin v<=v+3'd1; if (v==VOICES-1) run<=0; end
            end
        end
    // The values without a reset (timing: with one they would all be held by it)
    always @(posedge clk) begin
        if (start) base<=from;
        if (!ask) begin nx<=live[q] ? next[q] : 11'd0; full<=held[q][1]; end
        if (look2) qa<={base,4'd0}+{8'd0,nx};
        if (got && ask) next[q]<=nx+11'd1;
        if (run) case (c)
            3'd0: begin {sum,a}<=st[v]; have<=held[v]!=0; r<=rh[v]; alive<=set[v]; end
            3'd1: begin {step,sum}<=alive ? {1'b0,sum}+{1'b0,RATE} : {1'b0,v,13'd0}; if (!alive) a<=0; end
            3'd2: begin ra<={v,r,a[3:2]}; end_<=a==4'd15; end
            3'd3: ;                                          // the buffer gives ra's word
            3'd4: begin b<=rd[8*a[1:0] +: 8]; if (due) a<=a+4'd1; end
            3'd5: st[v]<={sum,a};
            default: ;
        endcase
    end
    always @(posedge clk) sound<=$signed({{2{!s[7]}},s[6:0],7'd0})+$signed({{4{!s[7]}},s[6:0],5'd0});   // x 160: about as loud as the other devices
endmodule
