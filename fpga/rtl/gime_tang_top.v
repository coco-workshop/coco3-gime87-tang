// SPDX-License-Identifier: GPL-3.0-or-later
// Derived from CoCoTANG (https://github.com/lfantoniosi/CoCoTANG, commit 5ae5314), Copyright (c) lfantoniosi,
// GPL-3.0-or-later. Modified for GIME-TANG by Daniel Spears, 2026; the changes are described in the comments.
// GIME-TANG Rev A: Tang Nano 20K in the CoCo 3 GIME socket (IC6), HDMI only.
// Clocks: clkin is 28.63636 MHz from the module's MS5351 (pin 10).
// 'clk108' = x4 (114.545 MHz), 'clk27' = the 28.63636 MHz pixel clock.
// Derived from CoCoTANG (lfantoniosi) top_coco3.v at 5ae5314.
`default_nettype none   // an undeclared name is an error: Gowin made new, empty wires of two names used before their declaration, and every simulation was right (2027-01-02)
module gime_tang_top #(
    parameter integer RESET_HOLD_CYCLES=10800000,
    parameter integer GIME87=1,
    parameter [1:0] ARTIFACT_MODE=2'd1,      // 0 off, 1 blue/orange, 2 reversed
    parameter [1:0] SCANLINES=2'd0,          // every second HDMI row darker: 0 off, 1 by 25 %, 2 by 50 %, 3 by 75 %
    parameter integer DISTO_2MB=1, NOCAN3_8MB=1,
    parameter integer READ_HOLD=3,           // clocks D0-D7 stay driven after E falls
    parameter integer TURBO_SETUP=7,         // clocks from data ready to E fall in turbo
    parameter integer S_HOLD_ROM=2, S_HOLD_IO=5,
    parameter integer ENABLE_ORCHESTRA90=1,    // virtual Orchestra-90 ($FF7A-$FF7B, write-only, stereo over HDMI)
    parameter integer ENABLE_PSG=1,            // virtual CoCo PSG, sound only ($FF5D-$FF5F)
    parameter integer ENABLE_GMC=1,            // virtual Game Master Cartridge, sound only ($FF41, write-only)
    parameter integer ENABLE_SYM12=1,          // virtual Symphony 12 / Philharmonic 12 ($FF60-$FF67)
    parameter integer ENABLE_SAMPLES=1,        // the sample player (gime_samples.v)
    parameter integer ENABLE_SSC=0,            // virtual Speech/Sound Cartridge ($FF7D-$FF7E): dropped 2026-12-28, code still here
    parameter integer ENABLE_SSC_SPEECH=1,     // its speech chip and text-to-speech
    parameter integer ENABLE_IDE=0,            // virtual Glenside IDE ($FF50-$FF58) on the Tang's TF card: dropped 2026-12-28, code still here
    parameter integer ENABLE_ENHANCED=1,        // 256 colours and 12-bit palette, locked until $FF8A bit 0 is set (docs/ENHANCED-MODES.md); 0 = left out
    parameter integer ENABLE_POINTER=1,         // the sprite trial: one sprite, a mouse pointer (docs/proposals/sprites.md, step 2); 0 = left out
    parameter integer ENABLE_MENU=0,            // the setup menu's box on HDMI (docs/proposals/setup-menu.md, step 1): only the bare-Tang test switches it on so far
    parameter [7:0] DEVICES_ON=8'h08           // virtual devices on at power-up ($FF89 bits): Orchestra-90 on, the others off
) (
    input wire clkin, input wire s1,
    input wire [7:0] mp, output wire mp_lo_oe_n, mp_hi_oe_n,
    inout wire [7:0] cpu_data, output wire data_oe_n,  // 74LVC245, direction = R/W
    input wire rw_pin, reset_pin, input wire [2:0] il_n,
    output wire e_out, q_out, output reg [2:0] sam_s, output wire hs_n, fs_n,
    output wire irq_drive, firq_drive, reset_drive, // high = pull the line low
    output wire tmds_clk_p, tmds_clk_n, output wire [2:0] tmds_data_p, tmds_data_n,
    output wire sd_sclk, sd_cmd, sd_dat3, input wire sd_dat0,   // Tang TF card, SPI mode (Glenside IDE); DAT1/DAT2 are /IL1, /IL2
    output wire O_sdram_clk, O_sdram_cke, O_sdram_cs_n, O_sdram_cas_n,
    output wire O_sdram_ras_n, O_sdram_wen_n,
    inout wire [31:0] IO_sdram_dq, output wire [10:0] O_sdram_addr,
    output wire [1:0] O_sdram_ba, output wire [3:0] O_sdram_dqm
);
    wire clk108,clk108p,clk270,clk135,clk27,board_reset_n,clocks_locked;
    coco_clocks clocks(.clkin(clkin),.button_reset(s1),.clk108(clk108),
        .clk108p(clk108p),.clk270(clk270),.clk135(clk135),.clk27(clk27),
        .board_reset_n(board_reset_n),.clocks_locked(clocks_locked));
    reg cpu_release=0;
    wire [15:0] address; wire rw_n, rw_next, hi_ff_next, s_load, address_valid, bus_valid, cycle_open;
    wire [7:0] slot_rom_tab, slot_ext_tab; wire a_slot_rom, a_slot_ext;   // ROM decode per 8K block (S0-S2 timing)
    wire fe_constant; wire [79:0] slot_page_tab; wire [9:0] a_page;                         // RAM page per 8K block (memory timing)
    wire a_hi_ff, a_hi_ffs, a_hi_fe;   // address[15:8]==$FF / $FE from the bus, registered with the address (decode timing)
    wire e_core,q_core,eq_low,e_rise,e_fall,scan_go,turbo_active;
    gime_socket_bus bus(.clk(clk108),.reset_n(board_reset_n),.scan_go(scan_go),
        .e_fall(e_fall),.mp(mp),.rw_pin(rw_pin),.lo_oe_n(mp_lo_oe_n),
        .hi_oe_n(mp_hi_oe_n),.addr(address),.addr_hi_ff(a_hi_ff),.addr_hi_ffs(a_hi_ffs),.addr_hi_fe(a_hi_fe),
        .slot_rom_tab(slot_rom_tab),.slot_ext_tab(slot_ext_tab),.addr_slot_rom(a_slot_rom),.addr_slot_ext(a_slot_ext),
        .slot_page_tab(slot_page_tab),.fe_constant(fe_constant),.addr_page(a_page),.rw_n(rw_n),.rw_next(rw_next),.hi_ff_next(hi_ff_next),
        .s_load(s_load),.address_valid(address_valid),.bus_valid(bus_valid),.cycle_open(cycle_open));

    // IL0=/CART, IL1=keyboard, IL2=serial; already active low at the socket.
    reg [2:0] il_m=7, il_s=7;
    always @(posedge clk108) begin il_m<=il_n; il_s<=il_m; end
    // Socket /RESET must be steady for 64 clocks (0.6 us) to change state.
    reg rst_m=1,rst_s=1,socket_reset_n=1; reg [5:0] rst_cnt=0;
    always @(posedge clk108) begin
        rst_m<=reset_pin; rst_s<=rst_m;
        if (rst_s==socket_reset_n) rst_cnt<=0;
        else if (&rst_cnt) begin socket_reset_n<=rst_s; rst_cnt<=0; end
        else rst_cnt<=rst_cnt+1'b1;
    end
    // Unlike CoCoTANG, the RESET button also resets the GIME registers
    // (ASSUMED to match a real GIME; pin 9 is its /RESET input).
    reg machine_reset_n=0;
    always @(posedge clk108) machine_reset_n<=cpu_release && socket_reset_n;

    wire cpu_mem_read,cpu_mem_write,cpu_mem_is_rom,cpu_mem_window;
    wire [22:0] cpu_mem_addr;
    wire [7:0] core_rdata; reg [7:0] bus_left=8'h00; wire flag_read; wire [5:0] flag_data;
    wire core_data_oe,gime_irq,gime_firq;
    wire [2:0] machine_sam_s;
    wire [7:0] active_height;
    wire video_50hz, frame_mark, acc_ready;
    wire compatibility_video;
    wire artifact_video_active,artifact_css;
    wire [5:0] border_rgb,cvbs_pixel_data,cvbs_border_data;
    wire [5:0] cvbs_right_border_data;
    wire cvbs_border_valid;
    wire [5:0] cvbs_vertical_left_border_data;
    wire [5:0] cvbs_vertical_right_border_data;
    wire cvbs_vertical_border_valid;
    wire [8:0] cvbs_border_raster_y;
    wire [23:0] hdmi_pixel_data;
    wire [5:0] hdmi_left_border_data,hdmi_right_border_data;
    wire hdmi_border_valid;
    wire [5:0] hdmi_vertical_left_border_data,hdmi_vertical_right_border_data;
    wire hdmi_vertical_border_valid,hdmi_frame_start;
    wire [8:0] hdmi_border_raster_y;
    wire [7:0] native_red,native_green,native_blue;
    wire native_hblank,native_vblank;
    wire video_memory_request,video_memory_valid;
    wire [22:0] video_memory_addr;
    wire [31:0] sd_dout32;                                                          // up here, before its first use: Gowin takes a name used before its declaration for a new wire of one bit, and inside a generate block it stays one
    wire video_memory_free; wire sh_req,sh_long,sh_ack,sh_lwe; wire [22:0] sh_addr;      // the shared entrance to the memory (gime_samples.v)
    wire [31:0] video_memory_data32; wire video_memory_long; wire video_memory_lwe; wire sd_rd_long;
    wire [9:0] hdmi_source_x;
    wire [7:0] hdmi_source_y;
    wire hdmi_source_valid,hdmi_source_picture_active;
    wire hdmi_video_50hz;
    wire [7:0] hdmi_prefetch_y;
    wire hdmi_prefetch_valid;
    wire [9:0] cvbs_source_x_raw;
    wire [9:0] cvbs_source_read_address_raw;
    wire [7:0] cvbs_source_y_raw,cvbs_prefetch_y_raw;
    wire cvbs_source_valid_raw,cvbs_prefetch_valid_raw;
    reg [9:0] cvbs_source_x=0;
    reg [9:0] cvbs_read_address=0;
    reg [7:0] cvbs_source_y=0,cvbs_prefetch_y=0;
    reg cvbs_source_valid=0,cvbs_prefetch_valid=0;

    wire [31:0] raster_debug;
    wire [5:0] mmu_task0_page_debug,mmu_task1_page_debug;
    wire mmu_task_debug,mmu_enabled_debug;
    wire [79:0] gime_register_debug;
    wire [127:0] gime_trace_registers;
    wire gime_trace_sample,gime_trace_cache_valid;
    wire [8:0] gime_trace_y;
    wire [7:0] gime_trace_active_line,gime_trace_cache_y,
               gime_trace_dma_next_y;
    wire [1:0] gime_trace_phase;
    wire [22:0] gime_trace_cache_start;
    wire [18:0] gime_trace_dma_next_address;
    wire [3:0] gime_trace_dma_line;
    wire [95:0] mmu_register_debug;
    wire native_bit_plane;

    reg [7:0] cpu_write_data=8'hff;
    wire [7:0] cpu_data_in;
    wire [15:0] pia1_pcm_sample; wire pia1_audio_clk;
    coco_pia1_dac pia1_audio_shadow(.clk(clk108),.reset_n(machine_reset_n),
        .e_fall(e_fall),.cpu_rw_n(rw_n),.cpu_addr(address),
        .cpu_data(cpu_write_data),.dac_level(),.sound_enable(),.pwm_sample(),
        .pcm_sample(pia1_pcm_sample),.audio_clk(pia1_audio_clk));
    // Orchestra-90: two DACs written at $FF7A/$FF7B (CoCoTANG module).
    // Writes only, so it never answers the bus: a real Orchestra-90 in the cartridge slot still works alongside.
    // GIME-TANG's own two registers (docs/REGISTERS.md): $FF89 virtual devices, $FF8A control. $FF80-$FF8F holds no register of the CoCo 3, and
    // /CTS, /SCS and the PIAs are not selected there (S0-S2 = 7), so nothing on the motherboard drives the bus.
    // Locked, both ignore writes and don't answer reads. The key, $47 $54 ("GT") written to $FF8A, opens both:
    //   $FF89 read or write: the devices; stays open.   $FF8A write: the control byte, then locked.
    //   $FF8A read: first the control byte, then the identification byte DEV_ID, then locked.
    // A second key, $47 $46 ("GF"), opens the function registers instead: $FF89 is then a function's number (read or write, stays open, 0 at first), $FF8A that function's
    // data: one read or write, then locked. 0: DEV_ID, read only. 1 and 2: the devices and the control byte, the same flip-flops. Numbers not in use read 0 and take nothing.
    // Any other byte at $FF8A drops a key being entered, and so does the CoCo's reset; one read of $FF8A first clears a key left half entered.
    // Accesses anywhere else don't matter, so a BASIC POKE sequence works, and STD $FF89 sets both.
    // Devices: bit 7 the sound clock (1 = E) of cards the CPU clocks, 6 Symphony 12, 5 Game Master, 4 CoCo PSG, 3 Orchestra-90; 2 the dropped SSC and
    // 1 the dropped IDE, if built. Kept through CoCo resets, DEVICES_ON at power-up. Control: bit 0 the enhanced modes, bit 2 the enhanced text font, bit 3 semigraphics 6, bit 1 keep this register through
    // a CoCo reset; without bit 1 a reset makes all of it 0, and power-up always does.
    // Bits of parts not built stay 0.
    localparam [7:0] DEV_ID=8'hA5;     // version 5: function registers (high nibble A = GIME-TANG, low = version)
    localparam [7:0] DEV_BITS={{2{ENABLE_SYM12!=0}},ENABLE_GMC!=0,ENABLE_PSG!=0,ENABLE_ORCHESTRA90!=0,ENABLE_SSC!=0 || ENABLE_SAMPLES!=0,ENABLE_IDE!=0,1'b0};
    localparam [7:0] CTL_BITS={4'd0,{4{ENABLE_ENHANCED!=0}}};
    reg [7:0] devices=DEVICES_ON & DEV_BITS, control=0; reg [1:0] dev_key=0;
    reg fn_open=0; reg [7:0] fn_num=0, fn_val=0; wire [7:0] fn_ptr, fn_pcm; reg [7:0] fn_more=0; wire [7:0] fn_txt; reg [7:0] fn_txt_r=0; always @(posedge clk108) begin fn_more<=fn_ptr|fn_pcm_r|fn_txt_r; fn_txt_r<=fn_txt; end reg [7:0] fn_pcm_r=0; always @(posedge clk108) fn_pcm_r<=fn_pcm;    // fn_val: the chosen function's byte, one to three clocks after the number; fn_more: of those outside this block
    // Registered (timing): the address is complete the clock before cycle_open starts, so these equal the live decode
    // whenever cycle_open is set (sim/boot_sync.sv checks the registered selects).
    reg dev_pre=0, vdev_pre=0;
    always @(posedge clk108) begin dev_pre<=cpu_release && (a_hi_ff && address[7:0]==8'h8a); vdev_pre<=cpu_release && (a_hi_ff && address[7:0]==8'h89); end
    wire dev_access=cycle_open && dev_pre, vdev_access=cycle_open && vdev_pre;
    wire dev_read=(dev_access || vdev_access) && rw_n && (dev_key[1] || fn_open);             // an unlocked read
    // Acted on a clock after E falls (timing, 2027-01-01): the byte written is caught from the pins up to the clock before, and stands still until E is high again.
    reg vdev_go=0, dev_go=0, dev_rw=1, dev_47=0, dev_54=0, dev_46=0; always @(posedge clk108) begin vdev_go<=e_fall && vdev_access; dev_go<=e_fall && dev_access; dev_rw<=rw_n; dev_47<=cpu_write_data==8'h47; dev_54<=cpu_write_data==8'h54; dev_46<=cpu_write_data==8'h46; end
    wire fn_write=dev_go && fn_open && !dev_rw;                                 // one clock: cpu_write_data goes to function fn_num
    always @(posedge clk108) fn_val<=fn_num==8'd0 ? DEV_ID : fn_num==8'd1 ? devices : fn_num==8'd2 ? control : fn_more;
    always @(posedge clk108 or negedge board_reset_n)
        if (!board_reset_n) begin devices<=DEVICES_ON & DEV_BITS; control<=0; dev_key<=0; fn_open<=0; fn_num<=0; end
        else if (!socket_reset_n) begin if (!control[1]) control<=0; dev_key<=0; fn_open<=0; end   // a plain GIME87 again unless told to keep; a half-entered key is gone
        else if (fn_open && vdev_go) begin if (!dev_rw) fn_num<=cpu_write_data; end
        else if (fn_open && dev_go) begin
            fn_open<=0;
            if (!dev_rw && fn_num==8'd1) devices<=cpu_write_data & DEV_BITS;
            if (!dev_rw && fn_num==8'd2) control<=cpu_write_data & CTL_BITS;
        end
        else if (vdev_go) begin if (!dev_rw && dev_key[1]) devices<=cpu_write_data & DEV_BITS; end
        else if (dev_go) begin
            if (dev_rw) dev_key<=(dev_key==2'd2) ? 2'd3 : 2'd0;       // read 1: control, read 2: ID, then locked
            else case (dev_key)
                2'd0: dev_key<=dev_47 ? 2'd1 : 2'd0;
                2'd1: begin dev_key<=dev_54 ? 2'd2 : dev_47 ? 2'd1 : 2'd0; if (dev_46) begin fn_open<=1; fn_num<=0; end end
                2'd2: begin control<=cpu_write_data & CTL_BITS; dev_key<=0; end
                default: dev_key<=dev_47 ? 2'd1 : 2'd0;   // after the control read: may start a new key
            endcase
        end
    // The sprite trial's functions (docs/REGISTERS.md): $20 bit 7 the pointer on, $2C and $2D its X, high and low, $2E its Y, which also makes the new place count, from the next frame on.
    // Shown only while the enhanced modes are on. A reset clears them unless KEEP is set.
    reg ptr_on=0, ptr_new=0; reg [15:0] ptr_x=0; reg [7:0] ptr_y=0;
    generate if (ENABLE_POINTER!=0 && ENABLE_ENHANCED!=0) begin : pointer_functions
        always @(posedge clk108 or negedge board_reset_n)
            if (!board_reset_n) begin ptr_on<=0; ptr_x<=0; ptr_y<=0; ptr_new<=0; end
            else if (!socket_reset_n) begin ptr_new<=0; if (!control[1]) begin ptr_on<=0; ptr_x<=0; ptr_y<=0; end end
            else begin
                ptr_new<=0;
                if (fn_write) case (fn_num)
                    8'h20: ptr_on<=cpu_write_data[7];
                    8'h2c: ptr_x[15:8]<=cpu_write_data;
                    8'h2d: ptr_x[7:0]<=cpu_write_data;
                    8'h2e: begin ptr_y<=cpu_write_data; ptr_new<=1; end
                    default: ;
                endcase
            end
        assign fn_ptr=fn_num==8'h20 ? {ptr_on,7'd0} : fn_num==8'h2c ? ptr_x[15:8] : fn_num==8'h2d ? ptr_x[7:0] : fn_num==8'h2e ? ptr_y : 8'd0;
    end else assign fn_ptr=8'd0;
    endgenerate
    // Text in the enhanced modes (docs/REGISTERS.md): $10 bit 0: 16 colours for letter and background; bits 3-2: whose letters, with $FF8A bit 2 on. $11 and $12: a font's address / 256, a multiple of
    // 2,048; $13: copy it, bit 0 into font 1, bit 1 into font 2; read: still to be copied. A reset clears $10 unless KEEP is set; the fonts stay.
    reg [7:0] text_ctl=0; reg [11:0] font_from=0; wire [1:0] fl_we; wire [8:0] fl_wa; wire [31:0] fl_wd; wire fl_open;
    reg font_go=0; reg [1:0] font_which=0; wire [1:0] font_left; wire f_want, f_got, f_lwe; wire [22:4] f_addr;
    generate if (ENABLE_ENHANCED!=0) begin : text_functions
        localparam [7:0] TEXT_BITS=8'h0d;
        always @(posedge clk108 or negedge board_reset_n)
            if (!board_reset_n) text_ctl<=0;
            else if (!socket_reset_n) begin if (!control[1]) text_ctl<=0; end
            else if (fn_write && fn_num==8'h10) text_ctl<=cpu_write_data & TEXT_BITS;
        always @(posedge clk108) begin
            font_go<=fn_write && fn_num==8'h13; font_which<=cpu_write_data[1:0];
            if (fn_write && fn_num==8'h11) font_from[11:5]<=cpu_write_data[6:0];
            if (fn_write && fn_num==8'h12) font_from[4:0]<=cpu_write_data[7:3];
        end
        assign fn_txt=fn_num==8'h10 ? text_ctl : fn_num==8'h11 ? {1'b0,font_from[11:5]} : fn_num==8'h12 ? {font_from[4:0],3'd0} : fn_num==8'h13 ? {6'd0,font_left} : 8'd0;
    end else assign fn_txt=8'd0;
    endgenerate
    wire signed [17:0] sample_left, sample_right;
    wire orch_on=devices[3];
    // Alone here, at half gain (mono input 0); gime_sound_mix.v adds it to the CoCo's sound.
    wire [15:0] orch_left,orch_right,hdmi_pcm_left,hdmi_pcm_right;
    wire enhanced=ENABLE_ENHANCED!=0 && control[0]; wire refresh_due,row640,cpu_slow;
`ifdef OLD_RENDERER
    assign row640=0; assign cpu_slow=0;
