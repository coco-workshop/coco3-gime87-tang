// SPDX-License-Identifier: GPL-3.0-or-later
// PROTOTYPE (branch beam-video), simulation only so far. The GIME87 picture path, drawn in step with the raster.
//
// Written for GIME-TANG as synchronous logic on one clock. How the real chip does it (which signals steer the path, when
// bytes are taken, the row and colour rules) is from Stephen Dennis's gime-die, https://github.com/brazilofmux/gime-die,
// Copyright (c) 2026 Stephen Dennis, MIT licence (fpga/GIME_DIE_LICENSE.txt): gime87_top.v and the modules it joins.
// What to rebuild, and the behaviour of working chips it has to match, also from Luc Dion's gime-measurements,
// https://github.com/Frozenbeefpie/gime-measurements, CC BY 4.0, DOI 10.5281/zenodo.25545154.
// Checked so far (2026-12-25, simulation): still screens only, against the gime-die model. Not yet checked: anything that
// changes within a frame, against Luc Dion's figures or our own in test/gtiming.
// gime87_font.hex: 128 letters x 8 rows x 5 dots, read from the screen of CoCo3 System-1's GIME87 (GPARITY, 2026-12-25).
//
// One path serves every mode. A few mode signals (graphics, attr, h2, h1, cres1, x5) set the bytes per row, the dot rate
// and the lines per row; the CoCo 1/2 modes only set those signals differently.
//
// Position: 114 counts of 8 ticks (14.3 MHz) a line, h = count, k = tick. h*8+k = raster x - 11 (mod 912): FS falls at
// h=17 k=0 and /HS in 128/160-dot graphics at h=0 k=3, both as measured on the GIME87.
//
// Memory: the address side runs at the raster position. The dot side runs LATE ticks behind it, on a delayed copy of every
// register and control signal, so a read has that long to arrive. `late` counts reads that did not.
module gime_beam_video (
    input clk, reset_n,
    input tick, input [9:0] x, input [8:0] y, input last_line, input fifty,   // raster position valid with tick
    input [7:0] vmode, vres, input [5:0] border, input [3:0] vscroll, input [15:0] voffset, input [7:0] hoffset,
    input [3:0] bank, input coco, input [7:3] ff22, input [2:0] sam_v, input [6:0] sam_f, input [95:0] palettes, input blink,
    output reg mem_req, output [22:0] mem_addr, input mem_ack, input [31:0] mem_data,
    output reg out_en, output reg [9:0] out_x, output reg [8:0] out_y, output reg [5:0] out_rgb, output reg out_inside,
    output reg [15:0] late
);
    // ---- position, one clock after the raster's tick
    wire [9:0] p = x>=10'd11 ? x-10'd11 : x+10'd901;
    reg t=0; reg [6:0] h=0; reg [2:0] k=0; reg [8:0] ry=0; reg rlast=0;
    always @(posedge clk) begin t<=tick; if (tick) begin h<=p[9:3]; k<=p[2:0]; ry<=y; rlast<=last_line; end end

    // ---- mode signals
    wire ag=ff22[7]; wire [2:0] gm=ff22[6:4]; wire css=ff22[3];
    wire graphics = coco ? ag : vmode[7];
    wire attr  = coco ? ag && (sam_v[0] ? gm==0 : gm!=7) : vres[0];
    wire h1    = coco ? !ag || !sam_v[0] : vres[3];
    wire h2    = vres[4];                                  // acts in CoCo 1/2 modes too
    wire cres1 = !coco && vres[1];
    wire x5    = !coco && vres[2];
    wire [2:0] code = !coco ? vmode[2:0] : !ag ? 3'd6 : {1'b0, sam_v<=2, sam_v==3 || sam_v==4};
    // 0..3: 16, 32, 64, 128 bytes per row (times 5/4 with x5)
    wire [1:0] width = graphics ? {h2,h1} : {h2|attr, h2 ? attr : !attr};

    // ---- along the line
    wire vis_on = h==17 && k==0, vis_off = h==110 && k==0;
    reg vis=0, start1=0, start2=0, pic=0, hblank=1, sync=0;
    wire k4 = k==4;
    // ---- down the frame. Line 0 comes twice; the last line is where field sync starts
    reg [8:0] line=0; reg vborder=1, vborder_d=1, vsync=0, vblank=1, step=0;
    wire [2:0] lsel={fifty,vres[6:5]};
    wire first = lsel==0 ? line==41 : lsel==1 ? line==39 : lsel==3 ? line==24 : lsel==4 ? line==68 : lsel==5 ? line==64 :
                 lsel==7 ? line==51 : 1'b0;
    wire last  = lsel==0 ? line==233 : lsel==1 ? line==238 : lsel==3 ? line==249 : lsel==4 ? line==260 : lsel==5 ? line==265 :
                 lsel==7 ? line==276 : 1'b0;
    // ---- rows
    reg [3:0] row=0; reg half=0; reg [18:3] a=0; reg [6:0] xc=0;
    reg row_end;
    always @* case (code)
        3'd0: row_end=1;              3'd1: row_end=row[0];        3'd2: row_end=row[1];         3'd3: row_end=row[3];
        3'd4: row_end=row[3]&row[0];  3'd5: row_end=row[3]&row[1]; 3'd6: row_end=row[3]&row[1]&row[0]; default: row_end=0;
    endcase
    wire step_now = vborder_d ? vsync : row_end;
    wire [5:0] inc = width==0 ? 6'd2 : width==1 ? (x5?6'd5:6'd4) : width==2 ? (x5?6'd10:6'd8) : (x5?6'd20:6'd16);
    // 32-byte rows whose address ends in +24 with A6, A7 set carry into A8 as well (measured, and in the die)
    wire carry_fault = width==1 && !x5 && a[7:3]==5'b11011;
    wire [18:3] a_next = hoffset[7] ? a+16'd32 : a+{10'd0,inc}+(carry_fault?16'd32:16'd0);
    wire [18:3] a_start = {voffset[15:13], coco ? sam_f : voffset[12:6], voffset[5:0]};
    wire xstep = !vis || (width==3) || (width==2 && !h[0]) || (width==1 && h[1:0]==0) || (width==0 && h[2:0]==4);
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin
            vis<=0; start1<=0; start2<=0; pic<=0; hblank<=1; sync<=0; line<=0; vborder<=1; vborder_d<=1; vsync<=0; vblank<=1;
            step<=0; row<=0; half<=0; a<=0; xc<=0;
        end else begin
            if (t) begin
                if (k4) begin
                    start1 <= !pic && h==(x5?7'd19:7'd27); start2 <= start1;
                    if (h==(x5?7'd101:7'd93)) pic<=0; else if (start2) pic<=1;
                    if (h==16) hblank<=0; if (h==109) hblank<=1;
                    if (h==113) sync<=1; if (h==8) sync<=0;
                end
                if (k==0) begin
                    vborder_d<=vborder;
                    if (xstep) xc <= start1 ? hoffset[6:0] : xc+7'd1;
                end
                if (vis_on) begin
                    vis<=1; step<=step_now;
                    if (step_now) a <= vborder_d ? a_start : a_next;
                end
                if (vis_off) begin
                    vis<=0; line <= rlast ? (fifty?9'd312:9'd261) : ry<=1 ? 9'd0 : ry-9'd1;
                end
                if (h==113 && k==7) step<=0;
                if (h==8 && k==7) row<=row+4'd1;
            end
            if (vis) begin                                 // latches, open while the line is visible
                if (last) vborder<=1; else if (first) vborder<=0;
                if (line==(fifty?9'd312:9'd261)) vsync<=1; else if (line[1] && !line[8]) vsync<=0;
                if (line==(fifty?9'd311:9'd260)) vblank<=1; else if (!line[8] && line[0] && line[2]) vblank<=0;
            end
            if (vborder_d || (coco && step)) row<=vscroll; else if (step) row<=0;
            half <= code==6 && row!=15 && (half || (row[0] && row[2]));
        end
    wire underline = code==3 ? row==7 : (code==4||code==5) ? row==8 : code>=6 ? row==9 : 1'b0;

    // ---- memory: one word of four bytes serves two pairs. Up to four words outstanding
    wire [18:1] va = {a,2'b0} + {11'd0,xc};
    reg t1=0; always @(posedge clk) t1<=t;                  // address settled
    wire need = t1 && k==0 && !vborder_d && h>=(x5?20:28) && h<(x5?101:93);
    reg [18:2] have=0; reg have_v=0; reg [1:0] wr_s=0, rq_s=0, dn_s=0;   // newest word asked for, being read, arrived
    reg [18:2] qa[0:3]; reg [31:0] wd[0:3]; reg [3:0] got=0; reg [2:0] pend=0;
    reg [2:0] ref_[0:7];                                    // for each count: which word, which half
    wire same = have_v && have==va[18:2];
    assign mem_addr={bank,qa[rq_s],2'b00};
    wire push=need && !same, pop=mem_req && mem_ack;
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin have_v<=0; wr_s<=0; rq_s<=0; got<=0; pend<=0; mem_req<=0; end
        else begin
            if (t && h==10) have_v<=0;
            if (need) begin
                ref_[h[2:0]] <= {same?wr_s:wr_s+2'd1, va[1]};
                if (!same) begin wr_s<=wr_s+2'd1; qa[wr_s+2'd1]<=va[18:2]; got[wr_s+2'd1]<=0; have<=va[18:2]; have_v<=1; end
            end
            pend<=pend+{2'd0,push}-{2'd0,pop};
            if (pop) begin wd[rq_s]<=mem_data; got[rq_s]<=1; mem_req<=0; end
            else if (!mem_req && !mem_ack && pend!=0) begin mem_req<=1; rq_s<=rq_s+2'd1; end
        end

    // ---- everything the dot side needs, LATE ticks behind
    localparam W=57;
    reg [W-1:0] dl[0:31]; reg [4:0] dp=0; reg [W-1:0] d=0; reg dt0=0, dt=0;
    wire [W-1:0] din={ry,rlast,h[2:0],k,sync,pic,hblank|vblank,vborder,row,half,underline,blink,
                      coco,graphics,attr,h2,h1,cres1,ag,gm,css,border,need_c,10'd0};
    reg need_c=0; always @(posedge clk) if (t && k==1) need_c<=!vborder_d && h>=(x5?20:28) && h<(x5?101:93);
    reg t2=0; always @(posedge clk) t2<=t1;
    always @(posedge clk) begin dt0<=t2; dt<=dt0; if (t2) begin dl[dp]<=din; d<=dl[dp]; dp<=dp+5'd1; end end
    wire [8:0] D_y; wire D_l; wire [2:0] D_h, D_k; wire D_sync,D_pic,D_blank,D_vb; wire [3:0] D_row;
    wire D_half,D_ul,D_blink,D_coco,D_gfx,D_attr,D_h2,D_h1,D_c1,D_ag; wire [2:0] D_gm; wire D_css; wire [5:0] D_bd; wire D_need; wire [9:0] nc;
    assign {D_y,D_l,D_h,D_k,D_sync,D_pic,D_blank,D_vb,D_row,D_half,D_ul,D_blink,D_coco,D_gfx,D_attr,D_h2,D_h1,D_c1,D_ag,D_gm,D_css,D_bd,D_need,nc}=d;
    // palette, the same number of ticks behind (prototype: whole table; hardware would delay the writes)
    reg [95:0] pd[0:31]; reg [95:0] pal=0; always @(posedge clk) if (t2) begin pd[dp]<=palettes; pal<=pd[dp]; end

    // ---- bytes: latches x and w, taken at the start of a count from the pair read in the count before
    reg [7:0] bx=0, bw=0; wire txt=!D_gfx;
    wire [2:0] hp=D_h-3'd1; wire [2:0] rf=ref_[hp]; wire [31:0] rw=wd[rf[2:1]];
    wire [7:0] b0=rf[0]?rw[23:16]:rw[7:0], b1=rf[0]?rw[31:24]:rw[15:8];
    wire x1 = D_gfx && ((!D_h2 && !D_h1 && hp==4) || (!D_h2 && D_h1 && hp[1:0]==0) || (D_h2 && !D_h1 && !hp[0]));
    wire x2 = D_gfx ? ((!D_h2 && !D_h1 && D_h==1) || (!D_h2 && D_h1 && D_h[1:0]==3) || (D_h2 && !D_h1 && !D_h[0]) || (D_h2 && D_h1))
                    : (D_attr && (D_h2 || D_h[0]));
    wire w1 = D_gfx ? D_h2 && D_h1 : (D_h2 ? D_attr || !hp[0] : D_attr ? !hp[0] : hp[1:0]==0);
    wire w2 = txt && !D_attr && (D_h2 ? !D_h[0] : D_h[1:0]==3);
    // ---- dot rate and loading
    wire r14 = D_gfx ? D_h2 && !D_c1 && (D_h1 ? D_attr : !D_attr) : D_h2;
    wire r7  = D_gfx ? (!D_h2 && D_h1 && !D_c1 && !D_attr) || (D_h2 && !D_h1 && !D_c1 && D_attr) || (D_h2 && D_h1 && D_c1) : !D_h2;
    wire r3  = D_gfx && ((!D_h2 && D_h1 && !D_c1 && D_attr) || (!D_h2 && !D_h1 && !D_c1 && !D_attr) || (D_h2 && !D_h1 && D_c1));
    wire dot = r14 || (r7 && D_k[0]) || (r3 && D_k[1:0]==3) || D_k==3;
    wire ld3 = D_gfx ? (D_h2 || (D_h1 ? D_h[0] : D_h[1:0]==1)) : (D_h2 || D_h[0]);
    wire load = (D_k==3 && ld3) || (D_k==7 && D_gfx && D_h2 && D_h1);
    wire [7:0] gb = (D_gfx && D_h2 && D_h1 && !D_k[2]) ? bw : bx;
    // ---- letters
    reg [7:0] at=0, rb=0; reg [6:0] sr=0; reg side=0;
    wire old=D_coco && !D_ag;
    wire f6 = (bw[6] && (!D_coco || D_ag)) || (old && !bw[5]);
    wire f5 = bw[5] || (old && !bw[6] && D_gm[0]);
    reg [4:0] font[0:1023]; reg [4:0] glyph=0; initial $readmemh("gime87_font.hex",font);
    always @(posedge clk) glyph<=font[{f6,f5,bw[4:0],D_row[2:0]}];
    wire inv = old && (rb[6] ? !D_gm[1] : D_gm[1] ? (!D_gm[0] || rb[5]) : (D_gm[0] && !rb[5]));
    wire show = !D_attr || !at[7] || D_blink;
    wire pix = ((sr[6] && show) || (D_ul && at[6] && D_attr && show)) ^ inv;
    // ---- graphics
    reg [7:0] q=0; reg [7:0] qn; wire [1:0] cr={D_c1,D_attr};
    always @* case (cr)
        2'd0: qn = load ? {gb[0],gb[1],gb[2],gb[3],gb[4],gb[5],gb[6],gb[7]} : q>>1;
        2'd1: qn = load ? {gb[1:0],gb[3:2],gb[5:4],gb[7:6]} : q>>2;
        2'd2: qn = load ? {gb[3:0],gb[7:4]} : q>>4;
        default: qn = 8'd0;
    endcase
    // ---- colour number: each group adds its own bits
    wire semi = rb[7] && old, left = !(txt && !D_h2 && side);
    wire lit = !D_ag && (D_half ? (left?rb[1]:rb[0]) : (left?rb[3]:rb[2]));
    wire letter = txt && D_coco && !semi, en = D_attr && ((txt && !D_coco) || semi);
    wire four = D_coco && D_gfx && !D_gm[0], two = D_coco && D_gfx && D_gm[0];
    wire g1 = D_gfx && !D_coco && D_c1, g0 = D_gfx && !D_coco && D_attr;
    wire [3:0] col;
    assign col[0] = (D_gfx && q[0]) || (txt && D_attr && (pix?at[3]:at[0])) || (semi && txt && lit && rb[4]) || (txt && !D_attr && !semi && pix);
    assign col[1] = ((g0||g1) && q[1]) || (en && (pix?at[4]:at[1])) || (semi && lit && rb[5]) || (four && q[1]) || (two && D_css) || (letter && D_css);
    assign col[2] = letter || (semi && lit && rb[6]) || (four && D_css) || (en && (pix?at[5]:at[2])) || (g1 && q[2]);
    assign col[3] = (g1 && q[3]) || (en && pix) || (semi && !lit) || two || letter;
    // ---- to the output. Sync goes through the same two dot stages, so the picture stays put against it in every mode
    reg [3:0] cn=0; reg [5:0] pr=0; reg [1:0] hb=3, hs=0; reg hs_d=0;
    wire oh = !D_gm[2] || D_gm[1];
    wire gh = D_ag || (!oh && !D_css), gl = D_ag || !oh, re = D_css && (D_ag || !oh), bl = D_ag && D_css;
    wire outside = hb[1] || D_vb;
    always @(posedge clk) begin
        out_en<=0;
        if (dt0) begin                                     // byte latches first, used by the dot edges from k=3 on
            if (D_k==0) begin
                if (x2) bx<=b1; else if (x1) bx<=b0;
                if (w2) bw<=b1; else if (w1) bw<=b0;
            end
        end
        if (dt) begin
            if (dot) begin
                q<=qn; sr <= D_row[3] ? 7'd0 : load ? {1'b0,glyph,1'b0} : {sr[5:0],1'b0};
                if (load) begin at<=bx; rb<=bw; end
                cn<=col; pr<=pal[cn*6+:6]; hb<={hb[0],!D_pic}; hs<={hs[0],D_sync};
            end
            if (D_k[1:0]==3) side<=!D_h[0];
            hs_d<=hs[1]; out_x <= (hs[1] && !hs_d) ? 10'd0 : out_x+10'd1; out_y<=D_y;
            out_en<=1; out_inside<=!outside;
            out_rgb <= D_blank ? 6'd0 : !outside ? pr : D_coco ? {re,gh,bl,re,gl,bl} : D_bd;
        end
    end
    // ---- the check: the pair of the count before must be here at the start of each count
    reg need_p=0;
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin late<=0; need_p<=0; end
        else if (dt0 && D_k==0) begin if (need_p && !got[rf[2:1]]) late<=late+16'd1; end
        else if (dt0 && D_k==2) need_p<=D_need;
endmodule
