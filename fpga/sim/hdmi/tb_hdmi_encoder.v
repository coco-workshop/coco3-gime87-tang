// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// Encoder test: two frames with a test tone and a test picture; dumps every TMDS word of both versions (AUDIO=1 and AUDIO=0).
`timescale 1ns/1ps
module tb;
    reg clk = 0; always #17.46 clk = !clk;   // 28.636 MHz
    reg reset = 1;
    wire [9:0] cx1, cy1, cx0, cy0; wire a1, a0; wire [29:0] w1, w0;
    reg [15:0] l = 0, r = 0;
    wire [23:0] rgb = {cx1[7:0] ^ cy1[7:0], cy1[7:0], cx1[7:0]};
    hdmi_encoder #(.AUDIO(1)) e1(.clk_pixel(clk), .reset(reset), .frame_mark(1'b0), .video_50hz(1'b0), .rgb(rgb),
        .audio_left(l), .audio_right(r), .cx(cx1), .cy(cy1), .active_video_50hz(a1), .tmds_words(w1));
    hdmi_encoder #(.AUDIO(0)) e0(.clk_pixel(clk), .reset(reset), .frame_mark(1'b0), .video_50hz(1'b0), .rgb(rgb),
        .audio_left(l), .audio_right(r), .cx(cx0), .cy(cy0), .active_video_50hz(a0), .tmds_words(w0));
    // Test tone: left a sawtooth that steps on every 48 kHz strobe, right its negative; the samples are logged too.
    integer f, n = 0;
    always @(posedge clk) if (!reset && e1.strobe) begin
        $fwrite(f, "S %0d %0d\n", l, r);
        l <= l + 16'd1000; r <= -(l + 16'd1000);
    end
    always @(posedge clk) if (!reset) begin $fwrite(f, "W %0d %0d %0d %0d %0d\n", cx1, cy1, w1[9:0], w1[19:10], w1[29:20]);
        $fwrite(f, "D %0d %0d %0d\n", w0[9:0], w0[19:10], w0[29:20]); end
    initial begin
        f = $fopen("hdmi_dump.txt", "w");
        repeat (5) @(posedge clk); reset = 0;
        repeat (912*526*2 + 100) @(posedge clk);
        $fclose(f); $finish;
    end
endmodule
