// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop). GIME-TANG bring-up test T5: the core without a CoCo.
//
// BARE TANG NANO 20K ONLY (USB power, HDMI, nothing on the header pins). The whole core with the new picture path
// runs as it would in the socket, and the CoCo around it is inside the FPGA too: a 6809 (Greg Miller's
// cycle-accurate mc6809i, MC6809_LICENSE.txt), a ROM with our GIME87 test programs, the two field-sync/line-sync
// interrupt flags and keyboard port of the PIAs, and the address buffers of our carrier board. The programs are the
// .BIN files of fpga/test/gtiming, unchanged. No header pin is driven except the six LEDs' (15-20).
//
// Buttons: S2 = next program (after the last, back to the first). S1 = a key on the CoCo's keyboard (next screen, in the
//   programs that have several). LEDs: the program's number in binary, 1 = the first (LED 0, pin 15, is the 1s).
// The list of programs is in t5_prep.py; what each should show is in README.md.
module t5_top #(parameter integer DEB_BITS = 18, parameter integer PROGRAMS = 11, parameter integer RST_BITS = 20,
                parameter integer HOLD = 10800000) (
    input clkin, input s1, input s2, output [5:0] led_n,
    output O_sdram_clk, output O_sdram_cke, output O_sdram_cs_n, output O_sdram_cas_n,
    output O_sdram_ras_n, output O_sdram_wen_n,
    inout [31:0] IO_sdram_dq, output [10:0] O_sdram_addr, output [1:0] O_sdram_ba, output [3:0] O_sdram_dqm,
    output tmds_clk_p, output tmds_clk_n, output [2:0] tmds_data_p, output [2:0] tmds_data_n);

    wire clk;                                                      // the core's 114.545 MHz clock
    wire e, q, lo_n, hi_n, doe_n, irqd, firqd, rstd, hs_n, fs_n; wire [2:0] s; wire [7:0] fd; wire [15:0] late; wire turbo;

    // ---- buttons: synchronised, debounced (2.3 ms); a press of S2 steps the program and holds /RESET for 9 ms
    reg [1:0] s1_s = 0, s2_s = 0; reg key = 0, s2_d = 0; reg [DEB_BITS-1:0] deb1 = 0, deb2 = 0;
    reg [3:0] prog = 0; reg [RST_BITS:0] rst = 0; wire nres = rst[RST_BITS] && !rstd;
    always @(posedge clk) begin
        s1_s <= {s1_s[0], s1}; s2_s <= {s2_s[0], s2};
        if (s1_s[1] == key) deb1 <= 0; else if (&deb1) key <= s1_s[1]; else deb1 <= deb1 + 1'b1;
        if (!rst[RST_BITS]) rst <= rst + 1'b1;
        if (s2_s[1] == s2_d) deb2 <= 0;
        else if (&deb2) begin
            s2_d <= s2_s[1];
            if (s2_s[1]) begin prog <= prog == PROGRAMS - 1 ? 4'd0 : prog + 4'd1; rst <= 0; end
        end else deb2 <= deb2 + 1'b1;
    end
    assign led_n = ~({2'd0, prog} + 6'd1);

    // ---- the CPU, with the delays of the board: E and Q arrive two clocks late, a new address 11 clocks after E falls
    reg [2:0] ep = 0, qp = 0; always @(posedge clk) begin ep <= {ep[1:0], e}; qp <= {qp[1:0], q}; end
    wire E = ep[1];
    reg ce_e = 0, ce_q = 0; always @(posedge clk) begin ce_e <= ep[0] && !e; ce_q <= qp[0] && !q; end   // the clock edge at which E, Q fall. From
    // registers since 2026-12-28 (the same clocks as ep[1] && !ep[0]): they reach the whole CPU, and this leaves them more time
    reg Ed = 0; always @(posedge clk) Ed <= E;
    wire fall = Ed && !E;
    wire [15:0] ca; wire crw; wire [7:0] cdo; reg [15:0] A = 0; reg RW = 1; reg [7:0] D, Dr = 0, WD = 0; reg [3:0] dl = 0;
    reg [7:0] pr[0:7], dr[0:7]; reg fsf = 0, hsf = 0;
    wire nirq = !(irqd || (fsf && pr[3][0]) || (hsf && pr[1][0]));
    mc6809i cpu(.clk(clk), .ce_e(ce_e), .ce_q(ce_q), .D(Dr), .DOut(cdo), .ADDR(ca), .RnW(crw), .BS(), .BA(),
        .nIRQ(nirq), .nFIRQ(!firqd), .nNMI(1'b1), .AVMA(), .BUSY(), .LIC(), .nHALT(1'b1), .nRESET(nres), .nDMABREQ(1'b1), .RegData());
    always @(posedge clk) begin
        Dr <= D; if (E) WD <= cdo;
        if (fall) dl <= 11; else if (dl != 0) dl <= dl - 4'd1;
        if (dl == 1) begin A <= ca; RW <= crw; end
    end

    // ---- ROM (the programs and their loader) and PIAs, chosen by S0-S2 as on the board
    reg [7:0] rom[0:32767]; initial $readmemh("t5rom.hex", rom);
    reg [7:0] romd = 0; reg nsel = 0; always @(posedge clk) begin romd <= rom[A[14:0]]; nsel <= A[14:3] == 12'hffc; end
    // $FFE0-$FFE7: the program's number, and what GTURBO shows of the core at work: picture reads that came too late, the longest
    // turbo RAM cycle in core clocks and how many took over 40, CPU cycles in the last frame. A read of $FFE7 starts the first three
    // from 0. A high byte's read keeps the low byte for the next.
    reg [15:0] late0 = 0, cyc = 0, frame = 0, lates = 0; always @(posedge clk) lates <= late - late0; reg [7:0] longest = 0, over = 0, lo = 0, stat = 0, len = 0;
    reg tc = 0, fsc = 1; wire tram = turbo && tc && sd == 7 && !(&A[15:8]);
    always @(posedge clk) begin
        fsc <= fs_n; if (fsc && !fs_n) begin frame <= cyc; cyc <= {15'd0, fall}; end else if (fall) cyc <= cyc + 16'd1;
        len <= fall ? 8'd1 : &len ? len : len + 8'd1; if (fall) tc <= turbo;
        if (!nres) begin late0 <= late; longest <= 0; over <= 0; end
        else if (fall) begin
            if (nsel && sd == 0 && RW) case (A[2:0]) 3'd1: lo <= lates[7:0]; 3'd5: lo <= frame[7:0]; default: ; endcase
            if (nsel && sd == 0 && RW && A[2:0] == 7) begin late0 <= late; longest <= 0; over <= 0; end
            else if (tram) begin if (len > longest) longest <= len; if (len > 40 && !(&over)) over <= over + 8'd1; end
        end
        case (A[2:0]) 3'd0: stat <= {4'd0, prog}; 3'd1: stat <= lates[15:8]; 3'd2, 3'd6: stat <= lo; 3'd3: stat <= longest;
            3'd4: stat <= over; 3'd5: stat <= frame[15:8]; default: stat <= 8'hff; endcase
    end
    reg [2:0] sd = 7, sd1 = 7, sd2 = 7; always @(posedge clk) begin sd1 <= s; sd2 <= sd1; sd <= sd2; end
    wire [2:0] pa = {A[5], A[1:0]}; reg [7:0] pq;
    wire krow0 = key && !(pr[2][1] && dr[2][1]);                     // column 1, row 0 of the keyboard
    always @* begin
        if (pa[0]) begin pq = pr[pa] & 8'h3f; if (pa == 3) pq[7] = fsf; if (pa == 1) pq[7] = hsf; end
        else pq = pr[{pa[2:1], 1'b1}][2] ? ((pr[pa] & dr[pa]) | ~dr[pa]) : dr[pa];
        if (pa == 0 && pr[1][2]) pq = {7'h7f, !krow0};
    end
    always @* D = !RW ? WD : !doe_n ? fd : sd == 0 ? (nsel ? stat : romd) : (sd == 2 && (E || Ed)) ? pq : 8'hff;
    reg fsd = 1, hsd = 1; integer i;
    always @(posedge clk) begin
        fsd <= fs_n; hsd <= hs_n;
        if (fsd && !fs_n) fsf <= 1; if (hsd && !hs_n) hsf <= 1;
        if (!nres) for (i = 0; i < 8; i = i + 1) begin pr[i] <= 0; dr[i] <= 0; end
        else if (fall && sd == 2) begin
            if (!RW) begin if (pa[0] || pr[{pa[2:1], 1'b1}][2]) pr[pa] <= WD; else dr[pa] <= WD; end
            else begin if (pa == 2) fsf <= 0; if (pa == 0) hsf <= 0; end
        end
    end

    // ---- the core as in the socket (t5_prep.py splits its data pins into in and out and brings its clock out)
    gime_tang_top #(.RESET_HOLD_CYCLES(HOLD), .ENABLE_ORCHESTRA90(0), .ENABLE_PSG(0), .ENABLE_GMC(0), .ENABLE_SYM12(0)) core(
        .clkin(clkin), .s1(1'b0), .clk_o(clk), .mp(!hi_n ? A[15:8] : A[7:0]), .mp_lo_oe_n(lo_n), .mp_hi_oe_n(hi_n),
        .cpu_data(WD), .cpu_data_o(fd), .late_o(late), .turbo_o(turbo), .data_oe_n(doe_n), .rw_pin(RW), .reset_pin(nres), .il_n(3'b111),
        .e_out(e), .q_out(q), .sam_s(s), .hs_n(hs_n), .fs_n(fs_n), .irq_drive(irqd), .firq_drive(firqd), .reset_drive(rstd),
        .tmds_clk_p(tmds_clk_p), .tmds_clk_n(tmds_clk_n), .tmds_data_p(tmds_data_p), .tmds_data_n(tmds_data_n),
        .sd_sclk(), .sd_cmd(), .sd_dat3(), .sd_dat0(1'b1),
        .O_sdram_clk(O_sdram_clk), .O_sdram_cke(O_sdram_cke), .O_sdram_cs_n(O_sdram_cs_n), .O_sdram_cas_n(O_sdram_cas_n),
        .O_sdram_ras_n(O_sdram_ras_n), .O_sdram_wen_n(O_sdram_wen_n), .IO_sdram_dq(IO_sdram_dq), .O_sdram_addr(O_sdram_addr),
        .O_sdram_ba(O_sdram_ba), .O_sdram_dqm(O_sdram_dqm));
endmodule
