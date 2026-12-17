// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop). GIME-TANG bring-up test T3 (docs/BRINGUP.md, tests A11-A12).
//
// BARE TANG NANO 20K ONLY (USB power, nothing on the header pins but the analyser): this test drives every header
// pin. Never load it with the Tang on the carrier board.
//
// The 34 header I/O pins (J6 and J5 on Sipeed's schematic, Tang_Nano_20K_3921 rev 1.31) are tested two ways.
//
// Self test (always running, results on HDMI):
//   1. Watch: every pin released (input, weak pull-down) for 10 ms; a pin that changes by itself (something else on the
//      module driving it, e.g. the BL616 on 75, 76, 86) is marked blue.
//   2. Sweep: for each pin in turn, drive it low for 20 us and read all pins, drive it high for 20 us and read all
//      pins, then release it. The pin must follow (else yellow: something holds it); no other pin may go low and
//      high with it (else red: the two are joined, e.g. a solder bridge). Pins marked blue are left out of the
//      joined check. Repeats every ~12 ms; marks stay until S1 clears them.
//   The module's own parts on some pins (LEDs on 15-20, HDMI CEC on 25 and hot-plug on 26, HDMI DDC on 52-53,
//   RGB LED on 79, TF slot on 80 and 85, the amplifier on 51 and 54-56) are light loads and must not fail this.
//   The six LEDs flicker during the sweep and the RGB LED may change colour: expected.
//
// Picture: two rows of 20 boxes, top = J6 pins 1-20, bottom = J5 pins 1-20, each labelled with its FPGA pin number
//   (as on the Tang's silkscreen); power and ground pins are dark. Box colours: grey = not swept yet, green = good,
//   red = joined to another pin, yellow = doesn't follow its own drive, blue = changed while released (a box can be
//   half blue). Below: the first joined pair found (two FPGA pin numbers), and the sweep count (hex).
// Buttons: S1 clears the marks. S2 switches to identify mode (magenta bar on screen): every pin sends, over and over,
//   a burst of pulses (5 us high, 5 us low) whose count is its J6/J5 pin number (J6 pins 1-20, J5 pins 21-40, e.g.
//   J5 pin 3 = FPGA 76 sends 23 pulses), then stays low for 500 us. On the analyser this checks the pin map itself.
module t3_top #(parameter integer DEB_BITS = 18, parameter integer T_STEP = 573, parameter integer T_WATCH = 286364)
    (input clkin, input s1, input s2, inout [33:0] hp,
     output tmds_clk_p, output tmds_clk_n, output [2:0] tmds_data_p, output [2:0] tmds_data_n);

    // hp[0..17] = J6 I/O pins in J6 order, hp[18..33] = J5 I/O pins in J5 order (see t3.cst).
    wire clk108, clk108p, clk270, clk135, clk27, board_reset_n, clocks_locked;
    coco_clocks clocks(.clkin(clkin), .button_reset(1'b0), .clk108(clk108), .clk108p(clk108p), .clk270(clk270),
        .clk135(clk135), .clk27(clk27), .board_reset_n(board_reset_n), .clocks_locked(clocks_locked));
    reg [2:0] rst_s = 3'b111; always @(posedge clk27) rst_s <= {rst_s[1:0], !board_reset_n};
    wire reset = rst_s[2];

    // Box b (0-39: J6 1-20 then J5 1-20) -> I/O index (63 = power or ground) and FPGA pin number in BCD for the label.
    function [5:0] box_io(input [5:0] b);
        case (b)
            0: box_io = 0;  1: box_io = 1;  2: box_io = 2;  3: box_io = 3;  4: box_io = 4;  5: box_io = 5;
            6: box_io = 6;  7: box_io = 7;  8: box_io = 8;  9: box_io = 9;  10: box_io = 10; 11: box_io = 11;
            12: box_io = 12; 13: box_io = 13; 14: box_io = 14; 15: box_io = 15; 16: box_io = 16; 17: box_io = 17;
            22: box_io = 18; 23: box_io = 19; 24: box_io = 20; 25: box_io = 21; 26: box_io = 22; 27: box_io = 23;
            28: box_io = 24; 29: box_io = 25; 30: box_io = 26; 31: box_io = 27; 32: box_io = 28; 33: box_io = 29;
            36: box_io = 30; 37: box_io = 31; 38: box_io = 32; 39: box_io = 33;
            default: box_io = 63;
        endcase
    endfunction
    function [7:0] io_pin(input [5:0] i);   // BCD FPGA pin number of I/O index i
        case (i)
            0: io_pin = 8'h73; 1: io_pin = 8'h74; 2: io_pin = 8'h75; 3: io_pin = 8'h85; 4: io_pin = 8'h77;
            5: io_pin = 8'h15; 6: io_pin = 8'h16; 7: io_pin = 8'h27; 8: io_pin = 8'h28; 9: io_pin = 8'h25;
            10: io_pin = 8'h26; 11: io_pin = 8'h29; 12: io_pin = 8'h30; 13: io_pin = 8'h31; 14: io_pin = 8'h17;
            15: io_pin = 8'h20; 16: io_pin = 8'h19; 17: io_pin = 8'h18;
            18: io_pin = 8'h76; 19: io_pin = 8'h80; 20: io_pin = 8'h42; 21: io_pin = 8'h41; 22: io_pin = 8'h56;
            23: io_pin = 8'h54; 24: io_pin = 8'h51; 25: io_pin = 8'h48; 26: io_pin = 8'h55; 27: io_pin = 8'h49;
            28: io_pin = 8'h86; 29: io_pin = 8'h79; 30: io_pin = 8'h72; 31: io_pin = 8'h71; 32: io_pin = 8'h53;
            33: io_pin = 8'h52;
            default: io_pin = 8'h00;
        endcase
    endfunction
    function [5:0] io_pos(input [5:0] i);   // header pin number: J6 1-20, J5 21-40
        if (i < 18) io_pos = i + 6'd1;      // J6 pins 1-18
        else if (i < 30) io_pos = i + 6'd5; // J5 pins 3-14 -> 23-34
        else io_pos = i + 6'd7;             // J5 pins 17-20 -> 37-40
    endfunction

    // Buttons.
    reg [1:0] s1_s = 0, s2_s = 0; reg s1_d = 0, s2_d = 0; reg [DEB_BITS-1:0] deb1 = 0, deb2 = 0;
    reg clear_p = 0, ident = 0;
    always @(posedge clk27) begin
        s1_s <= {s1_s[0], s1}; s2_s <= {s2_s[0], s2}; clear_p <= 0;
        if (s1_s[1] == s1_d) deb1 <= 0; else if (&deb1) begin s1_d <= s1_s[1]; if (s1_s[1]) clear_p <= 1; end
        else deb1 <= deb1 + 1'b1;
        if (s2_s[1] == s2_d) deb2 <= 0; else if (&deb2) begin s2_d <= s2_s[1]; if (s2_s[1]) ident <= !ident; end
        else deb2 <= deb2 + 1'b1;
    end

    // Pins.
    reg [33:0] oe = 0, od = 0;
    genvar gi;
    generate for (gi = 0; gi < 34; gi = gi + 1) begin: pins
        assign hp[gi] = oe[gi] ? od[gi] : 1'bz;
    end endgenerate
    reg [33:0] in_a = 0, in_b = 0; always @(posedge clk27) begin in_a <= hp; in_b <= in_a; end

    // Self test.
    reg [33:0] good = 0, joined = 0, stuck = 0, active = 0, swept = 0;
    reg [5:0] fj_a = 63, fj_b = 63;                        // first joined pair (I/O indices)
    reg [15:0] sweeps = 0;
    reg [1:0] ph = 0; localparam P_WATCH = 0, P_LOW = 1, P_HIGH = 2, P_REL = 3;
    reg [5:0] cur = 0; reg [18:0] t = 0; reg [33:0] lowv = 0, watch_ref = 0; reg watch_armed = 0;
    // Identify mode.
    reg [8:0] id_t = 0; reg [5:0] id_n = 0; reg [14:0] id_gap = 0; reg id_hi = 0;
    wire [33:0] id_out;
    generate for (gi = 0; gi < 34; gi = gi + 1) begin: idp
        assign id_out[gi] = id_hi && (id_n < io_pos(gi));
    end endgenerate

    integer k;
    always @(posedge clk27) begin
        if (reset || ident) begin
            ph <= P_WATCH; t <= 0; cur <= 0; watch_armed <= 0;
            oe <= ident ? {34{1'b1}} : 34'd0; od <= ident ? id_out : 34'd0;
        end else case (ph)
            P_WATCH: begin                                 // everything released; 1 ms to settle, then watch
                oe <= 0; t <= t + 1'b1;
                if (t == T_STEP * 50) begin watch_ref <= in_b; watch_armed <= 1; end
                else if (watch_armed) active <= active | (in_b ^ watch_ref);
                if (t == T_WATCH) begin t <= 0; ph <= P_LOW; cur <= 0; watch_armed <= 0; end
            end
            P_LOW: begin
                oe <= 34'd1 << cur; od <= 0; t <= t + 1'b1;
                if (t == T_STEP) begin lowv <= in_b; t <= 0; ph <= P_HIGH; end
            end
            P_HIGH: begin
                od <= 34'd1 << cur; t <= t + 1'b1;
                if (t == T_STEP) begin
                    t <= 0; ph <= P_REL; swept[cur] <= 1;
                    if (!(in_b[cur] && !lowv[cur])) stuck[cur] <= 1;
                    // pin k is joined to cur if it went low and high with it; pins that change by themselves
                    // (marked in the watch) are left out, or they would look joined to whatever is being driven
                    if (!active[cur]) for (k = 0; k < 34; k = k + 1)
                        if (k != cur && !active[k] && !lowv[k] && in_b[k]) begin
                            joined[k] <= 1; joined[cur] <= 1;
                        end
                    if (fj_a == 63 && !active[cur]) for (k = 33; k >= 0; k = k - 1)
                        if (k != cur && !active[k] && !lowv[k] && in_b[k]) begin
                            fj_a <= cur; fj_b <= k[5:0];
                        end
                end
            end
            default: begin                                 // P_REL: release, let it settle
                oe <= 0; od <= 0; t <= t + 1'b1;
                if (t == T_STEP) begin
                    t <= 0;
                    if (cur == 33) begin ph <= P_WATCH; sweeps <= sweeps + 1'b1; end
                    else begin cur <= cur + 1'b1; ph <= P_LOW; end
                end
            end
        endcase
        if (clear_p) begin joined <= 0; stuck <= 0; active <= 0; swept <= 0; fj_a <= 63; fj_b <= 63; sweeps <= 0; end
        // identify pulse train: 5 us high / 5 us low (143 clocks each), burst of up to 40, then 500 us low
        if (id_gap != 0) id_gap <= id_gap - 1'b1;
        else if (id_t == 142) begin
            id_t <= 0; id_hi <= !id_hi;
            if (id_hi) begin if (id_n == 39) begin id_n <= 0; id_gap <= 15'd14318; end else id_n <= id_n + 1'b1; end
        end else id_t <= id_t + 1'b1;
    end

    // ---------------------------------------------------------------- picture
    wire [9:0] cx, cy; wire active50; wire [29:0] tmds_words;
    // Boxes: 20 per row, 34 px wide on a 34 px pitch from x = 20; row 0 y 100-179, row 1 y 240-319.
    // Labels: two digits, font pixels 2 x 2 (10 x 14), above each box (y 80-93 and 220-233).
    wire [9:0] bx_x = (cx < 20) ? 10'd0 : cx - 10'd20;
    wire [4:0] col = bx_x / 34; wire [5:0] cin = bx_x % 34;
    wire in_cols = cx >= 20 && col < 20;
    wire [1:0] rowsel = (cy >= 80 && cy < 180) ? 2'd1 : (cy >= 220 && cy < 320) ? 2'd2 : 2'd0;
    wire [5:0] box = (rowsel == 2) ? col + 6'd20 : {1'b0, col};
    wire [5:0] io = box_io(box);
    wire [9:0] ylab = (rowsel == 1) ? cy - 10'd80 : cy - 10'd220;   // 0-13 label, 20-99 box
    wire [7:0] lab = io_pin(io);
    // label digits at x 6-15 and 18-27 inside the 34-px cell
    wire lab_d1 = cin >= 6 && cin < 16, lab_d2 = cin >= 18 && cin < 28;
    wire [5:0] lx = lab_d1 ? cin - 6'd6 : cin - 6'd18;
    wire lab_on;
    bu_hex_pixel lf(.digit(lab_d1 ? lab[7:4] : lab[3:0]), .px(lx[3:1]), .py(ylab[3:1]), .lit(lab_on));
    // first joined pair and sweep count, 8 x 8 font pixels, at y 380
    wire [9:0] fx = (cx < 120) ? 10'd0 : cx - 10'd120;
    wire [3:0] fd = fx / 48; wire [5:0] fxin = fx % 48; wire [9:0] fy = cy - 10'd380;
    wire [7:0] pa = io_pin(fj_a), pb = io_pin(fj_b);
    reg [3:0] fnib;
    always @* case (fd)
        0: fnib = pa[7:4]; 1: fnib = pa[3:0]; 3: fnib = pb[7:4]; 4: fnib = pb[3:0];
        6: fnib = sweeps[15:12]; 7: fnib = sweeps[11:8]; 8: fnib = sweeps[7:4]; default: fnib = sweeps[3:0];
    endcase
    wire f_on;
    bu_hex_pixel ff(.digit(fnib), .px(fxin[5:3]), .py(fy[5:3]), .lit(f_on));
    wire f_show = cx >= 120 && fd <= 9 && fd != 2 && fd != 5 && fxin < 40 && cy >= 380 && cy < 436 &&
                  (fd >= 6 || fj_a != 63);
    reg [23:0] rgb;
    always @* begin
        rgb = 24'h000000;
        if (cx < 720 && cy < 480) begin
            if (cx == 0 || cx == 719 || cy == 0 || cy == 479) rgb = 24'hFFFFFF;
            else if (ident && cy >= 20 && cy < 50 && cx >= 20 && cx < 700) rgb = 24'hFF00FF;
            else if (in_cols && rowsel != 0 && cin < 32) begin
                if (ylab < 14) begin if (io != 63 && (lab_d1 || lab_d2) && lab_on) rgb = 24'hFFFFFF; end
                else if (ylab >= 20) begin
                    if (io == 63) rgb = 24'h202020;
                    else if (active[io] && ylab >= 60) rgb = 24'h2040FF;
                    else if (joined[io]) rgb = 24'hFF0000;
                    else if (stuck[io]) rgb = 24'hFFFF00;
                    else if (swept[io]) rgb = 24'h00C000;
                    else rgb = 24'h606060;
                end
            end
            else if (f_show && f_on) rgb = (fd >= 6) ? 24'hFFFFFF : 24'hFF4040;
        end
    end

    hdmi_encoder encoder(.clk_pixel(clk27), .reset(reset), .frame_mark(1'b0), .video_50hz(1'b0), .rgb(rgb),
        .audio_left(16'd0), .audio_right(16'd0), .cx(cx), .cy(cy), .active_video_50hz(active50),
        .tmds_words(tmds_words));
    wire [2:0] tmds;
    generate for (gi = 0; gi < 3; gi = gi + 1) begin: ser
        OSER10 o(.Q(tmds[gi]), .D0(tmds_words[gi*10+0]), .D1(tmds_words[gi*10+1]), .D2(tmds_words[gi*10+2]),
            .D3(tmds_words[gi*10+3]), .D4(tmds_words[gi*10+4]), .D5(tmds_words[gi*10+5]), .D6(tmds_words[gi*10+6]),
            .D7(tmds_words[gi*10+7]), .D8(tmds_words[gi*10+8]), .D9(tmds_words[gi*10+9]),
            .PCLK(clk27), .FCLK(clk135), .RESET(reset));
    end endgenerate
    ELVDS_OBUF obc(.I(clk27), .O(tmds_clk_p), .OB(tmds_clk_n));
    ELVDS_OBUF ob0(.I(tmds[0]), .O(tmds_data_p[0]), .OB(tmds_data_n[0]));
    ELVDS_OBUF ob1(.I(tmds[1]), .O(tmds_data_p[1]), .OB(tmds_data_n[1]));
    ELVDS_OBUF ob2(.I(tmds[2]), .O(tmds_data_p[2]), .OB(tmds_data_n[2]));
endmodule
