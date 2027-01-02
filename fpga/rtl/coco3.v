// SPDX-License-Identifier: GPL-3.0-or-later
// Derived from CoCoTANG (https://github.com/lfantoniosi/CoCoTANG, commit 5ae5314), Copyright (c) lfantoniosi,
// GPL-3.0-or-later. Modified for GIME-TANG by Daniel Spears, 2026; the changes are described in the comments.
// Portions follow CoCo3FPGA, Copyright (c) 2008 Gary Becker, BSD-style licence: fpga/COCO3FPGA_VIDEO_LICENSE.txt.
// CoCo 3 machine-specific block. CPU timing, GIME registers/address mapping
// and native video rendering live here; SDRAM and output scan conversion are
// provided by the board top level.
module coco3 #(
    parameter integer DEBUG_S2_VIDEO_MODE = 0,
    parameter integer DISTO_2MB = 0,
    parameter integer NOCAN3_8MB = 0,
    parameter integer COCO3_SOCKET = 0,
    parameter integer GIME87 = 0,
    parameter integer POINTER = 0,           // the sprite trial (gime_sprites.v) is built in
    parameter integer CVBS_REGISTERED_READ_ADDRESS = 0
) (
    input             clk,
    input             reset_n,
    input             cpu_reset_n,
    input             s2,
    input       [1:0] artifact_mode,
    input      [15:0] cpu_addr,
    input             cpu_addr_hi_ff, cpu_addr_hi_ffs, cpu_addr_hi_fe,   // cpu_addr[15:8]==$FF / $FE, registered with it
    output      [7:0] slot_rom_tab, slot_ext_tab,     // per-block ROM decode tables for the bus
    input             cpu_slot_rom, cpu_slot_ext,     // the bus's entry for cpu_addr[15:13]
    output            fe_constant,
    output     [79:0] slot_page_tab,                  // RAM page per block, for the bus
    input       [9:0] cpu_page,                       // the bus's entry for cpu_addr[15:13]
    input             cpu_rw_n, cpu_rw_next, cpu_hi_ff_next,        // the second: the next cycle's, a clock before cpu_rw_n takes it
    input       [7:0] cpu_data,
    input             serint_n,
    input             keyint_n,
    input             cart_n,
    output            irq_assert,
    output            firq_assert,
    output      [2:0] sam_s,
    output            e,
    output            q,
    output            both_low,        // !e && !q
    output            e_pin,
    output            q_pin,
    output            e_rise,
    output            e_fall,
    output            cpu_mem_read,
    output            cpu_mem_write,
    output            cpu_mem_is_rom, cpu_mem_window,
    output     [22:0] cpu_mem_addr,
    output      [7:0] core_rdata,
    input       [7:0] bus_left,          // what a read of $FF90-$FF9F returns (gime_tang_top.v)
    output            flag_read, output [5:0] flag_data,
    output            core_data_oe,

    input       [7:0] video_memory_data,
    input      [31:0] video_memory_data32,
    input             video_memory_valid,
    output            video_memory_request,
    output     [22:0] video_memory_addr,
    output            video_memory_free,       // gime_beam_video.v, mem_free
    output            video_memory_long,       // four words, each on video_memory_lword with video_memory_lwe
    input             video_memory_lwe, input [31:0] video_memory_lword,
    output      [7:0] active_height,
    output            frame_mark,
    input             acc_ready,
    output            scan_go, turbo_active,
    output            video_50hz,
    output            native_bit_plane,
    output            compatibility_video,
    output            hs_n,
    output            fs_n,
    output      [7:0] red,
    output      [7:0] green,
    output      [7:0] blue,
    output      [5:0] border_rgb,
    output            artifact_video_active,
    output            artifact_css,
    output            hblank,
    output            vblank,
    output            framebuffer_write,
    output     [15:0] framebuffer_write_addr,
    output      [5:0] framebuffer_write_data,

    input             hdmi_read_clk,
    input       [9:0] hdmi_source_x,
    input       [7:0] hdmi_source_y,
    input             hdmi_source_valid,
    input             hdmi_source_picture_active,
    input       [7:0] hdmi_prefetch_y,
    input             hdmi_prefetch_valid,
    output     [23:0] hdmi_pixel_data,
    output      [5:0] hdmi_left_border_data,
    output      [5:0] hdmi_right_border_data,
    output            hdmi_border_valid,
    output      [5:0] hdmi_vertical_left_border_data,
    output      [5:0] hdmi_vertical_right_border_data,
    output            hdmi_vertical_border_valid,
    input             hdmi_frame_start,
    input             hdmi_active_50hz,
    input       [8:0] hdmi_border_raster_y,
    input             cvbs_read_clk,
    input       [9:0] cvbs_read_address,
    input       [9:0] cvbs_source_x,
    input       [7:0] cvbs_source_y,
    input             cvbs_source_valid,
    input       [7:0] cvbs_prefetch_y,
    input             cvbs_prefetch_valid,
    input       [8:0] cvbs_border_raster_y,
    output      [5:0] cvbs_pixel_data,
    output      [5:0] cvbs_border_data,
    output      [5:0] cvbs_right_border_data,
    output            cvbs_border_valid,
    output      [5:0] cvbs_vertical_left_border_data,
    output      [5:0] cvbs_vertical_right_border_data,
    output            cvbs_vertical_border_valid,
    output      [5:0] mmu_task0_page_debug,
    output      [5:0] mmu_task1_page_debug,
    output            mmu_task_debug,
    output            mmu_enabled_debug,
    output     [79:0] gime_register_debug,
    output     [127:0] gime_trace_registers,
    output             gime_trace_sample,
    output     [8:0]   gime_trace_y,
    output     [7:0]   gime_trace_active_line,
    output     [1:0]   gime_trace_phase,
    output     [7:0]   gime_trace_cache_y,
    output             gime_trace_cache_valid,
    output     [22:0]  gime_trace_cache_start,
    output     [18:0]  gime_trace_dma_next_address,
    output     [7:0]   gime_trace_dma_next_y,
    output     [3:0]   gime_trace_dma_line,
    output     [95:0] mmu_register_debug,
`ifndef OLD_RENDERER
    input [11:0] beam_rd_addr, output [13:0] beam_rd_data, input enhanced, text_font, text_16, input [1:0] text_fonts, fl_we, input [8:0] fl_wa, input [31:0] fl_wd, output fl_open, input sg6, refresh_due,
    input pointer_on, input [15:0] pointer_x, input [7:0] pointer_y, input pointer_new, output row640, cpu_slow,
`endif
    output reg [31:0] raster_debug
);
    wire core_reset_n = reset_n && cpu_reset_n;

    wire fast_mode, turbo;
