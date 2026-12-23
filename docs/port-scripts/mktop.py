# SPDX-License-Identifier: GPL-3.0-or-later
# GIME-TANG port script; contains parts of CoCoTANG (https://github.com/lfantoniosi/CoCoTANG), Copyright (c)
# lfantoniosi, GPL-3.0-or-later. Written by Daniel Spears, 2026.
U='/home/claude/src/CoCoTANG/fpga/src/top_coco3.v'
t=open(U).read()
def between(a,b,inc=False):
    i=t.index(a); j=t.index(b,i); return t[i:j+(len(b) if inc else 0)]
wires=between("    wire cpu_mem_read,cpu_mem_write,cpu_mem_is_rom;","    reg [7:0] cpu_write_data=8'hff;")
wires='\n'.join(l for l in wires.split('\n') if 'cvbs_request_x' not in l and "cvbs_source_x_raw[0] &&" not in l)
wires2=between("    wire [31:0] raster_debug;","    // The PIA0 adapter's") if "    // The PIA0 adapter's" in t else None
machine=between("    coco3 #(.DISTO_2MB","        .raster_debug(raster_debug));",True)
machine=machine.replace(".NOCAN3_8MB(NOCAN3_8MB),",".NOCAN3_8MB(NOCAN3_8MB),\n        .COCO3_SOCKET(1),.GIME87(GIME87),",1).replace(".cpu_reset_n(cpu_release)",".cpu_reset_n(machine_reset_n)").replace(".artifact_mode(artifact_mode_video)",".artifact_mode(ARTIFACT_MODE)").replace(".cart_n(mux_cart_n)",".cart_n(il_s[0])").replace("gime_serint_n","il_s[2]").replace("gime_keyint_n","il_s[1]")
import re
for s in ['cvbs_source_x','cvbs_read_address','cvbs_source_y','cvbs_prefetch_y','cvbs_border_raster_y']:
    w={'cvbs_source_x':10,'cvbs_read_address':10,'cvbs_source_y':8,'cvbs_prefetch_y':8,'cvbs_border_raster_y':9}[s]
    machine=machine.replace('.%s(%s)'%(s,s),'.%s(%d\'d0)'%(s,w))
for s in ['cvbs_source_valid','cvbs_prefetch_valid']: machine=machine.replace('.%s(%s)'%(s,s),".%s(1'b0)"%s)
machine=machine.replace('.cvbs_read_clk(clk135)','.cvbs_read_clk(clk108)')
for s in ['cvbs_pixel_data','cvbs_border_data','cvbs_right_border_data','cvbs_border_valid','cvbs_vertical_left_border_data','cvbs_vertical_right_border_data','cvbs_vertical_border_valid']:
    machine=machine.replace('.%s(%s)'%(s,s),'.%s()'%s)
