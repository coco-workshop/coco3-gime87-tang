// SPDX-License-Identifier: GPL-3.0-or-later
// Derived from CoCoTANG (https://github.com/lfantoniosi/CoCoTANG, commit 5ae5314), Copyright (c) lfantoniosi,
// GPL-3.0-or-later. Modified for GIME-TANG by Daniel Spears, 2026; the changes are described in the comments.
// Portions follow CoCo3FPGA, Copyright (c) 2008 Gary Becker, BSD-style licence: fpga/COCO3FPGA_VIDEO_LICENSE.txt.
module gime_registers #(
    // External DISTO DAT/video-bank extension.  The stock GIME remains the
    // low six address bits, so disabling this parameter is bit-for-bit the
    // original 512 KiB map.
    parameter integer DISTO_2MB = 0,
    // NoCan3: FF9B[5:4] is captured with each MMU write; FF9B[3:0]
    // selects the video 512 KiB bank. Zero extra bits preserve DISTO.
    parameter integer NOCAN3_8MB = 0,
    // GIME-TANG: 1 = CoCo 3 GIME socket. The motherboard supplies the ROM
    // (S=0) and S0-S2 use the CoCo 3 74LS138 codes.
    parameter integer COCO3_SOCKET = 0,
    // GIME-TANG: 1 = 1987 GIME timer (n+1); 0 = 1986 (n+2).
    parameter integer GIME87 = 0
) (
    input clk, input reset_n, input e, input e_fall,
    input [15:0] cpu_addr, input cpu_rw_n, cpu_rw_next, cpu_hi_ff_next, input [7:0] cpu_data,
    // cpu_addr[15:8]==$FF / $FE, registered by the bus with the high byte (timing): the decodes below test these
    // flags and the low byte instead of all 16 bits. Exactly equivalent while the bus keeps them with the address.
    input cpu_addr_hi_ff, input cpu_addr_hi_ffs, input cpu_addr_hi_fe,     // the second: the same, for S0-S2
    // ROM decode per 8K CPU block, as tables for the bus (timing): the bus registers the entry for the high byte's
    // block with the high byte, so S0-S2 need no MMU lookup after the high byte arrives.
    output reg [7:0] slot_rom_tab, output reg [7:0] slot_ext_tab,
    input cpu_slot_rom, input cpu_slot_ext,
    // RAM page (address bits 22:13) per 8K CPU block, as a table for the bus in the same way (memory timing).
    output reg [79:0] slot_page_tab, input [9:0] cpu_page, output fe_constant,
    input serint_n, input keyint_n, input cart_n,
    // Text blink (attribute bit 7), 1 = characters hidden. GIME87 (GBLINK, 2026-12-23): it changes on every second timer
    // expiry, on either timer clock, whether or not the timer interrupt is enabled, and stops with the timer.
    output reg blink,
    // Border-event inputs; physical HS/FS go separately to the PIAs.
    input hs_n, input fs_n,
    // GIME87 (measured 2026-12-10): the line-clock timer ticks on the /HS pin's fall, not on HBORD; HBORD and VBORD
    // are also levels: enabling one in $FF92/$FF93 while its level is true raises it at once.
    input line_hs_n, input hborder_level, input vborder_level,
    // GIME-TANG: 14.318 MHz tick from the same 28.636 MHz step as E and Q.
    input master_tick,
    input enhanced,            // enhanced modes on ($FF8A bit 0): the registers can be read back (docs/ENHANCED-MODES.md, section 9)
    output reg [7:0] core_rdata, input [7:0] bus_left, output core_data_oe,
    output reg flag_read, output [5:0] flag_data,      // a $FF92/$FF93 read: straight to the data pins (gime_tang_top.v)
    output irq_assert, output firq_assert, output wire fast_mode,
    output reg turbo,          // GIME-TANG: $5A written to $FFD9, as on a GIME-Z
    output reg [2:0] sam_s,
    output cpu_mem_read, output cpu_mem_write, output cpu_mem_is_rom, output cpu_mem_window,   // the last: $FFE8, $FFE9 as the memory window
    output [22:0] cpu_mem_addr,
    output reg [7:0] vmode, output reg [7:0] vres,
    output [7:0] vmode_live, output [7:0] vres_live,   // as the chip's latches show them: open while E is high in a write
    output reg [5:0] border_color,
    output reg [3:0] vertical_scroll,
    output reg [15:0] video_offset,
    output reg [7:0] horizontal_offset,
    output [3:0] video_bank,
    output compatibility_mode,
    output reg [2:0] sam_video_mode,
    output reg [6:0] sam_video_offset,
    output [95:0] palettes,
    // A CPU read or write of a palette register ($FFB0-$FFBF), one clock, from the E fall that ends the access (the
    // clock a write takes effect), with the entry number and whether it was a write: for the palette-access mark.
    output reg pal_access = 1'b0, output reg pal_access_write = 1'b0, output reg [3:0] pal_access_idx = 4'd0,
    output [5:0] mmu_task0_page_debug,
    output [5:0] mmu_task1_page_debug,
    output mmu_task_debug,
    output mmu_enabled_debug,
    output [79:0] gime_register_debug,
    output [127:0] gime_trace_registers,
    output [95:0] mmu_register_debug
);
    // Timer: see "The interval timer" below. n94_zero: would a $FF94 write make the reload value zero? Worked out from the write
    // data one clock before E falls; sim/boot_sync.sv checks the data is unchanged over that clock at every register write.
    reg n94_zero = 1'b1;
    always @(posedge clk) n94_zero <= {cpu_data[3:0],timer_reload[7:0]} == 12'd0;
    reg [7:0] init0, init1;
    reg [5:0] irq_enable, firq_enable;
    reg [5:0] irq_pending, firq_pending;
    // $FF92/$FF93 reads (requirement 8, measured on a GIME87): the read shows the flags as they stand (irq_shown, firq_shown)
    // and clears those at its E fall; one that comes just after is lost, as on the chip. Details where they are used, below.
    reg [5:0] irq_shown, firq_shown; reg e_prev; integer k;
    reg [2:0] clr92, clr93;              // clocks the flags are still held clear after a read
    reg [11:0] timer_reload;
    reg [11:0] timer_count;              // steps left before the expiry step
    reg timer_event;                     // the chip's timer output: 1 from an expiry step to the next step that is none
    reg blink_half;                      // counts the first of the two expiries of a blink phase
    reg [12:0] timer_divider;
    reg prior_hs_n;
    reg [5:0] irq_gate, firq_gate;       // each source's level AND its enable bit, one clock ago
    reg prior_line_hs_n = 1'b1;
    reg [5:0] palette [0:15];
    reg [5:0] mmu [0:15];
    reg [3:0] disto_mmu [0:15];
    reg [3:0] disto_video_bank;
    reg [1:0] nocan3_cpu_bank;
    reg ram_mode;
    reg selected_fast_mode;
    reg speed_explicit;
    integer i;

    wire [7:0] lo = cpu_addr[7:0];
    // The read mux uses a registered copy of the low byte (timing, Gowin 2026-12-11). The low byte arrives four
    // clocks before the high byte and read data is used only after the high byte, so the delay changes no read.
    reg [7:0] rd_lo = 8'hff;
    always @(posedge clk) rd_lo <= lo;
    always @(posedge clk) flag_read <= cpu_rw_n && cpu_addr_hi_ff && rd_lo[7:1] == 7'h49;
    assign flag_data = rd_lo[0] ? firq_shown : irq_shown;
    // The E-fall register writes (and the read-acknowledge of $FF92/$FF93) use a registered copy of the address
    // decode and R/W (timing, Gowin 2026-12-11). The bus holds the address and R/W from the high-byte capture until
    // after E falls, so at E fall these copies equal the live values (sim/boot_sync.sv checks this at every E fall).
    reg w_ff = 1'b1, w_gime = 1'b0, w_rw_n = 1'b1; reg [7:0] w_lo = 8'hff; reg w_rd92 = 1'b0, w_rd93 = 1'b0;   // the last two: w_ff, a read, w_lo = $92, $93 (timing)
    wire gime_selected = cpu_addr_hi_ff && lo >= 8'h90 && lo <= 8'hbf;
    always @(posedge clk) begin w_ff <= cpu_addr_hi_ff; w_gime <= gime_selected; w_rw_n <= cpu_rw_n; w_lo <= lo; w_rd92 <= cpu_addr_hi_ff && cpu_rw_n && lo == 8'h92; w_rd93 <= cpu_addr_hi_ff && cpu_rw_n && lo == 8'h93; end
    // One bit per register the timer, interrupts and picture latches look at, decoded with the same copy (timing): w_at[k] is
    // w_ff && w_lo == 8'h9k && R/W low.
    reg [9:1] w_at = 9'd0; integer wk;
    always @(posedge clk) for (wk = 1; wk < 10; wk = wk + 1) w_at[wk] <= cpu_addr_hi_ff && !cpu_rw_n && lo == {4'h9,wk[3:0]};
    always @(posedge clk) begin
        pal_access <= e_fall && w_ff && w_lo[7:4] == 4'hb;
        pal_access_write <= !w_rw_n; pal_access_idx <= w_lo[3:0];
    end
    // What was last written to $FF90-$FF9F, for reading back while the enhanced modes are on, as on a GIME-X. 0 after a reset, as the registers. A write that
    // sets only the extra colour bits (bit 7, border and palette) is not kept: a value read and written again must give the colour back.
    reg [7:0] kept [0:15]; reg [15:0] kept_ok = 16'd0; reg [7:0] kept_r = 8'd0;
    wire extra_bits = enhanced && cpu_data[7];
    always @(posedge clk) kept_r <= !kept_ok[rd_lo[3:0]] ? 8'd0 : rd_lo[3:0] == 4'h4 ? {4'd0,kept[rd_lo[3:0]][3:0]} : kept[rd_lo[3:0]];
    wire keep_w = e_fall && w_gime && !w_rw_n && w_lo[7:4] == 4'h9 && !(w_lo[3:0] == 4'ha && extra_bits);
    always @(posedge clk) if (keep_w) kept[w_lo[3:0]] <= cpu_data;
    always @(posedge clk or negedge reset_n) if (!reset_n) kept_ok <= 16'd0; else if (keep_w) kept_ok[w_lo[3:0]] <= 1'b1;
    // The memory window of the GIME-X and CoCo3FPGA, while the enhanced modes are on (docs/ENHANCED-MODES.md, section 6). $FFE1-$FFE3 the address for
    // writes, $FFE4-$FFE6 for reads, $FFE7 bit 0 adds 1 after each write, bit 1 after each read; a read or write of $FFE8 or $FFE9 is a RAM cycle there. $FFE0 is
    // the 256-colour palette's entry number (gime_beam_video.v), kept here only to be read back. The low address byte is known four clocks before the
    // high one, so its part of the decode is a register.
    reg [22:0] win_dst = 23'd0, win_src = 23'd0; reg [1:0] win_inc = 2'd0; reg [7:0] win_idx = 8'd0, win_r = 8'd0;
    reg win_lo = 1'b0, win_reg_lo = 1'b0;
    always @(posedge clk) begin win_lo <= enhanced && lo[7:1] == 7'h74; win_reg_lo <= enhanced && lo[7:3] == 5'h1c; end
    // win_lo && cpu_addr_hi_ff, as a register (timing): it chooses the memory address
    reg win_sel = 1'b0; always @(posedge clk) win_sel <= COCO3_SOCKET && win_lo && cpu_hi_ff_next;
    assign cpu_mem_window = win_sel;
    wire win_reg = COCO3_SOCKET && win_reg_lo && cpu_addr_hi_ff;
    // Chosen by R/W as the bus samples it, a clock ahead, so that it is there together with cpu_rw_n (timing): both addresses stand still from the E fall on.
    reg [22:0] win_addr = 23'd0; always @(posedge clk) win_addr <= cpu_rw_next ? win_src : win_dst;
    always @(posedge clk) case (rd_lo[2:0])
        3'd0: win_r <= win_idx;       3'd1: win_r <= {1'b0,win_dst[22:16]}; 3'd2: win_r <= win_dst[15:8]; 3'd3: win_r <= win_dst[7:0];
        3'd4: win_r <= {1'b0,win_src[22:16]}; 3'd5: win_r <= win_src[15:8]; 3'd6: win_r <= win_src[7:0];  default: win_r <= {6'd0,win_inc};
    endcase
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin win_dst <= 23'd0; win_src <= 23'd0; win_inc <= 2'd0; win_idx <= 8'd0; end
        else if (e_fall && w_ff && enhanced && w_lo[7:4] == 4'he) begin
            if (!w_rw_n) case (w_lo[3:0])
                4'h0: win_idx <= cpu_data;
                4'h1: win_dst[22:16] <= cpu_data[6:0]; 4'h2: win_dst[15:8] <= cpu_data; 4'h3: win_dst[7:0] <= cpu_data;
                4'h4: win_src[22:16] <= cpu_data[6:0]; 4'h5: win_src[15:8] <= cpu_data; 4'h6: win_src[7:0] <= cpu_data;
                4'h7: win_inc <= cpu_data[1:0];
                4'h8, 4'h9: if (win_inc[0]) win_dst <= win_dst + 23'd1;
                default: ;
            endcase
            else if (w_lo[3:1] == 3'd4 && win_inc[1]) win_src <= win_src + 23'd1;
        end
    wire io_selected = cpu_addr_hi_ff && lo < 8'he0;
    wire vector_selected = cpu_addr_hi_ff && lo >= 8'he0;
    wire [2:0] cpu_block = cpu_addr[15:13];
    wire [3:0] mmu_index = {init1[0],cpu_block};
    // COCO (bit 7) selects the compatibility video/register personality;
    // it does not disable address translation.  Software such as the CoCo 3
    // memory checker deliberately leaves compatibility video selected while
    // enabling the MMU with bit 6.  Coupling the two bits aliases every MMU
    // page back into the fixed upper 64K and makes a 512K machine appear to
    // contain only 64K/128K.
    wire mmu_enabled = init0[6];
    wire [5:0] selected_mmu_page = mmu[mmu_index];
    // INIT0.MC3 makes $FE00-$FEFF the GIME's constant system page.  It is
    // always physical block $3F, independent of the selected MMU task and
    // block-7 register.  NitrOS-9 relies on this for its direct-page kernel
    // globals while switching tasks.
    wire constant_fe_page = init0[3] && cpu_addr_hi_fe; assign fe_constant = init0[3];
    // In MMU RAM/ROM mode, $3C-$3F in any MMU slot select ROM.  The two
    // low page bits are supplied by the destination slot, not by the value
    // written to the MMU register.  Consequently a RAM page such as $00
    // mapped at CPU $8000 must remain RAM; ROM is not a fixed CPU window.
    // Predecode ROM-capable MMU pages on register writes. The cartridge
    // select path needs only this bit; selecting all six page bits and then
    // reducing four of them was the longest 108-MHz pad-control path.
    reg mmu_rom_flag [0:15];
    wire mmu_rom_page = mmu_rom_flag[mmu_index];
    wire legacy_rom_window = !mmu_enabled && cpu_addr >= 16'h8000;
    wire mapped_rom_window = mmu_enabled && mmu_rom_page;
    // The hardware-vector page is always supplied by the internal ROM,
    // including while TY selects all-RAM mode.  Keeping vector_selected
    // outside the ram_mode qualification is essential: IRQ entry commonly
    // occurs after Extended BASIC has enabled all-RAM, and otherwise FFF8/9
    // are incorrectly translated through the RAM/MMU path.
    wire mapped_rom_selected = !ram_mode && !io_selected &&
                      !constant_fe_page &&
                      (legacy_rom_window || mapped_rom_window);
    wire [14:0] rom_byte_addr = vector_selected ? cpu_addr[14:0] :
                                mmu_enabled ? {cpu_block[1:0],cpu_addr[12:0]} :
                                              cpu_addr[14:0];
    wire [1:0] rom_map = init0[1:0];
    // TINS=0 selects the horizontal-sync clock, not an unrelated nominal
    // 63.5 us divider.  Sharing the actual HS edge keeps timer-driven raster
    // effects phase-locked to HBORD and to the displayed scan lines.
    // The chip's register latches are open while E is high in a write, so a write acts from there on, not from the E fall. That
    // matters for the timer ($FF91 bit 5, $FF95), the interrupt enables and the picture's latches (vmode_live, vres_live). Here
    // the timer sees the write data from 6 clocks after E rises (22 after Q, 192 ns), just before its step inside E high; the
    // enables, where a false bit would set a flag, from 9 (218 ns). A 1.79 MHz 6809 has its data out 110 ns after Q.
    // Not in turbo, which a GIME87 does not have: there a write acts at the E fall.
    reg [5:0] e_age = 6'd0;                 // clocks since E rose: E is high for 32 at 1.79 MHz, 64 at 0.89
    always @(posedge clk) e_age <= !e ? 6'd0 : e_age == 6'd63 ? e_age : e_age + 1'b1;
    // e_age >= 5, 6, 8, 9 from registers (timing, 2027-01-01). E itself need not be looked at below: in the one clock after it fell, before e_age is 0 again, e_fall is set anyway
    reg [3:0] age = 0; always @(posedge clk) age <= {e && e_age >= 6'd8, e && e_age >= 6'd7, e && e_age >= 6'd5, e && e_age >= 6'd4};
    wire w_live = (age[1] || e_fall) && !turbo, w_live_late = (age[3] || e_fall) && !turbo;
    wire live91 = w_live && w_at[1], live94 = w_live && w_at[4], live95 = w_live && w_at[5];
    // The write data's way to the interrupt flags (timer clock select, expiry, enable, flag) was the longest in the full variant. So the
    // timer's clock select and the interrupt enables are taken a clock ahead: the live forms (*_live, unused in the chip) one clock earlier
    // in E, with the data of that clock, which has long been steady. Equal at every clock, in turbo too: sim/boot_sync.sv checks it.
    wire tins_live = live91 ? cpu_data[5] : init1[5];
    wire w_pre = age[0] && !turbo || e_fall, w_pre_late = age[2] && !turbo || e_fall;
    reg tins = 1'b0, d5_r = 1'b0; reg [5:0] irq_en = 6'd0, firq_en = 6'd0;
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin tins <= 1'b0; irq_en <= 6'd0; firq_en <= 6'd0; end
        else begin
            tins    <= w_pre && w_at[1]      ? cpu_data[5]   : init1[5];
            irq_en  <= w_pre_late && w_at[2] ? cpu_data[5:0] : irq_enable;
            firq_en <= w_pre_late && w_at[3] ? cpu_data[5:0] : firq_enable;
        end
    always @(posedge clk) d5_r <= cpu_data[5];
    assign vmode_live = w_live_late && w_at[8] ? cpu_data : vmode, vres_live = w_live_late && w_at[9] ? cpu_data : vres;
    reg hs_in_live91 = 1'b0;                          // /HS fell, and was counted, inside this write
    always @(posedge clk) hs_in_live91 <= live91 && (hs_in_live91 || (prior_line_hs_n && !line_hs_n));
    wire timer_clock = tins ?
        (COCO3_SOCKET ? (master_tick && timer_divider == 13'd3) : timer_divider == 13'd29) :
                                  (COCO3_SOCKET ? (prior_line_hs_n && !line_hs_n) : (prior_hs_n && !hs_n));
    // GIME87 (measured 2026-12-13/15, GRACEX on two chips): the 279 ns timer's /IRQ falls about 352 ns after the CPU's
    // E fall at 1.79 MHz (reload 399); counting on the fourth dot tick put ours 163 ns later. The countdown now steps
    // 20 clocks (175 ns, 2.5 dots) before that dot tick: one dot tick into the period plus 4 clocks. The divider and
    // the 32-clock period are unchanged; the line-clock timer (TINS=0) is unchanged.
    reg [2:0] mt_cnt = 3'd0;                          // clocks since the last dot tick
    always @(posedge clk) mt_cnt <= master_tick ? 3'd0 : mt_cnt + 1'b1;
    // That step is timer_divider==1 && mt_cnt==3 && !master_tick. It is formed one clock ahead as step_r (timing):
    // mt_cnt is 3 exactly when it was 2 with no dot tick, a dot tick cannot follow 4 clocks after the last one, and the
    // divider stays at 1 unless a dot tick or a reset to 0 comes between; resets set div_rst. sim/boot_sync.sv checks
    // it against the live form at every clock.
    reg step_r = 1'b0, div_rst = 1'b0;
    wire timer_step = tins ?
        (COCO3_SOCKET ? (step_r && !div_rst) : timer_clock) : timer_clock;
    // The interval timer, as the GIME87's gates have it (gime-die; the rules are also Luc Dion's measurements, gime-measurements
    // section 1). It never stops. Every step: at 0 it reloads and raises timer_event, otherwise it counts down and timer_event
    // falls. So the period is N+1; with N = 0 it stays at 0 and timer_event stays high: one expiry, then none. $FF95 alone changes
    // only what the next reload takes, which starts a timer that stands at 0.
    // While $FF94 is written the chip steps the timer from its 279 ns clock, and such a step loads. That is one step at 1.79 MHz
    // and two at 0.89 MHz, where E is high twice as long. With the line clock selected there is one more as the write ends, if
    // /HS is low then: the switch back to it is itself an edge (it still loads: no shift in Luc Dion's M5 V0.6 on a 1987).
    // $FF91 bit 5 only selects the clock; it reloads nothing. To the line clock while /HS is low is an edge too, one step.
    wire timer_zero = timer_count == 12'd0;
    wire [11:0] timer_n = live95 ? {timer_reload[11:8],cpu_data} : timer_reload;
    wire [11:0] timer_load = (GIME87 || timer_n == 0) ? timer_n : timer_n + 1'b1;   // 1986: N+2
    wire wr94 = e_fall && w_at[4], wr91 = e_fall && w_at[1];
    wire wr94_twice = !fast_mode || (!init1[5] && !line_hs_n);
    wire tins_edge = wr91 && init1[5] && !d5_r && !line_hs_n && !hs_in_live91;
    wire timer_go = (timer_step && !live94) || tins_edge;
    // an expiry: timer_event rises
    wire timer_expiry = wr94 ? (timer_zero && !timer_event) || (wr94_twice && n94_zero && !timer_zero) :
                        timer_go && timer_zero && !timer_event;
    // The interrupt sources as levels, active high, and the flags' set terms. A flag is set when (level AND enable bit) rises,
    // whichever of the two changes (gime-die; measured by Luc Dion, section 2): enabling a source that is already active sets it,
    // and writing $FF92/$FF93 never clears a flag, only reading does. The timer's term is its expiry, or enabling it while its
    // output is high.
    wire [5:0] int_level = {timer_event, COCO3_SOCKET ? hborder_level : !hs_n, COCO3_SOCKET ? vborder_level : !fs_n,
                            !serint_n, !keyint_n, !cart_n};
    wire rd92 = e_fall && !turbo && w_rd92, rd93 = e_fall && !turbo && w_rd93;
    wire [5:0] irq_en_live = w_live_late && w_at[2] ? cpu_data[5:0] : irq_enable, firq_en_live = w_live_late && w_at[3] ? cpu_data[5:0] : firq_enable;
    wire [5:0] irq_and = int_level & irq_en, firq_and = int_level & firq_en;
    wire [5:0] irq_set  = (irq_and & ~irq_gate)   | {timer_expiry && irq_en[5], 5'd0};
    wire [5:0] firq_set = (firq_and & ~firq_gate) | {timer_expiry && firq_en[5], 5'd0};
    // INIT0.MC1:MC0: 0x is 16K internal plus 16K external, 10 is
    // 32K internal, and 11 is 32K external except for vectors.  The FPGA
    // contains the complete internal 32K image; external portions must
    // release the data bus for the cartridge/motherboard path.
    // Decode the ROM bank independently of the MMU-page selection. Avoid
    // feeding the wide page mux through external-ROM decode and back into
    // the internal-ROM/address mux on the 108-MHz memory capture path.
    wire external_rom_bank = (!rom_map[1] && rom_byte_addr[14]) || rom_map == 2'b11;
    wire external_rom_selected = !vector_selected && mapped_rom_selected && external_rom_bank;
    wire rom_selected = vector_selected || (mapped_rom_selected && !external_rom_bank);
    // The same two decodes from the per-block tables (used for S0-S2). Outside $FFxx, rom_byte_addr[14] is address
    // bit 14 (block bit 1) in both MMU modes and the legacy window is block bit 2, so the tables hold everything but
    // the $FE-page and $FFxx terms, which are applied here. The tables follow the registers one clock late; the
    // bus takes an entry at least five clocks after the E fall on which any MMU or INIT register is written.
    // sim/boot_sync.sv checks both against the full decodes at every S0-S2 load.
    integer slot_k;
    always @(posedge clk)
        for (slot_k = 0; slot_k < 8; slot_k = slot_k + 1) begin
            slot_rom_tab[slot_k] <= !ram_mode && (mmu_enabled ? mmu_rom_flag[{init1[0],slot_k[2:0]}] : slot_k[2]) &&
                                    !((!rom_map[1] && slot_k[1]) || rom_map == 2'b11);
            slot_ext_tab[slot_k] <= !ram_mode && (mmu_enabled ? mmu_rom_flag[{init1[0],slot_k[2:0]}] : slot_k[2]) &&
                                    ((!rom_map[1] && slot_k[1]) || rom_map == 2'b11);
        end
    wire rom_selected_s = vector_selected || (!cpu_addr_hi_ff && !constant_fe_page && cpu_slot_rom);
    // Low-address-byte terms of the S0-S2 decode, as registers (timing, 2026-12-18). The socket bus captures the low
    // byte at its scan step 1 and loads S0-S2 at step T_HI+1, at least four clocks later, so these equal the live
    // compares whenever S0-S2 load (sim/pic.sv checks this at every load). The bus-to-S0-S2 path was the slowest in
    // the timing survey.
    reg s_lo_vec = 1'b1, s_lo_pia = 1'b0, s_lo_scs = 1'b0;
    always @(posedge clk) begin s_lo_vec <= lo >= 8'he0; s_lo_pia <= lo[7:6] == 2'b00; s_lo_scs <= lo[7:5] == 3'b010; end
    wire rom_selected_s_pad = (cpu_addr_hi_ffs && s_lo_vec) || (!cpu_addr_hi_ffs && !constant_fe_page && cpu_slot_rom);
    wire external_rom_selected_s = !cpu_addr_hi_ffs && !constant_fe_page && cpu_slot_ext;
    // The card supplies D7:D6 externally.  It has no GIME MMU-enable input,
    // so those two latched bits remain active over the GIME's fixed $38-$3f
    // compatibility pages when INIT0.MMU is clear.
    wire [3:0] external_page = DISTO_2MB ? disto_mmu[mmu_index] : 4'b0000;
    wire [22:0] compatibility_ram_address =
        {external_page,3'b111,cpu_addr};
    wire [22:0] ram_address_full = constant_fe_page ?
                              (23'h07fe00 + {15'd0,cpu_addr[7:0]}) :
                              mmu_enabled ?
                              {external_page,mmu[mmu_index],cpu_addr[12:0]} :
                              compatibility_ram_address;
    // The same address with bits 22:13 from the per-block page table (timing, Gowin 2026-12-11): in both MMU modes
    // bits 22:13 depend only on the block (cpu_addr[15:13]) and the registers, and the bus takes the block's entry
    // with the high byte, so the RAM address needs no MMU lookup after the high byte arrives. The table follows the
    // registers one clock late; the bus takes an entry at least five clocks after the E fall on which an MMU, INIT
    // or DISTO register is written. sim/boot_sync.sv checks this against ram_address_full while a cycle is open.
    integer page_k;
    always @(posedge clk)
        for (page_k = 0; page_k < 8; page_k = page_k + 1)
            slot_page_tab[10*page_k +: 10] <= {(DISTO_2MB ? disto_mmu[{init1[0],page_k[2:0]}] : 4'b0000),
                                               (mmu_enabled ? mmu[{init1[0],page_k[2:0]}] : {3'b111,page_k[2:0]})};
    // The constant page $FE00-$FEFF is $07FE00-$07FEFF, page $03F with the address's own low 13 bits: the bus puts that page there (timing, 2027-01-01).
    wire [22:0] ram_address = cpu_mem_window ? win_addr : {cpu_page,cpu_addr[12:0]};

    assign cpu_mem_read = cpu_rw_n && !gime_selected &&
                          (!io_selected || vector_selected) &&
                          !external_rom_selected &&
                          !(COCO3_SOCKET && rom_selected) || (cpu_rw_n && cpu_mem_window);
    // ROM is a read overlay. Writes still reach the translated RAM beneath
    // it, which is required by MMU memory probes and shadow-RAM software.
    // Not in $FF00-$FFFF: a GIME87 has no RAM cycle anywhere in that page, $FFE0-$FFFF included (gates: gime-die; $FFE0 measured, 2026-12-29), but for the memory window.
    assign cpu_mem_write = !cpu_rw_n && (!cpu_addr_hi_ff || cpu_mem_window);
    assign cpu_mem_is_rom = !COCO3_SOCKET && cpu_rw_n && rom_selected;
    assign cpu_mem_addr = (!COCO3_SOCKET && cpu_rw_n && rom_selected) ?
                          {8'd0,rom_byte_addr} : ram_address;
    assign core_data_oe = e && cpu_rw_n && (gime_selected || win_reg);
    assign irq_assert = init0[5] && |irq_pending;
    assign firq_assert = init0[4] && |firq_pending;
    assign compatibility_mode = init0[7];
    // Preserve the native CoCo 3 reset speed. Before the first explicit
    // $FFD8/$FFD9 write, compatibility software sees the slow CoCo 2 rate.
    assign fast_mode=selected_fast_mode&&
                     (!compatibility_mode||speed_explicit);
    assign video_bank = DISTO_2MB ? disto_video_bank : 4'b0000;
    assign mmu_task0_page_debug=mmu[{1'b0,cpu_block}];
    assign mmu_task1_page_debug=mmu[{1'b1,cpu_block}];
    assign mmu_task_debug=init1[0];
    assign mmu_enabled_debug=mmu_enabled;
    // Complete live state for the fixed HDMI debugger status row.  Keep the
    // bus byte-oriented so the display side can print the same values a CPU
    // read would see without reconstructing partial registers.
    assign gime_register_debug={init0,init1,vmode,vres,
        {2'b00,border_color},{4'b0000,vertical_scroll},video_offset,
        horizontal_offset,{1'b0,sam_video_offset}};
    // Byte-for-byte FF90..FF9F snapshot for the field logger. Read-only
    // diagnostic fanout; it does not alter GIME register timing.
    assign gime_trace_registers={init0,init1,{2'b00,irq_enable},
        {2'b00,firq_enable},{4'b0000,timer_reload[11:8]},
        timer_reload[7:0],8'h00,8'h00,vmode,vres,
        {2'b00,border_color},{2'b00,nocan3_cpu_bank,disto_video_bank},
        {4'b0000,vertical_scroll},video_offset,horizontal_offset};

    genvar p;
    generate
        for (p=0;p<16;p=p+1) begin : flatten_palette
            assign palettes[p*6 +: 6] = palette[p];
            assign mmu_register_debug[p*6 +: 6] = mmu[p];
        end
    endgenerate

    always @(*) begin
        // S1/S2 physically enable the motherboard EXTROM/ROM devices.  All
        // FPGA-owned RAM, internal CoCo 3 ROM, vectors and GIME registers use
        // S0 so those legacy ROMs cannot contend with the FPGA data driver.
        // Only an external-ROM mapping is released to the cartridge select.
        // S is purely an address-region decode.  Do not feed the RAM/ROM
        // request qualifiers back into this pad path: those qualifiers add
        // the MMU, R/W and I/O decode to an output which only needs to know
        // whether the selected ROM window is external.  Everything below
        // FF00 is FPGA RAM/internal ROM unless that one external-ROM case
        // applies; vectors and GIME registers are FPGA-owned as well.
        if (COCO3_SOCKET) begin
            // CoCo 3 IC9 (74LS138, not qualified by E or R/W):
            //   0=/ROM  1=/CTS  2=PIAs (A5 picks one)  6=/SCS  7=none.
            // IC2's /OE is grounded, so ROM codes are issued for reads only.
            sam_s = 3'd7;
            if (cpu_rw_n && rom_selected_s_pad) sam_s = 3'd0;
            else if (cpu_rw_n && external_rom_selected_s) sam_s = 3'd1;
            else if (cpu_addr_hi_ffs && s_lo_pia) sam_s = 3'd2;
            else if (cpu_addr_hi_ffs && s_lo_scs) sam_s = 3'd6;
        end else if (external_rom_selected)
            sam_s = 3'd3;
        else if (!cpu_addr_hi_ff)
            sam_s = 3'd0;
        else case (cpu_addr[7:4])
            4'h0,4'h1: sam_s = 3'd4; // PIA0
            4'h2,4'h3: sam_s = 3'd5; // PIA1
            4'h4,4'h5: sam_s = 3'd6; // cartridge control
            4'h6,4'h7,4'h8,
            4'hc,4'hd: sam_s = 3'd7; // spare/cart I/O and SAM strobes
            // $FF90-$FFBF are GIME registers and $FFE0-$FFFF are internal
            // vectors; both are FPGA-owned and therefore use S0.
            default: sam_s = 3'd0;
        endcase

        core_rdata = 8'hff;
        if (cpu_addr_hi_ff) case (rd_lo)
             8'h92: core_rdata = {bus_left[7:6],irq_shown};   // six bits: 7-6 are left from the cycle before (measured, GREADS)
             8'h93: core_rdata = {bus_left[7:6],firq_shown};
            default: begin
                if (rd_lo[7:4] == 4'ha)
                    // Read the latched DISTO page bits, independent of the active task (without a 2 MB board a GIME87 gives leftovers here too).
                    core_rdata = {DISTO_2MB ? disto_mmu[rd_lo[3:0]][1:0] :
                                  2'b00,mmu[rd_lo[3:0]]};
                else if (rd_lo[7:4] == 4'hb)
                    core_rdata = {enhanced ? 2'b00 : bus_left[7:6],palette[rd_lo[3:0]]};
                else if (rd_lo[7:4] == 4'h9)
                    core_rdata = enhanced && rd_lo[3:1] != 3'd3 ? kept_r : bus_left;   // GIME87: no register can be read back, the byte of the cycle before; $FF96, $FF97 never
                else if (win_reg_lo) core_rdata = win_r;
            end
        endcase
    end

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            init0 <= 8'h00;
            init1 <= 8'h00;
            irq_enable <= 6'd0;
            firq_enable <= 6'd0;
            irq_pending <= 6'd0;
            firq_pending <= 6'd0;
            irq_shown <= 6'd0; clr92 <= 3'd0; clr93 <= 3'd0;
            firq_shown <= 6'd0;
            e_prev <= 1'b0;
            timer_reload <= 12'd0;
            timer_count <= 12'hfff; timer_event <= 1'b0;   // as the chip's reset leaves them
            irq_gate <= 6'd0; firq_gate <= 6'd0;
            blink <= 1'b0; blink_half <= 1'b0;
            timer_divider <= 13'd0; step_r <= 1'b0; div_rst <= 1'b0;
            prior_hs_n <= 1'b1;
            prior_line_hs_n <= 1'b1;
            // A CoCo 3 powers up and resets at 0.89 MHz.
            selected_fast_mode <= COCO3_SOCKET ? 1'b0 : 1'b1;
            speed_explicit <= 1'b0;
            turbo <= 1'b0;
            vmode <= 8'h00;
            vres <= 8'h00;
            border_color <= 6'd0;
            vertical_scroll <= 4'd0;
            video_offset <= 16'd0;
            horizontal_offset <= 8'd0;
            disto_video_bank <= 4'd0;
            nocan3_cpu_bank <= 2'd0;
            sam_video_mode <= 3'd0;
            sam_video_offset <= 7'd0;
            ram_mode <= 1'b0;
            // Both MMU tasks power up with the logical 64K window on the
            // uppermost 64K of 512K RAM.  Each task owns eight 8K blocks;
            // using i directly here formerly wrapped task 1 to pages 00-07.
            for (i=0;i<16;i=i+1) begin
                mmu[i] <= 6'h38 + {3'b000,i[2:0]};
                mmu_rom_flag[i] <= i[2];
                disto_mmu[i] <= 4'b0000;
            end
            // CoCo3FPGA RGB defaults.  The former values were its composite
            // approximations and produced visibly wrong HDMI/derived-CVBS.
            palette[0]<=6'd18; palette[1]<=6'd54; palette[2]<=6'd9;  palette[3]<=6'd36;
            palette[4]<=6'd63; palette[5]<=6'd27; palette[6]<=6'd45; palette[7]<=6'd38;
            palette[8]<=6'd0;  palette[9]<=6'd18; palette[10]<=6'd0; palette[11]<=6'd63;
            palette[12]<=6'd0; palette[13]<=6'd18; palette[14]<=6'd0; palette[15]<=6'd38;
        end else begin
            prior_hs_n <= hs_n;
            prior_line_hs_n <= line_hs_n;

            // (the timer's bit already holds an expiry of this clock, so that it sets the flag once)
            irq_gate  <= {irq_en[5]  && (timer_event || timer_expiry), irq_and[4:0]};
            firq_gate <= {firq_en[5] && (timer_event || timer_expiry), firq_and[4:0]};

            // The 279 ns clock runs all the time, in step with E: every E fall is at the same point of it (not in turbo, which a
            // GIME87 does not have: there only a $FF94 write sets its phase).
            step_r <= tins && timer_divider == 13'd1 && mt_cnt == 3'd2 && !master_tick;
            div_rst <= e_fall && (!turbo || wr94);
            if (e_fall && (!turbo || wr94)) timer_divider <= 13'd0;
            else if (COCO3_SOCKET ? (master_tick && timer_divider == 13'd3) : timer_divider == 13'd29) timer_divider <= 13'd0;
            else if (!COCO3_SOCKET || master_tick) timer_divider <= timer_divider + 1'b1;
            if (wr94) begin
                timer_count <= (GIME87 || n94_zero) ? {cpu_data[3:0],timer_reload[7:0]} : {cpu_data[3:0],timer_reload[7:0]} + 1'b1;
                timer_event <= wr94_twice ? n94_zero : timer_zero;
            end else if (timer_go) begin
                timer_count <= timer_zero ? timer_load : timer_count - 1'b1;
                timer_event <= timer_zero;
            end
            // GIME87 (GBLINK): two expiries a phase; the expiry that stops the timer counts, a write that only restarts it does not.
            if (timer_expiry) {blink,blink_half} <= {blink,blink_half} + 1'b1;

            e_prev <= e;
            // What a $FF92/$FF93 read shows. A GIME87 passes the flags to the bus as long as E is high (measured, gime-data; read in the
            // gates, gime-die). Here until 8 clocks before E falls: the pins follow one clock
            // later and are steady about 50 ns before the CPU takes them (a 68B09E needs 40). The latest flag known to be returned comes
            // 104 ns before (/IRQ pin), 9 to 10 clocks here. In turbo, which a GIME87 does not have: as E rises.
            if (e && (!e_prev || (!turbo && e_age < (fast_mode ? 6'd24 : 6'd56)))) begin irq_shown <= irq_pending; firq_shown <= firq_pending; end
            // A read clears the flags it showed at its E fall; one that comes then or in the next 7 clocks (61 ns) is lost, as on a GIME87.
            // Measured there: HBORD 36 ns after E falls is lost, the timer at 74 ns is kept (gime-data, GRACEB and GRACEX); here those are set
            // 6 and 8 clocks after. The gates: a pulse from the end of the read to the next edge of the 3.58 MHz clock (gime-die).
            clr92 <= rd92 ? 3'd7 : clr92 - (clr92 != 0); clr93 <= rd93 ? 3'd7 : clr93 - (clr93 != 0);
            // One set in the 8 clocks before E falls was not shown and stays for the next read (a GIME87 returns at least the earlier of these
            // at once). In turbo, which a GIME87 does not have, none is lost.
            for (k = 0; k < 6; k = k + 1) begin
                if (irq_set[k] && !rd92 && clr92 == 0) irq_pending[k] <= 1'b1;
                else if (e_fall && w_rd92 && irq_shown[k]) irq_pending[k] <= 1'b0;
                if (firq_set[k] && !rd93 && clr93 == 0) firq_pending[k] <= 1'b1;
                else if (e_fall && w_rd93 && firq_shown[k]) firq_pending[k] <= 1'b0;
            end

            if (e_fall && !w_rw_n) begin
                // CoCo speed-control POKEs remain available in native mode.
                if ((w_ff && w_lo == 8'hd8)) begin
                    selected_fast_mode <= 1'b0;
                    turbo <= 1'b0;
                    speed_explicit <= 1'b1;
                end
                if ((w_ff && w_lo == 8'hd9)) begin
                    selected_fast_mode <= 1'b1;
                    turbo <= COCO3_SOCKET && cpu_data == 8'h5a;
                    speed_explicit <= 1'b1;
                end
                // Legacy SAM controls retained by the GIME.  V0:V2 still
                // control compatibility-video DMA geometry independently of
                // the MC6847 GM pins on PIA1.  Games such as Mega-Bug use
                // the 128x96 SAM geometry even when the live GM value would
                // otherwise look like a 192-line fetch to a simplified VDG.
                // Each paired address clears/sets one bit. TY selects
                // ROM-overlay versus all-RAM mapping.  The CoCo 3 GIME
                // ignores the legacy SAM P1 strobes at FFD4/FFD5; Extended
                // BASIC writes FFD5 during startup and expects no remapping.
                if ((w_ff && w_lo >= 8'hc0 && w_lo <= 8'hc5))
                    sam_video_mode[(w_lo-8'hc0)>>1] <= w_lo[0];
                if ((w_ff && w_lo >= 8'hc6 && w_lo <= 8'hd3))
                    sam_video_offset[(w_lo-8'hc6)>>1] <= w_lo[0];
                if ((w_ff && w_lo == 8'hde)) ram_mode <= 1'b0;
                if ((w_ff && w_lo == 8'hdf)) ram_mode <= 1'b1;
                if (w_gime) begin
                    case (w_lo)
                         8'h90: init0 <= cpu_data;
                         8'h91: init1 <= cpu_data;
                         8'h92: irq_enable <= cpu_data[5:0];
                         8'h93: firq_enable <= cpu_data[5:0];
                         8'h94: timer_reload[11:8] <= cpu_data[3:0];      // and loads the timer, above
                         8'h95: timer_reload[7:0] <= cpu_data;
                         8'h98: vmode <= cpu_data;
                         8'h99: vres <= cpu_data;
                         8'h9a: border_color <= cpu_data[5:0];
                         8'h9b: if (DISTO_2MB)begin
                            disto_video_bank <= NOCAN3_8MB ? cpu_data[3:0] : {2'b00,cpu_data[1:0]};
                            nocan3_cpu_bank <= NOCAN3_8MB ? cpu_data[5:4] : 2'b00;
                        end
                         8'h9c: vertical_scroll <= cpu_data[3:0];
                         8'h9d: video_offset[15:8] <= cpu_data;
                         8'h9e: video_offset[7:0] <= cpu_data;
                         8'h9f: horizontal_offset <= cpu_data;
                        default: begin
                            if ((w_ff && w_lo >= 8'ha0 && w_lo <= 8'haf)) begin
                                mmu[w_lo[3:0]] <= cpu_data[5:0];
                                mmu_rom_flag[w_lo[3:0]] <= &cpu_data[5:2];
                                if (DISTO_2MB)
                                    disto_mmu[w_lo[3:0]] <=
                                        {nocan3_cpu_bank,cpu_data[7:6]};
                            end
                            else if ((w_ff && w_lo >= 8'hb0 && w_lo <= 8'hbf))
                                if (!extra_bits) palette[w_lo[3:0]] <= cpu_data[5:0];
                        end
                    endcase
                end
            end
        end
    end
endmodule
