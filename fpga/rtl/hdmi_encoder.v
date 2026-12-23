// SPDX-License-Identifier: MIT
// Copyright (c) 2019 Sameer Puri (hdl-util/hdmi); GIME-TANG changes Copyright (c) 2026 Daniel Spears.
// Full text: fpga/HDMI_CORE_LICENSE.txt
// HDMI (video and audio) for the CoCo 3 line cache: 720x480 in a 912x526 frame (2026-12-10: was 524; a GIME87 frame
// is 263 lines, measured) (50 Hz: 720x576 in 912x628, a 314-line GIME87 frame, measured 2026-12-14; was 624) at
// 28.63636 MHz, exactly two lines per GIME line, locked to the GIME raster by frame_mark. Replaces dvi_encoder.v:
// the frame, sync and video timing are unchanged; the blanking now carries HDMI data islands (Sameer Puri's
// scheduling, hdl-util/hdmi, MIT / Apache-2.0, as carried in CoCoTANG) with 48 kHz stereo audio.
// AUDIO=0 gives the old video-only (DVI) output.
module hdmi_encoder #(
    parameter AUDIO = 1,
    parameter [7:0] VIDEO_ID_CODE = 8'd2,   // ASSUMED: as CoCoTANG; our frame is 912 wide, not VIC 2's 858 (test on TVs)
    parameter [15:0] RATE_NUM = 16'd22,      // 48 kHz from 315/11 MHz: one sample every 13125/22 pixels, exactly
    parameter [15:0] RATE_DEN = 16'd13125
) (
    input clk_pixel, reset, frame_mark, video_50hz, input [23:0] rgb,
    input [15:0] audio_left, audio_right,   // signed PCM, already in this clock domain
    output reg [9:0] cx, cy, output reg active_video_50hz,
    output [29:0] tmds_words);
    wire p = active_video_50hz;
    wire [9:0] fw = 10'd912, sw = 10'd720, fh = p ? 10'd628 : 10'd526, sh = p ? 10'd576 : 10'd480;
    wire [9:0] h0 = 10'd752, h1 = 10'd816;
    wire [9:0] v0 = p ? 10'd581 : 10'd489, v1 = p ? 10'd586 : 10'd495;
    wire hsync = !(cx >= h0 && cx < h1);
    wire vsync = !((cy == v0) ? cx >= h0 : (cy == v1) ? cx < h0 : (cy > v0 && cy < v1));
    // Realign only when really out of step, so clock-crossing jitter of a
    // pixel or two never disturbs a running picture.
    reg [2:0] fm = 0;
    always @(posedge clk_pixel) fm <= {fm[1:0], frame_mark};
    wire mark = fm[2] ^ fm[1];
    wire in_step = (cy == 0 && cx < 10'd32) || (cy == fh - 1 && cx > fw - 10'd32);
    always @(posedge clk_pixel)
        if (reset) begin cx <= 0; cy <= 0; active_video_50hz <= 0; end
        else if (mark && !in_step) begin cx <= 0; cy <= 0; active_video_50hz <= video_50hz; end
        else if (cx == fw - 1) begin
            cx <= 0;
            if (cy == fh - 1) begin cy <= 0; active_video_50hz <= video_50hz; end
            else cy <= cy + 1'b1;
        end else cx <= cx + 1'b1;

    // Stage 1 (one clock after cx): periods, guards and preambles (HDMI 1.4b 5.2).
    reg de = 0, video_guard = 0, video_preamble = 0, di_guard = 0, di_preamble = 0, di_period = 0;
    // (912 - 720 - 2 - 8 - 12 - 2 - 2 - 8) / 32 = 4 packets in each line's blanking.
    localparam [9:0] NPK = 10'd4;
    wire lead_line = (cy == fh - 1) || (cy < sh);
    wire di_now = AUDIO && cx >= sw + 10 && cx < sw + 10 + NPK * 32;
    wire packet_enable = di_now && cx[4:0] == 5'd26;   // 5'(cx + 720 + 22) == 0
    always @(posedge clk_pixel)
        if (reset) begin de <= 0; video_guard <= 0; video_preamble <= 0; di_guard <= 0; di_preamble <= 0; di_period <= 0; end
        else begin
            de <= cx < sw && cy < sh;
            video_guard <= AUDIO && cx >= fw - 2 && lead_line;
            video_preamble <= AUDIO && cx >= fw - 10 && cx < fw - 2 && lead_line;
            di_guard <= AUDIO && ((cx >= sw + 8 && cx < sw + 10) || (cx >= sw + 10 + NPK * 32 && cx < sw + 12 + NPK * 32));
            di_preamble <= AUDIO && cx >= sw && cx < sw + 8;
            di_period <= di_now;
        end

    // 48 kHz sample strobe, exact for a 315/11 MHz pixel clock.
    reg [15:0] acc = 0; reg strobe = 0;
    wire [16:0] acc_next = acc + RATE_NUM;
    always @(posedge clk_pixel) begin
        strobe <= acc_next >= RATE_DEN;
        acc <= (acc_next >= RATE_DEN) ? acc_next - RATE_DEN : acc_next[15:0];
    end

    wire [23:0] header; wire [223:0] sub; wire [8:0] packet_data; wire [4:0] packet_counter;
    generate if (AUDIO) begin: aux
        hdmi_packet_picker #(.VIDEO_ID_CODE(VIDEO_ID_CODE)) picker(.clk_pixel(clk_pixel), .reset(reset),
            .video_50hz(active_video_50hz), .video_field_end(cx == sw - 1 && cy == sh - 1),
            .packet_enable(packet_enable), .packet_pixel_counter(packet_counter),
            .sample_strobe(strobe), .left(audio_left), .right(audio_right), .header(header), .sub(sub));
        hdmi_packet_assembler assembler(.clk_pixel(clk_pixel), .reset(reset), .data_island_period(di_period),
            .header(header), .sub(sub), .packet_data(packet_data), .counter(packet_counter));
    end else begin: no_aux
        assign packet_data = 9'd0; assign packet_counter = 5'd0;
    end endgenerate

    // Stage 2: mode and channel data (syncs one clock after cx, as the original encoder).
    // The pixel colour is registered once more (rgb_s1) so that it lines up with de: mode at stage 2 comes from de,
    // which stage 1 made from cx, so the colour must be stage 1's too. Taking rgb straight into vd (as the original
    // encoder did) sent column cx+1 in column cx: column 0 never went out (Tang T1 on a monitor, 2026-12-18).
    reg [23:0] rgb_s1 = 0;
    always @(posedge clk_pixel) rgb_s1 <= rgb;
    reg [2:0] mode = 0; reg [23:0] vd = 0; reg [5:0] ctrl = 0; reg [11:0] di = 0;
    always @(posedge clk_pixel)
        if (reset) begin mode <= AUDIO ? 3'd2 : 3'd0; vd <= 0; ctrl <= 0; di <= 0; end
        else begin
            mode <= di_guard ? 3'd4 : di_period ? 3'd3 : video_guard ? 3'd2 : de ? 3'd1 : 3'd0;
            vd <= rgb_s1;
            ctrl <= {1'b0, di_preamble, 1'b0, video_preamble || di_preamble, vsync, hsync};
            di <= {packet_data[8:1], cx != 0, packet_data[0], vsync, hsync};
        end
    genvar i;
    generate for (i = 0; i < 3; i = i + 1) begin: ch
        tmds_channel #(.CN(i)) t(.clk_pixel(clk_pixel), .video_data(vd[i*8 +: 8]),
            .data_island_data(di[i*4 +: 4]), .control_data(ctrl[i*2 +: 2]),
            .mode(mode), .tmds(tmds_words[i*10 +: 10]));
    end endgenerate
endmodule
