// GIME-TANG Rev A: Tang Nano 20K in the CoCo 3 GIME socket (IC6), HDMI only.
// Clocks: clkin is 28.63636 MHz from the module's MS5351 (pin 10).
// 'clk108' = x4 (114.545 MHz), 'clk27' = the 28.63636 MHz pixel clock.
// Derived from CoCoTANG (lfantoniosi) top_coco3.v at 5ae5314.
module gime_tang_top #(
    parameter integer RESET_HOLD_CYCLES=10800000,
    parameter integer GIME87=1,
    parameter [1:0] ARTIFACT_MODE=2'd1,      // 0 off, 1 blue/orange, 2 reversed
    parameter integer DISTO_2MB=1, NOCAN3_8MB=1,
    parameter integer READ_HOLD=3,           // clocks D0-D7 stay driven after E falls
    parameter integer TURBO_SETUP=7,         // clocks from data ready to E fall in turbo
    parameter integer S_HOLD_ROM=2, S_HOLD_IO=5,
    parameter integer ENABLE_ORCHESTRA90=1     // virtual Orchestra-90 ($FF7A-$FF7B, write-only, stereo over HDMI)
) (
    input clkin, input s1,
    input [7:0] mp, output mp_lo_oe_n, mp_hi_oe_n,
    inout [7:0] cpu_data, output data_oe_n,  // 74LVC245, direction = R/W
    input rw_pin, reset_pin, input [2:0] il_n,
    output e_out, q_out, output reg [2:0] sam_s, output hs_n, fs_n,
    output irq_drive, firq_drive, reset_drive, // high = pull the line low
    output tmds_clk_p, tmds_clk_n, output [2:0] tmds_data_p, tmds_data_n,
    output O_sdram_clk, O_sdram_cke, O_sdram_cs_n, O_sdram_cas_n,
    output O_sdram_ras_n, O_sdram_wen_n,
    inout [31:0] IO_sdram_dq, output [10:0] O_sdram_addr,
    output [1:0] O_sdram_ba, output [3:0] O_sdram_dqm
);
    wire clk108,clk108p,clk270,clk135,clk27,board_reset_n,clocks_locked;
    coco_clocks clocks(.clkin(clkin),.button_reset(s1),.clk108(clk108),
        .clk108p(clk108p),.clk270(clk270),.clk135(clk135),.clk27(clk27),
        .board_reset_n(board_reset_n),.clocks_locked(clocks_locked));
    reg cpu_release=0;
    wire [15:0] address; wire rw_n, s_load, address_valid, bus_valid, cycle_open;
    wire e_core,q_core,e_rise,e_fall,scan_go,turbo_active;
    gime_socket_bus bus(.clk(clk108),.reset_n(board_reset_n),.scan_go(scan_go),
        .e_fall(e_fall),.mp(mp),.rw_pin(rw_pin),.lo_oe_n(mp_lo_oe_n),
        .hi_oe_n(mp_hi_oe_n),.addr(address),.rw_n(rw_n),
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

    wire cpu_mem_read,cpu_mem_write,cpu_mem_is_rom;
    wire [22:0] cpu_mem_addr;
    wire [7:0] core_rdata;
    wire core_data_oe,gime_irq,gime_firq;
    wire [2:0] machine_sam_s;
    wire [7:0] active_height;
    wire video_50hz, frame_mark, acc_slow, acc_ready;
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
    wire [31:0] video_memory_data32;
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
    // Orchestra-90: two DACs written at $FF7A/$FF7B, mixed at half gain with the CoCo's own sound (CoCoTANG module).
    // Writes only, so it never answers the bus: a real Orchestra-90 in the cartridge slot still works alongside.
    wire [15:0] hdmi_pcm_left,hdmi_pcm_right;
    coco_orchestra90 #(.ENABLED(ENABLE_ORCHESTRA90)) orchestra90(.clk(clk108),.reset_n(machine_reset_n),
        .e_fall(e_fall),.cpu_rw_n(rw_n),.cpu_addr(address),.cpu_data(cpu_write_data),
        .mono_pcm(pia1_pcm_sample),.left_pcm(hdmi_pcm_left),.right_pcm(hdmi_pcm_right),.mono_mix_pcm());
    coco3 #(.DISTO_2MB(DISTO_2MB),.NOCAN3_8MB(NOCAN3_8MB),
        .COCO3_SOCKET(1),.GIME87(GIME87),
        .CVBS_REGISTERED_READ_ADDRESS(1)) machine(
        .clk(clk108),.reset_n(board_reset_n),
        .cpu_reset_n(machine_reset_n),
        .s2(1'b0),.artifact_mode(ARTIFACT_MODE),
        .cpu_addr(address),
        .cpu_rw_n(rw_n),.cpu_data(cpu_write_data),
        .serint_n(il_s[2]),.keyint_n(il_s[1]),.cart_n(il_s[0]),
        .irq_assert(gime_irq),.firq_assert(gime_firq),.sam_s(machine_sam_s),
        .e(e_core),.q(q_core),.e_pin(e_out),.q_pin(q_out),
        .e_rise(e_rise),.e_fall(e_fall),
        .cpu_mem_read(cpu_mem_read),.cpu_mem_write(cpu_mem_write),
        .cpu_mem_is_rom(cpu_mem_is_rom),.cpu_mem_addr(cpu_mem_addr),
        .core_rdata(core_rdata),.core_data_oe(core_data_oe),
        .video_memory_data(video_memory_data32[7:0]),
        .video_memory_data32(video_memory_data32),
        .video_memory_valid(video_memory_valid),
        .video_memory_request(video_memory_request),
        .video_memory_addr(video_memory_addr),.active_height(active_height),
        .frame_mark(frame_mark),
        .acc_known(s_load),.acc_slow(acc_slow),.acc_ready(acc_ready),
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
    wire [31:0] sd_dout32; wire [1:0] sd_wdm;
    // clk108 now runs at 114.545 MHz; SDRAM waits rounded up to suit.
    sdram #(.FREQ(114_545_000),.T_RCD(5'd3),.T_RP(5'd3),.T_RC(5'd8)) sdram_controller(.SDRAM_DQ(IO_sdram_dq),.SDRAM_A(O_sdram_addr),
        .SDRAM_BA(O_sdram_ba),.SDRAM_nCS(O_sdram_cs_n),
        .SDRAM_nWE(O_sdram_wen_n),.SDRAM_nRAS(O_sdram_ras_n),
        .SDRAM_nCAS(O_sdram_cas_n),.SDRAM_CLK(O_sdram_clk),
        .SDRAM_CKE(O_sdram_cke),.SDRAM_DQM(O_sdram_dqm),
        .clk(clk108),.clk_sdram(clk108p),.resetn(sdram_reset_n),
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
    coco3_memory #(.EXTERNAL_ROM(1)) memory(.clk(clk108),.reset_n(sdram_reset_n),
        .loader_start(loader_start),.cpu_access_enable(cpu_memory_service),
        .cpu_bus_valid(bus_valid),.cpu_address_valid(address_valid),
        .e(e_core),.q(q_core),.e_fall(e_fall),
        .cpu_mem_read(cpu_mem_read),
        .cpu_mem_write(cpu_mem_write && cpu_bus_active),
        .cpu_mem_is_rom(cpu_mem_is_rom),.cpu_logical_addr(address),
        .cpu_mem_addr(cpu_mem_addr),
        .cpu_wdata(cpu_write_data),.cpu_rdata(memory_rdata),
        .cpu_data_oe(memory_data_oe),.cpu_wait(cpu_memory_wait),
        .video_req(video_memory_request),.video_addr(video_memory_addr),
        .video_ack(video_memory_valid),.video_rdata(video_memory_data32),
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
    always @(posedge clk108) if (e_fall) last_fffe<=rw_n && address==16'hfffe;
    wire idle_cycle=rw_n && address==16'hffff && !last_fffe;
    assign acc_slow=!idle_cycle && (machine_sam_s!=3'd7 ||
        (address>=16'hff00 && !(address>=16'hff90 && address<16'hffc0) && address<16'hffe0));
    // RAM reads: data on the pins, then through the 74LVC245 and IC3 to the CPU.
    reg [3:0] ready_count=0;
    always @(posedge clk108)
        if (!cycle_open || !memory_data_oe) ready_count<=0;
        else if (!(&ready_count)) ready_count<=ready_count+1'b1;
    assign acc_ready=!(rw_n && cpu_mem_read) || idle_cycle || ready_count>=TURBO_SETUP;

    // S0-S2: released to 7 after every E fall so that a motherboard ROM can
    // not still be driving D0-D7 when the next cycle turns out to be a write.
    reg [2:0] s_hold=0;
    always @(posedge clk108 or negedge board_reset_n)
        if (!board_reset_n) begin sam_s<=3'd7; s_hold<=0; end
        else if (e_fall) s_hold<=(sam_s<=3'd1) ? S_HOLD_ROM : S_HOLD_IO;
        else if (s_hold!=0) begin
            s_hold<=s_hold-1'b1; if (s_hold==1) sam_s<=3'd7;
        end else if (s_load && cpu_release) sam_s<=idle_cycle ? 3'd7 : machine_sam_s;

    // One read path for registers and RAM: live while E is high, then held.
    reg [7:0] read_pipe=8'hff; reg live_d=0; reg [2:0] hold=0;
    wire live=cpu_release && rw_n && cycle_open && e_core &&
              (core_data_oe || memory_data_oe);
    always @(posedge clk108 or negedge board_reset_n)
        if (!board_reset_n) begin read_pipe<=8'hff; live_d<=0; hold<=0; end
        else begin
            live_d<=live;
            if (live) begin read_pipe<=core_data_oe?core_rdata:memory_rdata; hold<=READ_HOLD; end
            else if (hold!=0) hold<=hold-1'b1;
        end
    wire [7:0] fpga_read_data=read_pipe;
    wire fpga_data_oe=live_d || hold!=0;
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
    coco3_hdmi #(.ALIGN_SCANLINE_READ(1)) hdmi_output(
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
        .active_video_50hz(hdmi_video_50hz),.tmds_clk_p(tmds_clk_p),
        .tmds_clk_n(tmds_clk_n),.tmds_data_p(tmds_data_p),
        .tmds_data_n(tmds_data_n));
endmodule
