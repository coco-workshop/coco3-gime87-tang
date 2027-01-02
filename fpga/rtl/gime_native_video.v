// SPDX-License-Identifier: GPL-3.0-or-later
// Derived from CoCoTANG (https://github.com/lfantoniosi/CoCoTANG, commit 5ae5314), Copyright (c) lfantoniosi,
// GPL-3.0-or-later. Modified for GIME-TANG by Daniel Spears, 2026; the changes are described in the comments.
module gime_native_video #(
    parameter integer USE_CPU_VIDEO_CLOCK=0,
    // GIME-TANG: 1 = one 912-dot, 262-line raster (57 E cycles a line) in
    // every mode, as in a real GIME. CoCoTANG's separate HDMI-paced native
    // raster is the same picture 18 lines later, so it is simply not used.
    parameter integer SINGLE_RASTER=0
) (
    input clk, input reset_n, input video_50hz, input bit_plane,
    input [3:0] hres, input [1:0] cres, input [7:0] vmode,
`ifndef OLD_RENDERER
    input [1:0] dot_width, input live_x5, live_50hz, input [1:0] live_lpf, input lines210, live_full,   // the last: the full-border modes of gime_beam_video.v
    output tick_out, output [9:0] x_out, output last_line_out,
`endif
    input ff99_hr2,   // $FF99 bit 4 as written (HRES bit 2); used for the CoCo-mode /HS phase below
    input hdmi_frame_start, input hdmi_active_50hz,
    input [7:0] active_height,
    input compatibility_mode, input compatibility_css,
    input compatibility_clock_tick,input compatibility_clock_sync,
    input [5:0] compatibility_border_rgb,
    input [5:0] pixel_rgb,
    output wire hs_n, output wire fs_n, output wire hborder_irq_n,
    output wire vborder_irq_n,
    // GIME87 (measured 2026-12-10, fpga/test/gtiming): HBORD and VBORD are also levels, true outside the active
    // picture; enabling the interrupt while its level is true raises it at once (gime_registers).
    output wire hborder_level, output wire vborder_level,
    output wire hblank, output wire vblank,
    output [8:0] debug_raster_y,
    output reg frame_mark,   // toggles at raster line 18, dot 0: HDMI line 0
    output wire trace_line_sample,
    output wire [7:0] trace_active_line,
    output wire [1:0] trace_phase,
    output reg compatibility_sample,
    output reg compatibility_sample_css,
    output reg [7:0] compatibility_sample_y,
    output reg [4:0] compatibility_sample_byte,
    output reg compatibility_border_sample,
    output reg compatibility_border_right,
    output reg [8:0] compatibility_border_y,
    output reg [5:0] compatibility_border_sample_rgb,
    output [7:0] red, output [7:0] green, output [7:0] blue,
    // Raster position for the HDMI renderer's mid-line palette replay: horizontal dot (0 at the /HS fall) and the
    // picture line being drawn (valid inside the active picture).
    output [9:0] raster_hx, output [8:0] raster_line, output raster_line_valid
);
    // 910 GIME dots occupy exactly two 858-dot 27 MHz HDMI lines.  With the
    // 108 MHz system clock the native dot-rate ratio is therefore 35/264.
    // Keeping that exact relationship prevents the CPU-visible raster IRQs
    // from walking horizontally through the independently scanned picture.
    localparam [31:0] RASTER_STEP = 32'd569408543;
    reg [31:0] accumulator=0;
    wire [32:0] sum={1'b0,accumulator}+{1'b0,RASTER_STEP};
    reg raster_tick=0;
    reg [9:0] x=0;
    reg [8:0] y=0;
    reg native_hs_n=1,native_fs_n=1,native_hborder_irq_n=1;
    reg native_vborder_irq_n=1;
    reg native_hblank=1,native_vblank=1;
    // The body is positioned inside the 240 visible raster lines, not the
    // complete 262.5-line field.  The omitted vertical-blank interval is
    // where HDMI is also outside its 480-line visible area.  Centering in
    // all 262 lines delayed HBORD-relative raster effects by 10-11 native
    // lines (most visibly BOINK in the non-standard 225-line mode).
    wire [8:0] live_top=video_50hz ?
        (active_height==8'd225 ? 9'd31 :
         active_height==8'd199 ? 9'd44 : active_height==8'd210 ? 9'd40 : 9'd48) :
        (active_height==8'd225 ? 9'd8 :
         active_height==8'd199 ? 9'd23 : active_height==8'd210 ? 9'd17 : 9'd24);
    wire [8:0] native_top = live_top;
    // Fold the standard-height sums before the mode mux. Cascading the top
    // lookup, an adder and the IRQ comparator was a marginal 108-MHz path.
    wire [8:0] native_bottom=video_50hz ?
        (active_height==8'd225 ? 9'd256 :
         active_height==8'd199 ? 9'd243 : active_height==8'd210 ? 9'd250 : 9'd48+active_height) :
        (active_height==8'd225 ? 9'd233 :
         active_height==8'd199 ? 9'd222 : active_height==8'd210 ? 9'd227 : 9'd24+active_height);
    // XRoar's default CoCo 3 is the 1986 GIME. Its HBORD interrupt position
    // is derived from the mode-dependent horizontal timing, relative to HS
    // falling, rather than from the HDMI picture's fixed right edge. The
    // 1986 GIME uses 80 HS clocks, a mode-dependent back porch/left border,
    // and a 512- or 640-clock active area.
    wire timing_hr2 = compatibility_mode ? 1'b0 : hres[2];
    wire timing_hr0 = compatibility_mode ? 1'b0 : hres[0];
    wire timing_graphics = vmode[7];
    wire [10:0] hb_tbp = timing_hr2 ? 11'd63 :
                              timing_graphics ? 11'd57 : 11'd61;
    wire [10:0] hb_tlb = timing_hr2 ? (timing_hr0 ? 11'd42 : 11'd104) :
                         timing_hr0 ? (timing_graphics ? 11'd48 : 11'd44) :
                                      (timing_graphics ? 11'd110 : 11'd106);
    wire [10:0] hb_taa = timing_hr0 ? 11'd640 : 11'd512;
    wire [10:0] hb_irq_position = 11'd80 + hb_tbp + hb_tlb + hb_taa;
    // 1986 GIME vertical events occur near the start of the left border.
    // XRoar's tHS_VB varies with horizontal resolution and text/graphics.
    wire [9:0] vb_irq_position = timing_hr2 ?
        (timing_hr0 ? 10'd163 : 10'd227) :
        timing_hr0 ? (timing_graphics ? 10'd157 : 10'd161) :
                     (timing_graphics ? 10'd221 : 10'd225);
    // GIME87, measured on a stock CoCo 3 (2026-12-10, fpga/test/gtiming, hardware/REQUIREMENTS.md requirement 8), for
    // the single raster below: HBORD 160 dots before the line end (11.17 us before /HS falls), 7 dots earlier than
    // XRoar's 1986 formula above (9 dots for the 640-dot widths). /FS falls 137 dots (9.6 us) after /HS falls and
    // stays low 4 lines; VBORD at that dot in every width, 28 / 23 / 12 lines before /FS for 192 / 200 / 225 lines.
    // /HS low 72 dots (5.04 us). 263 lines a frame in every mode.
    // Widths measured 2026-12-10 (GTIMING width pass, all 8 hr2/hr0 x text/graphics settings): HBORD depends only on
    // hr0, 64 dots later for the 640-dot widths (XRoar's formula gives 66); hr2 and text/graphics change nothing.
    wire [10:0] hb87_position_c = hb_irq_position - (timing_hr0 ? 11'd9 : 11'd7);
    wire [10:0] hb87_active_start_c = hb87_position_c - hb_taa;   // HBORD level ends where the active picture starts
    // GIME87 horizontal phase (measured 2026-12-10, GPHASE / GRASTER2, fpga/test/gtiming): /HS, HBORD and the picture
    // move together against the CPU clock with the video mode; /FS and VBORD do not. Relative to 128/160-pixel
    // graphics (HRES 0-1): graphics HRES 2-3 4 dots earlier, 4-5 6 earlier, 6-7 8 later; text (attributes or not,
    // CoCo mode included) HRES 0-3 4 earlier, 4-7 6 earlier. Same at both CPU speeds, whenever the mode is written;
    // a mode change makes that one line longer or shorter by the difference. compatibility_x below is the frame dot
    // (fixed to E); hx is the horizontal dot, 0 where /HS falls, HS87_SHIFT + the mode offset later.
    // HS87_SHIFT puts E's fall 1.5 dots after /HS at 1.79 MHz (measured 1.64) and 1 dot at 0.89 MHz for HRES 0-1.
    localparam [9:0] HS87_SHIFT = 10'd14;
    reg [9:0] hs87_dot = HS87_SHIFT;
    // CoCo mode (GCOCO, measured 2026-12-13): the text phase follows $FF99 HRES bit 2 as written, not the VDG mode
    // (hres here is derived from the VDG mode in CoCo mode and never has bit 2 set). HRES 0xx: /HS 165 ns after E falls,
    // 1xx: 25 ns (2 dots earlier); /FS after /HS 9.54-9.58 vs 9.67-9.71 us. HRES 000 inferred from its count only.
    // CoCo mode with $FF98 bit 7 set, and VDG graphics with HRES bit 2 set, are not measured.
    wire hs87_text_hr2 = compatibility_mode ? ff99_hr2 : hres[2];
`ifndef OLD_RENDERER
    // The rule below for every mode, CoCo 1/2 graphics included (those from the die alone). dot_width: 0 = 14.3 MHz dots, 1 = 7.2, 2 = 3.6, 3 = 1.8.
    wire [9:0] hs87_mode_dot = dot_width==2'd0 ? HS87_SHIFT-10'd6 : dot_width==2'd1 ? HS87_SHIFT-10'd4 :
                               dot_width==2'd2 ? HS87_SHIFT : HS87_SHIFT+10'd8;
`else
    // Graphics: what counts is the width of a dot, colours included, not the HRES bits alone. GPHASE (2026-12-10) tried 2
    // colours only, and until 2026-12-25 its result was used for every colour depth, wrong in 24 of the 32 settings (HBORD 12
    // dots late with 160 bytes in 16 colours). Rule and all 32 settings on a real 1987: Luc Dion, gime-measurements
    // section 3 (CC BY 4.0); cause (two flip-flops on the dot clock) and the steps in dots: gime-die.
    // Dot of 1 (640 wide): 6 earlier; 2: 4 earlier; 4: 0; 8 or more, and the impossible settings: 8 later.
    wire gw1 = hres[2] && !cres[1] && hres[1]==cres[0];
    wire gw2 = cres[1] ? hres[2]&&hres[1] : hres[2] ? !hres[1]&&cres[0] : hres[1]&&!cres[0];
    wire gw4 = cres[1] ? hres[2]&&!hres[1] : !hres[2] && hres[1]==cres[0];
    wire [9:0] hs87_mode_dot = vmode[7] ?
        (gw1 ? HS87_SHIFT-10'd6 : gw2 ? HS87_SHIFT-10'd4 : gw4 ? HS87_SHIFT : HS87_SHIFT+10'd8) :
        (hs87_text_hr2 ? HS87_SHIFT-10'd6 : HS87_SHIFT-10'd4);
`endif
    // /FS falls 133 dots after /HS in HRES 0-1 graphics (125-139 in other modes, as /HS moves); VBORD 2 dots before
    // the /FS dot, 28 / 23 / 12 lines earlier (measured 1783.6 us before /FS for 192 lines).
    localparam [9:0] FS87_DOT = HS87_SHIFT + 10'd133;
    wire [9:0] vb87_position = FS87_DOT - 10'd2;
    // Capture after FF98 writes made early in HBORD (BOINK writes at dot 71),
    // at the same left-border point used by XRoar's field trace.
    assign trace_line_sample=raster_tick && x==10'd200;
    assign trace_active_line=y<9'd7 ? y[7:0] :
        y<native_top ? y-9'd7 :
        y<native_bottom ? y-native_top : y-native_bottom;
    assign trace_phase=y<9'd7 ? 2'd0 :
        y>=native_top && y<native_bottom ? 2'd2 : 2'd1;
    reg hdmi_frame_meta=0,hdmi_frame_sync=0,hdmi_frame_prev=0;
    reg hdmi_50_meta=0,hdmi_50_sync=0;
    reg video_50hz_prev=0,standard_60_resync_pending=0;
    // A cold 60 Hz start has a fixed phase relative to HDMI, but it is not
    // necessarily native x/y zero at the HDMI frame marker. Preserve that
    // observed phase before the first 50 Hz field so 50->60 restores the
    // working cold alignment instead of shifting the picture by ~18 rows.
    reg standard_50_seen=0,standard_60_phase_valid=0;
    reg [9:0] standard_60_phase_x=0;
    reg [8:0] standard_60_phase_y=0;
    wire hdmi_frame_rise=hdmi_frame_sync&&!hdmi_frame_prev;
    wire [9:0] line_last_dot = 10'd909;
    wire [9:0] half_line_dot = 10'd454;
    // H50 may change at any point in the field.  Keep the current field's
    // terminal until it wraps; using the live register here can make the
    // terminal unreachable when 50 Hz is cleared below line 262.
    reg native_field_50hz=0;
    wire [8:0] frame_last_line = native_field_50hz ? 9'd312 : 9'd262;
    // The CoCo 3 hires path keeps the HDMI-locked 262.5-line raster above.
    // VDG software counts slow E cycles from FS and needs complete 912-tick
    // lines. Run that clock independently so switching to VDG never changes
    // the native raster cadence or BOINK's border interrupts.
    localparam [31:0] COMPATIBILITY_STEP = 32'd569408471;
    reg [31:0] compatibility_accumulator=0;
    wire [32:0] compatibility_sum=
        {1'b0,compatibility_accumulator}+{1'b0,COMPATIBILITY_STEP};
    reg compatibility_raster_tick=0;
    reg compatibility_clock_started=0;
    reg [9:0] compatibility_x=0;
    reg [8:0] compatibility_y=0;
    // /FS for the current dot, decided a clock ahead (timing): x and y change only at a raster tick, and ticks are 8 clocks apart, so at the next one this
    // is what the live comparison gives (checked at every tick in simulation with -DCHECK_FS)
    wire fs_n_c = !((compatibility_y<9'd4 && !(compatibility_y==9'd0 && compatibility_x<FS87_DOT)) || (compatibility_y==9'd4 && compatibility_x<FS87_DOT));
    reg fs_n_r=1; always @(posedge clk) fs_n_r<=fs_n_c;
`ifdef CHECK_FS
    integer fs_ticks=0, fs_wrong=0; always @(posedge clk) if (reset_n && compatibility_raster_tick && compatibility_clock_started) begin
        fs_ticks=fs_ticks+1; if (fs_n_r!=fs_n_c) fs_wrong=fs_wrong+1; if (fs_ticks%2000000==0) $display("CHECK_FS: %0d ticks, %0d wrong",fs_ticks,fs_wrong); end
`endif
    // hx = compatibility_x - hs87_dot (mod 912), kept as its own register for timing (Gowin, 2026-12-11): each raster
    // tick it advances by 1 - (new - old shift). The new shift is sampled one clock before the tick (hs87_step).
    reg [9:0] hx = 10'd912-HS87_SHIFT;
    reg signed [5:0] hs87_step = 6'sd1;
    wire signed [11:0] hx_sum = $signed({2'b00,hx}) + hs87_step;
    reg [3:0] compatibility_sample_phase=0;
    reg compatibility_hs_n=1,compatibility_fs_n=1;
    reg compatibility_vborder_irq_n=1;
    reg compatibility_hborder_irq_n=1;
    reg compatibility_hblank=1,compatibility_vblank=1;
    reg compatibility_hborder_level=0,compatibility_vborder_level=0;
`ifndef OLD_RENDERER
    // HBORD and VBORD come from the picture latches, not from places in the line and frame, so they follow what software does to
    // the picture: no HBORD while a width change holds the borders open, no picture or no border at all with LPF 10 set at the
    // right time (measured on a 1987, Luc Dion, gime-measurements section 13). These are the latches of gime_beam_video.v once
    // more (from gime-die), at the chip's own time: that module draws 16 dots later. h = count, k = dot of 8, as there.
    // pp follows compatibility_x a clock late (timing): that moves only with a raster tick, and pp is looked at with the next one
    reg [9:0] pp=10'd901; always @(posedge clk) pp <= compatibility_x>=10'd11 ? compatibility_x-10'd11 : compatibility_x+10'd901;
    wire [6:0] ph = pp[9:3]; wire [2:0] pk = pp[2:0];
    reg p_open=0, p_s1=0, p_s2=0; reg [3:0] hb_age=15;
    // The line number is compared with all six places first, one clock ahead (timing): it changes at x = 0, count 112, far from the
    // counts 16-109 where the result is looked at. Only then the mode as it stands now picks one. Order: 60 Hz LPF 0, 1, 3, 50 Hz 0, 1, 3.
    // LPF 10: nothing on a GIME87; 210 lines in the enhanced modes (lines210), as in gime_beam_video.v.
    reg [5:0] y_first=0, y_last=0; reg [1:0] y_first210=0, y_last210=0, y_first240=0, y_last240=0; reg full_r=0, p_full=0;
    always @(posedge clk) begin
        y_first210<={2{lines210}} & {compatibility_y==9'd62, compatibility_y==9'd35}; y_last210<={2{lines210}} & {compatibility_y==9'd272, compatibility_y==9'd245};
        y_first240<={compatibility_y==9'd44, compatibility_y==9'd17}; y_last240<={compatibility_y==9'd284, compatibility_y==9'd257};
        y_first<={compatibility_y==9'd53, compatibility_y==9'd66, compatibility_y==9'd70, compatibility_y==9'd26, compatibility_y==9'd41, compatibility_y==9'd43};
        y_last <={compatibility_y==9'd278,compatibility_y==9'd267,compatibility_y==9'd262,compatibility_y==9'd251,compatibility_y==9'd240,compatibility_y==9'd235};
    end
    wire [2:0] f_sel = live_50hz ? y_first[5:3] : y_first[2:0], l_sel = live_50hz ? y_last[5:3] : y_last[2:0];
    wire v_first_c = live_lpf==0 ? f_sel[0] : live_lpf==1 ? f_sel[1] : live_lpf==3 ? f_sel[2] : full_r ? y_first240[live_50hz] : y_first210[live_50hz];
    wire v_last_c  = live_lpf==0 ? l_sel[0] : live_lpf==1 ? l_sel[1] : live_lpf==3 ? l_sel[2] : full_r ? y_last240[live_50hz] : y_last210[live_50hz];
    // One clock later (timing): a write's data is valid several clocks before it is looked at.
    reg v_first=0, v_last=0, x5_r=0; always @(posedge clk) begin v_first<=v_first_c; v_last<=v_last_c; x5_r<=live_x5; full_r<=live_full; end
    // From the latch to the interrupt level: two flip-flops on the dot clock, as /HS has them, so both move with the dot width.
    wire [3:0] hb_delay = dot_width==0 ? 4'd1 : dot_width==1 ? 4'd3 : dot_width==2 ? 4'd7 : 4'd15;
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin p_open<=0; p_full<=0; p_s1<=0; p_s2<=0; hb_age<=15; compatibility_hborder_level<=1; compatibility_vborder_level<=1; end
        else if (compatibility_raster_tick && compatibility_clock_started) begin
            if (pk==4) begin
                p_s1<=!p_open && (full_r ? ph==7'd15 : {ph[6],ph[4:0]}==(x5_r?6'd19:6'd27)); p_s2<=p_s1;
                if (ph==(p_full?7'd105:x5_r||full_r?7'd101:7'd93)) begin p_open<=0; p_full<=0; end else if (p_s2) begin p_open<=1; p_full<=full_r; end
            end
            if (compatibility_hborder_level==!p_open) hb_age<=1;
            else if (hb_age>=hb_delay) begin compatibility_hborder_level<=!p_open; hb_age<=1; end
            else hb_age<=hb_age+1'b1;
            // The vertical latch is open for the visible part of the line, counts 17 to 110. Looked at once a count, when a write's data
            // is valid, and first 2 dots before it opens: VBORD's measured place.
            if ((ph==16 && pk==6) || (pk==4 && ph>=17 && ph<110)) compatibility_vborder_level <= v_last ? 1'b1 : v_first ? 1'b0 : compatibility_vborder_level;
        end
`endif
    // CSS capture is timed against the CPU-visible compatibility raster,
    // independently of HDMI scanout. Align the corrected Dragonfire raster
    // writes with the picture: two lines and one slow E cycle after the old
    // capture origin (one E cycle = 16 master ticks = eight VDG pixels).
    // 60 Hz rows: GIME87 VBORD (= picture end) 28 / 23 / 12 lines before /FS (line 0) in a 263-line frame; 192 lines
    // was one line early (234) before 2026-12-10. 50 Hz rows: GIME87 picture lines 70-262 (192 lines and CoCo mode),
    // 66-267 (200), 53-278 (225) after /FS in a 314-line frame (test/gtiming GVPOS, 2026-12-14); before: 66/62/49.
    wire [8:0] compatibility_top_c=video_50hz ?
        (active_height==8'd225 ? 9'd53 :
         active_height==8'd199 ? 9'd66 : active_height==8'd210 ? 9'd62 : 9'd70) :
        (active_height==8'd225 ? 9'd26 :
         active_height==8'd199 ? 9'd41 : active_height==8'd210 ? 9'd35 : 9'd43);
    wire [8:0] compatibility_bottom_c=video_50hz ?
        (active_height==8'd225 ? 9'd278 :
         active_height==8'd199 ? 9'd267 : active_height==8'd210 ? 9'd272 : 9'd70+active_height) :
        (active_height==8'd225 ? 9'd251 :
         active_height==8'd199 ? 9'd240 : active_height==8'd210 ? 9'd245 : 9'd43+active_height);
    reg compatibility_field_50hz=0;
    wire [8:0] compatibility_last_line_c=
        compatibility_field_50hz?9'd313:9'd262;   // 263 / 314 lines (GIME87, measured; 50 Hz was 312 before 2026-12-14)
    localparam [9:0] COMPATIBILITY_SAMPLE_START=10'd246;
    localparam [9:0] COMPATIBILITY_SAMPLE_END=COMPATIBILITY_SAMPLE_START+10'd512;
    // The values above follow mode registers; they are registered here (timing, Gowin 2026-12-11). At 0.89 and
    // 1.79 MHz a mode write lands at least 3 clocks before the next raster tick (measured in sim), so the one-clock
    // delay never changes which tick sees it. (In turbo, which a GIME87 does not have, it can move by one dot.)
    reg [8:0] compatibility_top=0,compatibility_bottom=0,compatibility_last_line=262;
    reg [10:0] hb87_position=0,hb87_active_start=0;
    always @(posedge clk) begin
        compatibility_top<=compatibility_top_c; compatibility_bottom<=compatibility_bottom_c;
        compatibility_last_line<=compatibility_last_line_c;
        hb87_position<=hb87_position_c; hb87_active_start<=hb87_active_start_c;
    end
`ifndef OLD_RENDERER
    assign tick_out=compatibility_raster_tick&&compatibility_clock_started, x_out=compatibility_x, last_line_out=compatibility_y==compatibility_last_line;
`endif
    assign raster_hx=hx;
    assign raster_line=compatibility_y-compatibility_top;
    assign raster_line_valid=compatibility_y>=compatibility_top && compatibility_y<compatibility_bottom;
    assign hs_n=(SINGLE_RASTER||compatibility_mode)?compatibility_hs_n:native_hs_n;
    assign fs_n=(SINGLE_RASTER||compatibility_mode)?compatibility_fs_n:native_fs_n;
    assign hborder_irq_n=(SINGLE_RASTER||compatibility_mode)?
        compatibility_hborder_irq_n:native_hborder_irq_n;
    // VBORD phase (GIME-TANG, 2026-12-16): GRACEX puts the GIME87's VBORD /IRQ 229 ns after the CPU's E fall at
    // 1.79 MHz (240 ns at 0.89 MHz); at the raster tick ours came 13 clocks (113 ns) after it. The single raster's
    // VBORD event and level are delayed by VB87_DELAY clocks (13 = 113.5 ns), both by the same amount, so enabling
    // VBORD while the level is active still matches the event. The frame dot itself (vb87_position) is unchanged.
    localparam integer VB87_DELAY = 13;
    reg [VB87_DELAY-1:0] vb87_irq_d = {VB87_DELAY{1'b1}}, vb87_level_d = {VB87_DELAY{1'b0}};
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin vb87_irq_d <= {VB87_DELAY{1'b1}}; vb87_level_d <= {VB87_DELAY{1'b0}}; end
        else begin
            vb87_irq_d <= {vb87_irq_d[VB87_DELAY-2:0], compatibility_vborder_irq_n};
            vb87_level_d <= {vb87_level_d[VB87_DELAY-2:0], compatibility_vborder_level};
        end
    assign vborder_irq_n=SINGLE_RASTER ? vb87_irq_d[VB87_DELAY-1] : compatibility_mode ?
        compatibility_vborder_irq_n:native_vborder_irq_n;
    assign hborder_level=compatibility_hborder_level;   // single raster (GIME-TANG) only
    assign vborder_level=vb87_level_d[VB87_DELAY-1];
    assign hblank=(SINGLE_RASTER||compatibility_mode)?compatibility_hblank:native_hblank;
    assign vblank=(SINGLE_RASTER||compatibility_mode)?compatibility_vblank:native_vblank;
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            accumulator<=0; raster_tick<=0; x<=0; y<=0;
            native_field_50hz<=0;
            hdmi_frame_meta<=0;hdmi_frame_sync<=0;hdmi_frame_prev<=0;
            hdmi_50_meta<=0;hdmi_50_sync<=0;
            video_50hz_prev<=0;standard_60_resync_pending<=0;
            standard_50_seen<=0;standard_60_phase_valid<=0;
            standard_60_phase_x<=0;standard_60_phase_y<=0;
            native_hs_n<=1; native_fs_n<=1;native_hborder_irq_n<=1;
            native_vborder_irq_n<=1;
            native_hblank<=1; native_vblank<=1;
        end else begin
            hdmi_frame_meta<=hdmi_frame_start;
            hdmi_frame_sync<=hdmi_frame_meta;
            hdmi_frame_prev<=hdmi_frame_sync;
            hdmi_50_meta<=hdmi_active_50hz;
            hdmi_50_sync<=hdmi_50_meta;
            video_50hz_prev<=video_50hz;
            if(video_50hz)standard_50_seen<=1'b1;
            if(hdmi_frame_rise&&!video_50hz&&!standard_50_seen)begin
                standard_60_phase_x<=x;
                standard_60_phase_y<=y;
                standard_60_phase_valid<=1'b1;
            end
            if(video_50hz_prev&&!video_50hz)
                standard_60_resync_pending<=1'b1;
            accumulator<=sum[31:0];
            raster_tick<=sum[32];
            if(standard_60_resync_pending&&
                        !video_50hz&&!hdmi_50_sync&&hdmi_frame_rise)begin
                // Finish the 50 Hz field using its latched terminal, then
                // realign this independent raster to the first 480p field.
                // The working cold-start 60 Hz timing is unchanged.
                x<=standard_60_phase_valid ? standard_60_phase_x : 10'd0;
                y<=standard_60_phase_valid ? standard_60_phase_y : 9'd18;
                native_field_50hz<=1'b0;
                standard_60_resync_pending<=1'b0;
            end else if (raster_tick) begin
                // VBORD is the end of the active picture, independent of
                // FS, which remains the external/PIA frame-sync signal.
                native_vborder_irq_n<=!(y==native_bottom && x==vb_irq_position);
                native_hs_n<=x>=10'd64; native_fs_n<=y>=9'd3;
                native_hblank<=x<10'd200 || x>=10'd840;
                native_vblank<=y<native_top || y>=native_bottom;
                // GIME interrupt bits 4/3 are border events, not the raw
                // HSYNC/FSYNC pins. Match the XRoar 1986-GIME HBORD point;
                // its location changes with HRES and graphics/text mode.
                if(x==hb_irq_position)native_hborder_irq_n<=1'b0;
                else if(x==10'd200)native_hborder_irq_n<=1'b1;
                // A 480p frame is 525 HDMI lines, or 262.5 native line
                // periods.  End the final native row after a half-line so
                // FS/HBORD timing has the same frame cadence as scanout.
                // Wrapping at 262 complete lines made the interrupt raster
                // gain half a line on the displayed image every frame.
                if ((y==frame_last_line && x==half_line_dot) ||
                    x>=line_last_dot) begin
                    x<=0;
                    y<=y==frame_last_line ? 0 : y+1'b1;
                    if (y==frame_last_line) begin
                        native_field_50hz<=video_50hz;
                    end
                end else x<=x+1'b1;
            end
        end
    end
    always @(posedge clk) hs87_step<=6'sd1-($signed({1'b0,hs87_mode_dot})-$signed({1'b0,hs87_dot}));
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            hx<=10'd912-HS87_SHIFT; hs87_dot<=HS87_SHIFT;   // constants: a later mode is taken up by hs87_step
            compatibility_accumulator<=0;
            compatibility_raster_tick<=0;
            compatibility_clock_started<=0;
            compatibility_x<=0;compatibility_y<=0;
            compatibility_field_50hz<=0;
            compatibility_hs_n<=1;compatibility_fs_n<=1;
            compatibility_hborder_irq_n<=1;
            compatibility_vborder_irq_n<=1;
            compatibility_hblank<=1;compatibility_vblank<=1;
            compatibility_sample<=0;compatibility_sample_css<=0;
            compatibility_sample_y<=0;compatibility_sample_byte<=0;
            compatibility_sample_phase<=0;
            compatibility_border_sample<=0;
            compatibility_border_right<=0;
            compatibility_border_y<=0;
            compatibility_border_sample_rgb<=0;
        end else begin
            compatibility_sample<=0;
            compatibility_border_sample<=0;
            compatibility_accumulator<=compatibility_sum[31:0];
            compatibility_raster_tick<=USE_CPU_VIDEO_CLOCK ?
                compatibility_clock_tick : compatibility_sum[32];
            // CPU release can land on either fast E cycle. Start on the
            // video tick following the fixed slow-E boundary, so HS/FS and
            // CSS retain their phase across CPU speed changes and reloads.
            if(USE_CPU_VIDEO_CLOCK&&!compatibility_clock_started)begin
                compatibility_raster_tick<=0;
                if(compatibility_clock_sync)compatibility_clock_started<=1;
            end else if (compatibility_raster_tick) begin
                // LPF 10 (active_height 0): no VBORD at all; /HS and /FS continue (GIME87, measured). Modelled as the
                // zero-lines case (all border); the infinite-lines case (set during the picture) is not modelled.
                compatibility_vborder_irq_n<=
                    !(active_height!=8'd0 && compatibility_y==compatibility_bottom &&
                      compatibility_x==vb87_position);
                hs87_dot<=hs87_dot+10'd1-{{4{hs87_step[5]}},hs87_step};   // = the mode's shift sampled for hs87_step
                hx<=hx_sum<0 ? hx_sum+12'sd912 : hx_sum>=12'sd912 ? hx_sum-12'sd912 : hx_sum;
                compatibility_hs_n<=hx>=10'd72;
                compatibility_fs_n<=fs_n_r;
                compatibility_hblank<=hx<10'd200 || hx>=10'd840;
                compatibility_vblank<=compatibility_y<live_top ||
                                      compatibility_y>=live_top+active_height;
                // HBORD falls at hb87_position and the level ends where the picture starts; as a level, a mode
                // change that moves hx across the point cannot skip or repeat it.
                compatibility_hborder_irq_n<=!(hx>=hb87_position || hx<hb87_active_start);
`ifdef OLD_RENDERER
                compatibility_hborder_level<=hx>=hb87_position || hx<hb87_active_start;
                compatibility_vborder_level<=active_height!=8'd0 &&
                    (compatibility_y>compatibility_bottom ||
                     (compatibility_y==compatibility_bottom && compatibility_x>=vb87_position) ||
                     compatibility_y<compatibility_top ||
                     (compatibility_y==compatibility_top && compatibility_x<vb87_position));
`endif
                if(compatibility_mode&&
                   (hx==10'd200||hx==10'd840))begin
                    compatibility_border_sample<=1;
                    compatibility_border_right<=hx==10'd840;
                    compatibility_border_y<=compatibility_y;
                    compatibility_border_sample_rgb<=compatibility_border_rgb;
                end
                if(hx==COMPATIBILITY_SAMPLE_START)begin
                    compatibility_sample_phase<=0;
                    compatibility_sample_byte<=0;
                    if(compatibility_mode&&compatibility_y>=compatibility_top&&
                       compatibility_y<compatibility_bottom)begin
                        compatibility_sample<=1;
                        compatibility_sample_css<=compatibility_css;
                        compatibility_sample_y<=compatibility_y-compatibility_top;
                    end
                end else if(hx>COMPATIBILITY_SAMPLE_START&&
                            hx<COMPATIBILITY_SAMPLE_END)begin
                    if(compatibility_sample_phase==4'd15)begin
                        compatibility_sample_phase<=0;
                        compatibility_sample_byte<=
                            compatibility_sample_byte+1'b1;
                        if(compatibility_mode&&compatibility_y>=compatibility_top&&
                           compatibility_y<compatibility_bottom)begin
                            compatibility_sample<=1;
                            compatibility_sample_css<=compatibility_css;
                            compatibility_sample_y<=compatibility_y-compatibility_top;
                        end
                    end else compatibility_sample_phase<=
                        compatibility_sample_phase+1'b1;
                end
                if(compatibility_x==10'd911)begin
                    compatibility_x<=0;
                    compatibility_y<=compatibility_y==compatibility_last_line?
                                     0:compatibility_y+1'b1;
                    if(compatibility_y==compatibility_last_line)
                        compatibility_field_50hz<=video_50hz;
                end else compatibility_x<=compatibility_x+1'b1;
            end
        end
    end
    initial frame_mark=1'b0;
    always @(posedge clk)
        if(compatibility_clock_started&&compatibility_raster_tick&&
           compatibility_y==9'd18&&compatibility_x==10'd0) frame_mark<=!frame_mark;
    assign red={4{pixel_rgb[5:4]}};
    assign green={4{pixel_rgb[3:2]}};
    assign blue={4{pixel_rgb[1:0]}};
    assign debug_raster_y=(SINGLE_RASTER||compatibility_mode)?compatibility_y:y;
endmodule
