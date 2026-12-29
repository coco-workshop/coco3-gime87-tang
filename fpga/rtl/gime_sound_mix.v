// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop)
// All the sound that goes to HDMI: the CoCo's own 6-bit DAC and the virtual sound cartridges, stereo, one sample per 48 kHz tick.
//
// Each source is averaged over most of a sample period (256 looks, 8 clocks apart, of the 298 there is time for): the sound chips switch far faster
// than 48 kHz, and single looks would fold that back as noise. Then its steady level is taken out (corner about 7.5 Hz), so a DAC
// parked at one end leaves the others their full range, and all are added. The sum is limited once, at the very end.
// One adder does all of it, a source at a time, so nothing here is near a critical path.
//
// Levels set by ear (Daniel Spears, bare Tang, 2026-12-28): each cartridge matched the CoCo's DAC when that was 6 dB softer. Largest steady swings at the
// output (of 32767): CoCo DAC 10080; Orchestra-90 20480 a side, PSG 21420, Game Master 20400, Symphony 12 21420 a side. The DAC and any one cartridge
// fit together; more at their loudest are limited. A sudden step can reach twice its source's swing for a moment, before the steady level settles.
module gime_sound_mix (
    input clk, reset_n, tick48,
    input signed [15:0] dac,                    // the CoCo's DAC, full scale
    input signed [15:0] orch_l, orch_r,         // Orchestra-90 alone, at half gain as coco_orchestra90 gives it
    input [9:0] psg,                            // CoCo PSG: 0 to 765, three voices
    input signed [10:0] gmc,                    // Game Master: +-1020, three voices and noise
    input [10:0] sym_l, sym_r,                  // Symphony 12: 0 to 1530, two chips a side
    input signed [15:0] ssc,                    // Speech/Sound Cartridge, in builds that still have it
    output reg signed [15:0] left=0, right=0
);
    // Each source to the output's scale, 18 bits, in registers of its own (timing: these inputs change slowly, a clock more is nothing)
    reg signed [15:0] d0=0,o0=0,o1=0; reg [9:0] p0=0; reg signed [10:0] g0=0; reg [10:0] y0=0,y1=0;
    reg signed [17:0] d=0,ol=0,o2=0,g=0; reg [16:0] pk=0,yl=0,yr=0;
    always @(posedge clk) begin
        d0<=dac; o0<=orch_l; o1<=orch_r; p0<=psg; g0<=gmc; y0<=sym_l; y1<=sym_r;
        d <=$signed({{4{d0[15]}},d0[15:2]})+$signed({{6{d0[15]}},d0[15:4]});       // x 5/16
        ol<=$signed({{2{o0[15]}},o0})+$signed({{4{o0[15]}},o0[15:2]});             // x 5/4
        o2<=$signed({{2{o1[15]}},o1})+$signed({{4{o1[15]}},o1[15:2]});
        g <=$signed({{3{g0[10]}},g0,4'd0})+$signed({{5{g0[10]}},g0,2'd0});         // x 20
        pk<={1'b0,p0,6'd0}-{4'd0,p0,3'd0};                                         // x 56
        yl<={1'b0,y0,5'd0}-{4'd0,y0,2'd0}; yr<={1'b0,y1,5'd0}-{4'd0,y1,2'd0};      // x 28
    end
    reg [2:0] s=0; reg signed [17:0] x=0; reg [2:0] s1=0;
    always @(posedge clk) begin
        s1<=s;
        case (s)
            3'd0: x <= d;
            3'd1: x <= ol;
            3'd2: x <= o2;
            3'd3: x <= {1'b0,pk};
            3'd4: x <= g;
            3'd5: x <= {1'b0,yl};
            3'd6: x <= {1'b0,yr};
            default: x <= {{2{ssc[15]}},ssc};
        endcase
    end
    // ---- phase 1: 256 rounds of the eight sources
    reg signed [25:0] sum[0:7]; reg signed [26:0] dc[0:7]; integer i; initial for (i=0;i<8;i=i+1) begin sum[i]=0; dc[i]=0; end
    reg [7:0] round=0; reg run=0, run1=0, run2=0, first1=0, first2=0, end1=0, end2=0, end3=0; reg [2:0] s2=0;
    reg signed [25:0] sr=0; reg signed [17:0] x2=0;
    // ---- phase 2: one source every four clocks
    reg calc=0; reg [4:0] c=0; reg signed [26:0] dr=0; reg signed [27:0] err=0; reg signed [30:0] al=0, ar=0; reg fin=0;
    wire [2:0] n=c[4:2];
    function signed [15:0] limit; input signed [30:0] v; limit = v[30:23]!={8{v[30]}} ? (v[30]?16'h8000:16'h7fff) : v[23:8]; endfunction
    always @(posedge clk or negedge reset_n)
        if (!reset_n) begin
            s<=0; round<=0; run<=0; run1<=0; run2<=0; end1<=0; end2<=0; end3<=0; calc<=0; c<=0; fin<=0; left<=0; right<=0;
        end else begin
            // s is the source being scaled, s1 that of x, s2 that of x2 and sr
            if (tick48) begin run<=1; s<=0; round<=0; end
            else if (run) begin s<=s+3'd1; if (s==7) begin round<=round+8'd1; if (round==8'd255) run<=0; end end
            run1<=run; first1<=round==0; end1<=run && s==7 && round==8'd255;
            run2<=run1; first2<=first1; end2<=end1; end3<=end2; s2<=s1; x2<=x; sr<=sum[s1];
            if (run2) sum[s2] <= first2 ? {{8{x2[17]}},x2} : sr+{{8{x2[17]}},x2};
            if (end3) begin calc<=1; c<=0; al<=0; ar<=0; end
            else if (calc) begin
                c<=c+5'd1; if (c==5'd31) begin calc<=0; fin<=1; end
                case (c[1:0])
                    2'd0: begin sr<=sum[n]; dr<=dc[n]; end
                    2'd1: err<=$signed({{2{sr[25]}},sr})-$signed({dr[26],dr});
                    2'd2: dc[n]<=dr+(err>>>10);
                    default: begin
                        if (n!=2 && n!=6) al<=al+{{3{err[27]}},err};
                        if (n!=1 && n!=5) ar<=ar+{{3{err[27]}},err};
                    end
                endcase
            end
            if (fin) begin fin<=0; left<=limit(al); right<=limit(ar); end
        end
endmodule

// A stereo sample from the core clock to the HDMI pixel clock. It changes once every 48 kHz tick, all bits in one core clock, but the bits do not arrive at the
// pixel clock's registers at quite the same moment: read just then, a sample could be part old, part new. So it is taken over only once two
// readings in a row agree. Four pixel clocks late, left and right alike.
module gime_sound_cross (input clk, input [31:0] in, output reg [31:0] out);
    reg [31:0] a=0, b=0, c=0; initial out=0;
    always @(posedge clk) begin a<=in; b<=a; c<=b; if (b==c) out<=c; end
endmodule
