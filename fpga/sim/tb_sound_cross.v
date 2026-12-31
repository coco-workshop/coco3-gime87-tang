// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// gime_sound_cross: samples whose bits arrive at different moments, at every place relative to the pixel clock. Only whole samples may come out,
// each of them once, in order. Also counts what two plain registers (as before 2026-12-29) would have let through. Run: iverilog -g2012 -s tb tb_sound_cross.v ../rtl/coco3_dvi.sv
`timescale 1ps/1ps
module tb;
    reg clk=0; always #17460 clk=!clk;
    reg [31:0] in=0, src=0; wire [31:0] out; reg [31:0] m=0, s=0, last=0, prev=0; integer i, k, bad=0, old=0, got=0, lost=0;
    gime_sound_cross dut(.clk(clk),.in(in),.out(out));
    always @(posedge clk) begin m<=in; s<=m; end
    always @(s) if (s!=src && s!=prev) old=old+1;
    always @(out) if (out!=0) begin if (out!=src) bad=bad+1; else got=got+1; end
    genvar g; generate for (g=0;g<32;g=g+1) begin:b always @(src[g]) in[g]<=#((g*7919+src[15:0])%3000) src[g]; end endgenerate   // up to 3 ns apart
    initial begin
        #100000;
        for (i=1;i<=20000;i=i+1) begin prev=src; src=$random; if (src==0) src=1; #(34920*8+(i*37)%34920); if (out!==src) lost=lost+1; end
        $display("%0d samples: %0d whole, %0d wrong, %0d lost; two plain registers: %0d torn", i-1, got, bad, lost, old);
        if (bad==0 && lost==0 && got==i-1 && old>0) $display("ok"); else $display("FAIL"); $finish;
    end
endmodule