`endif
    // $FFEF while unlocked: the version byte a GIME-X has there, read only. Which value it has is not settled (docs/ENHANCED-MODES.md, section 7).
    // The motherboard's ROM answers reads there, so S0-S2 must not select it in such a cycle. Locked, it is the ROM's as on a GIME87.
    // ver_lo is the low byte's compare, registered like s_lo_vec in gime_registers.v (the low byte comes first, four clocks before S0-S2 load).
    localparam [7:0] GIMEX_VERSION=8'h21;
    // $FFE0-$FFE9, the memory window and its registers, are the FPGA's then too (gime_registers.v).
    reg ver_lo=0, ver_ef=0, ver_pre=0; wire ver_s_pad=ver_lo && a_hi_ffs && rw_n;
    always @(posedge clk108) begin ver_ef<=address[7:0]==8'hef; ver_pre<=cpu_release && ver_s_pad && ver_ef;
        ver_lo<=enhanced && address[7:4]==4'he && (!address[3] || address[3:1]==3'd4 || address[3:0]==4'hf); end
    wire ver_read=cycle_open && ver_pre;
    coco_orchestra90 #(.ENABLED(ENABLE_ORCHESTRA90)) orchestra90(.clk(clk108),.reset_n(machine_reset_n && orch_on),
        .e_fall(e_fall),.cpu_rw_n(rw_n),.cpu_addr(address),.cpu_data(cpu_write_data),
        .mono_pcm(16'd0),.left_pcm(orch_left),.right_pcm(orch_right),.mono_mix_pcm());
    // 48 kHz tick for all sound: clk108 x 11/26250, exact for 114.545 MHz.
    reg [14:0] tick48_acc=0; reg tick48=0;
    always @(posedge clk108) begin
        tick48<=tick48_acc>=15'd26239;
        tick48_acc<=(tick48_acc>=15'd26239) ? tick48_acc-15'd26239 : tick48_acc+15'd11;
    end

    // Speech/Sound Cartridge (CoCoTANG modules; the two clock-dependent ones copied into rtl/ with our clock).
    // $FF7D/$FF7E are not decoded by anything on the motherboard (S0-S2 stay at 7 for $FF60-$FF7F), so the FPGA
    // answers its reads itself. With a real SSC in the slot this one must be off, or both would drive a read.
    wire ssc_on=ENABLE_SSC!=0 && devices[2];
    // Registered locally (timing, 2026-12-11: the shared reset to the speech ROM's address registers was one seed's
    // critical path, 8.9 ns). Releases one clock after the machine reset; the SSC is idle then.
    reg ssc_reset_n=0;
    always @(posedge clk108) ssc_reset_n<=machine_reset_n && ssc_on;
    // Registered like the IDE select (timing): the address is complete before cycle_open starts.
    reg ssc_pre=0;
    always @(posedge clk108) ssc_pre<=ENABLE_SSC!=0 && ssc_on && cpu_release &&
                      ((a_hi_ff && address[7:0]==8'h7d) || (a_hi_ff && address[7:0]==8'h7e));
    wire ssc_selected=cycle_open && ssc_pre;
    wire [7:0] ssc_rdata; wire ssc_data_oe;
    wire signed [15:0] ssc_psg_pcm,ssc_speech_pcm;
    reg signed [15:0] ssc_audio_pcm=0;
    wire signed [16:0] ssc_audio_sum=$signed({ssc_psg_pcm[15],ssc_psg_pcm})+$signed({ssc_speech_pcm[15],ssc_speech_pcm});
    always @(posedge clk108 or negedge ssc_reset_n)
        if (!ssc_reset_n) ssc_audio_pcm<=0;
        else if (ssc_audio_sum[16]!=ssc_audio_sum[15]) ssc_audio_pcm<=ssc_audio_sum[16] ? 16'h8000 : 16'h7fff;
        else ssc_audio_pcm<=ssc_audio_sum[15:0];
    generate if (ENABLE_SSC) begin:ssc_hardware
        coco_ssc_psg #(.ENABLE_SPEECH(ENABLE_SSC_SPEECH),.DECODE_ADDRESS(0)) ssc(.clk(clk108),.reset_n(ssc_reset_n),
            .cpu_enable(ssc_selected),.e(e_core),.e_fall(e_fall),.cpu_addr(address),.cpu_rw_n(rw_n),
            .cpu_wdata(cpu_write_data),.audio_clk(tick48),.cpu_rdata(ssc_rdata),.cpu_data_oe(ssc_data_oe),
            .psg_pcm(ssc_psg_pcm),.speech_pcm(ssc_speech_pcm));
    end else begin:ssc_absent
        assign ssc_rdata=8'hff; assign ssc_data_oe=0; assign ssc_psg_pcm=0; assign ssc_speech_pcm=0;
    end endgenerate
    // Glenside IDE on the TF card (CoCoTANG's glenside_ata and sd_spi_block in our wrapper). While it is on, $FF50-$FF5F
    // put out S0-S2 = 7 instead of 6 (/SCS), so no cartridge port is selected and the FPGA answers. A real cartridge
    // using $FF50-$FF5F needs it off. The card keeps its state through CoCo resets, as in CoCoTANG.
    wire ide_on=ENABLE_IDE!=0 && devices[1];
    wire ide_page=a_hi_ff && address[7:4]==4'h5;
    // The IDE's register select uses a registered copy of the address (timing): it acts on its registers at E fall
    // and its read data is registered again before the bus, both many clocks after the low byte arrives.
    reg [15:0] ide_addr_r=16'hffff;
    always @(posedge clk108) ide_addr_r<=address;
    wire ide_s=ide_on && ide_page;                                  // for S0-S2, from the address alone
    // Registered page decode for the IDE (timing): the high byte is captured at T_HI and cycle_open starts the clock
    // after, so ide_page_r already equals ide_page whenever cycle_open is set (sim/boot_sync.sv checks this).
    reg ide_page_r=0, ide_pre=0;
    always @(posedge clk108) begin ide_page_r<=ide_page; ide_pre<=ide_on && cpu_release && ide_page; end
    wire ide_selected=cycle_open && ide_pre;
    wire [7:0] ide_rdata; wire ide_data_oe; wire ide_mosi, ide_cs_n, ide_sclk;
    generate if (ENABLE_IDE) begin:ide_hardware
        gime_tang_ide ide(.clk(clk108),.reset_n(board_reset_n && ide_on),.cpu_enable(ide_selected),.e_fall(e_fall),
            .cpu_addr(ide_addr_r),.cpu_rw_n(rw_n),.cpu_wdata(cpu_write_data),.cpu_rdata(ide_rdata),.cpu_data_oe(ide_data_oe),
            .sd_sclk(ide_sclk),.sd_mosi(ide_mosi),.sd_cs_n(ide_cs_n),.sd_miso(sd_dat0));
    end else begin:ide_absent
        assign ide_rdata=8'hff; assign ide_data_oe=0; assign ide_sclk=0; assign ide_mosi=1; assign ide_cs_n=1;
    end endgenerate
    assign sd_sclk=ide_sclk; assign sd_cmd=ide_mosi; assign sd_dat3=ide_cs_n;

    // The CoCo PSG, Game Master and Symphony 12. While one is on, the cycles meant for it put out S0-S2 = 7 (below), so no card in the cartridge
    // port sees them: a Tandy disk controller's motor latch, for one, answers at $FF41 too. Each is held in reset while off.
    wire psg_on=ENABLE_PSG!=0 && devices[4], gmc_on=ENABLE_GMC!=0 && devices[5], sym_on=ENABLE_SYM12!=0 && devices[6];
    reg psg_reset_n=0, gmc_reset_n=0, sym_reset_n=0;
    always @(posedge clk108) begin psg_reset_n<=machine_reset_n && psg_on; gmc_reset_n<=machine_reset_n && gmc_on; sym_reset_n<=machine_reset_n && sym_on; end
    wire [7:0] psg_rdata, sym_rdata; wire psg_oe, sym_oe; wire [9:0] psg_sound; wire signed [10:0] gmc_sound; wire [10:0] sym_left, sym_right;
    generate if (ENABLE_PSG) begin:psg_hardware
        gime_cart_psg psg(.clk(clk108),.reset_n(psg_reset_n),.e_fall(e_fall),.cycle_open(cycle_open),.rw_n(rw_n),.hi_ff(a_hi_ff),.lo(address[7:0]),
            .wdata(cpu_write_data),.rdata(psg_rdata),.oe(psg_oe),.sound(psg_sound));
    end else begin:psg_absent assign psg_rdata=8'hff; assign psg_oe=0; assign psg_sound=0; end endgenerate
    generate if (ENABLE_GMC) begin:gmc_hardware
        gime_cart_gmc gmc(.clk(clk108),.reset_n(gmc_reset_n),.e_fall(e_fall),.rw_n(rw_n),.hi_ff(a_hi_ff),.lo(address[7:0]),.wdata(cpu_write_data),.sound(gmc_sound));
    end else begin:gmc_absent assign gmc_sound=0; end endgenerate
    generate if (ENABLE_SYM12) begin:sym12_hardware
        gime_cart_sym12 sym12(.clk(clk108),.reset_n(sym_reset_n),.e_fall(e_fall),.cycle_open(cycle_open),.rw_n(rw_n),.e_clock(devices[7]),
            .hi_ff(a_hi_ff),.lo(address[7:0]),.wdata(cpu_write_data),.rdata(sym_rdata),.oe(sym_oe),.left(sym_left),.right(sym_right));
    end else begin:sym12_absent assign sym_rdata=8'hff; assign sym_oe=0; assign sym_left=0; assign sym_right=0; end endgenerate

    gime_sound_mix sound_mix(.clk(clk108),.reset_n(board_reset_n),.tick48(tick48),.dac(pia1_pcm_sample),
        .orch_l(orch_left),.orch_r(orch_right),.psg(psg_sound),.gmc(gmc_sound),.sym_l(sym_left),.sym_r(sym_right),.smp_l(ENABLE_SSC!=0 ? {{2{ssc_audio_pcm[15]}},ssc_audio_pcm} : sample_left),.smp_r(ENABLE_SSC!=0 ? {{2{ssc_audio_pcm[15]}},ssc_audio_pcm} : sample_right),
        .left(hdmi_pcm_left),.right(hdmi_pcm_right));
`ifndef OLD_RENDERER
    wire [11:0] beam_rd_addr; wire [13:0] beam_rd_data;
