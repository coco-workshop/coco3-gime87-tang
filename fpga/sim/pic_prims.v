// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
module OSER10(output Q,input D0,D1,D2,D3,D4,D5,D6,D7,D8,D9,PCLK,FCLK,RESET); assign Q=0; endmodule
module TLVDS_OBUF(input I,output O,OB); assign O=I; assign OB=~I; endmodule
module tmds_channel #(parameter CN=0)(input clk_pixel,input [7:0] video_data,input [3:0] data_island_data,input [1:0] control_data,input [2:0] mode,output [9:0] tmds); assign tmds=0; endmodule
