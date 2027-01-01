# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""How much more of a line can the picture read if each of its reads brings 2, 4 or 8 words instead of one? An experiment, in the scratch copy of wide_rows.py only.
The SDRAM is set to bursts of two words (mode register: burst length 2, writes single). Every read command then brings its word and the next, a clock apart; the CPU's reads go on as they are
and leave the second unused. For 4 and 8 words the picture's read gives 2 or 4 commands in the same open row, two clocks apart, so the column is always out a whole clock before its command,
as now. The reader asks for groups that start on a multiple of their own size. The memory model is a stricter one: it counts a bank opened too early or while open, a read from a closed
row, and data driven from both sides; and every word the picture gets is compared with the memory.
usage: OUT=scratch LONG=4 python3 long_reads.py [words ...]   (words a line, 0 = as many as it gets). EARLY: in turbo the picture's turn closes so many clocks sooner (3 with
4 or 8 words; with 0 a turbo cycle now and then lasts 42 clocks instead of 40, with 2 none).
RANDOM=1: every group from another address (sprites, tiles)."""
import os, re, shutil, sys
N = int(os.environ.get('LONG', '2')); EARLY = int(os.environ.get('EARLY', '3' if N > 2 else '0')); RANDOM = int(os.environ.get('RANDOM', '0')); assert N in (1, 2, 4, 8)
SRC = os.environ.get('COCOTANG', '/home/claude/src/CoCoTANG/fpga/src'); S2 = os.environ.get('OUT', '/tmp/beam') + '/src_long%d' % N
shutil.rmtree(S2, ignore_errors=True); shutil.copytree(SRC, S2); os.environ['COCOTANG'] = S2
import wide_rows as W
c = W.copy(); put = W.put
# the core has rtl/gime_sdram.v since 2027-01-01, with reads of four words; this script puts the older controller back and makes its own changes to that, for every size alike
put(c + '/sim/files.sh', [('rtl/gime_sdram.v', '$U/memory/sdram.v')]); put(c + '/rtl/gime_tang_top.v', [('    gime_sdram #(', '    sdram #('), (".long_rd(1'b0),.long_data(),", '')])
# the reader: groups of N words
b = c + '/rtl/gime_beam_video.v'
put(b, [("reg [16:0] xa=0;", "reg [31:0] lf=32'h1; reg [16:0] xa=0;"), ("xn<=xn+1'b1;", "xn<=xn+10'd%d;" % N),
        ("xa<=xa+1'b1;", "lf<=lf*32'd1664525+32'd1013904223; xa<=%s;" % ("{lf[20:4]}&~17'd%d" % (N - 1) if RANDOM else "xa+17'd%d" % N))])
put(c + '/rtl/coco3_memory.v', [("video_slot_count >= (turbo ? 5'd23 : 5'd2)", "video_slot_count >= (turbo ? 5'd%d : 5'd2)" % (23 + EARLY))])
# the arbiter: tells the controller which reads are long
a = c + '/rtl/cpu_sdram_arbiter.v'; put(a, [("    output reg rd,\n", "    output reg long_rd,\n    output reg rd,\n"), ("            rd <= !selected_write;\n", "            rd <= !selected_write; long_rd <= selected_owner == OWNER_VIDEO;\n")])
put(c + '/rtl/coco3_memory.v', [("    output sd_rd,", "    output sd_long, output sd_rd,"), (".rd(sd_rd),", ".long_rd(sd_long),.rd(sd_rd),")])
put(c + '/rtl/gime_tang_top.v', [(".sdram_enabled(sdram_enabled),.sd_rd(sd_rd)", ".sdram_enabled(sdram_enabled),.sd_long(sd_long),.sd_rd(sd_rd)"), ("    sdram #(.FREQ", "    wire sd_long;\n    sdram #(.FREQ"), (".clk(clk108),.clk_sdram(clk108p)", ".long_rd(sd_long),.clk(clk108),.clk_sdram(clk108p)")])
# the controller
if N > 1:
    s = S2 + '/memory/sdram.v'
    put(s, [("    input             rd,           // command: read\n", "    input long_rd,\n    input             rd,\n"), ("localparam [2:0] BURST_LEN = 3'b0;", "localparam [2:0] BURST_LEN = 3'b1;"), ("{4'b0, CAS[2:0], BURST_MODE, BURST_LEN}", "{1'b0,1'b1,2'b0, CAS[2:0], BURST_MODE, BURST_LEN}"),
            ("reg cfg_now; ", "reg [%d:0] long_data; reg is_long;\nreg cfg_now; " % (32 * N - 1)),
            ("                state <= rd ? READ : WRITE;\n", "                state <= rd ? READ : WRITE; is_long <= rd && long_rd;\n"),
            ("        casex ({state, cycle})\n", "        if (state==READ && is_long && cycle>=T_RCD+CAS+1 && cycle<=T_RCD+CAS+%d) long_data[32*(cycle-T_RCD-CAS-1)+:32]<=dq_in;\n" % N
               + ("        if (state==READ && is_long && cycle>T_RCD-1 && cycle<T_RCD+%d) begin\n            if ((cycle-T_RCD)&1) begin FF_SDRAM_A[9:0] <= {1'b0, addr[COL_WIDTH-1+1:1]}+(cycle-T_RCD+1); FF_SDRAM_A[10] <= cycle==T_RCD+%d; end\n"
                  "            else if (cycle!=T_RCD) {FF_SDRAM_nRAS, FF_SDRAM_nCAS, FF_SDRAM_nWE} <= CMD_Read;\n        end\n" % (N, N - 3) if N > 2 else '') + "        casex ({state, cycle})\n"),
            ("            {READ, T_RCD-5'd1}: begin\n                FF_SDRAM_A[10] <= 1'b1; ", "            {READ, T_RCD-5'd1}: begin\n                FF_SDRAM_A[10] <= %s; " % ("!is_long" if N > 2 else "1'b1")),
            ("            {READ, T_RCD+CAS+5'd1}: begin\n                read_data <= dq_in;\n                ff_data_ready <= 1'b1;", "            {READ, T_RCD+CAS+5'd1}: begin\n                read_data <= dq_in;\n                ff_data_ready <= !is_long;"),
            ("            {READ, T_RCD+CAS+5'd2}: begin\n", "            {READ, T_RCD+CAS+5'd%d}: if (is_long) ff_data_ready <= 1'b1;\n            {READ, T_RCD+CAS+5'd%d}: begin ff_data_ready <= 1'b0; ff_busy <= 0; state <= IDLE; end\n            {READ, T_RCD+CAS+5'd2}: if (!is_long) begin\n" % (N, N + 1) if N > 2 else
               "            {READ, T_RCD+CAS+5'd3}: begin ff_data_ready <= 1'b0; ff_busy <= 0; state <= IDLE; end\n            {READ, T_RCD+CAS+5'd2}: if (is_long) ff_data_ready <= 1'b1; else begin\n")])
else: put(S2 + '/memory/sdram.v', [("    input             rd,           // command: read\n", "    input long_rd,\n    input             rd,\n")])
# the stricter memory
p = c + '/sim/prims_nopll.sv'; s = open(p).read(); i = s.index('module sdram_model('); j = s.index('endmodule', i) + len('endmodule')
open(p, 'w').write(s[:i] + r'''module sdram_model(input clk,ras_n,cas_n,we_n,input [10:0] a,input [1:0] ba,input [3:0] dqm,inout [31:0] dq);
 reg [31:0] mem[0:2097151]; reg [10:0] row[0:3]; reg [31:0] p1,p2,p3,p4; reg v1=0,v2=0,v3=0,v4=0; reg [2:0] bl=0; reg more=0; reg [20:0] na=0;
 integer early=0,closed=0,clash=0,now=0,busyto=0,ready[0:3]; reg [3:0] open=0; integer k; initial for(k=0;k<2097152;k=k+1) mem[k]=k*32'h9e3779b1; initial for(k=0;k<4;k=k+1) ready[k]=0;
 wire [20:0] ad={ba,row[ba],a[7:0]};
 assign dq=v4?p4:32'bz;
 always @(posedge clk) begin now<=now+1;
  v1<=0; v2<=v1; v3<=v2; v4<=v3; p2<=p1; p3<=p2; p4<=p3; more<=0; if(more) begin p1<=mem[na]; v1<=1; end
  case({ras_n,cas_n,we_n}) 3'b000: bl<=a[2:0];
   3'b011: begin row[ba]<=a; if(open[ba]||now<ready[ba]) early<=early+1; open[ba]<=1; ready[ba]<=now+8; end                                   // tRC 8 clocks
   3'b101: begin p1<=mem[ad]; v1<=1; if(!open[ba]) closed<=closed+1; if(bl==1) begin more<=1; na<={ad[20:1],!ad[0]}; end
      if(a[10]) begin open[ba]<=0; if(now+(bl==1?2:1)+3>ready[ba]) ready[ba]<=now+(bl==1?2:1)+3; end end                                       // precharge after the burst, tRP 3 clocks
   3'b100: begin if(v1||v2||v3||v4||more) clash<=clash+1; if(!open[ba]) closed<=closed+1; for(k=0;k<4;k=k+1) if(!dqm[k]) mem[ad][8*k +: 8]<=dq[8*k +: 8]; if(a[10]) begin open[ba]<=0; if(now+5>ready[ba]) ready[ba]<=now+5; end end
   3'b001: if(open!=0||now<ready[0]||now<ready[1]||now<ready[2]||now<ready[3]) early<=early+1;
  endcase end
endmodule''' + s[j:])
chk = r"""
 integer words=0,wrong=0; integer wj; reg va=0; always @(posedge clk) begin va<=dut.memory.video_ack; if(dut.memory.arbiter.owner==1&&dut.memory.arbiter.state==1&&dut.sdram_controller.data_ready) begin words<=words+NN;
   for(wj=0;wj<NN;wj=wj+1) if(LD[32*wj+:32]!==ram.mem[dut.sdram_controller.addr[21:1]+wj]) wrong<=wrong+1; end
  if(cpu.st==5&&cpu.n==4&&Ed&!E) $fwrite(32'h80000001,"M %0d %0d %0d %0d %0d\n",words,wrong,ram.early,ram.closed,ram.clash); end
 // turbo statistics""".replace('NN', str(N)).replace('LD', 'dut.sdram_controller.long_data' if N > 1 else 'dut.sdram_controller.read_data')
put(c + '/sim/pic.sv', [(' // turbo statistics', chk.lstrip('\n'))])
run = W.subprocess.run
def spy(a, *x, **k):                                                # measure() drops the lines it does not know: show the memory's here
    r = run(a, *x, **k)
    if a[0].endswith('/bench'): M = [l for l in r.stdout.split('\n') if l[:2] == 'M ']; print('   picture words read %s, wrong %s; bank opened too early %s, closed row %s, both driving %s' % tuple(M[0].split()[1:]) if M else '   NO MEMORY REPORT', flush=True)
    return r
W.subprocess.run = spy
print('%d words a read%s, EARLY %d\nasked   MHz  words/line  last word (clock of 7296)  refreshes/line, longest gap  CPU data ready (clocks before E falls)  longest cycle  bytes wrong' % (N, ', scattered' if RANDOM else '', EARLY), flush=True)
for w in [int(x) for x in sys.argv[1:]] or [0]: W.measure(c, w)
