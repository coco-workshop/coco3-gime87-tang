# SPDX-License-Identifier: GPL-3.0-or-later
# GIME-TANG port script; contains parts of CoCoTANG (https://github.com/lfantoniosi/CoCoTANG), Copyright (c)
# lfantoniosi, GPL-3.0-or-later. Written by Daniel Spears, 2026.
U='/home/claude/src/CoCoTANG/fpga/src/'; O='/home/claude/gime-tang/rtl/'
def rep(t,a,b,n=1):
    assert t.count(a)==n,(a,t.count(a)); return t.replace(a,b)
t=open(U+'coco3/gime_registers.v').read()
t=rep(t,"    parameter integer NOCAN3_8MB = 0\n","""    parameter integer NOCAN3_8MB = 0,
    // GIME-TANG: 1 = CoCo 3 GIME socket. The motherboard supplies the ROM
    // (S=0) and S0-S2 use the CoCo 3 74LS138 codes.
    parameter integer COCO3_SOCKET = 0,
    // GIME-TANG: 1 = 1987 GIME timer (n+1); 0 = 1986 (n+2).
    parameter integer GIME87 = 0
""")
t=rep(t,"    reg [7:0] init0, init1;\n","    localparam [12:0] TIMER_EXTRA = GIME87 ? 13'd1 : 13'd2;\n    reg [7:0] init0, init1;\n")
n=t.count("+ 13'd2;"); assert n==3,n
t=t.replace("+ 13'd2;","+ TIMER_EXTRA;")
t=rep(t,"                          !external_rom_selected;\n","                          !external_rom_selected &&\n                          !(COCO3_SOCKET && rom_selected);\n")
t=rep(t,"assign cpu_mem_is_rom = cpu_rw_n && rom_selected;","assign cpu_mem_is_rom = !COCO3_SOCKET && cpu_rw_n && rom_selected;")
t=rep(t,"assign cpu_mem_addr = (cpu_rw_n && rom_selected) ?","assign cpu_mem_addr = (!COCO3_SOCKET && cpu_rw_n && rom_selected) ?")
t=rep(t,"        if (external_rom_selected)\n","""        if (COCO3_SOCKET) begin
            // CoCo 3 IC9 (74LS138, not qualified by E or R/W):
            //   0=/ROM  1=/CTS  2=PIAs (A5 picks one)  6=/SCS  7=none.
            // IC2's /OE is grounded, so ROM codes are issued for reads only.
            sam_s = 3'd7;
            if (cpu_rw_n && rom_selected) sam_s = 3'd0;
            else if (cpu_rw_n && external_rom_selected) sam_s = 3'd1;
            else if (cpu_addr[15:6] == 10'h3fc) sam_s = 3'd2;
            else if (cpu_addr[15:5] == 11'h7fa) sam_s = 3'd6;
        end else if (external_rom_selected)
""")
t=rep(t,"            selected_fast_mode <= 1'b1;\n            speed_explicit <= 1'b0;","            // A CoCo 3 powers up and resets at 0.89 MHz.\n            selected_fast_mode <= COCO3_SOCKET ? 1'b0 : 1'b1;\n            speed_explicit <= 1'b0;")
t=rep(t,"    input hs_n, input fs_n,\n","    input hs_n, input fs_n,\n    // GIME-TANG: 14.318 MHz tick from the same 28.636 MHz step as E and Q.\n    input master_tick,\n")
t=rep(t,"init1[5] ? (timer_divider == 13'd29) :","init1[5] ?\n        (COCO3_SOCKET ? (master_tick && timer_divider == 13'd3) : timer_divider == 13'd29) :")
t=rep(t,"                    else timer_divider <= timer_divider + 1'b1;","                    else if (!COCO3_SOCKET || master_tick)\n                        timer_divider <= timer_divider + 1'b1;")
t=rep(t,"    output irq_assert, output firq_assert, output wire fast_mode,\n","    output irq_assert, output firq_assert, output wire fast_mode,\n    output reg turbo,          // GIME-TANG: $5A written to $FFD9, as on a GIME-Z\n")
t=rep(t,"            speed_explicit <= 1'b0;\n            vmode","            speed_explicit <= 1'b0;\n            turbo <= 1'b0;\n            vmode")
t=rep(t,"                    selected_fast_mode <= 1'b0;\n                    speed_explicit <= 1'b1;","                    selected_fast_mode <= 1'b0;\n                    turbo <= 1'b0;\n                    speed_explicit <= 1'b1;")
t=rep(t,"                    selected_fast_mode <= 1'b1;\n                    speed_explicit <= 1'b1;","                    selected_fast_mode <= 1'b1;\n                    turbo <= COCO3_SOCKET && cpu_data == 8'h5a;\n                    speed_explicit <= 1'b1;")
open(O+'gime_registers.v','w').write(t)
t=open(U+'coco3/coco3.v').read()
t=rep(t,"    parameter integer NOCAN3_8MB = 0,\n","    parameter integer NOCAN3_8MB = 0,\n    parameter integer COCO3_SOCKET = 0,\n    parameter integer GIME87 = 0,\n")
t=rep(t,".NOCAN3_8MB(NOCAN3_8MB)) registers",".NOCAN3_8MB(NOCAN3_8MB),\n        .COCO3_SOCKET(COCO3_SOCKET),.GIME87(GIME87)) registers")
t=rep(t,".hs_n(hborder_irq_n), .fs_n(vborder_irq_n),",".hs_n(hborder_irq_n), .fs_n(vborder_irq_n),\n        .master_tick(compatibility_clock_tick),")
t=rep(t,"    output     [7:0] active_height,\n","    output     [7:0] active_height,\n    output            frame_mark,\n") if "    output     [7:0] active_height,\n" in t else rep(t,"    output      [7:0] active_height,\n","    output      [7:0] active_height,\n    output            frame_mark,\n")
t=rep(t,"gime_native_video #(.USE_CPU_VIDEO_CLOCK(1)) native_video(\n        .clk(clk),.reset_n(core_reset_n),","gime_native_video #(.USE_CPU_VIDEO_CLOCK(1),.SINGLE_RASTER(COCO3_SOCKET)) native_video(\n        // The raster keeps running through the RESET button.\n        .clk(clk),.reset_n(COCO3_SOCKET ? reset_n : core_reset_n),.frame_mark(frame_mark),")
t=rep(t,"    output            frame_mark,\n","    output            frame_mark,\n    input             acc_known, acc_slow, acc_ready,\n    output            scan_go, turbo_active,\n")
t=rep(t,"    wire fast_mode;\n","    wire fast_mode, turbo;\n")
t=rep(t,".fast_mode(fast_mode),\n        .e(e), .q(q),",".fast_mode(fast_mode), .turbo(turbo),\n        .acc_known(acc_known),.acc_slow(acc_slow),.acc_ready(acc_ready),\n        .scan_go(scan_go),.turbo_active(turbo_active),\n        .e(e), .q(q),")
t=rep(t,"        .fast_mode(fast_mode),\n        .core_rdata","        .fast_mode(fast_mode),.turbo(turbo),\n        .core_rdata")
open(O+'coco3.v','w').write(t)
t=open(U+'memory/coco3_memory.v').read()
t=rep(t,"    parameter integer ROM_BYTES = 32768\n","    parameter integer ROM_BYTES = 32768,\n    // GIME-TANG: 1 = no internal ROM or flash loader (motherboard ROM).\n    parameter integer EXTERNAL_ROM = 0\n")
t=rep(t,"    coco_flash_loader #(","    generate if (!EXTERNAL_ROM) begin:flash_rom\n    coco_flash_loader #(")
t=rep(t,"        .mspi_miso(mspi_miso),.mspi_mosi(mspi_mosi));\n    assign flash_vector_done","        .mspi_miso(mspi_miso),.mspi_mosi(mspi_mosi));\n    end else begin:no_flash_rom\n    assign mspi_cs=1'b1; assign mspi_sclk=1'b0; assign mspi_mosi=1'b0;\n    assign flash_tail_valid=1'b0; assign flash_tail_vector=16'd0;\n    assign raw_loader_done=1'b0; assign flash_loader_req=1'b0;\n    assign flash_loader_addr=23'd0; assign flash_loader_wdata=8'd0;\n    end endgenerate\n    assign flash_vector_done")
a=t.index('    (* syn_ramstyle = "block_ram" *) reg [7:0] rom_memory')
t=t[:a]+t[a:].replace("    always @(posedge clk) begin\n        if (rom_loader_write)","    generate if (!EXTERNAL_ROM) begin:rom_bsram\n    always @(posedge clk) begin\n        if (rom_loader_write)",1).replace("        rom_read_addr_tag <= rom_read_addr;\n    end\n","        rom_read_addr_tag <= rom_read_addr;\n    end\n    end endgenerate\n",1)
t=rep(t,"assign loader_done=rom_verify_done;","assign loader_done=EXTERNAL_ROM ? sdram_test_pass : rom_verify_done;")
open(O+'coco3_memory.v','w').write(t)