mid=between("    wire sdram_reset_n,loader_start,system_ready","    localparam integer RESET_HOLD_WIDTH")
reset=between("    localparam integer RESET_HOLD_WIDTH","    wire [7:0] memory_rdata;")
reset=reset.replace("    assign reset_drive=!cpu_release;\n","    assign reset_drive=!cpu_release; // high = /RESET pulled low\n")
mem=between("    coco3_memory memory(","        .sd_data_ready(sd_data_ready),.sd_busy(sd_busy));",True).replace("coco3_memory memory(","coco3_memory #(.EXTERNAL_ROM(1)) memory(").replace("bus_snapshot_valid","bus_valid").replace("bus_address_valid","address_valid").replace(".mspi_cs(mspi_cs),.mspi_sclk(mspi_sclk),",".mspi_cs(),.mspi_sclk(),").replace(".mspi_miso(mspi_miso),.mspi_mosi(mspi_mosi)",".mspi_miso(1'b1),.mspi_mosi()")
iob=between("    wire [7:0] cpu_pin_data,cpu_pin_oen;","      end endgenerate",True)
hd=between("    coco3_hdmi #(.LOG_ADDR_WIDTH","        .tmds_data_n(tmds_data_n));",True)
hd=re.sub(r"#\(\.LOG_ADDR.*?\) hdmi_output\(","#(.ALIGN_SCANLINE_READ(1)) hdmi_output(",hd,flags=re.S)
hd=re.sub(r"        \.debug_clk\(clk108\).*?\.raster_debug\(raster_debug\),\n","        .debug_clk(clk108),.log_we(1'b0),.log_addr(12'd0),.log_base(12'd0),\n        .log_data(48'd0),.log_count(13'd0),.log_page(6'd0),\n        .gime_trace_arm(1'b0),.gime_trace_page(3'd0),.gime_trace_sample(1'b0),\n        .gime_trace_y(9'd0),.gime_trace_data(201'd0),.debug_status(5'd0),\n        .interrupt_status(4'd0),.raster_debug(32'd0),\n",hd,flags=re.S)
hd=hd.replace(".artifact_mode(artifact_mode)",".artifact_mode(ARTIFACT_MODE)").replace(".ssc_enabled(ssc_enabled)",".ssc_enabled(1'b0)").replace(".overlay_enable(overlay_visible)",".overlay_enable(1'b0)").replace("hdmi_pcm_left","pia1_pcm_sample").replace("hdmi_pcm_right","pia1_pcm_sample")
hd=hd.replace(".audio_pcm_right(pia1_pcm_sample)",".audio_pcm_right(pia1_pcm_sample)")
out='''// GIME-TANG Rev A: Tang Nano 20K in the CoCo 3 GIME socket (IC6), HDMI only.
// Derived from CoCoTANG (lfantoniosi) top_coco3.v at 5ae5314.
module gime_tang_top #(
    parameter integer RESET_HOLD_CYCLES=10800000,
    parameter integer GIME87=1,
    parameter [1:0] ARTIFACT_MODE=2'd1,      // 0 off, 1 blue/orange, 2 reversed
    parameter integer DISTO_2MB=1, NOCAN3_8MB=1,
    parameter integer READ_HOLD=3,           // clocks D0-D7 stay driven after E falls
    parameter integer S_HOLD_ROM=2, S_HOLD_IO=5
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
    wire [15:0] address; wire rw_n, address_valid, bus_valid, cycle_open;
    wire e_core,q_core,e_rise,e_fall;
    gime_socket_bus bus(.clk(clk108),.reset_n(board_reset_n),.q(q_core),
        .e_fall(e_fall),.mp(mp),.rw_pin(rw_pin),.lo_oe_n(mp_lo_oe_n),
        .hi_oe_n(mp_hi_oe_n),.addr(address),.rw_n(rw_n),
        .address_valid(address_valid),.bus_valid(bus_valid),.cycle_open(cycle_open));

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

'''+wires+'''
    reg [7:0] cpu_write_data=8'hff;
    wire [7:0] cpu_data_in;
    wire [15:0] pia1_pcm_sample; wire pia1_audio_clk;
    coco_pia1_dac pia1_audio_shadow(.clk(clk108),.reset_n(machine_reset_n),
        .e_fall(e_fall),.cpu_rw_n(rw_n),.cpu_addr(address),
        .cpu_data(cpu_write_data),.dac_level(),.sound_enable(),.pwm_sample(),
        .pcm_sample(pia1_pcm_sample),.audio_clk(pia1_audio_clk));
'''+machine+'''
    assign irq_drive=gime_irq; assign firq_drive=gime_firq;

'''+mid+reset+'''    wire [7:0] memory_rdata; wire memory_data_oe,cpu_memory_wait;
'''+mem+'''

    // S0-S2: released to 7 after every E fall so that a motherboard ROM can
    // not still be driving D0-D7 when the next cycle turns out to be a write.
    reg [2:0] s_hold=0;
    always @(posedge clk108 or negedge board_reset_n)
        if (!board_reset_n) begin sam_s<=3'd7; s_hold<=0; end
        else if (e_fall) s_hold<=(sam_s<=3'd1) ? S_HOLD_ROM : S_HOLD_IO;
        else if (s_hold!=0) begin
            s_hold<=s_hold-1'b1; if (s_hold==1) sam_s<=3'd7;
        end else if (address_valid && cpu_release) sam_s<=machine_sam_s;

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
'''+iob+'''

    reg startup_video_blank=1'b1;
    always @(posedge clk108 or negedge cpu_release)
        if(!cpu_release) startup_video_blank<=1'b1;
        else if(compatibility_video) startup_video_blank<=1'b0;
    wire [23:0] visible_hdmi_pixel=startup_video_blank ? 24'h00ff00 : hdmi_pixel_data;
    wire [5:0] visible_border_rgb=startup_video_blank ? 6'b001100 : border_rgb;
'''+hd+'\nendmodule\n'
# signals the machine instance needs
need=re.findall(r'\(([a-z_0-9]+)\)',machine)
decl=between("    wire [31:0] raster_debug;","    wire gime_keyint_n") if "    wire gime_keyint_n" in t else ''
decl='\n'.join(l for l in decl.split('\n') if not l.strip().startswith('//'))
out=out.replace("    reg [7:0] cpu_write_data=8'hff;\n",decl+"    reg [7:0] cpu_write_data=8'hff;\n",1)
open('/home/claude/gime-tang/rtl/gime_tang_top.v','w').write(out)