`endif
    coco3 #(.POINTER(ENABLE_POINTER!=0 && ENABLE_ENHANCED!=0),.DISTO_2MB(DISTO_2MB),.NOCAN3_8MB(NOCAN3_8MB),
        .COCO3_SOCKET(1),.GIME87(GIME87),
        .CVBS_REGISTERED_READ_ADDRESS(1)) machine(
        .clk(clk108),.reset_n(board_reset_n),
        .cpu_reset_n(machine_reset_n),
        .s2(1'b0),.artifact_mode(ARTIFACT_MODE),
        .cpu_addr(address),.cpu_addr_hi_ff(a_hi_ff),.cpu_addr_hi_ffs(a_hi_ffs),.cpu_addr_hi_fe(a_hi_fe),
        .slot_rom_tab(slot_rom_tab),.slot_ext_tab(slot_ext_tab),.cpu_slot_rom(a_slot_rom),.cpu_slot_ext(a_slot_ext),
        .slot_page_tab(slot_page_tab),.fe_constant(fe_constant),.cpu_page(a_page),
        .cpu_rw_n(rw_n),.cpu_rw_next(rw_next),.cpu_hi_ff_next(hi_ff_next),.cpu_data(cpu_write_data),
        .serint_n(il_s[2]),.keyint_n(il_s[1]),.cart_n(il_s[0]),
        .irq_assert(gime_irq),.firq_assert(gime_firq),.sam_s(machine_sam_s),
        .e(e_core),.q(q_core),.both_low(eq_low),.e_pin(e_out),.q_pin(q_out),
        .e_rise(e_rise),.e_fall(e_fall),
        .cpu_mem_read(cpu_mem_read),.cpu_mem_write(cpu_mem_write),
        .cpu_mem_is_rom(cpu_mem_is_rom),.cpu_mem_window(cpu_mem_window),.cpu_mem_addr(cpu_mem_addr),
        .core_rdata(core_rdata),.bus_left(bus_left),.core_data_oe(core_data_oe),.flag_read(flag_read),.flag_data(flag_data),
        .video_memory_data(video_memory_data32[7:0]),
        .video_memory_data32(video_memory_data32),
        .video_memory_valid(video_memory_valid),
        .video_memory_request(video_memory_request),
        .video_memory_addr(video_memory_addr),.video_memory_free(video_memory_free),.video_memory_long(video_memory_long),.video_memory_lwe(video_memory_lwe),.video_memory_lword(sd_dout32),.active_height(active_height),
        .frame_mark(frame_mark),
        .acc_ready(acc_ready),
        .scan_go(scan_go),.turbo_active(turbo_active),
        .video_50hz(video_50hz),.native_bit_plane(native_bit_plane),
        .compatibility_video(compatibility_video),
        .artifact_video_active(artifact_video_active),
        .artifact_css(artifact_css),
        .hs_n(hs_n),.fs_n(fs_n),.red(native_red),.green(native_green),
        .blue(native_blue),.border_rgb(border_rgb),
        .hblank(native_hblank),.vblank(native_vblank),
        .framebuffer_write(),.framebuffer_write_addr(),
        .framebuffer_write_data(),
        .hdmi_read_clk(clk27),.hdmi_source_x(hdmi_source_x),
        .hdmi_source_y(hdmi_source_y),.hdmi_source_valid(hdmi_source_valid),
        .hdmi_source_picture_active(hdmi_source_picture_active),
        .hdmi_prefetch_y(hdmi_prefetch_y),
        .hdmi_prefetch_valid(hdmi_prefetch_valid),
        .hdmi_pixel_data(hdmi_pixel_data),
        .hdmi_left_border_data(hdmi_left_border_data),
        .hdmi_right_border_data(hdmi_right_border_data),
        .hdmi_border_valid(hdmi_border_valid),.cvbs_read_clk(clk108),
        .hdmi_vertical_left_border_data(hdmi_vertical_left_border_data),
        .hdmi_vertical_right_border_data(hdmi_vertical_right_border_data),
        .hdmi_vertical_border_valid(hdmi_vertical_border_valid),
        .hdmi_frame_start(hdmi_frame_start),
        .hdmi_active_50hz(hdmi_video_50hz),
        .hdmi_border_raster_y(hdmi_border_raster_y),
        .cvbs_source_x(10'd0),.cvbs_source_y(8'd0),
        .cvbs_read_address(10'd0),
        .cvbs_source_valid(1'b0),
        .cvbs_prefetch_y(8'd0),
        .cvbs_prefetch_valid(1'b0),
        .cvbs_border_raster_y(9'd0),
        .cvbs_pixel_data(),.cvbs_border_data(),
        .cvbs_right_border_data(),
        .cvbs_border_valid(),
        .cvbs_vertical_left_border_data(),
        .cvbs_vertical_right_border_data(),
        .cvbs_vertical_border_valid(),
        .mmu_task0_page_debug(mmu_task0_page_debug),
        .mmu_task1_page_debug(mmu_task1_page_debug),
        .mmu_task_debug(mmu_task_debug),
        .mmu_enabled_debug(mmu_enabled_debug),
        .gime_register_debug(gime_register_debug),
        .gime_trace_registers(gime_trace_registers),
        .gime_trace_sample(gime_trace_sample),.gime_trace_y(gime_trace_y),
        .gime_trace_active_line(gime_trace_active_line),
        .gime_trace_phase(gime_trace_phase),
        .gime_trace_cache_y(gime_trace_cache_y),
        .gime_trace_cache_valid(gime_trace_cache_valid),
        .gime_trace_cache_start(gime_trace_cache_start),
        .gime_trace_dma_next_address(gime_trace_dma_next_address),
        .gime_trace_dma_next_y(gime_trace_dma_next_y),
        .gime_trace_dma_line(gime_trace_dma_line),
        .mmu_register_debug(mmu_register_debug),
`ifndef OLD_RENDERER
        .beam_rd_addr(beam_rd_addr),.beam_rd_data(beam_rd_data),.enhanced(enhanced),.text_font(ENABLE_ENHANCED!=0 && control[2]),.text_16(text_ctl[0]),.text_fonts(text_ctl[3:2]),.fl_we(fl_we),.fl_wa(fl_wa),.fl_wd(fl_wd),.fl_open(fl_open),.sg6(ENABLE_ENHANCED!=0 && control[3]),
        .pointer_on(ptr_on && enhanced),.pointer_x(ptr_x),.pointer_y(ptr_y),.pointer_new(ptr_new),.refresh_due(refresh_due),.row640(row640),.cpu_slow(cpu_slow),
