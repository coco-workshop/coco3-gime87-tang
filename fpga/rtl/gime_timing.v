// E/Q generator. clk is exactly 4 x 28.63636 MHz.
// Slow / fast: as CoCoTANG's gime_timing, from the master phase.
// Turbo (GIME-TANG): counted in clocks from E fall, nominally 40 (2.86 MHz), to keep HD63C09E
// margins (Hitachi U70-B p. 350: E high 140 ns, each E-Q gap 65 ns minimum).
//  - E does not rise until the address has been decoded.
//  - Motherboard accesses (ROM, PIA, cartridge) get a full 1.79 MHz cycle.
//  - E does not fall until read data has had time to reach the CPU.
module gime_timing #(
    parameter integer T_Q=12, T_SCAN=15, T_E=23, T_QF=32, T_EF=41,
    parameter integer S_E=36, S_QF=48, S_EF=64, T_LIMIT=130
) (
    input clk, reset_n, fast_mode, turbo,
    input acc_known, acc_slow, acc_ready,
    output reg e, q, output e_pin, q_pin,
    output reg e_rise, e_fall, video_tick, video_e_fall,
    output reg scan_go, output reg turbo_active
);
    reg [1:0] step=0; wire master=&step;
    reg [4:0] phase=0; reg [7:0] t=0; reg slow=0;
    (* syn_preserve = 1 *) reg e_pad=0, q_pad=0;
    assign e_pin=e_pad; assign q_pin=q_pad;
    wire q_set=fast_mode ? phase[3:0]==2 : phase==5;
    wire e_set=fast_mode ? phase[3:0]==6 : phase==13;
    wire q_clr=fast_mode ? phase[3:0]==10 : phase==21;
    wire e_clr=fast_mode ? phase[3:0]==14 : phase==29;
    // Change mode only just after E falls, with both clocks low.
    wire may_switch=!e && !q && t<8;
    task qs; begin q<=1; q_pad<=1; end endtask
    task qc; begin q<=0; q_pad<=0; end endtask
    task es; begin e<=1; e_pad<=1; e_rise<=1; end endtask
    task ec; begin e<=0; e_pad<=0; e_fall<=1; t<=1; slow<=0; ec_now=1; end endtask
    // Turbo threshold compares kept as registers (timing, Gowin 2026-12-12): each flag is the compare below for the
    // values t and slow take at the next edge, worked out from both slow cases of t+1 and of t=1 (after ec), so the
    // flags equal the live compares at every clock (sim/boot_sync.sv checks this). Live forms:
    //   ge_q=t>=T_Q  ge_e=t>=(slow?S_E:T_E)  ge_qf=t>=(slow?S_QF:T_QF)  ge_ef=t>=(slow?S_EF:T_EF)-1  ge_lim=t>=T_LIMIT
    reg ge_q=0, ge_e=0, ge_qf=0, ge_ef=0, ge_lim=0, eq_scan=0; reg ec_now;
    wire [8:0] tp={1'b0,t}+9'd1;   // t+1 (t saturates at 255; tp is only used below 255)
    function [5:0] flags(input [8:0] tv, input sv);
        flags={tv>=T_Q, tv>=(sv?S_E:T_E), tv>=(sv?S_QF:T_QF), tv>=(sv?S_EF:T_EF)-1, tv>=T_LIMIT, tv==T_SCAN};
    endfunction
    wire [8:0] t_next_inc = (t!=255) ? tp : {1'b0,t};
    wire [5:0] f_inc0 = flags(t_next_inc,1'b0), f_inc1 = flags(t_next_inc,1'b1), f_ec = flags(9'd1,1'b0);
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin
            step<=0; phase<=0; t<=0; slow<=0; e<=0; q<=0; e_pad<=0; q_pad<=0;
            e_rise<=0; e_fall<=0; video_tick<=0; video_e_fall<=0;
            scan_go<=0; turbo_active<=0;
            {ge_q,ge_e,ge_qf,ge_ef,ge_lim,eq_scan}<=flags(9'd0,1'b0);
        end else begin
            ec_now=0;
            step<=step+1'b1; if (t!=255) t<=t+1'b1;
            e_rise<=0; e_fall<=0; video_tick<=0; video_e_fall<=0; scan_go<=0;
            if (master) begin
                phase<=phase+1'b1; video_tick<=phase[0]; video_e_fall<=phase==29;
            end
            if (may_switch) turbo_active<=turbo;
            if (turbo_active) begin
                if (acc_known) slow<=acc_slow;
                if (ge_q && !e && !q) qs;
                if (eq_scan && !e) scan_go<=1;
                if (!e && q && ge_e) es;   // >=, so a late change of slow cannot stall E
                if (e && q && ge_qf) qc;
                if (e && !q && ge_ef && (acc_ready || ge_lim)) ec;
            end else if (master) begin
                if (q_set && !e && !q) begin qs; scan_go<=1; end
                // q guards the first cycle after leaving turbo.
                if (e_set && !e && q) es;
                if (q_clr && e) qc;
                if (e_clr && e) ec;
            end
            // Next flags: after ec, t=1 and slow=0; otherwise t+1 with slow as updated above (acc_known in turbo).
            {ge_q,ge_e,ge_qf,ge_ef,ge_lim,eq_scan} <= ec_now ? f_ec :
                ((turbo_active && acc_known) ? acc_slow : slow) ? f_inc1 : f_inc0;
        end
endmodule
