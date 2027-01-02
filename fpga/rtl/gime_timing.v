// SPDX-License-Identifier: GPL-3.0-or-later
// Derived from CoCoTANG (https://github.com/lfantoniosi/CoCoTANG, commit 5ae5314), Copyright (c) lfantoniosi,
// GPL-3.0-or-later. Modified for GIME-TANG by Daniel Spears, 2026; the changes are described in the comments.
// E/Q generator. clk is exactly 4 x 28.63636 MHz.
// Slow / fast: as CoCoTANG's gime_timing, from the master phase.
// Turbo (GIME-TANG): counted in clocks from E fall, nominally 40 (2.86 MHz), to keep HD63C09E
// margins (Hitachi U70-B p. 350: E high 140 ns, each E-Q gap 65 ns minimum).
//  - E does not rise until the address has been decoded.
//  - Every turbo cycle has the same length, motherboard accesses (ROM, PIA, cartridge) included, as on a GIME-Z
//    (measured 2026-12-12 with test/gtiming GZIO: turbo RAM, ROM, cartridge and PIA loops all ran at one speed).
//  - E does not fall until read data has had time to reach the CPU.
module gime_timing #(
    parameter integer T_Q=12, T_SCAN=15, T_E=23, T_QF=32, T_EF=41, T_LIMIT=130
) (
    input clk, reset_n, fast_mode, turbo,
    input acc_ready,
    output reg e, q, output e_pin, q_pin,
    output reg both_low=1,                               // !e && !q, from one register (timing, 2027-01-01)
    output reg e_rise, e_fall, video_tick, video_e_fall,
    output reg scan_go, output reg turbo_active
);
    reg [1:0] step=0; wire master=&step;
    reg [4:0] phase=0; reg [7:0] t=0;
    (* syn_preserve = 1 *) reg e_pad=0, q_pad=0;
    assign e_pin=e_pad; assign q_pin=q_pad;
    // 0.89 MHz (GIME-TANG, 2026-12-16): Q and E change one master step later than CoCoTANG's 5/13/21/29, so E falls
    // at phase 30, where it falls at 1.79 MHz (14 and 30). The GIME87 has E at the same place against the video at both
    // speeds (gime-data gime87/README.md, 0.89 MHz section: HBORD /IRQ 735 ns after E fall at 0.89 MHz, 176 ns at
    // 1.79 MHz); ours was 4 clocks (35 ns) early at 0.89 MHz only. The raster anchor (video_e_fall, phase 29) is unchanged.
    wire q_set=fast_mode ? phase[3:0]==2 : phase==6;
    wire e_set=fast_mode ? phase[3:0]==6 : phase==14;
    wire q_clr=fast_mode ? phase[3:0]==10 : phase==22;
    wire e_clr=fast_mode ? phase[3:0]==14 : phase==30;
    // Change mode only just after E falls, with both clocks low.
    wire may_switch=both_low && t<8;
    reg e_n, q_n;      // what e and q become at this edge
    task qs; begin q<=1; q_n=1; q_pad<=1; end endtask
    task qc; begin q<=0; q_n=0; q_pad<=0; end endtask
    task es; begin e<=1; e_n=1; e_pad<=1; e_rise<=1; end endtask
    task ec; begin e<=0; e_n=0; e_pad<=0; e_fall<=1; t<=1; ec_now=1; end endtask
    // Turbo threshold compares kept as registers (timing, Gowin 2026-12-12): each flag is the compare below for the
    // value t takes at the next edge (t+1, or t=1 after ec), so the flags equal the live compares at every clock
    // (sim/boot_sync.sv checks this). Live forms:
    //   ge_scan=t>=T_SCAN  ge_q=t>=T_Q  ge_e=t>=T_E  ge_qf=t>=T_QF  ge_ef=t>=T_EF-1  ge_lim=t>=T_LIMIT
    reg ge_q=0, ge_e=0, ge_qf=0, ge_ef=0, ge_lim=0, eq_scan=0, ge_scan=0; reg ec_now;
    wire [8:0] tp={1'b0,t}+9'd1;   // t+1 (t saturates at 255; tp is only used below 255)
    function [6:0] flags(input [8:0] tv);
        flags={tv>=T_Q, tv>=T_E, tv>=T_QF, tv>=T_EF-1, tv>=T_LIMIT, tv==T_SCAN, tv>=T_SCAN};
    endfunction
    wire [8:0] t_next_inc = (t!=255) ? tp : {1'b0,t};
    wire [6:0] f_inc = flags(t_next_inc), f_ec = flags(9'd1);
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin
            step<=0; phase<=0; t<=0; e<=0; q<=0; both_low<=1; e_pad<=0; q_pad<=0;
            e_rise<=0; e_fall<=0; video_tick<=0; video_e_fall<=0;
            scan_go<=0; turbo_active<=0;
            {ge_q,ge_e,ge_qf,ge_ef,ge_lim,eq_scan,ge_scan}<=flags(9'd0);
        end else begin
            ec_now=0; e_n=e; q_n=q;
            step<=step+1'b1; if (t!=255) t<=t+1'b1;
            e_rise<=0; e_fall<=0; video_tick<=0; video_e_fall<=0; scan_go<=0;
            if (master) begin
                phase<=phase+1'b1; video_tick<=phase[0]; video_e_fall<=phase==29;
            end
            if (may_switch) turbo_active<=turbo;
            if (turbo_active) begin
                if (ge_q && !e && !q) qs;
                if (eq_scan && !e) scan_go<=1;
                if (!e && q && ge_e) es;
                if (e && q && ge_qf) qc;
                if (e && !q && ge_ef && (acc_ready || ge_lim)) ec;
            end else if (master) begin
                // ge_scan: at 0.89 and 1.79 MHz always true here (Q rises 16 or 32 clocks after E fell). On leaving turbo the phase
                // can be anywhere and Q could rise 4 to 12 clocks after E fell, before the CPU's next address is out: the core
                // then answered the address of the $FFD8/$FFD9 write and the CPU got a wrong byte (found 2026-12-26). Q now
                // waits for the next phase instead: one longer cycle.
                if (q_set && !e && !q && ge_scan) begin qs; scan_go<=1; end
                // q guards the first cycle after leaving turbo.
                if (e_set && !e && q) es;
                if (q_clr && e) qc;
                if (e_clr && e) ec;
            end
            both_low<=!e_n && !q_n;
            // Next flags: after ec, t=1; otherwise t+1.
            {ge_q,ge_e,ge_qf,ge_ef,ge_lim,eq_scan,ge_scan} <= ec_now ? f_ec : f_inc;
        end
endmodule
