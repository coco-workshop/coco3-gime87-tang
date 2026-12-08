// Video-only (DVI) stand-in for CoCoTANG's HDMI encoder: 720x480 in a
// 912x524 frame (50 Hz: 720x576 in 912x624) at 28.63636 MHz: exactly two lines
// per GIME line, locked to the GIME raster by frame_mark, no audio packets. Plain Verilog so open-source tools accept it.
module dvi_encoder(
    input clk_pixel, reset, frame_mark, video_50hz, input [23:0] rgb,
    output reg [9:0] cx, cy, output reg active_video_50hz,
    output [29:0] tmds_words);
    wire p=active_video_50hz;
    wire [9:0] fw=10'd912, fh=p?10'd624:10'd524, sh=p?10'd576:10'd480;
    wire [9:0] h0=10'd752, h1=10'd816;
    wire [9:0] v0=p?10'd581:10'd489, v1=p?10'd586:10'd495;
    wire hsync=!(cx>=h0 && cx<h1);
    wire vsync=!((cy==v0)?cx>=h0:(cy==v1)?cx<h0:(cy>v0 && cy<v1));
    // Realign only when really out of step, so clock-crossing jitter of a
    // pixel or two never disturbs a running picture.
    reg [2:0] fm=0;
    always @(posedge clk_pixel) fm<={fm[1:0],frame_mark};
    wire mark=fm[2]^fm[1];
    wire in_step=(cy==0 && cx<10'd32) || (cy==fh-1 && cx>fw-10'd32);
    always @(posedge clk_pixel)
        if (reset) begin cx<=0; cy<=0; active_video_50hz<=0; end
        else if (mark && !in_step) begin cx<=0; cy<=0; active_video_50hz<=video_50hz; end
        else if (cx==fw-1) begin
            cx<=0;
            if (cy==fh-1) begin cy<=0; active_video_50hz<=video_50hz; end
            else cy<=cy+1'b1;
        end else cx<=cx+1'b1;
    reg de=0,mode=0; reg [23:0] vd=0; reg [1:0] c=0;
    // Same two-stage alignment as the original encoder.
    always @(posedge clk_pixel) begin
        de<=!reset && cx<10'd720 && cy<sh; mode<=de; vd<=rgb; c<={vsync,hsync};
    end
    genvar i;
    generate for(i=0;i<3;i=i+1) begin:ch
        tmds_channel #(.CN(i)) t(.clk_pixel(clk_pixel),.video_data(vd[i*8+:8]),
            .data_island_data(4'd0),.control_data(i==0?c:2'b00),
            .mode({2'b00,mode}),.tmds(tmds_words[i*10+:10]));
    end endgenerate
endmodule
