// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop). GIME-TANG bring-up test T6: does the GW2AR's built-in SDRAM give four words a read? (docs/ENHANCED-MODES.md, "Possible experiment")
//
// Bare Tang Nano 20K, USB power only. T2 with another controller, rtl/gime_sdram.v: bursts of two words, single writes, the same clock and timings. All 8 MB.
// One pass writes every 16-bit word, as T2 does (every other four passes as two single-byte writes): a memory that wrote two words at a time would spoil the neighbour. Then for every group of four
// 32-bit words, straight after one another: a long read, a write of one of its 16-bit words with the value it has, and a short read of another. Refreshes come in between, as in T2.
//
// Picture (720x480, 60 Hz), rows top to bottom, each with a colour key at the left:
//   status box: grey = first pass not finished, green = at least one pass and no errors, red = errors;
//   white key: passes completed;   red key: 32-bit words wrong in long reads;   orange key: 16-bit words wrong in short reads (all 6 hex digits; an error count stops at 800000);
//   yellow key: address of the first wrong word of either kind (16-bit word address 000000-3FFFFF);   cyan key: the value expected there, magenta key: the value read (4 digits each);
//   bar at the bottom: progress through the current pass (left half write, right half read).
// Buttons: S1 clears the counts and restarts at pass 0. S2 makes the next word written one bit wrong on purpose: the long reads' count must then go up by exactly 1 (the short reads' too if that
//   word happens to be the one of its group they read, one time in eight).
module t6_top #(parameter integer DEB_BITS = 18, parameter integer AW = 22, parameter integer REF_BITS = 10) (
    input clkin, input s1, input s2,
    output O_sdram_clk, output O_sdram_cke, output O_sdram_cs_n, output O_sdram_cas_n,
    output O_sdram_ras_n, output O_sdram_wen_n,
    inout [31:0] IO_sdram_dq, output [10:0] O_sdram_addr, output [1:0] O_sdram_ba, output [3:0] O_sdram_dqm,
    output tmds_clk_p, output tmds_clk_n, output [2:0] tmds_data_p, output [2:0] tmds_data_n);

    wire clk108, clk108p, clk270, clk135, clk27, board_reset_n, clocks_locked;
    coco_clocks clocks(.clkin(clkin), .button_reset(1'b0), .clk108(clk108), .clk108p(clk108p), .clk270(clk270),
        .clk135(clk135), .clk27(clk27), .board_reset_n(board_reset_n), .clocks_locked(clocks_locked));

    // ---------------------------------------------------------------- buttons (pixel clock domain)
    reg [2:0] rst_s = 3'b111; always @(posedge clk27) rst_s <= {rst_s[1:0], !board_reset_n};
    wire reset = rst_s[2];
    reg [1:0] s1_s = 0, s2_s = 0; reg s1_d = 0, s2_d = 0; reg [DEB_BITS-1:0] deb1 = 0, deb2 = 0;
    reg clear_t = 0, inject_t = 0;                  // toggled once per press, read in the core clock domain
    always @(posedge clk27) begin
        s1_s <= {s1_s[0], s1}; s2_s <= {s2_s[0], s2};
        if (s1_s[1] == s1_d) deb1 <= 0; else if (&deb1) begin s1_d <= s1_s[1]; if (s1_s[1]) clear_t <= !clear_t; end
        else deb1 <= deb1 + 1'b1;
        if (s2_s[1] == s2_d) deb2 <= 0; else if (&deb2) begin s2_d <= s2_s[1]; if (s2_s[1]) inject_t <= !inject_t; end
        else deb2 <= deb2 + 1'b1;
    end

    // ---------------------------------------------------------------- SDRAM test (core clock domain)
    reg [2:0] rn_s = 0; always @(posedge clk108) rn_s <= {rn_s[1:0], board_reset_n};
    wire resetn = rn_s[2];
    reg [2:0] clr_s = 0, inj_s = 0;
    always @(posedge clk108) begin clr_s <= {clr_s[1:0], clear_t}; inj_s <= {inj_s[1:0], inject_t}; end
    wire clear_p = clr_s[2] ^ clr_s[1], inject_p = inj_s[2] ^ inj_s[1];

    reg rd = 0, wr = 0, refresh = 0, long_rd = 0; wire [127:0] long_data; reg [22:0] addr = 0; reg [15:0] din = 0; reg [1:0] wdm = 0;
    wire [15:0] dout; wire [31:0] dout32; wire data_ready, busy, enabled;
    gime_sdram #(.FREQ(114_545_000), .T_RCD(5'd3), .T_RP(5'd3), .T_RC(5'd8)) ram(.SDRAM_DQ(IO_sdram_dq),
        .SDRAM_A(O_sdram_addr), .SDRAM_BA(O_sdram_ba), .SDRAM_nCS(O_sdram_cs_n), .SDRAM_nWE(O_sdram_wen_n),
        .SDRAM_nRAS(O_sdram_ras_n), .SDRAM_nCAS(O_sdram_cas_n), .SDRAM_CLK(O_sdram_clk), .SDRAM_CKE(O_sdram_cke),
        .SDRAM_DQM(O_sdram_dqm), .clk(clk108), .clk_sdram(clk108p), .resetn(resetn), .long_rd(long_rd), .long_data(long_data), .rd(rd), .wr(wr),
        .refresh(refresh), .addr(addr), .din(din), .wdm(wdm), .dout(dout), .dout32(dout32),
        .data_ready(data_ready), .busy(busy), .enabled(enabled));

    reg [23:0] pass = 0, errors = 0, serrors = 0, err_addr = 0; reg [15:0] err_exp = 0, err_act = 0;
    reg [AW-1:0] wa = 0;                              // word address
    reg phase = 0;                                    // 0 write, 1 read
    reg [1:0] sub = 0;                                // write: byte step; read: 0 the long read, 1 the write, 2 the short read
    reg inject_arm = 0;
    reg [REF_BITS-1:0] ref_cnt = 0; reg ref_due = 0;
    reg [1:0] st = 0; localparam S_INIT = 0, S_IDLE = 1, S_WAIT = 2;
    reg chk = 0, have_err = 0; reg [15:0] rd_val = 0, rd_exp = 0; reg [AW-1:0] rd_addr = 0;
    reg [127:0] lg = 0; reg [AW-1:0] lg_a = 0, lc_a = 0, bl_a = 0, bs_a = 0; reg [23:0] lg_p = 0; reg [2:0] lg_n = 0; reg lc = 0, bad_l = 0, bad_s = 0, bl_hi = 0; reg [31:0] lc_v = 0, lc_e = 0, bl_v = 0, bl_e = 0; reg [15:0] bs_v = 0, bs_e = 0;
    reg [2:0] hold = 0; reg op_ref = 0;               // op_ref: the operation being waited for is a refresh

    // Expected data for word address a in pass p.
    function [15:0] pat(input [AW-1:0] a, input [23:0] p);
        reg [21:0] w; reg [15:0] bg;
        begin
            w = a;
            case (p[1:0]) 2'd0: bg = 16'h0000; 2'd1: bg = 16'hFFFF; 2'd2: bg = 16'h5555; default: bg = 16'hAAAA; endcase
            pat = w[15:0] ^ {w[21:16], w[21:16], w[21:18]} ^ bg ^ {p[9:2], p[9:2]};
        end
    endfunction
    wire byte_mode = pass[2];
    // the two words of the group the write and the short read go to: another pair from group to group and pass to pass, never the same
    wire [2:0] w3 = wa[5:3] ^ wa[9:7] ^ pass[4:2], r3 = w3 + 3'd1 + {1'b0, wa[11:10]};
    wire [AW-1:0] at = !phase ? wa : {wa[AW-1:3], sub == 0 ? 3'd0 : sub == 1 ? w3 : r3};
    wire [15:0] exp_w = pat(at, pass);

    always @(posedge clk108) begin
        rd <= 0; wr <= 0; refresh <= 0; long_rd <= 0;
        ref_cnt <= ref_cnt + 1'b1;
        if (&ref_cnt) ref_due <= 1;
        if (inject_p) inject_arm <= 1;
        if (!resetn || clear_p) begin
            st <= S_INIT; pass <= 0; err_addr <= 0; err_exp <= 0; err_act <= 0;
            wa <= 0; phase <= 0; sub <= 0;
        end else case (st)
            S_INIT: if (enabled && !busy) st <= S_IDLE;
            S_IDLE: if (!busy) begin
                hold <= 3'd3; st <= S_WAIT; op_ref <= ref_due;
                if (ref_due) begin refresh <= 1; ref_due <= 0; end
                else if (!phase) begin
                    wr <= 1; addr <= {{(23-AW){1'b0}}, wa};
                    if (!byte_mode) begin din <= exp_w ^ {15'd0, inject_arm}; wdm <= 2'b00; if (inject_arm) inject_arm <= 0; end
                    else if (sub == 0) begin din <= {exp_w[15:8], ~exp_w[7:0]}; wdm <= 2'b01; end    // high byte only
                    else begin din <= {~exp_w[15:8], exp_w[7:0] ^ {7'd0, inject_arm}}; wdm <= 2'b10;  // low byte only
                        if (inject_arm) inject_arm <= 0; end
                end else begin rd <= sub != 1; wr <= sub == 1; long_rd <= sub == 0; addr <= {{(23-AW){1'b0}}, at}; din <= exp_w; wdm <= 2'b00; end
            end
            default: begin   // S_WAIT: the controller raises busy the clock after the command; wait for it to drop
                if (hold != 0) hold <= hold - 1'b1;
                if (hold == 0 && !busy) begin
                    st <= S_IDLE;
                    if (!op_ref) begin
                        if (!phase && byte_mode && sub == 0) sub <= 1;
                        else if (phase && sub != 2) sub <= sub + 1'b1;
                        else begin
                            sub <= 0; wa <= wa + (phase ? 4'd8 : 4'd1);
                            if (phase ? &wa[AW-1:3] : &wa) begin if (phase) pass <= pass + 1'b1; phase <= !phase; end
                        end
                    end
                end
            end
        endcase
        // Compared after the data arrives, from registers, while the next command is already on its way: the long read's four words one a clock, the short read's in one.
        chk <= data_ready && st == S_WAIT && sub == 2; rd_val <= dout; rd_exp <= exp_w; rd_addr <= at;
        if (data_ready && st == S_WAIT && sub == 0) begin lg <= long_data; lg_a <= {wa[AW-1:3], 3'd0}; lg_p <= pass; lg_n <= 4; end
        else if (lg_n != 0) begin lg <= {32'd0, lg[127:32]}; lg_a <= lg_a + 2'd2; lg_n <= lg_n - 1'b1; end
        lc <= lg_n != 0; lc_v <= lg[31:0]; lc_e <= {pat(lg_a + 1'b1, lg_p), pat(lg_a, lg_p)}; lc_a <= lg_a;
        bad_l <= lc && lc_v != lc_e; bad_s <= chk && rd_val != rd_exp; bl_hi <= lc_v[15:0] == lc_e[15:0]; bl_v <= lc_v; bl_e <= lc_e; bl_a <= lc_a; bs_v <= rd_val; bs_e <= rd_exp; bs_a <= rd_addr;
        if (!resetn || clear_p) begin have_err <= 0; errors <= 0; serrors <= 0; lg_n <= 0; lc <= 0; chk <= 0; bad_l <= 0; bad_s <= 0; end
        else begin
            if ((bad_l || bad_s) && !have_err) begin have_err <= 1;
                err_addr <= bad_l ? {bl_a[AW-1:1], bl_hi} : bs_a; err_exp <= bad_l ? (bl_hi ? bl_e[31:16] : bl_e[15:0]) : bs_e; err_act <= bad_l ? (bl_hi ? bl_v[31:16] : bl_v[15:0]) : bs_v; end
            if (bad_l && !errors[23]) errors <= errors + 1'b1;      // stops at 800000
            if (bad_s && !serrors[23]) serrors <= serrors + 1'b1;
        end
    end

    // ---------------------------------------------------------------- snapshot for the picture
    reg req_t = 0; reg [2:0] req_s = 0; reg ack_t = 0;
    reg [23:0] sn_pass = 0, sn_err = 0, sn_serr = 0, sn_eaddr = 0; reg [15:0] sn_exp = 0, sn_act = 0; reg [9:0] sn_prog = 0;
    reg sn_started = 0;
    always @(posedge clk108) begin
        req_s <= {req_s[1:0], req_t};
        if (req_s[2] ^ req_s[1]) begin
            sn_pass <= pass; sn_err <= errors; sn_serr <= serrors; sn_eaddr <= err_addr; sn_exp <= err_exp; sn_act <= err_act;
            sn_prog <= {phase, wa[AW-1:AW-9]}; sn_started <= (st != S_INIT); ack_t <= !ack_t;
        end
    end
    reg [2:0] ack_s = 0;
    reg [23:0] d_pass = 0, d_err = 0, d_serr = 0, d_eaddr = 0; reg [15:0] d_exp = 0, d_act = 0; reg [9:0] d_prog = 0;
    reg d_started = 0;
    wire [9:0] cx, cy; wire active50; wire [29:0] tmds_words;
    reg [9:0] cy_d = 0;
    always @(posedge clk27) begin
        cy_d <= cy; ack_s <= {ack_s[1:0], ack_t};
        if (cy == 490 && cy_d != 490) req_t <= !req_t;                   // ask for new figures below the picture
        if (ack_s[2] ^ ack_s[1]) begin
            d_pass <= sn_pass; d_err <= sn_err; d_serr <= sn_serr; d_eaddr <= sn_eaddr; d_exp <= sn_exp; d_act <= sn_act;
            d_prog <= sn_prog; d_started <= sn_started;
        end
    end

    // ---------------------------------------------------------------- picture
    // Rows: 64 pixels apart from y = 40; key box x 40-95; digits from x = 120, 48 pixels each.
    wire [9:0] ry = (cy < 40) ? 10'd0 : cy - 10'd40;
    wire [2:0] row = ry / 64;                     // 0 status, 1 pass, 2 long errors, 3 short errors, 4 address, 5 expected/actual
    wire [5:0] yin = ry % 64;
    wire [9:0] dx = (cx < 120) ? 10'd0 : cx - 10'd120;
    wire [3:0] dig = dx / 48;
    wire [5:0] xin = dx % 48;
    reg [23:0] val; reg [3:0] ndig;
    always @* begin
        case (row)
            3'd1: begin val = d_pass; ndig = 6; end
            3'd2: begin val = d_err; ndig = 6; end
            3'd3: begin val = d_serr; ndig = 6; end
            3'd4: begin val = d_eaddr; ndig = 6; end
            3'd5: begin val = (dig < 4) ? {8'd0, d_exp} : {8'd0, d_act}; ndig = 9; end
            default: begin val = 0; ndig = 0; end
        endcase
    end
    // Row 5 shows expected in digits 0-3 and actual in digits 5-8 (digit 4 is a gap).
    wire [3:0] dpos = (row == 3'd5) ? ((dig < 4) ? 4'd3 - dig : 4'd8 - dig) : 4'd5 - dig;
    wire [3:0] nib = val[dpos*4 +: 4];
    wire glyph_on;
    bu_hex_pixel font(.digit(nib), .px(xin[5:3]), .py(yin[5:3]), .lit(glyph_on));
    wire in_digits = cx >= 120 && dig < ndig && !(row == 3'd5 && dig == 4) && yin < 56 && cy >= 40;
    reg [23:0] rgb;
    always @* begin
        rgb = 24'h000000;
        if (cx < 720 && cy < 480) begin
            if (cx == 0 || cx == 719 || cy == 0 || cy == 479) rgb = 24'hFFFFFF;
            else if (cy >= 40 && cy < 424 && yin < 56) begin
                if (row == 0 && cx >= 40 && cx < 680)
                    rgb = !d_started || d_pass == 0 && d_err == 0 && d_serr == 0 ? 24'h606060 : (d_err != 0 || d_serr != 0 ? 24'hFF0000 : 24'h00C000);
                else if (row != 0 && cx >= 40 && cx < 96) case (row)
                    3'd1: rgb = 24'hFFFFFF; 3'd2: rgb = 24'hFF0000; 3'd3: rgb = 24'hFF8000; 3'd4: rgb = 24'hFFFF00;
                    default: rgb = (cx < 68) ? 24'h00FFFF : 24'hFF00FF;
                endcase
                else if (in_digits && glyph_on) rgb = 24'hFFFFFF;
            end
            else if (cy >= 432 && cy < 464 && cx >= 40 && cx < 680) begin       // progress bar, 640 px for 1024 steps
                if ({3'd0, cx - 10'd40} * 13'd8 < {3'd0, d_prog} * 13'd5) rgb = d_prog[9] ? 24'h00FFFF : 24'hFFFF00;
                else rgb = 24'h303030;
            end
        end
    end

    hdmi_encoder encoder(.clk_pixel(clk27), .reset(reset), .frame_mark(1'b0), .video_50hz(1'b0), .rgb(rgb),
        .audio_left(16'd0), .audio_right(16'd0), .cx(cx), .cy(cy), .active_video_50hz(active50),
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
