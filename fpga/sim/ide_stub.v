// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// Idle stand-in for gime_tang_ide in the Verilator boot simulation (its sector buffer uses a Gowin primitive that only
// has a model for Icarus). The IDE is off at power-up and has its own test (sim/bfm_ide.v, Icarus).
module gime_tang_ide #(parameter [15:0] IDE_BASE=16'hff50) (
    input clk, input reset_n, input cpu_enable, input e_fall,
    input [15:0] cpu_addr, input cpu_rw_n, input [7:0] cpu_wdata,
    output [7:0] cpu_rdata, output cpu_data_oe,
    output sd_sclk, output sd_mosi, output sd_cs_n, input sd_miso);
    assign cpu_rdata=8'hff; assign cpu_data_oe=0; assign sd_sclk=0; assign sd_mosi=1; assign sd_cs_n=1;
endmodule
