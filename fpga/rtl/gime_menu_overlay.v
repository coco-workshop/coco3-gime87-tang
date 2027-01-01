// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// The setup menu's box on the HDMI picture (docs/proposals/setup-menu.md, step 1: fixed pages, fpga/menu/mkmenu.py). It comes after the finished picture, in the pixel clock,
// and nothing leads from here back to the core: while it is off the picture passes unchanged, and on or off the CPU and the GIME's timing cannot tell.
// 32 characters of 16 dots, HDMI dots 104-615. A row is 20 HDMI lines: 10 font lines, each shown twice, the character from the second on; lines and boxes (bit 8 of the
// font) reach into the first and the last, so they join. 16 rows from HDMI line 80, or the 5 rows of page 3 from line 190; 48 lines lower at 50 Hz.
module gime_menu_overlay (
    input clk, input [9:0] x, y, input hz50,
    input on, input [1:0] page,            // from the core clock; taken over between two pictures
    input [23:0] rgb_in, output [23:0] rgb_out);
`include "gime_menu_pages.vh"
`include "gime_tang_font.vh"
    (* syn_romstyle = "block_rom", rom_style = "block" *) reg [7:0] chars[0:2047];
    (* syn_romstyle = "block_rom", rom_style = "block" *) reg [3:0] colours[0:2047];
    (* syn_romstyle = "block_rom", rom_style = "block" *) reg [8:0] font[0:2047]; integer i;
    initial for (i=0;i<1024;i=i+1) begin   // in two halves: Gowin stops at 2000 rounds
        chars[i]=MENU_CHARS[i*8+:8]; chars[i+1024]=MENU_CHARS[(i+1024)*8+:8]; colours[i]=MENU_COLOURS[i*4+:4]; colours[i+1024]=MENU_COLOURS[(i+1024)*4+:4];
        font[i]=FONT2[i*9+:9]; font[i+1024]=FONT2[(i+1024)*9+:9]; end
    // Which row and font line this HDMI line shows: settled at dot 16, long before the box
    reg [2:0] m0=0, m1=0; always @(posedge clk) begin m0<={on,page}; m1<=m0; end
    reg show=0, lit=0, half=0; reg [1:0] pg=0; reg [3:0] row=0, line=0;
    wire [9:0] first=(pg==3 ? 10'd190 : 10'd80)+(hz50 ? 10'd48 : 10'd0);
    always @(posedge clk) if (x==10'd16) begin
        if (y==0) begin {show,pg}<=m1; lit<=0; end
        else if (y==first) begin lit<=show; half<=0; line<=0; row<=0; end
        else if (lit) begin
            half<=!half;
            if (half) begin line<=line==9 ? 4'd0 : line+4'd1; if (line==9) begin row<=row+4'd1; if (row==(pg==3 ? 4'd4 : 4'd15)) lit<=0; end end
        end
    end
    // Five clocks from the dot's number to its colour: character, its dots, colour
    wire [9:0] u=x-10'd99; wire [3:0] l1=line-4'd1;
    reg [10:0] ca=0, fa=0; reg [7:0] ch=0; reg [3:0] co=0, co3=0, co4=0; reg [8:0] fq=0; reg [2:0] d1=0, d2=0, d3=0, d4=0; reg [3:0] in=0; reg over=0; reg [23:0] dot=0;
    wire edge_line=line==0 || line==9, set=fq[~d4] && (!edge_line || fq[8]);
    always @(posedge clk) begin
        ca<={pg,row,u[8:4]}; d1<=u[3:1]; in<={in[2:0],lit && !u[9]};
        ch<=chars[ca]; co<=colours[ca]; d2<=d1;
        fa<={ch,line==0 ? 3'd0 : line==9 ? 3'd7 : l1[2:0]}; co3<=co; d3<=d2;
        fq<=font[fa]; co4<=co3; d4<=d3;
        over<=in[3];
        case (co4)
            4'd1: dot<=set ? 24'hffdd55 : 24'h000046;
            4'd2: dot<=set ? 24'h78d2ff : 24'h000046;
            4'd3: dot<=set ? 24'h96a0c8 : 24'h000046;
            4'd4: dot<=set ? 24'h000046 : 24'hffffff;
            4'd5: dot<=set ? 24'h000046 : 24'h78d2ff;
            default: dot<=set ? 24'hffffff : 24'h000046;
        endcase
    end
    assign rgb_out=over ? dot : rgb_in;
endmodule
