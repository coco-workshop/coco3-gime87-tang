// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// The modules' port lists follow CoCoTANG (https://github.com/lfantoniosi/CoCoTANG, GPL-3.0-or-later).
module gime_scanline_buffer #(parameter integer CVBS_REGISTERED_READ_ADDRESS=0) (
 input clk,input reset_n,input bit_plane,input [3:0] hres,input [1:0] cres,
 input [7:0] active_height,
 input [2:0] lines_per_row_code,input [3:0] vertical_scroll_in,
 input [18:0] screen_base,input [3:0] video_bank,
 input [7:0] horizontal_offset,input [95:0] palettes,input [5:0] border_rgb,
 input cpu_slow,input cpu_turbo,input pal_access,input pal_access_write,input [3:0] pal_access_idx,
 input [9:0] raster_hx,input [8:0] raster_line,input raster_line_valid,
 input compatibility_mode,input compatibility_an_g,input [2:0] compatibility_gm,
 input [2:0] compatibility_sam_mode,
 input compatibility_css,
 input compatibility_raster_write,input [7:0] compatibility_raster_y,
 input [4:0] compatibility_raster_byte,input compatibility_raster_css,
 input compatibility_border_write,input compatibility_border_right,
 input [8:0] compatibility_border_y,input [5:0] compatibility_border_rgb,
 input compatibility_bitmap_valid,input [8:0] compatibility_bitmap_data,
 output [12:0] compatibility_bitmap_read_addr,
 input [1:0] artifact_mode,input blink,
 input cpu_write_strobe,input [22:0] cpu_write_addr,
 input hdmi_read_clk,input [9:0] hdmi_read_x,input [7:0] hdmi_display_y,
 input hdmi_frame_start,input hdmi_active_50hz,
 output picture_fetch_complete,
 input [8:0] hdmi_border_raster_y,
 input hdmi_display_valid,input hdmi_picture_active,
 input [7:0] hdmi_prefetch_y,input hdmi_prefetch_valid,
 output [23:0] hdmi_pixel_data,
 output [5:0] hdmi_left_border_data,output [5:0] hdmi_right_border_data,
 output hdmi_border_valid,
 output [5:0] hdmi_vertical_left_border_data,
 output [5:0] hdmi_vertical_right_border_data,
 output hdmi_vertical_border_valid,
 input cvbs_read_clk,input [9:0] cvbs_read_x,input [7:0] cvbs_display_y,
 input [9:0] cvbs_read_address,
 input cvbs_display_valid,input [7:0] cvbs_prefetch_y,input cvbs_prefetch_valid,
 input [8:0] cvbs_border_raster_y,
 output [5:0] cvbs_pixel_data,output [5:0] cvbs_border_data,
 output [5:0] cvbs_right_border_data,
 output cvbs_border_valid,
 output [5:0] cvbs_vertical_left_border_data,
 output [5:0] cvbs_vertical_right_border_data,
 output cvbs_vertical_border_valid,
 output memory_request,output [22:0] memory_addr,
 input [31:0] memory_data,input memory_valid,
 output [7:0] debug_dma_next_y,output [7:0] debug_fill_y,
 output [3:0] debug_state,
 output [7:0] trace_cache_y,output trace_cache_valid,
 output [22:0] trace_cache_start,
 output [18:0] trace_dma_next_address,
 output [3:0] trace_dma_line
);
 assign memory_request=0; assign picture_fetch_complete=1;
endmodule
module gime_compat_capture(
 input clk,input reset_n,input enable,input hdmi_frame_start,
 input sample,input [7:0] sample_y,input [4:0] sample_byte,input sample_css,
 input [18:0] screen_base,input [3:0] video_bank,
 input [10:0] row_bytes,input [7:0] lines_per_row,
 input cpu_write_strobe,input [22:0] cpu_write_addr,
 input [12:0] read_addr,output [8:0] read_data,output display_valid,
 input renderer_request,input [22:0] renderer_addr,output renderer_valid,
 output memory_request,output [22:0] memory_addr,
 input memory_valid,input [31:0] memory_data
);
 assign memory_request=0; assign renderer_valid=0;
endmodule
module coco3_hdmi_stub(); endmodule