`endif
        .raster_debug(raster_debug));
    assign irq_drive=gime_irq; assign firq_drive=gime_firq;

    wire sdram_reset_n,loader_start,system_ready,sdram_enabled,loader_done;
    wire sdram_test_done,sdram_test_pass;
    wire [18:0] sdram_test_error_addr;
    wire [7:0] sdram_test_expected,sdram_test_actual;
    wire rom_verify_done,rom_verify_pass;
    wire [15:0] rom_verify_vector;
    wire flash_vector_done,flash_vector_pass;
    wire [15:0] flash_vector;
    coco_startup startup(.clk(clk108),.board_reset_n(board_reset_n),
        .sdram_enabled(sdram_enabled),.loader_done(loader_done),
        .sdram_reset_n(sdram_reset_n),.loader_start(loader_start),
        .system_ready(system_ready));
    wire sd_rd,sd_wr,sd_refresh,sd_data_ready,sd_busy;
    wire [22:0] sd_addr; wire [15:0] sd_din,sd_dout;
    wire [1:0] sd_wdm;
    // clk108 now runs at 114.545 MHz; SDRAM waits rounded up to suit.
    gime_sdram #(.FREQ(114_545_000),.T_RCD(5'd3),.T_RP(5'd3),.T_RC(5'd8)) sdram_controller(.SDRAM_DQ(IO_sdram_dq),.SDRAM_A(O_sdram_addr),
        .SDRAM_BA(O_sdram_ba),.SDRAM_nCS(O_sdram_cs_n),
        .SDRAM_nWE(O_sdram_wen_n),.SDRAM_nRAS(O_sdram_ras_n),
        .SDRAM_nCAS(O_sdram_cas_n),.SDRAM_CLK(O_sdram_clk),
        .SDRAM_CKE(O_sdram_cke),.SDRAM_DQM(O_sdram_dqm),
        .clk(clk108),.clk_sdram(clk108p),.resetn(sdram_reset_n),.long_rd(sd_rd_long),.long_data(),.long_we(sh_lwe),
        .rd(sd_rd),.wr(sd_wr),.refresh(sd_refresh),.addr(sd_addr),
        .din(sd_din),.wdm(sd_wdm),.dout(sd_dout),.dout32(sd_dout32),
        .data_ready(sd_data_ready),.busy(sd_busy),.enabled(sdram_enabled));

    localparam integer RESET_HOLD_WIDTH=$clog2(RESET_HOLD_CYCLES+1);
    reg [RESET_HOLD_WIDTH-1:0] reset_hold_count=0;
    reg release_pending=0;
    always @(posedge clk108 or negedge board_reset_n) begin
        if (!board_reset_n) begin
            reset_hold_count<=0; release_pending<=0; cpu_release<=0;
        end else if (!system_ready) begin
            reset_hold_count<=0; release_pending<=0; cpu_release<=0;
        end else if (!cpu_release) begin
            if (reset_hold_count<RESET_HOLD_CYCLES)
                reset_hold_count<=reset_hold_count+1'b1;
            else release_pending<=1;
            if (release_pending && e_fall) cpu_release<=1;
        end
    end
    assign reset_drive=!cpu_release; // high = /RESET pulled low
    wire cpu_bus_active=cpu_release;
    // Keep the SDRAM read engine alive during the post-loader CPU hold.  A
    // reset 6809 presents FFFE, so this preloads the high reset-vector byte
    // well before HALT is released.  Writes and the physical FPGA data driver
    // remain disabled until cpu_release, preventing any held/reset bus state
    // from modifying memory or contending with the motherboard.
    wire cpu_memory_service=system_ready;
    always @(posedge clk108 or negedge board_reset_n) begin
        if (!board_reset_n) cpu_write_data<=8'hff;
        else if (cpu_bus_active && e_core && !rw_n) cpu_write_data<=cpu_data_in;
    end

    wire [7:0] memory_rdata; wire memory_data_oe,cpu_memory_wait;
    coco3_memory #(.EXTERNAL_ROM(1)
`ifndef OLD_RENDERER
        ,.TURBO_WRITE_SLOT(1)
