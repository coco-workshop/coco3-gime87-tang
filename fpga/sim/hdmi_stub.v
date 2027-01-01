// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// The modules' port lists follow CoCoTANG (https://github.com/lfantoniosi/CoCoTANG, GPL-3.0-or-later).
module coco3_hdmi #(parameter ALIGN_SCANLINE_READ=0,ENABLE_MENU=0)(input [1:0] scanlines,input menu_on,input [1:0] menu_page,input pixel_clk,serial_clk,frame_mark,audio_clk,input [15:0] audio_pcm_left,audio_pcm_right,input reset,debug_clk,log_we,input [11:0] log_addr,input [47:0] log_data,input [11:0] log_base,input [12:0] log_count,input [5:0] log_page,input gime_trace_arm,input [2:0] gime_trace_page,input gime_trace_sample,input [8:0] gime_trace_y,input [200:0] gime_trace_data,input [4:0] debug_status,input overlay_enable,input [3:0] interrupt_status,input [31:0] raster_debug,input [79:0] gime_register_debug,input [95:0] mmu_register_debug,input rom_verify_done,rom_verify_pass,input [15:0] rom_verify_vector,input sdram_test_done,sdram_test_pass,input [18:0] sdram_test_error_addr,input [7:0] sdram_test_expected,sdram_test_actual,input [1:0] artifact_mode,input ssc_enabled,artifact_video_active,artifact_css,video_50hz,bit_plane,input [7:0] active_height,input compatibility_mode,input [5:0] border_rgb,row_left_border_rgb,row_right_border_rgb,input row_border_valid,input [5:0] vertical_left_border_rgb,vertical_right_border_rgb,input vertical_border_valid,
`ifndef OLD_RENDERER
output [11:0] beam_addr,input [13:0] beam_data,input beam_blank,
`endif
input [23:0] pixel_data,output [9:0] source_x,output [7:0] source_y,output source_valid,source_picture_active,source_frame_start,output [8:0] source_border_raster_y,output [7:0] prefetch_y,output prefetch_valid,active_video_50hz,tmds_clk_p,tmds_clk_n,output [2:0] tmds_data_p,tmds_data_n);
`ifndef OLD_RENDERER
assign beam_addr=0;
`endif
assign source_x=0,source_y=0,source_valid=0,source_picture_active=0,source_frame_start=0,source_border_raster_y=0,prefetch_y=0,prefetch_valid=0,active_video_50hz=0; endmodule
