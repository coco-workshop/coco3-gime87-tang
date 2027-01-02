// SPDX-License-Identifier: GPL-3.0-or-later
// The GIME87 picture path, drawn in step with the raster. The standard one since 2026-12-26; with OLD_RENDERER defined the line-cache
// renderer it replaces (gime_scanline_buffer.v) is built instead. Run on the bare Tang (test T5), not yet in a CoCo.
//
// Written for GIME-TANG as synchronous logic on one clock. How the real chip does it (which signals steer the path, when
// bytes are taken, the row and colour rules) is from Stephen Dennis's gime-die, https://github.com/brazilofmux/gime-die,
// Copyright (c) 2026 Stephen Dennis, MIT licence (fpga/GIME_DIE_LICENSE.txt): gime87_top.v and the modules it joins.
// What to rebuild, and the behaviour of working chips it has to match, also from Luc Dion's gime-measurements,
// https://github.com/Frozenbeefpie/gime-measurements, CC BY 4.0, DOI 10.5281/zenodo.25545154.
// Checked in simulation, still screens and changes within a frame, up to HDMI: sim/beam/README.md. Not on hardware.
// gime87_font.vh: 128 letters x 8 rows x 5 dots, read from the screen of CoCo3 System-1's GIME87 (GPARITY, 2026-12-25).
//
// One path serves every mode. A few mode signals (graphics, attr, h2, h1, cres1, x5) set the bytes per row, the dot rate
// and the lines per row; the CoCo 1/2 modes only set those signals differently.
//
// Position: 114 counts of 8 ticks (14.3 MHz) a line, h = count, k = tick. h*8+k = raster x - 11 (mod 912), then EARLY ticks later (below): FS falls at
// h=17 k=0 and /HS in 128/160-dot graphics at h=0 k=3, both as measured on the GIME87.
//
// Memory: the address side runs at the raster position. The dot side runs LATE ticks behind it, on a delayed copy of every
// register and control signal, so a read has that long to arrive. `late` counts reads that did not.
module gime_beam_video (
    input clk, reset_n,
    input tick, input [9:0] x, input [8:0] y, input last_line, input fifty,   // raster position valid with tick
    input e, q_in, e_fall, io_page, rw_n, input [7:0] io_addr, io_data,          // CPU cycles: io_page = $FFxx; address and data valid at e_fall
    input [3:0] bank, input blink,
    output reg row640=0,                                 // 640 bytes a line, one row or two of 320: at 0.89 MHz the memory then gives them a second slot
    input rdue,                                          // a memory refresh is due: the wide rows' reads wait for it
    input fnt,                                           // CoCo 3 text in the enhanced font ($FF8A bit 2; section 8 of that page). 0 = the GIME87's
    input t16,                                           // CoCo 3 text with attributes: 16 colours for letter and background, no blink, no underline (function $10 bit 0; docs/REGISTERS.md)
    input [1:0] fonts,                                   // with fnt: whose letters: 0 the enhanced font, 1 and 2 the loaded ones, 3 both, chosen by bit 6 of the attribute in place of the underline (function $10 bits 3-2)
    input [1:0] fl_we, input [8:0] fl_wa, input [31:0] fl_wd, output reg fl_open=0,   // the loaded fonts are written from gime_fonts.v, while fl_open
    input sg6,                                           // semigraphics 6 on the CoCo 1/2 text screen ($FF8A bit 3; section 5 of that page). 0 = a GIME87
    input enh,                                           // enhanced modes unlocked ($FF8A bit 0; docs/ENHANCED-MODES.md). 0 = a GIME87
    output reg mem_req, output [22:0] mem_addr, input mem_ack, input [31:0] mem_data,
    output reg mem_free=0,                                // a read by somebody else, started now, makes none of the picture's late (gime_samples.v)
    output mem_long, input mem_lwe, input [31:0] mem_lword,  // a read of four words (16 bytes, from a multiple of 16): each on mem_lword with mem_lwe, the last before mem_ack
    output reg out_en, output reg [9:0] out_x, output reg [8:0] out_y, output reg [11:0] out_rgb, out_rgb2, output reg out_inside,
    output reg out_mono, out_pmode4, out_css,             // the 2-colour dot itself, for artifact colours
    output reg out_two,                                   // 450 or 480 lines: the second HDMI row is a row of its own (out_rgb2), not the first one again
    output reg out_bpi, out_moch,                         // $FF98 bits 5 and 4: colour burst turned round, no colour (artifact colours only)
    output reg [15:0] late
);
    // ---- register writes. The chip's latches are open while E is high, so a write acts when E RISES, and a palette access
    // shows the entry addressed while E or Q is high. Here the cycle is known only when E falls, so the whole module runs
    // EARLY ticks behind the raster and each cycle is replayed at its own time: tq = Q rise, te = E rise, tf = E fall.
    localparam [9:0] EARLY=10'd16; localparam [6:0] CAL=7'd0;
    reg [6:0] tc=0, tq=0, te=0; reg ed=0, qd=0, ef_d=0;
    reg [36:0] ev[0:3]; reg rwq[0:3]; reg [1:0] evw=0, evr=0;
    wire snoop = io_page && (io_addr[7:4]==4'hB || (!rw_n && (io_addr[7:4]==4'h9 || io_addr[7:1]==7'h11 || io_addr[7:5]==3'b110 || (enh && io_addr==8'hE0))));
    reg snoop_r=0; always @(posedge clk) snoop_r<=snoop;    // address and R/W stand still from the high byte's capture until after E falls, so at E fall this equals snoop (timing)
    // The oldest cycle in the queue, and whether its times have come, from registers (timing). They are looked at with tick only, every 8 clocks, and settle two
    // clocks after the queue moves on; a new cycle is written at least 4 ticks before it acts (EARLY less three quarters of a slow cycle).
    reg [36:0] ev0=0; reg evv=0, rw0=0; always @(posedge clk) begin ev0<=ev[evr]; evv<=evr!=evw; rw0<=rwq[evr]; end
    wire [6:0] now=tc-EARLY[6:0]+CAL;
    reg act=0, at_tf=0, at_tq=0; always @(posedge clk) begin act <= evv && now==ev0[29:23] && !rw0; at_tf <= evv && now==ev0[22:16]; at_tq <= evv && now==ev0[36:30]; end
    wire [7:0] ra=ev0[7:0], rd=ev0[15:8];
    wire lowbits = enh && rd[7];                           // unlocked: this write sets only the two extra low bits of each colour
    reg coco=0, ddr=0; reg [7:0] vmode=0, vres=0, hoffset=0; reg [5:0] border=0, border_lo=0; reg [3:0] vscroll=0; reg [15:0] voffset=0;
    reg [7:3] ff22=0; reg [2:0] sam_v=0; reg [6:0] sam_f=0; reg pw=0; reg [3:0] pwa=0; reg [7:0] pwd=0; reg pe0=0; reg acc=0; reg [3:0] acci=0;
    // without reset, as every cycle sets them anew (timing, 2027-01-01: the reset line would be in the way of their enables)
    always @(posedge clk) begin ed<=e; qd<=q_in; if (e && !ed) te<=tc; if (q_in && !qd && !e) tq<=tc; end
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin
            evw<=0; evr<=0; coco<=0; ddr<=0; vmode<=0; vres<=0; hoffset<=0; border<=0; border_lo<=0; vscroll<=0; voffset<=0; ff22<=0; sam_v<=0; sam_f<=0; acc<=0;
        end else begin
            if (e_fall && snoop_r) begin ev[evw]<={tq,te,tc,io_data,io_addr}; rwq[evw]<=rw_n; evw<=evw+2'd1; end
            if (tick) begin
                tc<=tc+7'd1;
                pw<=act && ra[7:4]==4'hB; pwa<=ra[3:0]; pwd<=rd; pe0<=act && ra==8'hE0;
                if (at_tq && ra[7:4]==4'hB) begin acc<=1; acci<=ra[3:0]; end
                if (at_tf) begin acc<=0; evr<=evr+2'd1; end
                if (act) begin
                    case (ra)
                        8'h90: coco<=rd[7];          8'h98: vmode<=rd;           8'h99: vres<=rd;             8'h9A: begin border_lo<=rd[5:0]; if (!lowbits) border<=rd[5:0]; end
                        8'h9C: vscroll<=rd[3:0];     8'h9D: voffset[15:8]<=rd;   8'h9E: voffset[7:0]<=rd;     8'h9F: hoffset<=rd;
                        8'h23: ddr<=rd[2];           8'h22: if (ddr) ff22<=rd[7:3];
                        default: ;
                    endcase
                    if (ra[7:5]==3'b110 && ra[4:1]<3) sam_v[ra[2:1]]<=ra[0];
                    if (ra[7:5]==3'b110 && ra[4:1]>=3 && ra[4:1]<10) sam_f[ra[4:1]-4'd3]<=ra[0];
                end
            end
        end
    // ---- position, one clock after the raster's tick
    wire [9:0] p = x>=10'd11+EARLY ? x-10'd11-EARLY : x+10'd901-EARLY;
    reg t=0; reg [6:0] h=0; reg [2:0] k=0; reg [8:0] ry=0; reg rlast=0;
    always @(posedge clk) begin t<=tick; if (tick) begin h<=p[9:3]; k<=p[2:0]; ry<=y; rlast<=last_line; end end

    reg t1=0, t2=0, t3=0; always @(posedge clk) begin t1<=t; t2<=t1; t3<=t2; end   // the clocks after t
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

    // Rows of 256 and 320 bytes: $FF98 bit 6 with $FF99 bits 4-3 = 0, CRES 11 (256 colours, a byte a dot: 256 or 320 dots) or CRES 10 (16 colours, two
    // dots a byte: 512 or 640). Rows of 512 bytes: bits 4-2 = 010, CRES 11 only (512 dots); 640 bytes: 011, the same (640 dots). h1 tells
    // these two from the others. Bit 6 does nothing with 512 and 640 bytes in 16 colours or with CRES 00 and 01 (more than 640 dots)
    reg wide=0; always @(posedge clk) begin wide <= enh && !coco && vmode[7:6]==2'b11 && !vres[4] && vres[1] && (!vres[3] || vres[0]); row640 <= wide && vres[2] && (vres[3] || dv); end
    // 450 lines (2026-12-30): $FF99 bit 7 with CoCo 3 graphics. HDMI shows every CoCo line twice, now with a row of its own each time, so everything counts twice as
    // fast down the picture: 384, 398 or 450 lines, and the lines per row in $FF98 are such half lines. Both rows of a line are read a line ahead, as the
    // wide rows are, whatever their length. Not with rows of 512 and 640 bytes, which would need longer reads than one word (docs/ENHANCED-MODES.md, "Possible experiment"), nor with half dots (160 bytes in 2 colours),
    // for these bit 7 does nothing, nor with full-border rows of 704 bytes; those of 88, 176 and 352 have it, up to 480 lines. CoCo 3 text has it too (2026-12-31): two letters looked up for every place, one for each row.
    // Full border (2026-12-31): 352 or 704 dots, four counts more on each side. $FF98 bit 6 with $FF99 bits 4-2 = 100, rows of 176 bytes: CRES 01 (4 colours, 704 dots), 10 (16, 352 dots) or 11 (256, 176 dots);
    // 110, rows of 88 bytes: CRES 00 (2 colours, 704 dots) or 01 (4, 352 dots);
    // 101, rows of 352 bytes: CRES 10 (16 colours, 704 dots) or 11 (256, 352 dots). And 240 lines with bits 6-5 = 10, all that HDMI shows. Read a line ahead like the other wide rows. The start address steps by 8 bytes, so a full 360 dots would not fit.
    // Text too (2026-12-31): $FF98 bit 6 without bit 7, and $FF99 bit 2 = 0: 88 columns with bit 4, 44 without, where a GIME87 has 64 and 32. Bit 3 does nothing, as in all text. The letters
    // come from the buffer, by the way of the 450-line text. 44 columns without attributes take 48 bytes a row, 4 of them not shown: again the 8-byte steps.
    wire full_c = enh && !coco && vmode[6] && (!vmode[7] ? !vres[2] : (vres[4:2]==3'b100 && vres[1:0]!=0 || vres[4:2]==3'b101 && vres[1] || vres[4:2]==3'b110 && !vres[1] || vres[4:0]==5'b11111)); reg full=0; always @(posedge clk) full<=full_c;
    // 111 with CRES 11, rows of 704 bytes: 256 colours, 704 dots (2027-01-01). One word a read is too slow for it, so its rows are read four words at a time. $FF9F bit 7 does nothing in it: no ring of 256 bytes
    // Rows of 352 bytes with bit 7, two a line (2027-01-01): 704 x 480 in 16 colours (CRES 10), 352 x 480 in 256 (11). Read four words at a time too, and bit 7 of $FF9F does nothing in them either; in rows of 352 bytes, one a line, it does
    wire w352_2 = full_c && vmode[7] && vres[7] && vres[4:2]==3'b101;
    reg w_long=0; always @(posedge clk) w_long <= full_c && vmode[7] && vres[3:2]==2'b11 || w352_2;      // rows read four words at a time
    reg dv=0; always @(posedge clk) dv <= enh && !coco && vres[7] && (full_c ? !vres[2] || w352_2 : !vmode[7] || ((vmode[6] && !vres[4] && vres[1] && (!vres[3] || vres[0])) ? !vres[3] : !(vres[4:3]==2'b11 && vres[1:0]==0)));
    wire ahead = wide || dv || full;                               // rows come from the buffer

    // ---- along the line
    wire vis_on = h==17 && k==0, vis_off = h==110 && k==0;
    reg vis=0, start1=0, start2=0, pic=0, pic_f=0, hblank=1, sync=0;
    wire k4 = k==4;
    // ---- down the frame. Line 0 comes twice; the last line is where field sync starts
    reg [8:0] line=0; reg vborder=1, vborder_d=1, vsync=0, vblank=1, step=0;
    wire [2:0] lsel={fifty,vres[6:5]};
    // Bits 6-5 = 10 (2026-12-31): on a GIME87 no line opens or closes the picture. Unlocked, in the CoCo 3 modes, 210 lines, placed as CoCo3FPGA does: 8
    // more than 192 above and 10 below; at 50 Hz 27 lines lower, as 192 (our choice).
    reg l210=0; always @(posedge clk) l210 <= enh && !coco;
    wire first = lsel==0 ? line==41 : lsel==1 ? line==39 : lsel==3 ? line==24 : lsel==4 ? line==68 : lsel==5 ? line==64 :
                 lsel==7 ? line==51 : l210 && line==(full ? (fifty?9'd42:9'd15) : fifty?9'd60:9'd33);
    wire last  = lsel==0 ? line==233 : lsel==1 ? line==238 : lsel==3 ? line==249 : lsel==4 ? line==260 : lsel==5 ? line==265 :
                 lsel==7 ? line==276 : l210 && line==(full ? (fifty?9'd282:9'd255) : fifty?9'd270:9'd243);
    // ---- rows
    reg [3:0] row=0; reg half=0; reg [18:3] a=0, a_next_r=0; reg a_go=0, a_load=0; reg [6:0] xc=0;
    function row_ends; input [2:0] c; input [3:0] r; case (c)
        3'd0: row_ends=1;         3'd1: row_ends=r[0];      3'd2: row_ends=r[1];           3'd3: row_ends=r[3];
        3'd4: row_ends=r[3]&r[0]; 3'd5: row_ends=r[3]&r[1]; 3'd6: row_ends=r[3]&r[1]&r[0]; default: row_ends=0;
    endcase endfunction
    wire row_end = row_ends(code,row);
    wire step_now = vborder_d ? vsync : row_end;
    // Unlocked: semigraphics 8, 12 and 24, which a GIME87 lacks. The CoCo 1/2 text screen, but the SAM's V bits (2, 4, 6) give a new row of 32 bytes
    // every 3, 2 or 1 lines instead of every 12; which line of a letter or block is drawn doesn't change. row is 15 on a character's first line, 0 on
    // its second (VSC = $0F), so the 4th, 7th and 10th lines are row 2, 5 and 8. V 1, 3, 5 and 7: as on a GIME87.
    reg sg8=0, sg12=0, sg24=0; always @(posedge clk) begin
        sg8<=enh && coco && !ag && sam_v==3'd2; sg12<=enh && coco && !ag && sam_v==3'd4; sg24<=enh && coco && !ag && sam_v==3'd6; end
    wire sg_step = !vborder_d && ((sg8 && (row==4'd2 || row==4'd5 || row==4'd8)) || (sg12 && row[0]) || sg24);
    reg [1:0] w1r=0; reg x5r=0; always @(posedge clk) begin w1r<=width; x5r<=x5; end   // steady by t1, inc by t2, when the sum is taken
    reg [6:0] inc=0; always @(posedge clk) inc <= full ? (x5r ? (w1r[0] ? 7'd88 : 7'd44) : !graphics ? (w1r==3 ? 7'd22 : w1r==2 ? 7'd11 : 7'd6) : w1r[0] ? 7'd11 : 7'd22) : wide ? (w1r[0] ? (x5r?7'd80:7'd64) : (x5r?7'd40:7'd32)) : w1r==0 ? 7'd2 : w1r==1 ? (x5r?7'd5:7'd4) : w1r==2 ? (x5r?7'd10:7'd8) : (x5r?7'd20:7'd16);
    // 32-byte rows whose address ends in +24 with A6, A7 set carry into A8 as well (measured, and in the die)
    reg row32=0; always @(posedge clk) row32 <= w1r==1 && !x5r && !wide && !full;   // as steady as inc
    wire carry_fault = row32 && a[7:3]==5'b11011;
    // One sum in place of two (timing, 2027-01-01): a stands still from one line's start to the next, so a + 32 is there long before it is needed
    reg [18:3] a_32=0; always @(posedge clk) a_32<=a+16'd32;
    wire a_ring = hoffset[7] && !w_long, a_far = a_ring || carry_fault; wire [6:0] a_inc = a_ring ? 7'd0 : inc;
    wire [18:3] a_next = {9'd0,a_inc}+(a_far ? a_32 : a);
    wire [18:3] a_start = {voffset[15:13], coco ? sam_f : voffset[12:6], voffset[5:0]};
    // The column counter runs on one of four divider outputs, chosen by the row width; a change of width can itself make an edge
    wire xlev = (!vis || width==3) ? !k[2] : width==2 ? !h[0] : width==1 ? !h[1] : h[2]; reg xlev_d=0;
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin
            vis<=0; start1<=0; start2<=0; pic<=0; pic_f<=0; hblank<=1; sync<=0; line<=0; vborder<=1; vborder_d<=1; vsync<=0; vblank<=1;
            step<=0; row<=0; half<=0; a<=0; xc<=0; a_go<=0;
        end else begin
            if (t) begin
                if (k4) begin
                    // the start gate has no input for h[5] (gime-die): counts 51 and 59 start a picture too, if none is open
                    // A full-border picture is counts 17 to 105. How it was opened is kept in pic_f, so that it also ends there if the mode changes before
                    start1 <= !pic && (full ? h==7'd15 : {h[6],h[4:0]}==(x5?6'd19:6'd27)); start2 <= start1;
                    if (h==(pic_f?7'd105:x5||full?7'd101:7'd93)) begin pic<=0; pic_f<=0; end else if (start2) begin pic<=1; pic_f<=full; end
                    if (h==16) hblank<=0; if (h==109) hblank<=1;
                    if (h==113) sync<=1; if (h==8) sync<=0;
                end
                if (k==0) begin
                    vborder_d<=vborder;
                end
                xlev_d<=xlev; if (xlev && !xlev_d) xc <= start1 ? hoffset[6:0] : xc+7'd1;
                if (vis_on) begin
                    vis<=1; step<=step_now;
                    a_go<=step_now || sg_step; a_load<=vborder_d;
                end
                if (vis_off) begin
                    vis<=0; line <= rlast ? (fifty?9'd312:9'd261) : ry<=1 ? 9'd0 : ry-9'd1;
                end
                if (h==113 && k==7) step<=0;
                if (dv && h==18 && k==0) step<=0;           // 450 lines: at count 19 on to the line's second row, so that the next line starts from there
                if (dv && h==19 && k==0 && !vborder_d) begin a<=pa; row<=nstep ? 4'd0 : nrow; end
                if (h==8 && k==7) row<=row+4'd1;
            end
            // the new row's address three clocks later: mode to row length to sum is too long for one clock
            a_next_r <= a_load ? a_start : a_next;
            if (t3 && a_go) begin a<=a_next_r; a_go<=0; end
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
    localparam [2:0] FK=3'd2;                               // tick of the count at which the address is taken
    wire need = t1 && k==FK && !vborder_d && vis && !ahead;
    reg [18:2] have=0; reg have_v=0; reg [1:0] wr_s=0, rq_s=0, dn_s=0;   // newest word asked for, being read, arrived
    reg [18:2] qa[0:3]; reg [31:0] wd[0:3]; reg [3:0] got=0; reg [2:0] pend=0;
    reg [2:0] ref_[0:7];                                    // for each count: which word, which half
    wire same = have_v && have==va[18:2];
    // ---- wide rows: read a line ahead into a buffer of two rows, one shown while the other fills. The next line's address is this line's, or
    // the next row's if this is the row's last line; both are settled well before count SW. So a write to $FF9F acts a line later
    // here than in the GIME87's modes; the start address is taken once a frame, as there (sim/beam/wide_split.py). With $FF9F bit 7 rows are 256 bytes apart and the column wraps within them, as in those modes.
    localparam [6:0] SW=7'd20;                              // after the address step (17), before the picture's first dot (21). A full-border picture starts at 17, so its row is shown
                                                            // from 16 on and has to be read by then; the next one is read from SW on as always
    reg [3:0] nrow=0; reg nstep=0; reg [18:3] pa=0, an_r=0; always @(posedge clk) begin nrow<=row+4'd1; nstep<=row_ends(code,nrow) && !vborder_d; an_r<=a_next; pa<=nstep ? an_r : a; end   // an_r: timing
    reg w_on=0, w_have=0, w_bank=0, w_stale=0, mem_w=0, d_bank=0, d_ok=0, w_late=0, w_hv=0, rd_r=0; reg [2:0] w_st=0; reg [7:0] w_n=0, w_len=0;
    reg [5:0] w_0=0; reg [18:3] w_base=0; reg [18:2] w_addr=0, w_next=0; reg [8:0] w_col=0; reg [1:0] w_odd=0;
    wire [7:0] w_np = w_n+8'd1; wire [8:0] w_c = {3'd0,w_0}+{1'b0,w_np}; wire w_flip = t1 && h==SW && k==0, w_show = t1 && h==(full?SW-7'd4:SW) && k==0;
    // the second of two rows: one more step from the first, whose place in its row is w_r
    reg dv_w=0, d_dv=0, w_sub=0, w_s2=0; reg [3:0] w_r=0, w_rn=0; reg [18:3] w_b2=0, w_b2s=0, w_b2i=0;
    always @(posedge clk) begin w_rn<=w_r+4'd1; w_s2<=row_ends(code,w_rn); w_b2i <= hoffset[7] && !w_long ? 16'd32 : {9'd0,inc}+(row32 && w_base[7:3]==5'b11011 ? 16'd32 : 16'd0); w_b2s <= w_base+w_b2i; w_b2 <= w_s2 ? w_b2s : w_base; end   // w_b2i: timing; w_b2 is used a whole row later
    // 450 lines of text: which line of its letters each of the two rows shows, and whether that is the underline. Taken over with the buffer, before the first dot
    reg [3:0] s_r0=0, s_r1=0; reg s_u0=0, s_u1=0;
    function ul_row; input [2:0] c; input [3:0] r; ul_row = c==3 ? r==7 : (c==4||c==5) ? r==8 : c>=6 ? r==9 : 1'b0; endfunction
    always @(posedge clk) begin if (w_show) begin s_r0<=w_r; s_r1<=w_s2 ? 4'd0 : w_rn; end s_u0<=ul_row(code,s_r0); s_u1<=ul_row(code,s_r1); end
    // Four words at a time: groups start on a multiple of 16 bytes, so the first l_sk words of a row's first group are before its start and are dropped. l_g: groups still to come
    // after this one. The words go into the buffer as the memory gives them
    reg l_on=0; reg [1:0] l_sk=0; reg [5:0] l_g=0; reg l_st=0; wire [7:0] l_sum=w_len+{6'd0,w_addr[3:2]};
    assign mem_long = mem_w && l_on;
    reg b_we=0; reg [8:0] b_wa=0; reg [31:0] b_wd=0;
    (* syn_ramstyle = "block_ram", ram_style = "block" *) reg [31:0] rowbuf[0:511]; reg [31:0] b_rd=0; wire [8:0] b_ra;
    always @(posedge clk) begin if (b_we) rowbuf[b_wa]<=b_wd; b_rd<=rowbuf[b_ra]; end
    assign mem_addr={bank,mem_w?{w_addr[18:4],l_on?2'b00:w_addr[3:2]}:qa[rq_s],2'b00};
    wire push=need && !same, pop=mem_req && mem_ack && !mem_w, w_pop=mem_req && mem_ack && mem_w;
    // What a row starts from: without reset too, as every line sets them. w_len a clock ahead: with full and wide, which are as late
    reg [7:0] w_lenr=0; always @(posedge clk) w_lenr<=(full ? (x5r?(h1?8'd175:8'd87):!graphics?(w1r==3?8'd43:w1r==2?8'd21:8'd10):h1?8'd21:8'd43) : wide ? (x5r?(h1?8'd159:8'd79):(h1?8'd127:8'd63)) : w1r==0 ? (x5r?8'd4:8'd3) : w1r==1 ? (x5r?8'd9:8'd7) : w1r==2 ? (x5r?8'd19:8'd15) : (x5r?8'd39:8'd31))+{7'd0,hoffset[0]};   // w1r, x5r: as late as full and wide are (timing, 2027-01-01)
    wire w_second = w_pop && dv_w && !w_sub && !w_stale && (l_on ? l_g==0 : w_n==w_len);    // the first of two rows is read: on to the other
    always @(posedge clk) if (w_flip) begin w_base<=pa; w_0<=hoffset[6:1]; w_hv<=hoffset[7] || !(wide || full); w_odd[!w_bank]<=hoffset[0]; w_len<=w_lenr; end else if (w_second) w_base<=w_b2;
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin have_v<=0; wr_s<=0; rq_s<=0; got<=0; pend<=0; mem_req<=0; mem_w<=0; w_on<=0; w_have<=0; w_st<=0; w_stale<=0; b_we<=0; d_ok<=0; w_late<=0; l_on<=0; l_st<=0; end
        else begin
            if (t && h==10) have_v<=0;      // start afresh on every line
            if (need) begin
                ref_[h[2:0]] <= {same?wr_s:wr_s+2'd1, va[1]};
                if (!same) begin wr_s<=wr_s+2'd1; qa[wr_s+2'd1]<=va[18:2]; got[wr_s+2'd1]<=0; have<=va[18:2]; have_v<=1; end
            end
            pend<=pend+{2'd0,push}-{2'd0,pop};
            if (pop) begin wd[rq_s]<=mem_data; got[rq_s]<=1; mem_req<=0; end
            else if (w_pop) mem_req<=0;
            else if (!mem_req && !mem_ack) begin
                if (pend!=0) begin mem_req<=1; mem_w<=0; rq_s<=rq_s+2'd1; end
                else if (w_on && !rd_r && !w_flip) begin mem_req<=1; mem_w<=1; end
            end
            // wide rows
            rd_r<=rdue; b_we<=0; w_late<=0;
            w_col <= w_hv ? {3'd0,w_c[5:0]} : w_c; w_next <= {w_base,1'b0}+{8'd0,w_col};
            l_st<=0; if (l_st) l_g<=l_sum[7:2];
            if (w_pop && l_on) begin
                w_stale<=0; if (!w_stale) begin w_addr[18:4]<=w_addr[18:4]+15'd1; l_g<=l_g-6'd1; if (l_g==0) begin w_on<=0; if (dv_w && !w_sub) begin w_sub<=1; w_n<=8'hff; w_st<=3'd5; end end end
            end
            if (mem_lwe && l_on && !w_stale) begin
                b_wa<={w_bank,w_sub||w_n[7],w_n[6:0]}; b_wd<=mem_lword;
                if (l_sk!=0) l_sk<=l_sk-2'd1; else begin b_we<=w_n<=w_len; w_n<=w_np; end
            end
            if (w_pop && !l_on) begin
                w_stale<=0; b_we<=!w_stale; b_wa<={w_bank,w_sub||w_n[7],w_n[6:0]}; b_wd<=mem_data;
                if (!w_stale) begin w_n<=w_n+8'd1; w_addr<=w_next; if (w_n==w_len) begin w_on<=0; if (dv_w && !w_sub) begin w_sub<=1; w_n<=8'hff; w_st<=3'd5; end end end
            end
            if (!ahead) w_on<=0;
            if (w_st!=0) begin w_st<=w_st-3'd1; if (w_st==1 && ahead) begin w_addr<=w_next; l_sk<=w_next[3:2]; l_st<=1; w_n<=0; w_on<=1; end end
            if (w_show) begin d_bank<=w_bank; d_ok<=w_have && dv_w==dv; w_late<=w_have && (w_on || w_st!=0); end      // the row read during the last line is shown now
            if (w_flip) begin
                w_bank<=!w_bank; l_on<=w_long; w_have<=ahead; dv_w<=dv; w_sub<=0; w_r<=vborder_d ? row : nstep ? 4'd0 : nrow; w_on<=0; w_st<=3'd5; w_n<=8'hff; w_stale<=mem_req && mem_w && !mem_ack;
            end
        end

    // ---- everything the dot side needs, LATE ticks behind
    localparam W=95;
    reg [W-1:0] dl[0:31]; reg [4:0] dp=0; reg [W-1:0] d=0, din_r=0; reg dt0=0, dt=0;
    wire [W-1:0] din={ry,rlast,h[2:0],k,sync,pic,hblank|vblank,vborder,row,half,underline,blink,
                      coco,graphics,attr,h2,h1,cres1,ag,gm,css,border,need_c,acc,acci,pw,pwa,pwd,enh,pe0,border_lo,wide||full,start2,d_bank,d_ok,dv,fnt,sg6,full,full&&x5,vmode[5:4],t16&&enh,enh&&fnt?fonts:2'd0,
                      e_old,e_old&&!graphics,graphics||h2,e_pair,e_old&&sg6&&gm[0],coco&&!graphics,coco&&graphics&&!gm[0],coco&&graphics&&gm[0],!coco&&!graphics};
    // the last line: what the letters' and blocks' colours need of the mode, put together before the delay, not after it (timing, 2027-01-01). e_pair: the two bits of the byte that a block's line shows
    wire e_old = coco && !ag; wire [3:0] row6 = row + 4'd1; wire [1:0] e_pair = sg6 && gm[0] ? (row6[3] ? 2'd0 : row6[2] ? 2'd1 : 2'd2) : half ? 2'd0 : 2'd1;
    // Rows read a line ahead: once the line's reading is done. The others, read just in time from count 17 to 110: in between, ending early enough for a read to wait for its turn and be over.
    always @(posedge clk) mem_free <= ahead ? !w_on && w_st==0 && !w_flip : h>=7'd111 || h<=7'd12 || (vborder_d && h>=7'd24);
    always @(posedge clk) fl_open <= vborder_d && h>=7'd24;      // the dots run four counts behind; a read begun at a line's end is over long before the first letter
    reg need_c=0; always @(posedge clk) if (t && k==3) need_c<=!vborder_d && vis && !ahead;
    always @(posedge clk) begin dt0<=t2; dt<=dt0; if (t2) begin d<=dl[dp]; din_r<=din; end
        if (dt0) begin dl[dp]<=din_r; dp<=dp+5'd1; end end        // write one clock after the read: no read-before-write needed
    wire [8:0] D_y; wire D_l; wire [2:0] D_h, D_k; wire D_sync,D_pic,D_blank,D_vb; wire [3:0] D_row;
    wire D_half,D_ul,D_blink,D_coco,D_gfx,D_attr,D_h2,D_h1,D_c1,D_ag; wire [2:0] D_gm; wire D_css; wire [5:0] D_bd; wire D_need,D_acc; wire [3:0] D_acci; wire D_pw; wire [3:0] D_pwa; wire [7:0] D_pwd; wire D_enh,D_pe0; wire [5:0] D_bl; wire D_wide,D_st,D_db,D_ok,D_dv,D_fnt,D_sg6,D_full,D_f2,D_bpi,D_moch,D_t16,D_old,D_oldt,D_left,D_s6,D_lett,D_four,D_two,D_enht; wire [1:0] D_pair, D_fl;
    assign {D_y,D_l,D_h,D_k,D_sync,D_pic,D_blank,D_vb,D_row,D_half,D_ul,D_blink,D_coco,D_gfx,D_attr,D_h2,D_h1,D_c1,D_ag,D_gm,D_css,D_bd,D_need,D_acc,D_acci,D_pw,D_pwa,D_pwd,D_enh,D_pe0,D_bl,D_wide,D_st,D_db,D_ok,D_dv,D_fnt,D_sg6,D_full,D_f2,D_bpi,D_moch,D_t16,D_fl,D_old,D_oldt,D_left,D_pair,D_s6,D_lett,D_four,D_two,D_enht}=d;
    // the palette, written the same number of ticks behind
    // Colours are 12 bits, {high 6, low 6}, each half in the GIME's order RGBRGB. A normal write sets both halves alike, which is the GIME's
    // colour; the low half is looked at only while unlocked.
    reg [5:0] pal[0:15], pal_lo[0:15]; wire D_low = D_enh && D_pwd[7];   // bit 7 alone, as a GIME-X; bit 6 is free
    always @(posedge clk) if (dt0 && D_pw) begin pal_lo[D_pwa]<=D_pwd[5:0]; if (!D_low) pal[D_pwa]<=D_pwd[5:0]; end
    function [11:0] rgb12; input [5:0] c, l; rgb12={c[5],c[2],l[5],l[2], c[4],c[1],l[4],l[1], c[3],c[0],l[3],l[0]}; endfunction   // to R4 G4 B4
    // 256 colours: a write of n to $FFE0 copies palette register 0 to entry n. At power-up RRRGGGBB, spread evenly (our choice)
    (* syn_ramstyle = "block_ram", ram_style = "block" *) reg [11:0] pal256[0:255]; reg [11:0] c8=0; reg [7:0] cn8=0; reg cm8=0;
    reg [2:0] tk=0; always @(posedge clk) tk <= dt ? 3'd1 : tk+3'd1;      // clocks since the dot side's last tick, 1 to 7 and 0
    reg [7:0] cn8b=0; reg [11:0] c8a=0;
    reg p8w=0; reg [7:0] p8a=0; reg [11:0] p8d=0; integer pi;
    function [3:0] spread3; input [2:0] v; case (v) 0:spread3=0; 1:spread3=2; 2:spread3=4; 3:spread3=6; 4:spread3=9; 5:spread3=11; 6:spread3=13; default:spread3=15; endcase endfunction
    initial for (pi=0;pi<256;pi=pi+1) pal256[pi]={spread3(pi[7:5]),spread3(pi[4:2]),pi[1:0],pi[1:0]};
    always @(posedge clk) begin
        p8w<=dt0 && D_pe0; p8a<=D_pwd; p8d<=rgb12(pal[0],pal_lo[0]); if (p8w) pal256[p8a]<=p8d;
        c8<=pal256[P_dv && tk[2] ? cn8b : cn8]; if (tk==3) c8a<=c8;     // 450 lines: two entries a tick, one after the other
    end

    // ---- bytes: latches x and w, taken at the start of a count from the pair read in the count before
    reg [7:0] bx=0, bw=0; wire txt=!D_gfx;
    wire [2:0] hp=D_h-3'd1; wire [2:0] rf=ref_[hp]; wire [31:0] rw=wd[rf[2:1]];
    wire [7:0] b0=rf[0]?rw[23:16]:rw[7:0], b1=rf[0]?rw[31:24]:rw[15:8];
    wire x1 = D_gfx && ((!D_h2 && !D_h1 && hp==4) || (!D_h2 && D_h1 && hp[1:0]==0) || (D_h2 && !D_h1 && !hp[0]));
    wire x2 = D_gfx ? ((!D_h2 && !D_h1 && D_h==1) || (!D_h2 && D_h1 && D_h[1:0]==3) || (D_h2 && !D_h1 && !D_h[0]) || (D_h2 && D_h1))
                    : (D_attr && (D_h2 || D_h[0]));
    wire w1 = D_gfx ? D_h2 && D_h1 : (D_h2 ? D_attr || !hp[0] : D_attr ? !hp[0] : hp[1:0]==0);
    wire w2 = txt && !D_attr && (D_h2 ? !D_h[0] : D_h[1:0]==3);
    // ---- the same signals one clock later, from flip-flops instead of straight from the memory block (timing). d changes one clock before dt,
    // so while dt is high both are equal: everything below that acts on dt uses P_, what runs a clock earlier uses D_.
    reg [W-1:0] d2=0; always @(posedge clk) d2<=d;
    wire P_l, P_sync, P_pic, P_blank, P_vb, P_half, P_ul, P_blink, P_coco, P_gfx, P_attr, P_h2, P_h1, P_c1, P_ag, P_css, P_need, P_acc, P_pw, P_enh, P_pe0, P_wide, P_st, P_db, P_ok, P_dv, P_fnt, P_sg6, P_full, P_f2, P_bpi, P_moch, P_t16;
    wire [1:0] P_fl; wire [8:0] P_y; wire [2:0] P_h, P_k, P_gm; wire [3:0] P_row, P_acci, P_pwa; wire [5:0] P_bd, P_bl; wire [7:0] P_pwd;
    assign {P_y,P_l,P_h,P_k,P_sync,P_pic,P_blank,P_vb,P_row,P_half,P_ul,P_blink,P_coco,P_gfx,P_attr,P_h2,P_h1,P_c1,P_ag,P_gm,P_css,P_bd,P_need,P_acc,P_acci,P_pw,P_pwa,P_pwd,P_enh,P_pe0,P_bl,P_wide,P_st,P_db,P_ok,P_dv,P_fnt,P_sg6,P_full,P_f2,P_bpi,P_moch,P_t16,P_fl}=d2[W-1:10];
    // ---- dot rate and loading
    // Worked out a clock ahead from D_ and registered beside d2 (timing, 2027-01-01): at every clock the same as from P_.
    wire r14_d = D_gfx ? D_h2 && !D_c1 && (D_h1 ? D_attr : !D_attr) : D_h2; reg r14=0; always @(posedge clk) r14<=r14_d;
    wire r7_d = D_gfx ? (!D_h2 && D_h1 && !D_c1 && !D_attr) || (D_h2 && !D_h1 && !D_c1 && D_attr) || (D_h2 && D_h1 && D_c1) : !D_h2; reg r7=0; always @(posedge clk) r7<=r7_d;
    wire r3_d = D_gfx && ((!D_h2 && D_h1 && !D_c1 && D_attr) || (!D_h2 && !D_h1 && !D_c1 && !D_attr) || (D_h2 && !D_h1 && D_c1)); reg r3=0; always @(posedge clk) r3<=r3_d;
    wire w16_d = D_wide && !D_attr && (!D_full || D_f2); reg w16=0; always @(posedge clk) w16<=w16_d;                           // wide rows in 16 colours: a dot every tick, the high half of the byte first
    wire P_v_d = D_dv || (D_full && (!D_c1 || !D_gfx)); reg P_v=0; always @(posedge clk) P_v<=P_v_d;                   // the dots come from the decoder of the 450-line modes, below: it knows every number of colours
    wire w1t_d = D_wide && D_h1 && (!D_full || D_f2); reg w1t=0; always @(posedge clk) w1t<=w1t_d;                   // rows of 512, 640 and 704 bytes: a byte every tick. Full border: 176 bytes, a byte every four; 352 (P_f2), every two
    wire dot = r14 || w16 || w1t || P_v || ((r7 || P_wide) && P_k[0]) || (r3 && P_k[1:0]==3) || P_k==3;
    wire ld3 = P_gfx ? (P_h2 || (P_h1 ? P_h[0] : P_h[1:0]==1)) : (P_h2 || P_h[0]);
    wire load = (P_k==3 && ld3) || (P_k==7 && P_gfx && P_h2 && P_h1);
    wire [7:0] gb = (P_gfx && P_h2 && P_h1 && !P_k[2]) ? bw : bx;
    // ---- letters
    reg [7:0] at=0, rb=0; reg [6:0] sr=0; reg side=0;
    wire old=D_old;
    wire f6 = (bw[6] && (!D_coco || D_ag)) || (old && !bw[5]);
    wire f5 = bw[5] || (old && !bw[6] && D_gm[0]);
    reg [4:0] font[0:1023]; reg [4:0] glyph=0; integer fi;
`include "gime87_font.vh"
    initial for (fi=0;fi<1024;fi=fi+1) font[fi]=FONT[fi*5+:5];
    always @(posedge clk) glyph<=font[{f6,f5,bw[4:0],D_row[2:0]}];
    // ---- graphics
    reg [7:0] q=0; reg [7:0] qn; wire [1:0] cr={P_c1,P_attr};
    always @* case (cr)
        2'd0: qn = load ? {gb[0],gb[1],gb[2],gb[3],gb[4],gb[5],gb[6],gb[7]} : q>>1;
        2'd1: qn = load ? {gb[1:0],gb[3:2],gb[5:4],gb[7:6]} : q>>2;
        2'd2: qn = load ? {gb[3:0],gb[7:4]} : q>>4;
        default: qn = !P_enh ? 8'd0 : load ? gb : q;           // 256 colours: the byte itself; undefined on a GIME87 (colour 0)
    endcase
    // ---- wide rows: a byte every two ticks (512 and 640: every tick) from the buffer, the first one at the k=3 before the picture opens, like the other modes' first dot
    reg [9:0] w_i=0; reg [7:0] wq=0; assign b_ra={P_db,P_dv ? tk[2] : w_i[9],w_i[8:2]};
    always @(posedge clk) if (dt) begin
        if (!P_pic && !P_st) w_i<={8'd0,w_odd[P_db],1'b0};
        else if (P_v ? v_ld : P_k==3 || (P_pic && (P_full && !P_f2 ? P_k==7 : P_k[0] || w1t))) begin w_i<=w_i+(P_v && !P_gfx && P_attr ? 10'd2 : 10'd1); wq<=w_i[1] ? (w_i[0]?b_rd[31:24]:b_rd[23:16]) : (w_i[0]?b_rd[15:8]:b_rd[7:0]); end
    end
    // ---- 450 lines: a dot decoder of its own for each of the line's two rows, for every row length and number of colours. At normal height the full-border
    // rows in 2 and 4 colours use it too, both halves then showing the same row. Both words come from the
    // buffer between two ticks. v_t: ticks left in the byte, v_m: ticks a dot, less one.
    reg [31:0] vw0=0, vw1=0; reg [7:0] vs0=0, vs1=0; reg [4:0] v_t=0, v_tm=0, v_m=0;
    always @(posedge clk) begin
        if (tk==3) vw0<=b_rd; if (tk==6) vw1<=b_rd;
        v_tm <= !P_gfx ? (P_h2 ? 5'd7 : 5'd15)  : P_full ? (P_f2 ? 5'd1 : P_h1 ? 5'd7 : 5'd3) : P_wide ? 5'd1 : {P_h2,P_h1}==0 ? 5'd31 : {P_h2,P_h1}==1 ? 5'd15 : {P_h2,P_h1}==2 ? 5'd7 : 5'd3;
        v_m  <= !P_gfx ? (P_h2 ? 5'd0 : 5'd1) : {P_c1,P_attr}==3 ? v_tm : {P_c1,P_attr}==2 ? v_tm>>1 : {P_c1,P_attr}==1 ? v_tm>>2 : v_tm>>3;
    end
    wire v_ld = P_pic ? v_t==0 : P_k==3;
    function [7:0] vbyte; input [31:0] w; input [1:0] n; vbyte = n[1] ? (n[0]?w[31:24]:w[23:16]) : (n[0]?w[15:8]:w[7:0]); endfunction
    function [7:0] vnext; input [7:0] s; input [1:0] c; vnext = c==2 ? {s[3:0],4'd0} : c==1 ? {s[5:0],2'd0} : {s[6:0],1'd0}; endfunction
    function [3:0] vdot; input [7:0] s; input [1:0] c; vdot = c==2 ? s[7:4] : c==1 ? {2'd0,s[7:6]} : {3'd0,s[7]}; endfunction
    always @(posedge clk) if (dt) begin
        if (v_ld) begin vs0<=vbyte(vw0,w_i[1:0]); vs1<=vbyte(vw1,w_i[1:0]); v_t<=v_tm; end
        else begin v_t<=v_t-5'd1; if ((v_t & v_m)==0) begin vs0<=vnext(vs0,{P_c1,P_attr}); vs1<=vnext(vs1,{P_c1,P_attr}); end end
    end
    // ---- the second font memory (fpga/font/mkfont.py), for 450 lines of text and for the enhanced font. It holds the enhanced font's 256 characters; the
    // GIME87's 128 are among them, three under another code. It is read for one row of letters, then for the other, over and over: a letter lasts 8 ticks or
    // more, a round takes less than two. In 450 lines and with the full border the letters come from the buffer, else both turns look at the letter of the GIME87's own path, latched
    // three ticks before it is used. The attribute is the byte after the letter, in the same word.
`include "gime_tang_font.vh"
    (* syn_romstyle = "block_rom", rom_style = "block" *) reg [8:0] font2[0:2047]; integer ti;
    initial for (ti=0;ti<1024;ti=ti+1) begin font2[ti]=FONT2[ti*9+:9]; font2[ti+1024]=FONT2[(ti+1024)*9+:9]; end   // Gowin stops at 2000 rounds
    reg [7:0] tf_c=0; reg [3:0] tf_r=0; reg [10:0] tf_a=0; reg [8:0] tf_q=0; reg [3:0] tf_s=0; reg [2:0] tf_b=0; reg [7:0] tg0=0, tg1=0, ts0=0, ts1=0, ta0=0, ta1=0;
    wire P_b = P_dv || P_full;
    // the fonts that programs load (gime_fonts.v): four bytes a word, the first in the low byte. tf_f: whose letter it is; tf_k: goes on below line 7 ($B0-$DF, as in the enhanced font)
    (* syn_ramstyle = "block_ram", ram_style = "block" *) reg [31:0] fl1[0:511]; (* syn_ramstyle = "block_ram", ram_style = "block" *) reg [31:0] fl2[0:511]; integer fk;
    initial for (fk=0;fk<512;fk=fk+1) begin fl1[fk]=0; fl2[fk]=0; end
    reg [31:0] fl1q=0, fl2q=0; reg [7:0] fl1b=0, fl2b=0; reg [8:0] tf_q2=0; reg tf_a6=0; reg [1:0] tf_f1=0, tf_f2=0, tf_f3=0, tf_n=0; reg [2:0] tf_k=0;
    always @(posedge clk) begin if (fl_we[0]) fl1[fl_wa]<=fl_wd; fl1q<=fl1[tf_a[10:2]]; end
    always @(posedge clk) begin if (fl_we[1]) fl2[fl_wa]<=fl_wd; fl2q<=fl2[tf_a[10:2]]; end
    wire [7:0] tc0=vbyte(vw0,w_i[1:0]), tc1=vbyte(vw1,w_i[1:0]);
    always @(posedge clk) begin
        tf_c<=!P_b ? bw : tk[2] ? tc1 : tc0; tf_r<=!P_b ? P_row : tk[2] ? s_r1 : s_r0; tf_s<={tf_s[2:0],tk[2]};
        tf_a6<=!P_b ? bx[6] : vbyte(tk[2] ? vw1 : vw0, {w_i[1],1'b1})>>6;
        // below line 7 the shades go on with lines 6 and 7 in turn, the others with 7; bit 8 of the memory tells which characters go on there at all
        tf_a<={P_fnt ? tf_c : tf_c[6:0]==7'h5e ? 8'h80 : tf_c[6:0]==7'h5f ? 8'h81 : tf_c[6:0]==7'h60 ? 8'h5e : {1'b0,tf_c[6:0]},
               !tf_r[3] ? tf_r[2:0] : {2'b11, tf_r[0] || !(tf_c[7:2]==6'h2c && tf_c[1:0]!=2'd3)}};
        tf_f1<=P_fl!=2'd3 ? P_fl : P_attr && tf_a6 && !P_t16 ? 2'd2 : 2'd1; tf_k<={tf_k[1:0],tf_c[7:4]==4'hb || tf_c[7:5]==3'd6};
        tf_q<=font2[tf_a]; tf_b<={tf_b[1:0],tf_r[3]}; tf_n<=tf_a[1:0]; tf_f2<=tf_f1;
        tf_q2<=tf_q; fl1b<=vbyte(fl1q,tf_n); fl2b<=vbyte(fl2q,tf_n); tf_f3<=tf_f2;
        if (tf_s[3]) tg1<=tg_n; else tg0<=tg_n;
        if (dt) begin
            if (P_b ? v_ld : dot && load) begin ts0<=tg0; ts1<=tg1; end
            else if (P_b ? (v_t & v_m)==0 : dot) begin ts0<={ts0[6:0],1'b0}; ts1<={ts1[6:0],1'b0}; end
            if (v_ld) begin ta0<=vbyte(vw0,{w_i[1],1'b1}); ta1<=vbyte(vw1,{w_i[1],1'b1}); end
        end
    end
    // c16: bits 7 and 6 are colour bits: the background's entry is {a7, a2-a0}, the letter's {not a6, a5-a3}. With both at 0 the same as without
    wire [7:0] tg_n = tf_b[2] && !(tf_f3==0 ? tf_q2[8] : tf_k[2]) ? 8'd0 : tf_f3==0 ? tf_q2[7:0] : tf_f3[1] ? fl2b : fl1b;
    function [3:0] tdot; input d, u; input [7:0] a; input at_on, hide, c16; reg p; begin
        p = (d || (u && a[6] && at_on && !c16)) && !(at_on && a[7] && hide && !c16); tdot = at_on ? {c16 ? (p?!a[6]:a[7]) : p, p?a[5:3]:a[2:0]} : {3'd0,p}; end endfunction
    // ---- colour number: each group adds its own bits. Everything but the last choice is worked out a clock ahead, from D_ and registered beside d2 (timing, 2027-01-01). The letter, its attribute
    // and its dots (rb, at, sr, ts0, side, q) change with dt only, eight clocks apart, and the colour is taken with dt only: then the registers are the same as worked out from P_ there and then.
    // SG6: two blocks across and three down, bits 5-4, 3-2 and 1-0 from the top, bit 6 the colour: 2 or 3, 6 or 7 with CSS. A 6847 has it with $FF22 bit 4 on; the
    // GIME87 took that bit for its lower case, so SG6 has a bit of its own here, and bytes below $80 stay letters.
    // The row counter is 15 on a character's first line, as said above, so a strip is bits 3-2 of the count plus 1.
    wire x_semi = rb[7] && D_old, x_left = D_left || !side; wire [1:0] x_two2 = D_pair[1] ? rb[5:4] : D_pair[0] ? rb[3:2] : rb[1:0]; wire x_lit = x_left ? x_two2[1] : x_two2[0];   // x_lit is used with x_semi only
    wire x_c4 = D_s6 ? rb[6] : rb[4], x_c5 = D_s6 || rb[5], x_c6 = D_s6 ? D_css : rb[6], x_letter = D_lett && !x_semi;
    wire x_inv = D_old && (rb[6] ? !D_gm[1] : D_gm[1] ? (!D_gm[0] || rb[5]) : (D_gm[0] && !rb[5]));
    reg four=0, g1=0, g0=0, en=0, e16=0, ta=0, pl=0, pixs=0; reg [3:0] ck=0;
    always @(posedge clk) begin
        four<=D_four; g1<=D_gfx && !D_coco && D_c1; g0<=D_gfx && !D_coco && D_attr; en<=D_attr && (D_enht || x_semi); ta<=!D_gfx && D_attr; pl<=!D_gfx && !D_attr && !x_semi; e16<=D_attr && D_enht && D_t16;
        // blink: 1 = characters hidden (gime_registers.v). The enhanced font's dot comes from ts0; x_inv is 0 there
        pixs<=(((D_fnt && D_enht ? ts0[7] : sr[6]) || (D_ul && D_attr && at[6] && !D_t16 && D_fl!=2'd3)) && !(D_attr && D_blink && at[7] && !D_t16)) ^ x_inv;
        ck<={(x_semi && !x_lit) || D_two || x_letter, x_letter || (x_semi && x_lit && x_c6) || (D_four && D_css), (x_semi && x_lit && x_c5) || ((D_two || x_letter) && D_css), rb[7] && D_oldt && x_lit && x_c4};
    end
    wire [3:0] col;
    assign col[0] = ck[0] || (P_gfx && q[0]) || (ta && (pixs?at[3]:at[0])) || (pl && pixs);
    assign col[1] = ck[1] || ((g0||g1||four) && q[1]) || (en && (pixs?at[4]:at[1]));
    assign col[2] = ck[2] || (g1 && q[2]) || (en && (pixs?at[5]:at[2]));
    assign col[3] = ck[3] || (g1 && q[3]) || (en && (e16 ? (pixs?!at[6]:at[7]) : pixs));
    // ---- to the output. Sync goes through the same two dot stages, so the picture stays put against it in every mode
    reg [3:0] cn=0; reg [11:0] pr=0; reg [3:0] cnb=0; reg [11:0] prb=0; wire [3:0] pi4 = P_acc?P_acci:cn, pi4b = P_acc?P_acci:cnb; reg pm=0; reg [1:0] hb=3, hs=0; reg hs_d=0;
    wire oh = !P_gm[2] || P_gm[1];
    wire gh = P_ag || (!oh && !P_css), gl = P_ag || !oh, re = P_css && (P_ag || !oh), bl = P_ag && P_css;
    // border also for a wide row that was not read ahead: the first line after the mode comes on
    wire outside = hb[1] || P_vb || ((P_wide || P_dv) && !P_ok); reg [11:0] bc=0; reg bk=1; reg [7:0] b0r=0, b1r=0; reg l0=0; reg [1:0] lx=0, lw=0;
    always @(posedge clk) begin
        out_en<=0;
        b0r<=b0; b1r<=b1; l0<=D_k==0; lx<={x2,x1}; lw<={w2,w1};          // from the delay memory to a register first (timing)
        if (dt && l0) begin                                // byte latches first, used by the dot edges from k=3 on
            if (lx[1]) bx<=b1r; else if (lx[0]) bx<=b0r;
            if (lw[1]) bw<=b1r; else if (lw[0]) bw<=b0r;
        end
        if (dt) begin
            if (dot) begin
                q<=qn; sr <= P_row[3] ? 7'd0 : load ? {1'b0,glyph,1'b0} : {sr[5:0],1'b0};
                if (load) begin at<=bx; rb<=bw; end
                cn<=P_v?(P_gfx?vdot(vs0,{P_c1,P_attr}):tdot(ts0[7],s_u0&&P_fl!=2'd3,ta0,P_attr,P_blink,P_t16)):w16?(P_k[0]?wq[3:0]:wq[7:4]):P_full?(P_k[1]?wq[3:0]:wq[7:4]):col; cn8<=P_dv?vs0:P_wide?wq:q; cm8<=P_enh && g1 && g0;
                cnb<=P_gfx?vdot(vs1,{P_c1,P_attr}):tdot(ts1[7],s_u1&&P_fl!=2'd3,ta1,P_attr,P_blink,P_t16); cn8b<=vs1; prb<=cm8 ? c8 : rgb12(pal[pi4b],pal_lo[pi4b]); pr<=cm8 ? (P_dv?c8a:c8) : rgb12(pal[pi4], P_enh?pal_lo[pi4]:pal[pi4]); pm<=cn[0]; hb<={hb[0],!P_pic}; hs<={hs[0],P_sync};
            end
            if (P_k[1:0]==3) side<=!P_h[0];
            hs_d<=hs[1]; out_x <= (hs[1] && !hs_d) ? 10'd0 : out_x+10'd1; out_y<=P_y;
            out_en<=1; out_inside<=!outside; out_mono<=pm; out_pmode4<=P_coco && P_gfx && P_gm==3'd7; out_css<=P_css; out_bpi<=P_bpi; out_moch<=P_moch; out_two<=P_dv;
            // border colour and blanking do not pass the dot clock: they change half a tick after a dot edge, seen one tick on
            bc <= P_coco ? rgb12({re,gh,bl,re,gl,bl},{re,gh,bl,re,gl,bl}) : rgb12(P_bd, P_enh?P_bl:P_bd); bk <= P_blank;
            out_rgb <= bk ? 12'd0 : !outside ? pr : bc; out_rgb2 <= bk ? 12'd0 : !outside ? (P_dv ? prb : pr) : bc;
        end
    end
    // ---- the check: the pair of the count before must be here at the start of each count
    reg need_p=0, chk=0, chk_ok=0; always @(posedge clk) begin chk<=dt0 && D_k==0 && need_p; chk_ok<=got[rf[2:1]]; end   // counted a clock later (timing)
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin late<=0; need_p<=0; end
        else if (w_late) late<=late+16'd1;
        else begin if (chk && !chk_ok) late<=late+16'd1; if (dt0 && D_k==5) need_p<=D_need; end
endmodule
