// SPDX-License-Identifier: GPL-3.0-or-later
// Derived from CoCoTANG (https://github.com/lfantoniosi/CoCoTANG, commit 5ae5314), Copyright (c) lfantoniosi,
// GPL-3.0-or-later. Modified for GIME-TANG by Daniel Spears, 2026; the changes are described in the comments.
// Glenside IDE on the Tang Nano 20K's TF card, SPI mode. Same parts as CoCoTANG's storage/glenside_ide.v (lfantoniosi):
// glenside_ata (task file at $FF50-$FF58; our copy gime_tang_ata.v, whose read mux has its own register number) and
// sd_spi_block (unchanged). GIME-TANG wrapper: plain one-way SD signals (no tristate ports), and clk is clk57
// (57.27 MHz, half the core clock; 2026-12-16), so the dividers are:
//   start-up 57.27 MHz / (2 x 72) = 397.7 kHz (SD limit 400 kHz),
//   data     57.27 MHz / (2 x 28) = 1.023 MHz (CoCoTANG: 1.000 MHz; 1.005 MHz on the core clock before),
//   start-up timeout 10 s. sd_spi_block's response timeouts count SPI bytes, not clocks.
// Card wiring: SCLK = CLK (IO83), MOSI = CMD (IO82), MISO = DAT0 (IO84), CS_n = DAT3 (IO81). DAT1 (IO85) and DAT2
// (IO80) are not used in SPI mode and stay GIME-TANG's /IL1 and /IL2 inputs.
module gime_tang_ide #(parameter [15:0] IDE_BASE=16'hff50) (
    input clk, input reset_n, input cpu_enable, input e_fall,
    input [15:0] cpu_addr, input [3:0] rd_reg, input cpu_rw_n, input [7:0] cpu_wdata,
    output [7:0] cpu_rdata, output cpu_data_oe,
    output sd_sclk, output sd_mosi, output sd_cs_n, input sd_miso);
    wire sd_init, sd_read_start, sd_write_start, sd_busy, sd_done, sd_error, sd_data_valid;
    wire [31:0] sd_sector, capacity_sectors; wire [8:0] sd_data_addr; wire [7:0] sd_data_from_card, sd_data_to_card;
    gime_tang_ata #(.IDE_BASE(IDE_BASE), .INIT_TIMEOUT_CYCLES(572727273), .CPU_ENABLE_PREDECODED(1)) ata(
        .clk(clk), .reset_n(reset_n), .cpu_enable(cpu_enable), .e_fall(e_fall),
        .cpu_addr(cpu_addr), .rd_reg(rd_reg), .cpu_rw_n(cpu_rw_n), .cpu_wdata(cpu_wdata),
        .cpu_rdata(cpu_rdata), .cpu_data_oe(cpu_data_oe),
        .sd_init(sd_init), .sd_read_start(sd_read_start), .sd_write_start(sd_write_start), .sd_sector(sd_sector),
        .sd_busy(sd_busy), .sd_done(sd_done), .sd_error(sd_error),
        .sd_data_valid(sd_data_valid), .sd_data_addr(sd_data_addr),
        .sd_data_in(sd_data_from_card), .sd_data_out(sd_data_to_card), .capacity_sectors(capacity_sectors));
    sd_spi_block #(.INIT_DIV(72), .DATA_DIV(28)) card(
        .clk(clk), .reset_n(reset_n), .init(sd_init),
        .read_start(sd_read_start), .write_start(sd_write_start), .sector(sd_sector),
        .busy(sd_busy), .done(sd_done), .error(sd_error), .data_valid(sd_data_valid),
        .data_addr(sd_data_addr), .data_out(sd_data_from_card), .data_in(sd_data_to_card),
        .capacity_sectors(capacity_sectors),
        .sd_sclk(sd_sclk), .sd_cs_n(sd_cs_n), .sd_mosi(sd_mosi), .sd_miso(sd_miso));
endmodule
