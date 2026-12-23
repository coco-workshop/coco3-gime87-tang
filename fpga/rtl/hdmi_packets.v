// SPDX-License-Identifier: MIT
// Copyright (c) 2019 Sameer Puri (hdl-util/hdmi); GIME-TANG changes Copyright (c) 2026 Daniel Spears.
// Full text: fpga/HDMI_CORE_LICENSE.txt
// HDMI data-island packets: audio clock regeneration, audio samples, AVI, audio and source-product InfoFrames, and the
// BCH ECC packet assembler. Ported to plain Verilog (packed buses instead of array ports, no real parameters) from
// Sameer Puri's HDMI core (https://github.com/hdl-util/hdmi, dual-licensed MIT / Apache-2.0) as carried in CoCoTANG
// (lfantoniosi). Packet contents and scheduling follow the original; GIME-TANG change: one clock. Audio samples arrive
// with a strobe in the pixel-clock domain instead of on a separate audio clock, so there is no clock crossing.
// Bus layout: sub = {sub3, sub2, sub1, sub0}, 56 bits each.

// See HDMI 1.4b Figure 5-4/5-5: ECC of the header and four subpackets, sent over 32 pixels.
module hdmi_packet_assembler(
    input clk_pixel, input reset, input data_island_period,
    input [23:0] header, input [223:0] sub,
    output [8:0] packet_data, output reg [4:0] counter);
    always @(posedge clk_pixel)
        if (reset) counter <= 5'd0;
        else if (data_island_period) counter <= counter + 5'd1;
    wire [5:0] t2 = {counter, 1'b0}, t2p1 = {counter, 1'b1};
    reg [7:0] p0 = 0, p1 = 0, p2 = 0, p3 = 0, p4 = 0;
    wire [63:0] b0 = {p0, sub[55:0]}, b1 = {p1, sub[111:56]}, b2 = {p2, sub[167:112]}, b3 = {p3, sub[223:168]};
    wire [31:0] b4 = {p4, header};
    assign packet_data = {b3[t2p1], b2[t2p1], b1[t2p1], b0[t2p1], b3[t2], b2[t2], b1[t2], b0[t2], b4[counter]};
    function [7:0] next_ecc; input [7:0] ecc; input bit_in;
        next_ecc = (ecc >> 1) ^ ((ecc[0] ^ bit_in) ? 8'b10000011 : 8'd0);
    endfunction
    wire [7:0] n0 = next_ecc(next_ecc(p0, sub[t2]),       sub[t2p1]);
    wire [7:0] n1 = next_ecc(next_ecc(p1, sub[56+t2]),    sub[56+t2p1]);
    wire [7:0] n2 = next_ecc(next_ecc(p2, sub[112+t2]),   sub[112+t2p1]);
    wire [7:0] n3 = next_ecc(next_ecc(p3, sub[168+t2]),   sub[168+t2p1]);
    wire [7:0] n4 = next_ecc(p4, header[counter]);
    always @(posedge clk_pixel)
        if (reset || !data_island_period || counter == 5'd31) begin p0 <= 0; p1 <= 0; p2 <= 0; p3 <= 0; p4 <= 0; end
        else if (counter < 5'd28) begin
            p0 <= n0; p1 <= n1; p2 <= n2; p3 <= n3;
            if (counter < 5'd24) p4 <= n4;
        end
endmodule

// Audio clock regeneration (HDMI 1.4b 5.3.3). N = 6144 for 48 kHz; CTS = pixel clocks counted over N/128 = 48 samples.
module hdmi_acr_packet(
    input clk_pixel, input sample_strobe,
    output reg wrap = 1'b0, output [23:0] header, output [223:0] sub);
    localparam [19:0] N = 20'd6144;
    reg [5:0] samples = 0;
    reg [19:0] count = 0, cts = 0;
    always @(posedge clk_pixel)
        if (sample_strobe && samples == 6'd47) begin
            samples <= 0; cts <= count + 20'd1; count <= 0; wrap <= !wrap;
        end else begin
            if (sample_strobe) samples <= samples + 6'd1;
            count <= count + 20'd1;
        end
    assign header = {8'd0, 8'd0, 8'd1};
    wire [55:0] s = {N[7:0], N[15:8], {4'd0, N[19:16]}, cts[7:0], cts[15:8], {4'd0, cts[19:16]}, 8'd0};
    assign sub = {s, s, s, s};
endmodule

// L-PCM audio sample packet, four stereo samples, IEC 60958 channel status (HDMI 1.4b 5.3.4).
module hdmi_audio_sample_packet #(
    parameter [3:0] SAMPLING_FREQUENCY = 4'b0010,   // 48 kHz
    parameter [3:0] WORD_LENGTH = 4'b0010           // 16 bits ({bit-reversed 3'(20-16), limit 0}), as the original
) (
    input [7:0] frame_counter,
    input [191:0] samples,      // {s3R, s3L, s2R, s2L, s1R, s1L, s0R, s0L}, 24 bits each, left-justified
    input [3:0] present,
    output [23:0] header, output [223:0] sub);
    // Channel status: copyright not asserted, everything else 0 except frequency, word length and channel number.
    wire [191:0] csl = {152'd0, 4'b0000, WORD_LENGTH, 2'b00, 2'b00, SAMPLING_FREQUENCY, 4'd1, 4'd0, 8'd0, 2'b00, 3'b000, 1'b1, 1'b0, 1'b0};
    wire [191:0] csr = {152'd0, 4'b0000, WORD_LENGTH, 2'b00, 2'b00, SAMPLING_FREQUENCY, 4'd2, 4'd0, 8'd0, 2'b00, 3'b000, 1'b1, 1'b0, 1'b0};
    assign header[7:0] = 8'd2;
    assign header[19:12] = 8'd0;   // layout 0
    genvar i;
    generate for (i = 0; i < 4; i = i + 1) begin: smp
        wire [8:0] fsum = frame_counter + i;
        wire [7:0] afc = (fsum >= 9'd192) ? fsum - 9'd192 : fsum[7:0];
        wire [23:0] l = samples[i*48 +: 24], r = samples[i*48+24 +: 24];
        wire cl = csl[afc], cr = csr[afc];
        wire pl = ^{cl, 1'b0, 1'b0, l}, pr = ^{cr, 1'b0, 1'b0, r};
        assign header[20 + i] = afc == 8'd0 && present[i];
        assign header[8 + i] = present[i];
        assign sub[i*56 +: 56] = present[i] ? {{pr, cr, 1'b0, 1'b0, pl, cl, 1'b0, 1'b0}, r, l} : 56'd0;
    end endgenerate
endmodule

// InfoFrame helper: header and 28 payload bytes (byte 0 = checksum) to four subpackets.
module hdmi_infoframe #(parameter [7:0] TYPE = 8'h82, parameter [7:0] VERSION = 8'd2, parameter [4:0] LENGTH = 5'd13) (
    input [207:0] body,          // bytes 1..26, byte 1 in [7:0]
    output [23:0] header, output [223:0] sub);
    assign header = {{3'b0, LENGTH}, VERSION, TYPE};
    wire [7:0] sum = header[23:16] + header[15:8] + header[7:0]
        + body[7:0] + body[15:8] + body[23:16] + body[31:24] + body[39:32] + body[47:40] + body[55:48] + body[63:56]
        + body[71:64] + body[79:72] + body[87:80] + body[95:88] + body[103:96] + body[111:104] + body[119:112]
        + body[127:120] + body[135:128] + body[143:136] + body[151:144] + body[159:152] + body[167:160] + body[175:168]
        + body[183:176] + body[191:184] + body[199:192] + body[207:200];
    wire [7:0] checksum = 8'd1 + ~sum;
    wire [223:0] bytes = {8'd0, body, checksum};   // byte 27 reserved
    assign sub = bytes;                            // subpacket k = bytes 7k..7k+6, low byte first
endmodule

// Packet choice (HDMI 1.4b 5.2.3): clock regeneration when due, then samples, then each InfoFrame once a field.
module hdmi_packet_picker #(
    parameter [7:0] VIDEO_ID_CODE = 8'd2,
    parameter IT_CONTENT = 1'b1,
    parameter [63:0] VENDOR_NAME = {"coco-ws", 8'd0},
    parameter [127:0] PRODUCT_DESCRIPTION = {"GIME-TANG", 56'd0},
    parameter [7:0] SOURCE_DEVICE_INFORMATION = 8'h00
) (
    input clk_pixel, input reset, input video_50hz, input video_field_end, input packet_enable,
    input [4:0] packet_pixel_counter,
    input sample_strobe, input [15:0] left, input [15:0] right,
    output reg [23:0] header, output reg [223:0] sub);
    reg [7:0] packet_type = 8'd0;
    wire [23:0] acr_h, smp_h, avi_h, spd_h, aud_h;
    wire [223:0] acr_s, smp_s, avi_s, spd_s, aud_s;
    always @* case (packet_type)
        8'h01: begin header = acr_h; sub = acr_s; end
        8'h02: begin header = smp_h; sub = smp_s; end
        8'h82: begin header = avi_h; sub = avi_s; end
        8'h83: begin header = spd_h; sub = spd_s; end
        8'h84: begin header = aud_h; sub = aud_s; end
        default: begin header = 24'd0; sub = 224'd0; end
    endcase

    wire acr_wrap;
    hdmi_acr_packet acr(.clk_pixel(clk_pixel), .sample_strobe(sample_strobe), .wrap(acr_wrap), .header(acr_h), .sub(acr_s));

    // Four samples are gathered into one buffer while the other is waiting to be sent.
    reg cur = 1'b0, ready = 1'b0, used = 1'b0;
    reg [1:0] remaining = 2'd0;
    reg [191:0] buf0 = 0, buf1 = 0, packet_samples = 0;
    wire [47:0] pair = {right, 8'd0, left, 8'd0};
    always @(posedge clk_pixel) begin
        if (used) ready <= 1'b0;
        if (sample_strobe) begin
            if (cur) buf1[remaining*48 +: 48] <= pair; else buf0[remaining*48 +: 48] <= pair;
            if (remaining == 2'd3) begin remaining <= 2'd0; ready <= 1'b1; cur <= !cur; end
            else remaining <= remaining + 2'd1;
        end
    end
    reg [7:0] frame_counter = 8'd0;
    wire [8:0] fc4 = frame_counter + 9'd4;
    always @(posedge clk_pixel)
        if (reset) frame_counter <= 8'd0;
        else if (packet_pixel_counter == 5'd31 && packet_type == 8'h02)
            frame_counter <= (fc4 >= 9'd192) ? fc4 - 9'd192 : fc4[7:0];
    hdmi_audio_sample_packet samples(.frame_counter(frame_counter), .samples(packet_samples), .present(4'b1111),
        .header(smp_h), .sub(smp_s));

    // AVI InfoFrame v2: RGB, no bars or scan data, IT content, video code as given (17 = 576p50 in the 50 Hz frame).
    wire [7:0] vic = video_50hz ? 8'd17 : VIDEO_ID_CODE;
    hdmi_infoframe #(.TYPE(8'h82), .VERSION(8'd2), .LENGTH(5'd13)) avi(
        .body({160'd0, 8'h00, 8'h00, {1'b0, vic[6:0]}, {IT_CONTENT, 3'b000, 2'b00, 2'b00}, 8'b0000_1000, 8'd0}),
        .header(avi_h), .sub(avi_s));
    // Audio InfoFrame v1: two channels, coding and rate "refer to stream header".
    hdmi_infoframe #(.TYPE(8'h84), .VERSION(8'd1), .LENGTH(5'd10)) aud(
        .body({168'd0, 8'h00, 8'h00, 8'h00, 8'h00, {4'd0, 1'b0, 3'd1}}), .header(aud_h), .sub(aud_s));
    // Source product description: vendor (8 bytes), product (16 bytes), device type.
    wire [63:0] vn = VENDOR_NAME; wire [127:0] pd = PRODUCT_DESCRIPTION;
    hdmi_infoframe #(.TYPE(8'h83), .VERSION(8'd1), .LENGTH(5'd25)) spd(
        .body({8'd0, SOURCE_DEVICE_INFORMATION,
               pd[7:0], pd[15:8], pd[23:16], pd[31:24], pd[39:32], pd[47:40], pd[55:48], pd[63:56],
               pd[71:64], pd[79:72], pd[87:80], pd[95:88], pd[103:96], pd[111:104], pd[119:112], pd[127:120],
               vn[7:0], vn[15:8], vn[23:16], vn[31:24], vn[39:32], vn[47:40], vn[55:48], vn[63:56]}),
        .header(spd_h), .sub(spd_s));

    // "A Source shall always transmit... [an InfoFrame] at least once per two Video Fields"
    reg aud_sent = 0, avi_sent = 0, spd_sent = 0, last_wrap = 0;
    always @(posedge clk_pixel) begin
        if (used) used <= 1'b0;
        if (reset || video_field_end) begin
            aud_sent <= 0; avi_sent <= 0; spd_sent <= 0; packet_type <= 8'd0;
        end else if (packet_enable) begin
            if (last_wrap ^ acr_wrap) begin packet_type <= 8'h01; last_wrap <= acr_wrap; end
            else if (ready) begin packet_type <= 8'h02; packet_samples <= cur ? buf0 : buf1; used <= 1'b1; end
            else if (!aud_sent) begin packet_type <= 8'h84; aud_sent <= 1'b1; end
            else if (!avi_sent) begin packet_type <= 8'h82; avi_sent <= 1'b1; end
            else if (!spd_sent) begin packet_type <= 8'h83; spd_sent <= 1'b1; end
            else packet_type <= 8'd0;
        end
    end
endmodule
