// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// Simulation only: skip the 512 KB power-up RAM test.
module coco_sdram_startup_test(input clk,reset_n,start,output reg mem_req=0,output reg mem_wr=0,output [22:0] mem_addr,output [7:0] mem_wdata,input [7:0] mem_rdata,input mem_ack,output reg done=0,output reg passed=0,output reg failed=0,output reg [18:0] error_addr=0,output reg [7:0] error_expected=0,output reg [7:0] error_actual=0);
 assign mem_addr=0; assign mem_wdata=0; always @(posedge clk) if(start) begin done<=1; passed<=1; end
endmodule
