// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop). GIME-TANG bring-up test T1 (docs/BRINGUP.md, tests A5-A9).
//
// Bare Tang Nano 20K, USB power only. Uses the core's own clock module (CoCoTANG's coco_clocks: 28.63636 MHz on
// pin 10 from the MS5351, x4 = 114.545 MHz core clock, 28.636 MHz pixel clock, 143.18 MHz serial clock) and the
// core's HDMI encoder (hdmi_encoder.v) with the same OSER10 / emulated-LVDS output as coco3_dvi.sv, so a good picture
// here means the real design's clocking and HDMI path work on this board.
//
// Picture (720x480 at 60 Hz in a 912x526 frame, 720x576 at 50 Hz in 912x628, as the core):
//   - eight colour bars (white, yellow, cyan, green, magenta, red, blue, black) over the top two thirds;
//   - a one-pixel white frame round the 720-pixel-wide picture, to check nothing is cut off at the edges;
//   - below the bars, 16 boxes showing the frame counter in binary (white = 1), least significant at the right;
//   - a mode box at the bottom left: green = 60 Hz, yellow = 50 Hz; a box beside it: white while the tone is on.
// Buttons (on the module): S2 toggles 60 / 50 Hz (takes effect at the next frame); S1 toggles a test tone,
//   left channel 1000 Hz, right channel 750 Hz (triangle waves, about -12 dBFS).
// Clock pins (header, for the analyser): pin 73 = clkin / 1024 (27.965 kHz if clkin is 28.63636 MHz);
//   pin 74 = core clock / 4096 (27.965 kHz if the core clock is 114.545 MHz). Nothing else is driven.
module t1_top #(parameter integer DEB_BITS = 18) (
    input clkin, input s1, input s2,
    output clk_div_in, output clk_div_core,
    output tmds_clk_p, output tmds_clk_n, output [2:0] tmds_data_p, output [2:0] tmds_data_n);

    wire clk108, clk108p, clk270, clk135, clk27, board_reset_n, clocks_locked;
    coco_clocks clocks(.clkin(clkin), .button_reset(1'b0), .clk108(clk108), .clk108p(clk108p), .clk270(clk270),
        .clk135(clk135), .clk27(clk27), .board_reset_n(board_reset_n), .clocks_locked(clocks_locked));

    // Clock pins: straight dividers, one on the input clock and one on the core clock.
    reg [9:0] div_in = 0; always @(posedge clkin) div_in <= div_in + 1'b1;
    reg [11:0] div_core = 0; always @(posedge clk108) div_core <= div_core + 1'b1;
    assign clk_div_in = div_in[9];
    assign clk_div_core = div_core[11];

    // Reset into the pixel clock domain.
    reg [2:0] rst_s = 3'b111; always @(posedge clk27) rst_s <= {rst_s[1:0], !board_reset_n};
    wire reset = rst_s[2];

    // Buttons: synchronise, debounce (about 9 ms at 28.636 MHz), toggle on each press.
    reg [1:0] s1_s = 0, s2_s = 0; reg s1_d = 0, s2_d = 0; reg [DEB_BITS-1:0] deb1 = 0, deb2 = 0;
    reg tone_on = 0, mode50 = 0;
    always @(posedge clk27) begin
        s1_s <= {s1_s[0], s1}; s2_s <= {s2_s[0], s2};
        if (s1_s[1] == s1_d) deb1 <= 0; else if (&deb1) begin s1_d <= s1_s[1]; if (s1_s[1]) tone_on <= !tone_on; end
        else deb1 <= deb1 + 1'b1;
        if (s2_s[1] == s2_d) deb2 <= 0; else if (&deb2) begin s2_d <= s2_s[1]; if (s2_s[1]) mode50 <= !mode50; end
        else deb2 <= deb2 + 1'b1;
    end

    // Test tone: triangle waves from phase accumulators at the pixel clock (28,636,364 Hz):
    // increment = f * 2^32 / 28,636,364.
    reg [31:0] ph_l = 0, ph_r = 0;
    always @(posedge clk27) begin ph_l <= ph_l + 32'd149994; ph_r <= ph_r + 32'd112496; end   // 1000.0 Hz, 750.0 Hz
    function [15:0] tri16(input [31:0] ph);   // triangle, peak +-8191
        reg [14:0] r;
        begin r = ph[31] ? ~ph[30:16] : ph[30:16]; tri16 = {2'b00, r[14:1]} - 16'd8192; end
    endfunction
    wire [15:0] aud_l = tone_on ? tri16(ph_l) : 16'd0, aud_r = tone_on ? tri16(ph_r) : 16'd0;

    // Picture.
    wire [9:0] cx, cy; wire active50; wire [29:0] tmds_words;
    reg [15:0] frames = 0; reg [9:0] cy_d = 0;
    always @(posedge clk27) begin cy_d <= cy; if (cy == 0 && cy_d != 0) frames <= frames + 1'b1; end
    wire [9:0] sh = active50 ? 10'd576 : 10'd480;
    wire [9:0] bars_end = active50 ? 10'd384 : 10'd320;
    reg [23:0] rgb;
    always @* begin
        rgb = 24'h000000;
        if (cx < 720 && cy < sh) begin
            if (cx == 0 || cx == 719 || cy == 0 || cy == sh - 1) rgb = 24'hFFFFFF;           // edge frame
            else if (cy < bars_end) case (cx / 90)                                                // colour bars
                0: rgb = 24'hFFFFFF; 1: rgb = 24'hFFFF00; 2: rgb = 24'h00FFFF; 3: rgb = 24'h00FF00;
                4: rgb = 24'hFF00FF; 5: rgb = 24'hFF0000; 6: rgb = 24'h0000FF; default: rgb = 24'h000000;
            endcase
            else if (cy >= bars_end + 20 && cy < bars_end + 60 && cx >= 40 && cx < 680) begin  // frame counter
                if ((cx - 10'd40) % 40 < 34) rgb = frames[15 - (cx - 10'd40) / 40] ? 24'hFFFFFF : 24'h303030;
            end
            else if (cy >= sh - 60 && cy < sh - 20) begin
                if (cx >= 40 && cx < 120) rgb = active50 ? 24'hFFFF00 : 24'h00FF00;               // 50 / 60 Hz
                else if (cx >= 140 && cx < 220) rgb = tone_on ? 24'hFFFFFF : 24'h303030;          // tone on
            end
        end
    end

    // frame_mark held still: the encoder runs on its own count (912 x 526 or 628), the same frame as the core's.
    hdmi_encoder encoder(.clk_pixel(clk27), .reset(reset), .frame_mark(1'b0), .video_50hz(mode50), .rgb(rgb),
        .audio_left(aud_l), .audio_right(aud_r), .cx(cx), .cy(cy), .active_video_50hz(active50),
        .tmds_words(tmds_words));
    wire [2:0] tmds;
    genvar ti;
    generate for (ti = 0; ti < 3; ti = ti + 1) begin: ser
        OSER10 o(.Q(tmds[ti]), .D0(tmds_words[ti*10+0]), .D1(tmds_words[ti*10+1]), .D2(tmds_words[ti*10+2]),
            .D3(tmds_words[ti*10+3]), .D4(tmds_words[ti*10+4]), .D5(tmds_words[ti*10+5]), .D6(tmds_words[ti*10+6]),
            .D7(tmds_words[ti*10+7]), .D8(tmds_words[ti*10+8]), .D9(tmds_words[ti*10+9]),
            .PCLK(clk27), .FCLK(clk135), .RESET(reset));
    end endgenerate
    ELVDS_OBUF obc(.I(clk27), .O(tmds_clk_p), .OB(tmds_clk_n));
    ELVDS_OBUF ob0(.I(tmds[0]), .O(tmds_data_p[0]), .OB(tmds_data_n[0]));
    ELVDS_OBUF ob1(.I(tmds[1]), .O(tmds_data_p[1]), .OB(tmds_data_n[1]));
    ELVDS_OBUF ob2(.I(tmds[2]), .O(tmds_data_p[2]), .OB(tmds_data_n[2]));
endmodule