`endif
        ) memory(.clk(clk108),.reset_n(sdram_reset_n),
        .loader_start(loader_start),.cpu_access_enable(cpu_memory_service),
        .cpu_bus_valid(bus_valid),.cpu_address_valid(address_valid),
        .e(e_core),.q(q_core),.both_low(eq_low),.e_fall(e_fall),.turbo(turbo_active),.slow_row640(cpu_slow && row640),
        .cpu_mem_read(cpu_mem_read),
        .cpu_mem_write(cpu_mem_write && cpu_bus_active),
        .cpu_mem_is_rom(cpu_mem_is_rom),.cpu_mem_window(cpu_mem_window),.cpu_logical_addr(address),
        .cpu_mem_addr(cpu_mem_addr),
        .cpu_wdata(cpu_write_data),.cpu_rdata(memory_rdata),
        .cpu_data_oe(memory_data_oe),.cpu_wait(cpu_memory_wait),
        .video_req(sh_req),.video_addr(sh_addr),.video_long(sh_long),.sd_rd_long(sd_rd_long),
        .video_ack(sh_ack),.refresh_due(refresh_due),.video_rdata(video_memory_data32),
        .loader_done(loader_done),
        .flash_vector_done(flash_vector_done),
        .flash_vector_pass(flash_vector_pass),.flash_vector(flash_vector),
        .sdram_test_done(sdram_test_done),.sdram_test_pass(sdram_test_pass),
        .sdram_test_error_addr(sdram_test_error_addr),
        .sdram_test_expected(sdram_test_expected),
        .sdram_test_actual(sdram_test_actual),
        .rom_verify_done(rom_verify_done),
        .rom_verify_pass(rom_verify_pass),.rom_verify_vector(rom_verify_vector),
        .mspi_cs(),.mspi_sclk(),
        .mspi_miso(1'b1),.mspi_mosi(),
        .sdram_enabled(sdram_enabled),.sd_rd(sd_rd),.sd_wr(sd_wr),
        .sd_refresh(sd_refresh),.sd_addr(sd_addr),.sd_din(sd_din),
        .sd_wdm(sd_wdm),.sd_dout(sd_dout),.sd_dout32(sd_dout32),
        .sd_data_ready(sd_data_ready),.sd_busy(sd_busy));

    // Idle cycles select nothing, at any speed: the ROM is then already off the bus
    // when the write that usually follows begins. The 6809 puts $FFFF on the bus in its idle cycles;
    // only the read straight after $FFFE is a real one (the reset vector).
    reg last_fffe=0;
    always @(posedge clk108) if (e_fall) last_fffe<=rw_n && (a_hi_ff && address[7:0]==8'hfe);
    wire idle_cycle=rw_n && (a_hi_ff && address[7:0]==8'hff) && !last_fffe;
    // RAM reads: data on the pins, then through the 74LVC245 and IC3 to the CPU.
    reg [3:0] ready_count=0;
    always @(posedge clk108)
        if (!cycle_open || !memory_data_oe) ready_count<=0;
        else if (!(&ready_count)) ready_count<=ready_count+1'b1;
    // The address part is registered (timing, Gowin 2026-12-11): it is only consulted when E may fall, at least
    // 19 clocks after the high address byte is captured, so the one-clock delay never changes a cycle.
    reg acc_no_wait=1;
    always @(posedge clk108) acc_no_wait<=!(rw_n && cpu_mem_read) || idle_cycle;
    assign acc_ready=acc_no_wait || ready_count>=TURBO_SETUP;

    // Low-address-byte terms of the S0-S2 exceptions, as registers (timing, 2026-12-18): the low byte is captured at
    // least four clocks before s_load, so at every load these equal the live idle_cycle and ide_s
    // (sim/pic.sv checks this).
    reg s_lo_ff=1, s_lo_5x=0, s_lo_psg=0, s_lo_41=0;
    always @(posedge clk108) begin s_lo_psg<=address[7:2]==6'h17 && address[1:0]!=2'd0; s_lo_41<=address[7:0]==8'h41; end
    always @(posedge clk108) begin s_lo_ff<=address[7:0]==8'hff; s_lo_5x<=address[7:4]==4'h5; end
    wire idle_cycle_s=rw_n && (a_hi_ffs && s_lo_ff) && !last_fffe;
    wire ide_s_pad=ide_on && (a_hi_ffs && s_lo_5x);
    // The virtual PSG's three addresses, read and write, and the Game Master's writes, while they are on
    wire snd_s_pad=a_hi_ffs && ((psg_on && s_lo_psg) || (gmc_on && s_lo_41 && !rw_n));
    // S0-S2: released to 7 after every E fall so that a motherboard ROM can
    // not still be driving D0-D7 when the next cycle turns out to be a write.
    reg [2:0] s_hold=0;
    always @(posedge clk108 or negedge board_reset_n)
        if (!board_reset_n) begin sam_s<=3'd7; s_hold<=0; end
        else if (e_fall) s_hold<=(sam_s<=3'd1) ? S_HOLD_ROM : S_HOLD_IO;
        else if (s_hold!=0) begin
            s_hold<=s_hold-1'b1; if (s_hold==1) sam_s<=3'd7;
        end else if (s_load && cpu_release) sam_s<=(idle_cycle_s || ide_s_pad || snd_s_pad || ver_s_pad) ? 3'd7 : machine_sam_s;

    // One read path for registers and RAM: live while E is high, then held.
    reg [7:0] read_pipe=8'hff; reg live_d=0; reg [2:0] hold=0;
    // Timing (2026-12-10): the FPGA-internal sources (device switch, IDE, SSC, GIME registers) are registered one clock
    // before the read path, so their decode and five-way mux are not on the path to the data pins. Qualified with
    // cycle_open, so a registered value always comes from a fully captured address. Cost: the data reaches the pins one
    // clock (8.7 ns) later. Measured in sim/boot_sync.sv (smallest clocks from data settled to the CPU sampling it, for
    // $FFxx reads; before -> after): 0.89 MHz 63 -> 62, 1.79 MHz 31 -> 30, 2.86 MHz turbo 16 -> 15 (GIME registers and
    // the device switch run at turbo speed; the RAM budget there is TURBO_SETUP = 7). Same cycles and data before and after at all
    // three speeds. RAM reads are unchanged.
    reg snd_oe_r=0; reg [7:0] snd_rdata_r=8'hff; always @(posedge clk108) begin snd_oe_r<=psg_oe || sym_oe; snd_rdata_r<=sym_oe ? sym_rdata : psg_rdata; end
    reg periph_oe_r=0; reg [7:0] periph_rdata_r=8'hff; reg ide_oe_r=0; reg [7:0] ide_rdata_r=8'hff; reg core_oe_r=0; reg [7:0] core_rdata_r=8'hff;
    always @(posedge clk108) begin
        // The IDE's register read (address -> ATA register mux) gets one more clock of its own (timing, 2026-12-10:
        // 8.91 ns there after the $FF92 fix moved placement). $FF5x accesses always run a full 1.79 or 0.89 MHz cycle.
        ide_rdata_r<=ide_rdata; ide_oe_r<=ide_data_oe;
        // The GIME register read mux gets one more clock as well (timing, 2026-12-11: 102-112 MHz on two of four seeds
        // after the HDMI palette replay moved placement). Smallest read margins then 60 / 28 / 13 clocks at 0.89 / 1.79 /
        // 2.86 MHz (sim/boot_sync.sv).
        core_rdata_r<=core_rdata; core_oe_r<=core_data_oe;
        periph_oe_r<=cycle_open && (core_oe_r || snd_oe_r || ssc_data_oe || ide_oe_r || dev_read || ver_read);
        periph_rdata_r<=ver_pre?GIMEX_VERSION:dev_read?(fn_open ? (vdev_pre ? fn_num : fn_val) : vdev_pre ? devices : dev_key==2'd2 ? control : DEV_ID):ide_oe_r?ide_rdata_r:snd_oe_r?snd_rdata_r:ssc_data_oe?ssc_rdata:core_rdata_r;
    end
    wire live=cpu_release && rw_n && cycle_open && e_core && (periph_oe_r || memory_data_oe);
    always @(posedge clk108 or negedge board_reset_n)
        if (!board_reset_n) begin read_pipe<=8'hff; live_d<=0; hold<=0; end
        else begin
            live_d<=live;
            if (live) begin read_pipe<=periph_oe_r?periph_rdata_r:memory_rdata; hold<=READ_HOLD; end
            else if (hold!=0) hold<=hold-1'b1;
        end
    // Interrupt flags ($FF92, $FF93) join here, three clocks (26 ns) later than the other registers: a GIME87 shows a flag that comes
    // up to about 100 ns before the CPU takes the data, and HBORD does in graphics HRES 110 and 111 at 1.79 MHz.
    reg flags=0; always @(posedge clk108) if (live) flags<=flag_read && periph_oe_r;
    wire [7:0] fpga_read_data=flags?{bus_left[7:6],flag_data}:read_pipe;
    wire fpga_data_oe=live_d || hold!=0;
    // $FF90-$FF9F other than the two flag registers cannot be read back. A GIME87 drives the bus then, with the byte left on its inner
    // wires by the cycle before (measured by Luc Dion, gime-measurements section 7; the gates: gime-die). bus_left is that byte: what the
    // FPGA put out, or the CPU wrote. The transceiver points outward in every read, so bytes of the ROM, a cartridge or the PIAs are not
    // seen and leave it as it was, but for the one at $FFFF, on the bus in the 6809's idle cycles: $1B in the CoCo 3 ROM.
    always @(posedge clk108) if (e_fall && cpu_release)
        if (!rw_n) bus_left<=cpu_write_data;
        else if (fpga_data_oe) bus_left<=fpga_read_data;
        else if (a_hi_ff && address[7:0]==8'hff) bus_left<=8'h1b;
    // External transceiver: FPGA-owned reads, or any write while E is high.
    reg data_oe_n_r=1; assign data_oe_n=data_oe_n_r;
    always @(posedge clk108 or negedge board_reset_n)
        if (!board_reset_n) data_oe_n_r<=1;
        else data_oe_n_r<=!(fpga_data_oe || (cpu_release && cycle_open && e_core && !rw_n && !e_fall));
    // Plain registers rather than ODDR cells: the same one-clock delay, and
    // the output enable no longer depends on how a tool maps ODDR's TX input.
    reg [7:0] cpu_pin_data=8'hff;
    (* keep, syn_preserve = 1 *) reg [7:0] cpu_pin_oen=8'hff;   // 1 = released
    always @(posedge clk108 or negedge board_reset_n)
        if (!board_reset_n) begin cpu_pin_data<=8'hff; cpu_pin_oen<=8'hff; end
        else begin cpu_pin_data<=fpga_read_data; cpu_pin_oen<={8{!fpga_data_oe}}; end
    genvar cpu_data_bit;
    generate for(cpu_data_bit=0;cpu_data_bit<8;cpu_data_bit=cpu_data_bit+1)
      begin:cpu_data_pins
        IOBUF cpu_data_buffer(.O(cpu_data_in[cpu_data_bit]),
            .IO(cpu_data[cpu_data_bit]),.I(cpu_pin_data[cpu_data_bit]),
            .OEN(cpu_pin_oen[cpu_data_bit]));
      end endgenerate

    reg startup_video_blank=1'b1;
    always @(posedge clk108 or negedge cpu_release)
        if(!cpu_release) startup_video_blank<=1'b1;
        else if(compatibility_video) startup_video_blank<=1'b0;
    wire [23:0] visible_hdmi_pixel=startup_video_blank ? 24'h00ff00 : hdmi_pixel_data;
    wire [5:0] visible_border_rgb=startup_video_blank ? 6'b001100 : border_rgb;
    wire [1:0] scanlines=SCANLINES;
    wire menu_on=1'b0; wire [1:0] menu_page=2'd0;   // nothing in the core opens it yet
    coco3_hdmi #(.ALIGN_SCANLINE_READ(1),.ENABLE_MENU(ENABLE_MENU)) hdmi_output(
        .scanlines(scanlines),.menu_on(menu_on),.menu_page(menu_page),
        .frame_mark(frame_mark),
        .pixel_clk(clk27),.serial_clk(clk135),.reset(!board_reset_n),
        .audio_clk(pia1_audio_clk),.audio_pcm_left(hdmi_pcm_left),
        .audio_pcm_right(hdmi_pcm_right),
        .debug_clk(clk108),.log_we(1'b0),.log_addr(12'd0),.log_base(12'd0),
        .log_data(48'd0),.log_count(13'd0),.log_page(6'd0),
        .gime_trace_arm(1'b0),.gime_trace_page(3'd0),.gime_trace_sample(1'b0),
        .gime_trace_y(9'd0),.gime_trace_data(201'd0),.debug_status(5'd0),
        .interrupt_status(4'd0),.raster_debug(32'd0),
        .gime_register_debug(gime_register_debug),
        .mmu_register_debug(mmu_register_debug),
        .rom_verify_done(rom_verify_done),.rom_verify_pass(rom_verify_pass),
        .rom_verify_vector(rom_verify_vector),
        .sdram_test_done(sdram_test_done),.sdram_test_pass(sdram_test_pass),
        .sdram_test_error_addr(sdram_test_error_addr),
        .sdram_test_expected(sdram_test_expected),
        .sdram_test_actual(sdram_test_actual),
        .artifact_mode(ARTIFACT_MODE),
        .ssc_enabled(1'b0),
        .artifact_video_active(artifact_video_active),
        .artifact_css(artifact_css),
        .video_50hz(video_50hz),
        .bit_plane(native_bit_plane),
        .overlay_enable(1'b0),.active_height(active_height),
        .compatibility_mode(compatibility_video),
        .border_rgb(visible_border_rgb),
        .row_left_border_rgb(hdmi_left_border_data),
        .row_right_border_rgb(hdmi_right_border_data),
        .row_border_valid(!startup_video_blank&&hdmi_border_valid),
        .vertical_left_border_rgb(hdmi_vertical_left_border_data),
        .vertical_right_border_rgb(hdmi_vertical_right_border_data),
        .vertical_border_valid(compatibility_video&&!startup_video_blank&&
                               hdmi_vertical_border_valid),
        .pixel_data(visible_hdmi_pixel),
        .source_x(hdmi_source_x),.source_y(hdmi_source_y),
        .source_valid(hdmi_source_valid),
        .source_picture_active(hdmi_source_picture_active),
        .source_frame_start(hdmi_frame_start),
        .source_border_raster_y(hdmi_border_raster_y),
        .prefetch_y(hdmi_prefetch_y),
        .prefetch_valid(hdmi_prefetch_valid),
`ifndef OLD_RENDERER
        .beam_addr(beam_rd_addr),.beam_data(beam_rd_data),.beam_blank(startup_video_blank),
