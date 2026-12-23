# SPDX-License-Identifier: GPL-3.0-or-later
# GIME-TANG port script; contains parts of CoCoTANG (https://github.com/lfantoniosi/CoCoTANG), Copyright (c)
# lfantoniosi, GPL-3.0-or-later. Written by Daniel Spears, 2026.
t=open('/home/claude/src/CoCoTANG/fpga/src/coco3/gime_scanline_buffer.v').read()
def rep(a,b):
    global t; assert t.count(a)==1,(t.count(a),a); t=t.replace(a,b)
rep("""    compatibility_css_raster[{compatibility_css_write_bank,
                              compatibility_raster_y,
                              compatibility_raster_byte}]<=compatibility_raster_css;
""","")
rep("""   compatibility_css_read_data<=0;
  end else if""","""  end else if""")
rep("""   compatibility_css_read_data<=compatibility_css_raster[compatibility_css_read_addr];
  end
 end
""","""  end
 end
 // GIME-TANG: RAM ports kept out of the asynchronous-reset process so that
 // every synthesizer infers block RAM.
 always @(posedge clk)begin
  if(reset_n&&compatibility_mode&&compatibility_raster_write)
   compatibility_css_raster[{compatibility_css_write_bank,
                             compatibility_raster_y,
                             compatibility_raster_byte}]<=compatibility_raster_css;
  compatibility_css_read_data<=compatibility_css_raster[compatibility_css_read_addr];
 end
""")
rep("""   if(compatibility_border_right)
    compatibility_border_right_rgb[{compatibility_border_write_bank,
                                    compatibility_border_y}]<=compatibility_border_rgb;
   else
    compatibility_border_left[{compatibility_border_write_bank,
                               compatibility_border_y}]<=compatibility_border_rgb;
""","")
rep("""     compatibility_border_display_valid<=1;
   end
  end
 end
""","""     compatibility_border_display_valid<=1;
   end
  end
 end
 wire border_ram_write=reset_n&&compatibility_mode&&compatibility_border_write;
 wire [9:0] border_ram_addr={compatibility_border_write_bank,compatibility_border_y};
 always @(posedge clk)begin
  if(border_ram_write&&compatibility_border_right)
   compatibility_border_right_rgb[border_ram_addr]<=compatibility_border_rgb;
  if(border_ram_write&&!compatibility_border_right)
   compatibility_border_left[border_ram_addr]<=compatibility_border_rgb;
 end
""")
rep(" output reg [23:0] hdmi_pixel_data,"," output [23:0] hdmi_pixel_data,")
rep(" reg [9:0] h_read_addr=0;\n",""" reg [9:0] h_read_addr=0;
 // GIME-TANG: registered RAM outputs, then the bank select; same latency.
 reg [23:0] h_q0=0,h_q1=0;
 reg [1:0] h_sel=0;
 always @(posedge hdmi_read_clk)begin
  h_q0<=hdmi_line0[h_read_addr];h_q1<=hdmi_line1[h_read_addr];
 end
 assign hdmi_pixel_data=h_sel[0]?h_q0:h_sel[1]?h_q1:24'd0;
""")
i=t.index(" assign hdmi_pixel_data=h_sel")
h,s=t[:i],t[i:]
s=s.replace("hdmi_pixel_data<=hdmi_line0[h_read_addr]","h_sel<=2'b01").replace("hdmi_pixel_data<=hdmi_line1[h_read_addr]","h_sel<=2'b10").replace("hdmi_pixel_data<=0","h_sel<=2'b00")
t=h+s
assert 'hdmi_pixel_data<=' not in t
for a in [" reg [23:0] hdmi_line0[0:639]"," reg compatibility_css_raster[0:16383]"," reg [5:0] compatibility_border_left[0:1023]"," reg [5:0] compatibility_border_right_rgb[0:1023]"," reg css0[0:6143]"]:
    rep(a,' (* syn_ramstyle = "block_ram", ram_style = "block" *)'+a)
rep('(* syn_ramstyle = "block_ram" *) reg [7:0] field0','(* syn_ramstyle = "block_ram", ram_style = "block" *) reg [7:0] field0')
open('/home/claude/gime-tang/rtl/gime_scanline_buffer.v','w').write(t)
