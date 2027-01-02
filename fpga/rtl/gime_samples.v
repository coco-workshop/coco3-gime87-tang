// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// The sample player (docs/proposals/sample-player.md, docs/REGISTERS.md): eight voices that play 8-bit samples from RAM by themselves, each with its own pitch and volumes, over HDMI.
//
// Two parts. gime_mem_share lets a second reader use the picture's entrance to the memory (coco3_memory.v), only while the picture says that it can wait (gime_beam_video.v, mem_free) and no
// refresh is due; the arbiter between CPU and picture does not know of it. gime_samples is the player.
module gime_mem_share (
    input clk, input reset_n,
    input pic_req, input [22:0] pic_addr, input pic_long, input pic_free, output pic_ack, output pic_lwe,      // the picture. Nobody else asks: as if this module were not there
    input want, input [22:4] addr, output got, output got_lwe,                                                 // the other: want stands until got, then falls or stands for the next one
    input refresh_due,
    output busy,
    output req, output [22:0] req_addr, output req_long, input ack, input lwe                                  // to the memory
);
    // own: the entrance is the other's, from the clock its request goes out until the clock after its answer. The request is low for at least one clock before and after, as between two of the picture's.
    // own_p: own once more, for what goes back to the picture, which lies elsewhere in the chip (timing).
    reg own=0, go=0; (* syn_preserve = 1 *) reg own_p=0; reg [22:4] a=0;
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin own<=0; own_p<=0; go<=0; end
        else if (!own) begin if (want && pic_free && !pic_req && !ack && !refresh_due) begin own<=1; own_p<=1; go<=1; end end
        else if (ack) go<=0;
        else if (!go) begin own<=0; own_p<=0; end
    always @(posedge clk) if (!own) a<=addr;
    assign busy = own, req = own ? go : pic_req, req_addr = own ? {a,4'd0} : pic_addr, req_long = own || pic_long;
    assign pic_ack = ack && !own_p, pic_lwe = lwe && !own_p, got = ack && own && go, got_lwe = lwe && own;
endmodule

// Every 48 kHz tick one small program goes through the voices, 33 clocks each: it is never in a hurry, and only one voice is worked on at a time. What a voice is doing stands in the memory `state`;
// what other parts change at any time (blocks that arrived, wishes of the program) in flip-flops. Samples come in blocks of 16, each one read of four words, into `buffer`, four blocks a voice. What is to
// be read waits in a queue of 16, blocks and table entries alike, and goes out one by one as the picture leaves room.
// A voice begins when its second block is there (or all of a short sound), so that the blocks behind it never come too late when many voices start at once.
module gime_samples (
    input clk, input reset_n, input tick48,
    input [22:8] table_at,                                   // the table: 16 bytes a voice
    input start, update, clear, input [7:0] which,           // one clock: for the voices whose bit is set
    output [7:0] waiting, playing, output reg [7:0] ended=0, // waiting: start or update whose entry has not been read yet; ended: reached its end since cleared
    output reg [7:0] late=0,                                 // times a sample was not there yet when it was wanted, up to 255, since the device came on
    output want, output [22:4] addr, input got, input got_lwe, input [31:0] data,
    output reg signed [17:0] left=0, right=0                 // a voice at full volume: +-8160
);
    localparam [15:0] FASTEST=16'd43691;                     // 32,000 a second x 65,536 / 48,000
    localparam [7:0] RAMP=8'd4;                              // volumes move so much a tick at most: from full to nothing in 1.3 ms, so that nothing clicks
    integer i;
    // ---- flip-flops of each voice. asked: blocks asked for and not played out yet; have: those of them that are in the buffer
    reg [7:0] s_req=0, u_req=0, queued=0, s_got=0, u_got=0, on=0, stop=0; reg [2:0] asked[0:7], have[0:7];
    initial for (i=0;i<8;i=i+1) begin asked[i]=0; have[i]=0; end
    assign waiting=s_req|u_req, playing=on;
    // ---- what is to be read: {table entry?, voice, block of the buffer, address}
    reg [24:0] queue[0:15]; reg [3:0] qw=0, qr=0; reg push=0; reg [24:0] push_d=0; reg [24:0] head=0; reg head_v=0;
    wire [3:0] q_used=qw-qr; wire room=q_used<4'd13;
    always @(posedge clk) begin if (push) queue[qw]<=push_d; if (!head_v) head<=queue[qr]; end
    assign want=head_v, addr=head[18:0]; wire h_table=head[24]; wire [2:0] h_v=head[23:21]; wire [1:0] h_b=head[20:19];
    reg [1:0] w=0;
    (* syn_ramstyle = "block_ram", ram_style = "block" *) reg [31:0] buffer[0:255]; reg [31:0] bd=0; reg [7:0] ba=0;       // {0, voice, block, word} samples, {1, voice, 0, word} the entry read last
    always @(posedge clk) begin if (got_lwe) buffer[{h_table,h_v,h_b,w}]<=data; bd<=buffer[ba]; end
    // ---- state: 16 words a voice, 9 in use. 0: fraction, volumes now (left, right). 1: rate, volumes wanted. 2: where it is: see `place`. 3: samples left in this stretch. 4: address asked for next.
    // 5: blocks left to ask for. 6: loops, kept, address of the loop. 7: its length. 8: its blocks
    (* syn_ramstyle = "block_ram", ram_style = "block" *) reg [31:0] state[0:127]; reg [31:0] sd=0, sw_d=0; reg [6:0] sa=0, sw_a=0; reg sw=0;
    initial for (i=0;i<128;i=i+1) state[i]=0;
    always @(posedge clk) begin if (sw) state[sw_a]<=sw_d; sd<=state[sa]; end
    // ---- the program
    localparam [1:0] REST=2'd0, LOOK=2'd1, LOAD=2'd2, PLAY=2'd3;
    reg [1:0] st=REST; reg [2:0] v=0; reg c=0; reg upd=0;
    reg [23:0] ld=0; reg [30:0] pl=0;                        // the steps of LOAD and PLAY, a flip-flop each (timing)
    reg [15:0] frac=0, rate=0; reg [7:0] nl=0, nr=0, tl=0, tr=0;
    // place: in_loop: plays the loop; f_loop: asks for it; lb: the buffer's block with the loop's first sample; live: has begun; nb: block asked for next; at: sample played next, in the buffer; cur: sample now
    reg in_loop=0, f_loop=0; reg [1:0] lb=0, nb=0; reg live=0, uns=0; reg [5:0] at=0; reg signed [7:0] cur=0; wire [21:0] place={in_loop,f_loop,lb,live,uns,nb,at,cur};
    reg [23:0] todo=0, todo1=0, ll=0; reg [22:4] fa=0, fa1=0; reg [20:0] fl=0, fl1=0, lbn=0; reg loops=0, kept=0; reg [22:0] la=0;
    reg step=0, some=0, avail=0, take=0, done=0, crossed=0, ends=0, more=0, dry=0, was_kept=0; reg [1:0] idx=0, pb=0;
    reg [2:0] v_asked=0, v_have=0; reg v_stop=0; reg [7:0] b=0; reg used=0;
    reg e_on=0, e_loop=0, less=0; reg [22:0] from=0; reg [9:0] page=0; reg [15:0] off=0; reg [23:0] len=0, lo=0; reg [4:0] up=0, l_up=0; reg [24:0] na=0; wire [24:0] lb_sum={1'b0,ll}+{20'd0,l_up};
    reg signed [7:0] ma=0; reg [7:0] mb=0; reg signed [16:0] prod=0; reg signed [19:0] sl=0, sr=0;
    reg rl=0, rr=0, bl=0, br=0, fin=0; reg [7:0] dl=0, dr=0;     // the volumes' way: up?, more than one step away?, how far
    wire last=v==3'd7;
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin
            st<=REST; v<=0; c<=0; s_req<=0; u_req<=0; queued<=0; s_got<=0; u_got<=0; on<=0; stop<=0; ended<=0; late<=0; qw<=0; qr<=0; head_v<=0; push<=0; w<=0; sw<=0; used<=0; fin<=0; ld<=0; pl<=0; left<=0; right<=0;
            for (i=0;i<8;i=i+1) begin asked[i]<=0; have[i]<=0; end
        end else begin
            push<=0; sw<=0; used<=0; fin<=0; ld<={ld[22:0],1'b0}; pl<={pl[29:0],1'b0};
            if (fin) begin left<=sl[19:2]; right<=sr[19:2]; end
            if (push) qw<=qw+4'd1;
            if (!head_v && qr!=qw) begin head_v<=1; qr<=qr+4'd1; end
            if (got_lwe) w<=w+2'd1;
            if (got && head_v) head_v<=0;
            if (got && head_v && h_table) begin queued[h_v]<=0; s_req[h_v]<=0; u_req[h_v]<=0; if (s_req[h_v]) s_got[h_v]<=1; else u_got[h_v]<=1; end
            for (i=0;i<8;i=i+1) begin
                have[i]<=have[i]+{2'd0,got && head_v && !h_table && h_v==i}-{2'd0,used && v==i};
                if (used && v==i) asked[i]<=asked[i]-3'd1;
            end
            case (st)
                REST: if (tick48) begin st<=LOOK; v<=0; c<=0; sl<=0; sr<=0; end
                LOOK: begin                                  // what does this voice need?
                    c<=1; v_asked<=asked[v]; v_have<=have[v]; v_stop<=stop[v] || s_got[v];
                    if (c) begin
                        c<=0; upd<=u_got[v];
                        if ((s_req[v] || u_req[v]) && !queued[v] && !s_got[v] && !u_got[v] && room) begin push<=1; push_d<={1'b1,v,2'd0,table_at,1'b0,v}; queued[v]<=1; end
                        if (u_got[v] || (s_got[v] && !on[v] && v_asked==v_have)) begin st<=LOAD; ld<=24'd1; end            // a start waits until the sound before it has faded and its last block has come
                        else if (on[v]) begin st<=PLAY; pl<=31'd1; end
                        else begin v<=v+3'd1; if (last) begin st<=REST; fin<=1; end end
                    end
                end
                LOAD: begin                                  // the entry that was read
                    if (ld[14]) sw<=e_on && (!upd || on[v]);
                    if (ld[15] || ld[16] || ld[17] || ld[18] || ld[19] || ld[20] || ld[21] || ld[22]) sw<=e_on && !upd;
                    if (ld[23]) begin
                        if (upd) begin u_got[v]<=0; if (!e_on && on[v]) stop[v]<=1; end
                        else begin s_got[v]<=0; on[v]<=e_on; stop[v]<=0; asked[v]<=0; have[v]<=0; end
                        c<=0; st<=LOOK;                      // look again: it may play from this very tick on. After an update a start may be waiting too
                    end
                end
                default: begin
                    if (pl[15]) begin
                        used<=take && !was_kept && (crossed || done);
                        if (ends && !loops) begin ended[v]<=1; stop[v]<=1; end
                        if (step && live && some && !avail && !v_stop && late!=8'hff) late<=late+8'd1;
                    end
                    if (pl[18]) if (more) begin push<=1; push_d<={1'b0,v,nb,fa}; end
                    if (pl[19]) if (more) asked[v]<=asked[v]+3'd1;
                    if (pl[22]) sl<=sl+{{3{prod[16]}},prod};
                    if (pl[23]) sr<=sr+{{3{prod[16]}},prod};
                    if (pl[24] || pl[25] || pl[26] || pl[27] || pl[28]) sw<=1;
                    if (pl[29]) if (v_stop && nl==0 && nr==0) begin on[v]<=0; stop[v]<=0; end
                    if (pl[30]) begin c<=0; st<=LOOK; v<=v+3'd1; if (last) begin st<=REST; fin<=1; end end
                end
            endcase
            // the program's wishes come last: one that comes with another event is not lost
            if (start) begin s_req<=s_req|which; end
            if (update) begin u_req<=u_req|which; end
            if (clear) ended<=ended&~which;
        end
    // ---- the values, without a reset. One short sum a clock
    always @(posedge clk) begin
            if (ld[1]) ba<={1'b1,v,4'd0}; if (ld[2]) ba<={1'b1,v,4'd1};
            if (ld[3]) begin ba<={1'b1,v,4'd2}; e_on<=bd[7]; e_loop<=bd[6]; uns<=bd[5]; rate<={bd[23:16],bd[31:24]}; end
            if (ld[4]) begin ba<={1'b1,v,4'd3}; tl<=bd[7:0]; tr<=bd[15:8]; page<={bd[17:16],bd[31:24]}; if (rate>FASTEST) rate<=FASTEST; end
            if (ld[5]) begin off<={bd[7:0],bd[15:8]}; len[23:8]<={bd[23:16],bd[31:24]}; end
            if (ld[6]) begin len[7:0]<=bd[7:0]; lo<={bd[15:8],bd[23:16],bd[31:24]}; from<={page,13'd0}+{7'd0,off}; end
            if (ld[7]) begin {less,ll}<={1'b0,len}-{1'b0,lo}; if (!upd && len==0) e_on<=0; la<=from+lo[22:0]; up<={1'b0,from[3:0]}+5'd15; end
            if (ld[8]) begin if (less || ll==0) e_loop<=0; l_up<={1'b0,la[3:0]}+5'd15; na<={1'b0,len}+{20'd0,up}; end       // no loop that begins at the end or after it. The blocks a stretch touches, counted from its first one's beginning
            if (ld[9]) lbn<=lb_sum[24:4];
            if (ld[12]) kept<=lbn<=21'd4;                         // the whole loop fits in the buffer: it stays there
            if (ld[14]) begin sw_a<={v,4'd1}; sw_d<={rate,tl,tr}; end
            if (ld[15]) begin sw_a<={v,4'd0}; sw_d<={16'hffff,tl,tr}; end                                                 // its first sample comes at the first tick
            if (ld[16]) begin sw_a<={v,4'd2}; sw_d<={10'd0,2'b00,2'd0,1'b0,uns,2'd0,2'd0,from[3:0],8'd0}; end
            if (ld[17]) begin sw_a<={v,4'd3}; sw_d<={8'd0,len}; end
            if (ld[18]) begin sw_a<={v,4'd4}; sw_d<={13'd0,from[22:4]}; end
            if (ld[19]) begin sw_a<={v,4'd5}; sw_d<={11'd0,na[24:4]}; end
            if (ld[20]) begin sw_a<={v,4'd6}; sw_d<={7'd0,e_loop,kept,la}; end
            if (ld[21]) begin sw_a<={v,4'd7}; sw_d<={8'd0,ll}; end
            if (ld[22]) begin sw_a<={v,4'd8}; sw_d<={11'd0,lbn}; end
            if (pl[1]) sa<={v,4'd0}; if (pl[2]) sa<={v,4'd1};
            if (pl[3]) begin sa<={v,4'd2}; {frac,nl,nr}<=sd; end
            if (pl[4]) begin sa<={v,4'd5}; {rate,tl,tr}<=sd; end
            if (pl[5]) begin sa<={v,4'd3}; {in_loop,f_loop,lb,live,uns,nb,at,cur}<=sd[21:0]; if (v_stop) begin tl<=0; tr<=0; end end
            if (pl[6]) begin rl<=nl<tl; rr<=nr<tr; sa<={v,4'd4}; fl<=sd[20:0]; ba<={1'b0,v,at[5:2]}; end
            if (pl[7]) begin dl<=rl ? tl-nl : nl-tl; dr<=rr ? tr-nr : nr-tr; sa<={v,4'd6}; todo<=sd[23:0]; live<=live || v_have>3'd1 || (v_have!=0 && fl==0); idx<=at[5:4]-lb; end
            if (pl[8]) begin bl<=dl>RAMP; br<=dr>RAMP; sa<={v,4'd7}; fa<=sd[18:0]; {step,frac}<={1'b0,frac}+(live ? {1'b0,rate} : 17'd0); b<=bd[8*at[1:0] +: 8]; todo1<=todo-24'd1; end
            if (pl[9]) begin sa<={v,4'd8}; {loops,kept,la}<=sd[24:0]; some<=todo!=0; nl<=!bl ? tl : rl ? nl+RAMP : nl-RAMP; nr<=!br ? tr : rr ? nr+RAMP : nr-RAMP; end
            if (pl[10]) begin ll<=sd[23:0]; was_kept<=kept && in_loop; avail<=v_have>(kept && in_loop ? {1'b0,idx} : 3'd0); end      // in a loop that is kept no block is given back: then the block at hand must have come
            if (pl[11]) begin lbn<=sd[20:0]; take<=step && avail && some; end
            if (pl[12]) if (take) begin cur<=b^{uns,7'd0}; pb<=at[5:4]; at<=at+6'd1; todo<=todo1; end
            if (pl[13]) begin done<=todo==0; crossed<=at[3:0]==0; end
            if (pl[14]) ends<=take && done;
            if (pl[15]) if (ends && loops) begin todo<=ll; at<={was_kept ? lb : pb+2'd1,la[3:0]}; in_loop<=1; end         // round again, or from the first stretch into the loop
            if (pl[16]) begin more<=!v_stop && fl!=0 && v_asked<3'd4 && room; fl1<=fl-21'd1; fa1<=fa+19'd1; end
            if (pl[19]) if (more) begin nb<=nb+2'd1; fa<=fa1; fl<=fl1; end
            if (pl[20]) begin dry<=fl==0; ma<=cur; mb<=nl; end
            if (pl[21]) begin prod<=ma*$signed({1'b0,mb}); mb<=nr; if (dry && loops && !(f_loop && kept)) begin fl<=lbn; fa<=la[22:4]; f_loop<=1; if (!f_loop) lb<=nb; end end      // all asked for: the loop next, over and over, or once if it is kept
            if (pl[22]) prod<=ma*$signed({1'b0,mb});
            if (pl[24]) begin sw_a<={v,4'd0}; sw_d<={frac,nl,nr}; end
            if (pl[25]) begin sw_a<={v,4'd2}; sw_d<={10'd0,place}; end
            if (pl[26]) begin sw_a<={v,4'd3}; sw_d<={8'd0,todo}; end
            if (pl[27]) begin sw_a<={v,4'd4}; sw_d<={13'd0,fa}; end
            if (pl[28]) begin sw_a<={v,4'd5}; sw_d<={11'd0,fl}; end
    end
endmodule