`endif
        .active_video_50hz(hdmi_video_50hz),.tmds_clk_p(tmds_clk_p),
        .tmds_clk_n(tmds_clk_n),.tmds_data_p(tmds_data_p),
        .tmds_data_n(tmds_data_n));

    wire s_want, s_got, s_lwe, sh_busy; wire [22:4] s_addr;
    // The sample player: functions $40 and $41 the table's address / 256, $42 start and $43 update the voices whose bits are 1, $44 clears their end flags; read: $42 not read yet, $43 playing, $44 ended,
    // $45 samples that came too late. A reset stops it, and so does $FF89 bit 2 off.
    generate if (ENABLE_SAMPLES!=0) begin : sample_player
        reg [14:0] table_at=0; reg start=0, update=0, clear=0; reg [7:0] which=0; wire [7:0] waiting,playing,ended,late_n; wire want,got,got_lwe,busy; wire [22:4] sa; assign s_want=want, s_addr=sa, got=s_got, got_lwe=s_lwe, busy=sh_busy;
        always @(posedge clk108) begin
            start<=fn_write && fn_num==8'h42; update<=fn_write && fn_num==8'h43; clear<=fn_write && fn_num==8'h44; which<=cpu_write_data;
            if (fn_write && fn_num==8'h40) table_at[14:8]<=cpu_write_data[6:0];
            if (fn_write && fn_num==8'h41) table_at[7:0]<=cpu_write_data;
        end
        // out of reset only when no read of its former life is under way
        reg rn=0; always @(posedge clk108) rn<=machine_reset_n && devices[2] && (rn || !busy);
        gime_samples samples(.clk(clk108),.reset_n(rn),.tick48(tick48),.table_at(table_at),.start(start),.update(update),.clear(clear),.which(which),
            .waiting(waiting),.playing(playing),.ended(ended),.late(late_n),.want(want),.addr(sa),.got(got),.got_lwe(got_lwe),.data(sd_dout32),.left(sample_left),.right(sample_right));
        assign fn_pcm=fn_num==8'h40 ? {1'b0,table_at[14:8]} : fn_num==8'h41 ? table_at[7:0] : fn_num==8'h42 ? waiting : fn_num==8'h43 ? playing : fn_num==8'h44 ? ended : fn_num==8'h45 ? late_n : 8'd0;
    end else begin
        assign fn_pcm=8'd0, sample_left=18'd0, sample_right=18'd0, s_want=1'b0, s_addr=19'd0;
    end endgenerate
    generate if (ENABLE_ENHANCED!=0) begin : font_loader
        gime_font_copy fonts(.clk(clk108),.reset_n(sdram_reset_n),.from(font_from),.go(font_go),.which(font_which),.left(font_left),.open(fl_open),.want(f_want),.addr(f_addr),.got(f_got),.got_lwe(f_lwe),.data(sd_dout32),.we(fl_we),.wa(fl_wa),.wd(fl_wd));
    end else assign fl_we=2'd0, fl_wa=9'd0, fl_wd=32'd0, f_want=1'b0, f_addr=19'd0, font_left=2'd0;
    endgenerate
    // The picture's entrance to the memory, lent to the sample player and to the font copy
    wire sh_want, sh_got, sh_glwe; wire [22:4] sh_from;
    generate if (ENABLE_SAMPLES!=0 || ENABLE_ENHANCED!=0) begin : lent
        gime_mem_two two(.clk(clk108),.busy(sh_busy),.a_want(s_want),.a_addr(s_addr),.a_got(s_got),.a_lwe(s_lwe),.b_want(f_want),.b_addr(f_addr),.b_got(f_got),.b_lwe(f_lwe),.want(sh_want),.addr(sh_from),.got(sh_got),.lwe(sh_glwe));
        gime_mem_share share(.clk(clk108),.reset_n(sdram_reset_n),.pic_req(video_memory_request),.pic_addr(video_memory_addr),.pic_long(video_memory_long),.pic_free(video_memory_free),
            .pic_ack(video_memory_valid),.pic_lwe(video_memory_lwe),.want(sh_want),.addr(sh_from),.got(sh_got),.got_lwe(sh_glwe),.refresh_due(refresh_due),.busy(sh_busy),
            .req(sh_req),.req_addr(sh_addr),.req_long(sh_long),.ack(sh_ack),.lwe(sh_lwe));
    end else assign sh_req=video_memory_request, sh_addr=video_memory_addr, sh_long=video_memory_long, video_memory_valid=sh_ack, video_memory_lwe=sh_lwe, sh_busy=1'b0, s_got=1'b0, s_lwe=1'b0, f_got=1'b0, f_lwe=1'b0;
    endgenerate
endmodule
`default_nettype wire
