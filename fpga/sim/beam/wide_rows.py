"""How many bytes a line can the picture read beside the CPU? For the 256-640 byte rows of docs/ENHANCED-MODES.md, before any of it is built.
The real core, memory logic and SDRAM controller, in a scratch copy: there the picture's own reads are replaced by a reader that asks for a
set number of 4-byte words from the start of every line and waits while a refresh is due. wide_rows_cpu.v stands in for the CPU.
usage: OUT=scratch python3 wide_rows.py [words ...]    (0 = as many as it gets; default 40 80 128 160 0). About 2 minutes each."""
import os, re, shutil, subprocess, sys
OUT = os.environ.get('OUT', '/tmp/beam') + '/wide'; os.environ['OUT'] = OUT; HERE = os.path.dirname(os.path.abspath(__file__)); FPGA = os.path.dirname(os.path.dirname(HERE))
def put(p, L):
    s = open(p).read()
    for a, b in L: assert s.count(a) >= 1, (p, a); s = s.replace(a, b, 1)
    open(p, 'w').write(s)
def copy():
    c = OUT + '/fpga'; shutil.rmtree(OUT, ignore_errors=True); os.makedirs(OUT)
    shutil.copytree(FPGA, c, ignore=shutil.ignore_patterns('test', '__pycache__')); p = c + '/rtl/gime_beam_video.v'; s = open(p).read()
    i = s.index("    always @(posedge clk or negedge reset_n)\n        if (!reset_n) begin have_v<=0; wr_s<=0"); j = s.index("    // ---- everything the dot side needs")
    s = s[:i] + """    reg [16:0] xa=0; reg [9:0] xn=0, xwords=0; reg [12:0] xt=0, xlast=0, xdone=0; reg xline=0; assign mem_addr={4'd7,xa,2'b00};
    always @(posedge clk or negedge reset_n) if (!reset_n) begin mem_req<=0; xn<=0; xt<=0; end else begin
        xline<=0; xt<=xt+1'b1;
        if (mem_req && mem_ack) begin mem_req<=0; xn<=xn+1'b1; xlast<=xt; xa<=xa+1'b1; end
        else if (!mem_req && !mem_ack && (`WORDS==0 || xn<`WORDS) && !rdue) mem_req<=1;
        if (t && h==0 && k==0) begin xline<=1; xwords<=xn; xdone<=xlast; xn<=0; xt<=0; end
    end
""" + s[j:]
    open(p, 'w').write(s); put(p, [("    assign mem_addr={bank,qa[rq_s],2'b00};\n", ''), ('    input enh, ', '    input rdue, input enh, ')])
    put(c + '/rtl/coco3.v', [('.enh(enhanced),', '.enh(enhanced),.rdue(rdue),'), ('input enhanced,', 'input enhanced, input rdue,')])
    put(c + '/rtl/gime_tang_top.v', [('.enhanced(enhanced),', '.enhanced(enhanced),.rdue(memory.arbiter.refresh_due),')])
    put(c + '/sim/pic.sv', [(' // turbo statistics', r"""
 reg [7:0] Dq=0; integer ds=0,su=9999,wl=0,wmin=9999,wmax=0,rsum=0,rnow=0,dmax=0,c0=0,cmax=0,rgap=0,gmax=0; reg runq=0; reg [1:0] skip=0;
 always @(posedge clk) begin runq<=cpu.run; c0<=c0+1; rgap<=rgap+1; Dq<=D; ds<=(D!=Dq)?0:ds+1;
  if(dut.memory.arbiter.refresh) begin rnow<=rnow+1; rgap<=0; if(cpu.run&&rgap>gmax) gmax<=rgap; end
  if(Ed&!E) begin c0<=1; if(cpu.run&&cpu.n>4) begin if(c0>cmax) cmax<=c0; if(cpu.chk&&ds<su) su<=ds; end end
  if(dut.machine.beam.xline) begin rnow<=0; if(cpu.run) begin if(skip!=3) skip<=skip+1; else begin wl<=wl+1; rsum<=rsum+rnow;
    if(dut.machine.beam.xwords<wmin) wmin<=dut.machine.beam.xwords; if(dut.machine.beam.xwords>wmax) wmax<=dut.machine.beam.xwords; if(dut.machine.beam.xdone>dmax) dmax<=dut.machine.beam.xdone; end end end
  if(runq&!cpu.run) begin $fwrite(32'h80000001,"R %0d %0d %0d %0d %0d %0d %0d %0d %0d\n",cpu.sp,cpu.pat,wmin,wmax,rsum*10/wl,gmax,dmax,cmax,su);
    wl<=0;wmin<=9999;wmax<=0;rsum<=0;dmax<=0;cmax<=0;gmax<=0;skip<=0;su<=9999; end
  if(cpu.st==2&&cpu.n==1&&Ed&!E) $fwrite(32'h80000001,"B %0d\n",cpu.bad); end
 // turbo statistics""")])
    open(OUT + '/main.cpp', 'w').write('#include "Vpic.h"\n#include "verilated.h"\nint main(int c,char**v){Verilated::commandArgs(c,v);Vpic*t=new Vpic;for(long i=0;i<125000000L;i++){t->clk=1;t->eval();t->clk=0;t->eval();}}\n')
    return c
def measure(c, words):
    sys.path.insert(0, c + '/sim/beam'); os.environ['MC6809I'] = c + '/sim/beam/wide_rows_cpu.v'; import build
    run = subprocess.run; build.subprocess = type('S', (), {'run': staticmethod(lambda a, *x, **k: run(a[:1] + ['-DWORDS=%d' % words] + a[1:] if a[0] == 'verilator' else a, *x, **k))})
    build.rom('stub'); t = 'w%d' % words; build.ours(t, 'stub', '../../../main.cpp')
    L = [l.split() for l in run([OUT + '/%s/bench' % t], cwd=build.rundir(), capture_output=True, text=True).stdout.split('\n')]; shutil.rmtree(OUT + '/' + t)
    R = [[int(x) for x in l[1:]] for l in L if l and l[0] == 'R']; bad = sum(int(l[1]) for l in L if l and l[0] == 'B') + sum(1 for l in L if l and l[0] == 'DATA')
    assert len(R) == 21, len(R)
    for sp, n in enumerate(('0.89', '1.79', '2.86')):
        r = [x for x in R if x[0] == sp and x[1] != 1]       # pattern 1, a write in every cycle for ever, gives refresh no turn with any reader; no program does it
        print('%5s %5s  %3d-%3d  %5d  %5.1f %6d  %4d %4d  %d' % (words or 'max', n, min(x[2] for x in r), max(x[3] for x in r), max(x[6] for x in r), min(x[4] for x in r) / 10, max(x[5] for x in r), min(x[8] for x in r), max(x[7] for x in r), bad), flush=True)
if __name__ == '__main__':
    c = copy(); print('asked   MHz  words/line  last word (clock of 7296)  refreshes/line, longest gap  CPU data ready (clocks before E falls)  longest cycle  bytes wrong')
    for w in [int(x) for x in sys.argv[1:]] or [40, 80, 128, 160, 0]: measure(c, w)