`ifndef OLD_RENDERER
    assign cpu_slow=!fast_mode && !turbo;
`endif
    wire compatibility_mode;
    wire [7:0] vmode;
    reg effective_bit_plane = 1'b0;
    wire compatibility_clock_tick,compatibility_clock_sync;
    gime_timing timing (
        // E/Q must run while the physical CPU is held in RESET; register and
        // video state remain reset until cpu_reset_n is released.
        .clk(clk), .reset_n(reset_n), .fast_mode(fast_mode), .turbo(turbo),
        .acc_ready(acc_ready),
        .scan_go(scan_go),.turbo_active(turbo_active),
        .e(e), .q(q), .both_low(both_low),
        .e_pin(e_pin), .q_pin(q_pin),
        .e_rise(e_rise), .e_fall(e_fall),
        .video_tick(compatibility_clock_tick),.video_e_fall(compatibility_clock_sync)
    );

    wire [7:0] vres;
    wire [5:0] border_color;
    wire [3:0] vertical_scroll;
    wire [15:0] video_offset;
    wire [7:0] horizontal_offset;
    wire [3:0] video_bank;
    assign compatibility_video = compatibility_mode;
    wire [2:0] sam_video_mode;
    wire [6:0] sam_video_offset;
    wire [95:0] palettes;
    wire pal_access, pal_access_write; wire [3:0] pal_access_idx;
    wire [9:0] raster_hx; wire [8:0] raster_line; wire raster_line_valid;
    wire hborder_irq_n;
    wire [8:0] debug_native_y;
    assign gime_trace_y=debug_native_y;
    wire hborder_level, vborder_level;
    wire vborder_irq_n;
    wire raw_vborder_irq_n;
    wire picture_fetch_complete;
    reg raw_vborder_prev=1'b1;
    reg vborder_pending=1'b0;
    reg safe_vborder_irq_n=1'b1;
    // Keep the original HBORD/PIA raster phase. Only hold an early native
    // VBORD until the last picture row is cached: its handler may change
    // live HOFF/palette registers for the following frame.
`ifndef OLD_RENDERER
    assign vborder_irq_n=raw_vborder_irq_n;   // the beam-synchronous path fetches with the raster: nothing to wait for
`else
    assign vborder_irq_n=compatibility_mode ? raw_vborder_irq_n : safe_vborder_irq_n;
`endif
    always @(posedge clk or negedge core_reset_n) begin
        if(!core_reset_n)begin
            raw_vborder_prev<=1'b1;
            vborder_pending<=1'b0;
            safe_vborder_irq_n<=1'b1;
        end else begin
            raw_vborder_prev<=raw_vborder_irq_n;
            safe_vborder_irq_n<=1'b1;
            if(compatibility_mode) vborder_pending<=1'b0;
            else if((vborder_pending || (raw_vborder_prev && !raw_vborder_irq_n)) &&
                    (picture_fetch_complete || active_height==0))begin
                safe_vborder_irq_n<=1'b0;
                vborder_pending<=1'b0;
            end else if(raw_vborder_prev && !raw_vborder_irq_n)
                vborder_pending<=1'b1;
        end
    end
    assign video_50hz = vmode[3];
    wire text_blink;                     // text blink, from the timer
    wire [7:0] vmode_live, vres_live;
`ifndef OLD_RENDERER
    wire vborder_level_r=vborder_level;
`else
    reg vborder_level_r=1'b1;            // as the event above: the level begins when the old renderer has cached the last row
    always @(posedge clk) if(!vborder_level) vborder_level_r<=1'b0; else if(compatibility_mode||!safe_vborder_irq_n) vborder_level_r<=1'b1;
`endif
    gime_registers #(.DISTO_2MB(DISTO_2MB),.NOCAN3_8MB(NOCAN3_8MB),
        .COCO3_SOCKET(COCO3_SOCKET),.GIME87(GIME87)) registers (
        .clk(clk), .reset_n(core_reset_n), .e(e), .e_fall(e_fall),
        .cpu_addr(cpu_addr), .cpu_addr_hi_ff(cpu_addr_hi_ff), .cpu_addr_hi_ffs(cpu_addr_hi_ffs), .cpu_addr_hi_fe(cpu_addr_hi_fe),
        .slot_rom_tab(slot_rom_tab), .slot_ext_tab(slot_ext_tab), .cpu_slot_rom(cpu_slot_rom), .cpu_slot_ext(cpu_slot_ext),
        .slot_page_tab(slot_page_tab), .cpu_page(cpu_page), .fe_constant(fe_constant),
        .cpu_rw_n(cpu_rw_n), .cpu_rw_next(cpu_rw_next), .cpu_hi_ff_next(cpu_hi_ff_next), .cpu_data(cpu_data),
        .serint_n(serint_n), .keyint_n(keyint_n), .cart_n(cart_n),
        .blink(text_blink),
        .hs_n(hborder_irq_n), .fs_n(vborder_irq_n),
        .line_hs_n(hs_n), .hborder_level(hborder_level), .vborder_level(vborder_level_r),
        .vmode_live(vmode_live), .vres_live(vres_live),
        .master_tick(compatibility_clock_tick),
        .irq_assert(irq_assert), .firq_assert(firq_assert),
        .fast_mode(fast_mode),.turbo(turbo),
        .enhanced(enhanced), .core_rdata(core_rdata), .bus_left(bus_left), .core_data_oe(core_data_oe), .flag_read(flag_read), .flag_data(flag_data), .sam_s(sam_s),
        .cpu_mem_read(cpu_mem_read), .cpu_mem_write(cpu_mem_write),
        .cpu_mem_is_rom(cpu_mem_is_rom), .cpu_mem_window(cpu_mem_window), .cpu_mem_addr(cpu_mem_addr),
        .vmode(vmode), .vres(vres), .border_color(border_color),
        .vertical_scroll(vertical_scroll), .video_offset(video_offset),
        .horizontal_offset(horizontal_offset),
        .video_bank(video_bank),
        .compatibility_mode(compatibility_mode),
        .sam_video_mode(sam_video_mode),
        .sam_video_offset(sam_video_offset), .palettes(palettes),
        .pal_access(pal_access),.pal_access_write(pal_access_write),.pal_access_idx(pal_access_idx),
        .mmu_task0_page_debug(mmu_task0_page_debug),
        .mmu_task1_page_debug(mmu_task1_page_debug),
        .mmu_task_debug(mmu_task_debug),
        .mmu_enabled_debug(mmu_enabled_debug),
        .gime_register_debug(gime_register_debug),
        .gime_trace_registers(gime_trace_registers),
        .mmu_register_debug(mmu_register_debug)
    );

    wire debug_bit_plane;
    wire [2:0] debug_hres;
    wire [1:0] debug_cres;
    wire [1:0] debug_lpf;
    wire [2:0] debug_lines_per_row_code;
    gime_mode_debug debug_modes (
        .clk(clk), .reset_n(core_reset_n), .button(s2),
        .bit_plane(debug_bit_plane), .hres(debug_hres),
        .cres(debug_cres), .lpf(debug_lpf),
        .lines_per_row_code(debug_lines_per_row_code)
    );

    // PIA1 PB drives the compatibility-mode MC6847 controls on a real
    // CoCo 3. Shadow the DDR/data selection for A/G, GM, CSS and SG4/SG6.
    reg [7:0] pia1_pb = 8'd0;
    reg [7:0] pia1_ddrb = 8'd0;
    reg [7:0] pia1_crb = 8'd0;
    always @(posedge clk or negedge core_reset_n) begin
        if (!core_reset_n) begin
            pia1_pb <= 8'd0;
            pia1_ddrb <= 8'd0;
            pia1_crb <= 8'd0;
        end else if (e_fall && !cpu_rw_n) begin
            if ((cpu_addr_hi_ff && cpu_addr[7:0] == 8'h23))
                pia1_crb <= cpu_data;
            else if ((cpu_addr_hi_ff && cpu_addr[7:0] == 8'h22)) begin
                if (pia1_crb[2]) pia1_pb <= cpu_data;
                else pia1_ddrb <= cpu_data;
            end
        end
    end
    wire [7:0] pia1_effective = pia1_pb & pia1_ddrb;
    wire compatibility_an_g = pia1_effective[7];
    wire [2:0] compatibility_gm = pia1_effective[6:4];

    function [2:0] compatibility_hres;
        input [2:0] gm;
        begin
            case (gm)
                3'd2,3'd4,3'd6,3'd7: compatibility_hres=3'd2; // 32 bytes
                default: compatibility_hres=3'd0;              // 16 bytes
            endcase
        end
    endfunction

    // Raster lines per graphics row. Extended BASIC sets SAM V = PMODE + 3 (its ROM, $95F2), so with the 16-byte rows
    // of PMODE 0 and 2, V = 3 is 96 rows (2x, 1536 bytes) and V = 5 is 192 rows (1x, 3072 bytes). Until 2026-12-24 they
    // were 3x and 2x, and the bottom of the picture was missing. V = 3 and 5 with 32-byte rows (V and GM disagreeing;
    // CoCoTANG notes Mega-Bug does this) are unchanged: not measured. Same rule in gime_scanline_buffer.v.
    wire compatibility_row16=compatibility_gm==3'd0||compatibility_gm==3'd1||
                             compatibility_gm==3'd3||compatibility_gm==3'd5;
    function [2:0] compatibility_lpr;
        input [2:0] sam_mode;
        input row16;
        begin
            if (sam_mode <= 3'd3 && !(row16 && sam_mode == 3'd3)) compatibility_lpr=3'b010;      // 64 lines, 3x
            else if (sam_mode <= 3'd5 && !(row16 && sam_mode == 3'd5)) compatibility_lpr=3'b001; // 96 lines, 2x
            else compatibility_lpr=3'b000;                 // 192 lines
        end
    endfunction

    assign native_bit_plane = effective_bit_plane;
    reg [3:0] effective_hres = 4'd0;
    reg [1:0] effective_cres = 2'd0;
    reg [1:0] effective_lpf = 2'd0;
    reg [2:0] effective_lines_per_row_code = 3'd3;
    // Debug modes always view physical RAM from zero.  Native GIME video uses
    // FF9D:FF9E multiplied by eight.  In compatibility mode the SAM F bits
    // supply the legacy display offset, while the GIME still contributes the
    // implemented high FF9D bits and low FF9E bits.  In particular, do not
    // assume the legacy screen is in the power-up $70000 compatibility bank:
    // CoVDG can allocate it in any physical 8K block.
    reg [18:0] effective_screen_base = 19'd0;
    always @(posedge clk or negedge core_reset_n) begin
        if (!core_reset_n) begin
            effective_bit_plane <= 1'b0;
            effective_hres <= 4'd0;
            effective_cres <= 2'd0;
            effective_lpf <= 2'd0;
            effective_lines_per_row_code <= 3'd3;
            effective_screen_base <= 19'd0;
        end else begin
            effective_bit_plane <= DEBUG_S2_VIDEO_MODE ? debug_bit_plane :
                                   compatibility_mode ? compatibility_an_g : vmode[7];
            // FF99 bits 4:2 are the GIME HRES field. FF98 bit 6 has no effect
            // on a GIME87 (GUNDEF steps 5 and 7, measured 2026-12-17), so
            // HRES[3] (the CoCo3FPGA 256-640 byte widths) stays 0.
            effective_hres <= DEBUG_S2_VIDEO_MODE ? {1'b0,debug_hres} :
                              compatibility_mode ?
                                  {1'b0,compatibility_hres(compatibility_gm)} :
                                  {1'b0,vres[4:2]};
            effective_cres <= DEBUG_S2_VIDEO_MODE ? debug_cres :
                              compatibility_mode ?
                                  (compatibility_an_g ?
                                      (compatibility_gm[0] ? 2'b00 : 2'b01) :
                                      2'b00) : vres[1:0];
            effective_lpf <= DEBUG_S2_VIDEO_MODE ? debug_lpf :
                             compatibility_mode ? 2'b00 : vres[6:5];
            // GIME LPR=000 means one raster line in native mode.  It must
            // not be used as the reset value while COCO=1: compatible
            // 32-column text is the MC6847 twelve-raster character cell.
            effective_lines_per_row_code <= DEBUG_S2_VIDEO_MODE ?
                debug_lines_per_row_code : compatibility_mode ?
                (compatibility_an_g ? compatibility_lpr(sam_video_mode,compatibility_row16) : 3'b111) :
                vmode[2:0];
            effective_screen_base <= DEBUG_S2_VIDEO_MODE ? 19'd0 :
                compatibility_mode ?
                    ({video_offset[15:13],16'b0} +
                     {10'd0,video_offset[5:0],3'b0} +
                     {3'd0,sam_video_offset,9'b0}) :
                    {video_offset,3'b000};
        end
    end

    function [5:0] palette_rgb;
        input [5:0] color;
        begin palette_rgb={color[5],color[2],color[4],color[1],color[3],color[0]}; end
    endfunction
    wire artifact_pmode4=compatibility_mode && compatibility_an_g &&
                         compatibility_gm==3'd7 && artifact_mode!=0;
    assign artifact_video_active=artifact_pmode4;
    assign artifact_css=pia1_effective[3];
    // Artifacting applies only to the picture. The border remains the PMODE
    // source endpoint, matching MAME and avoiding a false edge-transition.
    assign border_rgb=artifact_pmode4 ?
        (pia1_effective[3] ? 6'h3e : 6'h18) : compatibility_mode ?
        (compatibility_an_g ?
            (pia1_effective[3] ? 6'b111111 : 6'b001100) : 6'b000000) :
        palette_rgb(border_color);
    assign framebuffer_write=1'b0;
    assign framebuffer_write_addr=16'd0;
    assign framebuffer_write_data=6'd0;

    // Register the translated physical write address before it fans out into
    // two sets of line-tag range comparators.  Besides making the snoop a
    // clean one-clock event, this avoids a long MMU-decode-to-cache-tag path.
    reg video_cpu_write_strobe = 1'b0;
    reg [22:0] video_cpu_write_addr = 23'd0;
    // GIME-TANG (timing, Gowin 2026-12-12): an identical copy for the compatibility capture, kept separate so each
    // copy can sit next to the comparators it feeds. Same values at every clock.
    (* syn_preserve = 1 *) reg capture_cpu_write_strobe = 1'b0;
    (* syn_preserve = 1 *) reg [22:0] capture_cpu_write_addr = 23'd0;
    always @(posedge clk or negedge core_reset_n) begin
        if (!core_reset_n) begin
            video_cpu_write_strobe <= 1'b0;
            video_cpu_write_addr <= 23'd0;
            capture_cpu_write_strobe <= 1'b0;
            capture_cpu_write_addr <= 23'd0;
        end else begin
            video_cpu_write_strobe <= e_fall && cpu_mem_write;
            capture_cpu_write_strobe <= e_fall && cpu_mem_write;
            if (e_fall && cpu_mem_write) begin
                video_cpu_write_addr <= cpu_mem_addr;
                capture_cpu_write_addr <= cpu_mem_addr;
            end
        end
    end
    // One renderer services both outputs. Compatibility graphics are first
    // captured with CSS on the machine raster; native modes fetch live RAM.
    wire [7:0] debug_dma_next_y,debug_fill_y;
    assign gime_trace_dma_next_y=debug_dma_next_y;
    wire [3:0] debug_scanline_state;
    wire compatibility_raster_sample;
    wire compatibility_raster_css;
    wire [7:0] compatibility_raster_y;
    wire [4:0] compatibility_raster_byte;
    wire compatibility_border_sample;
    wire compatibility_border_right;
    wire [8:0] compatibility_border_y;
    wire [5:0] compatibility_border_sample_rgb;
    wire renderer_memory_request,renderer_memory_valid;
    wire [22:0] renderer_memory_addr;
    wire [12:0] compatibility_bitmap_read_addr;
    wire [8:0] compatibility_bitmap_data;
    wire compatibility_bitmap_valid;
    wire [10:0] compatibility_row_bytes=compatibility_row16?11'd16:11'd32;
    wire [2:0] compatibility_capture_code=compatibility_lpr(sam_video_mode,compatibility_row16);
    wire [7:0] compatibility_capture_lpr={6'd0,compatibility_capture_code[1:0]}+8'd1;   // 3, 2 or 1 lines
`ifdef OLD_RENDERER
    assign video_memory_free=1'b0;                 // the sample player needs the beam's picture path
    gime_compat_capture compatibility_capture(
        .clk(clk),.reset_n(core_reset_n),
        .enable(compatibility_mode&&compatibility_an_g),
        .hdmi_frame_start(hdmi_frame_start),.sample(compatibility_raster_sample),
        .sample_y(compatibility_raster_y),.sample_byte(compatibility_raster_byte),
        .sample_css(compatibility_raster_css),.screen_base(effective_screen_base),
        .video_bank(video_bank),.row_bytes(compatibility_row_bytes),
        .lines_per_row(compatibility_capture_lpr),
        .cpu_write_strobe(capture_cpu_write_strobe),.cpu_write_addr(capture_cpu_write_addr),
        .read_addr(compatibility_bitmap_read_addr),.read_data(compatibility_bitmap_data),
        .display_valid(compatibility_bitmap_valid),
        .renderer_request(renderer_memory_request),.renderer_addr(renderer_memory_addr),
        .renderer_valid(renderer_memory_valid),
        .memory_request(video_memory_request),.memory_addr(video_memory_addr),
        .memory_valid(video_memory_valid),.memory_data(video_memory_data32));
    gime_scanline_buffer #(.CVBS_REGISTERED_READ_ADDRESS(CVBS_REGISTERED_READ_ADDRESS)) scanlines (
        .clk(clk),.reset_n(core_reset_n),
        .cpu_slow(!fast_mode&&!turbo),.cpu_turbo(turbo),
        .bit_plane(effective_bit_plane),
        .hres(effective_hres),
        .cres(effective_cres),
        .active_height(active_height),
        .lines_per_row_code(effective_lines_per_row_code),
        .vertical_scroll_in(vertical_scroll),
        .screen_base(effective_screen_base),
        .video_bank(video_bank),
        .horizontal_offset(horizontal_offset),
        .palettes(palettes),
        .pal_access(pal_access),.pal_access_write(pal_access_write),.pal_access_idx(pal_access_idx),
        .border_rgb(border_rgb),
        .raster_hx(raster_hx),.raster_line(raster_line),.raster_line_valid(raster_line_valid),
        .compatibility_mode(compatibility_mode),
        .compatibility_an_g(compatibility_an_g),
        .compatibility_gm(compatibility_gm),
        .compatibility_sam_mode(sam_video_mode),
        .compatibility_css(pia1_effective[3]),
        .compatibility_raster_write(compatibility_raster_sample&&compatibility_mode),
        .compatibility_raster_y(compatibility_raster_y),
        .compatibility_raster_byte(compatibility_raster_byte),
        .compatibility_raster_css(compatibility_raster_css),
        .compatibility_border_write(compatibility_border_sample),
        .compatibility_border_right(compatibility_border_right),
        .compatibility_border_y(compatibility_border_y),
        .compatibility_border_rgb(compatibility_border_sample_rgb),
        .compatibility_bitmap_valid(compatibility_bitmap_valid),
        .compatibility_bitmap_data(compatibility_bitmap_data),
        .compatibility_bitmap_read_addr(compatibility_bitmap_read_addr),
        .artifact_mode(artifact_mode),
        .blink(text_blink),
        .cpu_write_strobe(video_cpu_write_strobe),
        .cpu_write_addr(video_cpu_write_addr),
        .hdmi_read_clk(hdmi_read_clk),.hdmi_read_x(hdmi_source_x),
        .hdmi_display_y(hdmi_source_y),.hdmi_display_valid(hdmi_source_valid),
        .hdmi_picture_active(hdmi_source_picture_active),
        .hdmi_prefetch_y(hdmi_prefetch_y),.hdmi_prefetch_valid(hdmi_prefetch_valid),
        .hdmi_pixel_data(hdmi_pixel_data),
        .hdmi_left_border_data(hdmi_left_border_data),
        .hdmi_right_border_data(hdmi_right_border_data),
        .hdmi_border_valid(hdmi_border_valid),
        .hdmi_vertical_left_border_data(hdmi_vertical_left_border_data),
        .hdmi_vertical_right_border_data(hdmi_vertical_right_border_data),
        .hdmi_vertical_border_valid(hdmi_vertical_border_valid),
        .hdmi_frame_start(hdmi_frame_start),
        .picture_fetch_complete(picture_fetch_complete),
        .hdmi_active_50hz(hdmi_active_50hz),
        .hdmi_border_raster_y(hdmi_border_raster_y),
        .cvbs_read_clk(cvbs_read_clk),.cvbs_read_x(cvbs_source_x),
        .cvbs_read_address(cvbs_read_address),
        .cvbs_display_y(cvbs_source_y),.cvbs_display_valid(cvbs_source_valid),
        .cvbs_prefetch_y(cvbs_prefetch_y),.cvbs_prefetch_valid(cvbs_prefetch_valid),
        .cvbs_border_raster_y(cvbs_border_raster_y),
        .cvbs_pixel_data(cvbs_pixel_data),.cvbs_border_data(cvbs_border_data),
        .cvbs_right_border_data(cvbs_right_border_data),
        .cvbs_border_valid(cvbs_border_valid),
        .cvbs_vertical_left_border_data(cvbs_vertical_left_border_data),
        .cvbs_vertical_right_border_data(cvbs_vertical_right_border_data),
        .cvbs_vertical_border_valid(cvbs_vertical_border_valid),
        .memory_request(renderer_memory_request),.memory_addr(renderer_memory_addr),
        .memory_data(video_memory_data32),.memory_valid(renderer_memory_valid),
        .debug_dma_next_y(debug_dma_next_y),.debug_fill_y(debug_fill_y),
        .debug_state(debug_scanline_state),
        .trace_cache_y(gime_trace_cache_y),
        .trace_cache_valid(gime_trace_cache_valid),
        .trace_cache_start(gime_trace_cache_start),
        .trace_dma_next_address(gime_trace_dma_next_address),
        .trace_dma_line(gime_trace_dma_line)
    );
`else
    // The picture path of the GIME87, drawn in step with the raster: gime_beam_video.v. No line cache, no second path for CoCo modes.
    wire b_en,b_in,b_mono,b_p4,b_css,b_bpi,b_moch,b_two; wire [9:0] b_x; wire [8:0] b_y; wire [11:0] b_rgb,b_rgb2; wire beam_tick,beam_last; wire [9:0] beam_x;
    gime_beam_video beam(
        .clk(clk),.reset_n(core_reset_n),.tick(beam_tick),.x(beam_x),.y(debug_native_y),.last_line(beam_last),.fifty(video_50hz),
        .e(e),.q_in(q),.e_fall(e_fall),.io_page(cpu_addr_hi_ff),.rw_n(cpu_rw_n),.io_addr(cpu_addr[7:0]),.io_data(cpu_data),
        .bank(video_bank),.blink(text_blink),.rdue(refresh_due),.row640(row640),.enh(enhanced),.fnt(text_font),.t16(text_16),.fonts(text_fonts),.fl_we(fl_we),.fl_wa(fl_wa),.fl_wd(fl_wd),.fl_open(fl_open),.sg6(sg6),
        .mem_req(video_memory_request),.mem_addr(video_memory_addr),.mem_ack(video_memory_valid),.mem_data(video_memory_data32),.mem_free(video_memory_free),.mem_long(video_memory_long),.mem_lwe(video_memory_lwe),.mem_lword(video_memory_lword),
        .out_en(b_en),.out_x(b_x),.out_y(b_y),.out_rgb(b_rgb),.out_rgb2(b_rgb2),.out_inside(b_in),.out_mono(b_mono),.out_pmode4(b_p4),.out_css(b_css),.late(),.out_bpi(b_bpi),.out_moch(b_moch),.out_two(b_two));
    // The sprite trial, between the two; without it (POINTER=0) plain wires
    wire s_en,s_in,s_mono,s_p4,s_css,s_bpi,s_moch,s_two; wire [9:0] s_x; wire [8:0] s_y; wire [11:0] s_rgb,s_rgb2;
    generate if (POINTER) begin : sprite_stage
        gime_sprites sprites(.clk(clk),.reset_n(core_reset_n),.on(pointer_on),.new_x(pointer_x),.new_y(pointer_y),.new_xy(pointer_new),
            .in_en(b_en),.in_x(b_x),.in_y(b_y),.in_rgb(b_rgb),.in_rgb2(b_rgb2),.in_inside(b_in),.in_mono(b_mono),.in_pmode4(b_p4),.in_css(b_css),.in_bpi(b_bpi),.in_moch(b_moch),.in_two(b_two),
            .out_en(s_en),.out_x(s_x),.out_y(s_y),.out_rgb(s_rgb),.out_rgb2(s_rgb2),.out_inside(s_in),.out_mono(s_mono),.out_pmode4(s_p4),.out_css(s_css),.out_bpi(s_bpi),.out_moch(s_moch),.out_two(s_two));
    end else assign {s_en,s_x,s_y,s_rgb,s_rgb2,s_in,s_mono,s_p4,s_css,s_bpi,s_moch,s_two}={b_en,b_x,b_y,b_rgb,b_rgb2,b_in,b_mono,b_p4,b_css,b_bpi,b_moch,b_two};
    endgenerate
    gime_beam_output beam_output(.clk(clk),.artifact_mode(artifact_mode),
        .in_en(s_en),.in_x(s_x),.in_y(s_y),.in_rgb(s_rgb),.in_rgb2(s_rgb2),.in_inside(s_in),.in_mono(s_mono),.in_pmode4(s_p4),.in_css(s_css),.in_bpi(s_bpi),.in_moch(s_moch),.in_two(s_two),
        .rd_clk(hdmi_read_clk),.rd_addr(beam_rd_addr),.rd_data(beam_rd_data));
    // Outputs of the old renderer that nothing uses in this build
    assign {hdmi_pixel_data,hdmi_left_border_data,hdmi_right_border_data,hdmi_border_valid,hdmi_vertical_left_border_data,
            hdmi_vertical_right_border_data,hdmi_vertical_border_valid,cvbs_pixel_data,cvbs_border_data,cvbs_right_border_data,cvbs_border_valid,
            cvbs_vertical_left_border_data,cvbs_vertical_right_border_data,cvbs_vertical_border_valid}=0;
    assign {debug_dma_next_y,debug_fill_y,debug_scanline_state,gime_trace_cache_y,gime_trace_cache_valid,gime_trace_cache_start,
            gime_trace_dma_next_address,gime_trace_dma_line}=0;
    assign picture_fetch_complete=1'b1;
`endif

    function [7:0] line_count;
        input [1:0] value;
        input       unlocked;                          // 10: none on a GIME87, 210 in the enhanced modes
        begin case(value) 2'b00:line_count=192; 2'b01:line_count=199;
              2'b11:line_count=225; default:line_count=unlocked?210:0; endcase end
    endfunction
    assign active_height=line_count(effective_lpf,enhanced);
`ifndef OLD_RENDERER
    // Width of a dot from the mode as written, for the phase of /HS (same rule as in gime_beam_video.v)
    wire bg=compatibility_mode?compatibility_an_g:vmode[7];
    wire b0=compatibility_mode?compatibility_an_g&&(sam_video_mode[0]?compatibility_gm==0:compatibility_gm!=7):vres[0];
    wire b1=!compatibility_mode&&vres[1], b3=compatibility_mode?!compatibility_an_g||!sam_video_mode[0]:vres[3], b4=vres[4];
    wire [1:0] beam_dot_width = !bg ? {1'b0,!b4} :
        (b4&&!b1&&(b3==b0)) ? 2'd0 :
        ((!b4&&b3&&!b1&&!b0)||(b4&&!b3&&!b1&&b0)||(b4&&b3&&b1)) ? 2'd1 :
        ((!b4&&b3&&!b1&&b0)||(!b4&&!b3&&!b1&&!b0)||(b4&&!b3&&b1)) ? 2'd2 : 2'd3;
`endif
    gime_native_video #(.USE_CPU_VIDEO_CLOCK(1),.SINGLE_RASTER(COCO3_SOCKET)) native_video(
        // The raster keeps running through the RESET button.
        .clk(clk),.reset_n(COCO3_SOCKET ? reset_n : core_reset_n),.frame_mark(frame_mark),.video_50hz(video_50hz),
        .bit_plane(effective_bit_plane),.hres(effective_hres),.cres(effective_cres),.vmode(vmode),.ff99_hr2(vres[4]),
`ifndef OLD_RENDERER
        .dot_width(beam_dot_width),.live_x5(!compatibility_mode&&vres_live[2]),.live_50hz(vmode_live[3]),.live_lpf(vres_live[6:5]),.lines210(enhanced&&!compatibility_mode),
        .live_full(enhanced&&!compatibility_mode&&vmode_live[6]&&(!vmode_live[7]?!vres_live[2]:(vres_live[4:2]==3'b100&&vres_live[1:0]!=0||vres_live[4:2]==3'b101&&vres_live[1]||vres_live[4:2]==3'b110&&!vres_live[1]||vres_live[4:0]==5'b11111))),.tick_out(beam_tick),.x_out(beam_x),.last_line_out(beam_last),
`endif
        .hdmi_frame_start(hdmi_frame_start),
        .hdmi_active_50hz(hdmi_active_50hz),
        .active_height(active_height),.compatibility_mode(compatibility_mode),
        .compatibility_css(pia1_effective[3]),
        .compatibility_clock_tick(compatibility_clock_tick),
        .compatibility_clock_sync(compatibility_clock_sync),
        .compatibility_border_rgb(border_rgb),
        .pixel_rgb({hdmi_pixel_data[23:22],hdmi_pixel_data[15:14],
                    hdmi_pixel_data[7:6]}),.hs_n(hs_n),.fs_n(fs_n),
        .hborder_irq_n(hborder_irq_n),
        .hborder_level(hborder_level), .vborder_level(vborder_level),
        .vborder_irq_n(raw_vborder_irq_n),
        .hblank(hblank),.vblank(vblank),.debug_raster_y(debug_native_y),
        .trace_line_sample(gime_trace_sample),
        .trace_active_line(gime_trace_active_line),
        .trace_phase(gime_trace_phase),
        .compatibility_sample(compatibility_raster_sample),
        .compatibility_sample_css(compatibility_raster_css),
        .compatibility_sample_y(compatibility_raster_y),
        .compatibility_sample_byte(compatibility_raster_byte),
        .compatibility_border_sample(compatibility_border_sample),
        .compatibility_border_right(compatibility_border_right),
        .compatibility_border_y(compatibility_border_y),
        .compatibility_border_sample_rgb(compatibility_border_sample_rgb),
        .red(red),.green(green),.blue(blue),
        .raster_hx(raster_hx),.raster_line(raster_line),.raster_line_valid(raster_line_valid));

    // Snapshot renderer/raster phase on each video-register write.  This is
    // diagnostic-only and does not feed any video or interrupt decision.
    always @(posedge clk or negedge core_reset_n) begin
        if(!core_reset_n) raster_debug<=0;
        else if(e_fall&&!cpu_rw_n&&cpu_addr_hi_ff&&cpu_addr[7:0]>=8'h98&&cpu_addr[7:0]<=8'h9f)
            raster_debug<={cpu_addr[3:0],debug_scanline_state,
                           debug_native_y[7:0],debug_dma_next_y,debug_fill_y};
    end

    wire unused_video_byte = ^video_memory_data;
endmodule
