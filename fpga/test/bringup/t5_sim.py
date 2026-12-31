#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Runs the whole of bring-up test T5 in Verilator, buttons included, and compares each program's picture, dot for dot, with
gime-die's GIME87 as sim/beam/programs.py does (its OUT= folder must hold the runs: `python3 programs.py`, and `... GSCR1 GSCR2` and so on if left out there).
Usage: t5_sim.py <folder> [GPARITY screens, 16: a minute and a half each] [first program, 1]; GVPOS changes its mode every few frames, so more of its
frames are kept and the nearest is compared; every program's last frame is saved there as t5_<n>.ppm, GPARITY's screens as t5_1_<screen>.ppm."""
import os, subprocess, sys
B = os.path.dirname(os.path.abspath(__file__)); G = os.path.dirname(os.path.dirname(B)); sys.path[:0] = [B, G + '/sim/beam']
import numpy as np, t5_prep
O = os.path.abspath(sys.argv[1]); f = t5_prep.prep(O); N = len(t5_prep.PROGRAMS)
open(O + '/tb.sv', 'w').write('''
module CLK108(output clkout,output lock,output clkoutp,input reset,clkin); assign clkout=clkin; assign clkoutp=~clkin; assign lock=!reset; endmodule
module CLK270(output clkout,output lock,output clkoutd,input reset,clkin); reg [1:0] d=0; always @(posedge clkin) d<=d+1; assign clkoutd=d[1]; assign clkout=0; assign lock=!reset; endmodule
module tb(input clk, s1, s2, output [5:0] led, output ben, output [9:0] bx, output [8:0] by, output [5:0] brgb, output bin, output [15:0] late, output pclk, output [9:0] px, py, output [23:0] prgb, output reg [31:0] cyc, bad, setup, shortest);
 wire sck,ras,cas,we; wire [10:0] sa; wire [1:0] sba; wire [3:0] m; wire [31:0] dq;
 t5_top #(.DEB_BITS(6),.RST_BITS(12),.HOLD(2000)) dut(.clkin(clk),.s1(s1),.s2(s2),.led_n(led),.O_sdram_clk(sck),.O_sdram_ras_n(ras),.O_sdram_cas_n(cas),.O_sdram_wen_n(we),.IO_sdram_dq(dq),.O_sdram_addr(sa),.O_sdram_ba(sba),.O_sdram_dqm(m));
 sdram_model ram(sck,ras,cas,we,sa,sba,m,dq); integer i; initial for(i=0;i<2097152;i=i+1) ram.mem[i]=i*32'h9e3779b1;   // rubbish, as after power-up
 assign ben=dut.core.machine.beam.out_en,bx=dut.core.machine.beam.out_x,by=dut.core.machine.beam.out_y,brgb={dut.core.machine.beam.out_rgb[11],dut.core.machine.beam.out_rgb[7],dut.core.machine.beam.out_rgb[3],dut.core.machine.beam.out_rgb[10],dut.core.machine.beam.out_rgb[6],dut.core.machine.beam.out_rgb[2]},bin=dut.core.machine.beam.out_inside,late=dut.core.machine.beam.late;
 assign pclk=dut.core.hdmi_output.pixel_clk,px=dut.core.hdmi_output.x,py=dut.core.hdmi_output.y,prgb=dut.core.hdmi_output.rgb;
 reg [7:0] dd=0; reg [31:0] st=0, len=0; initial begin setup=9999; shortest=9999; end   // t5.sdc relies on these: clocks the read data is steady before the CPU takes it, and the shortest cycle
 always @(posedge clk) begin dd<=dut.Dr; st<=dut.Dr!=dd?1:st+1; len<=dut.ce_e?1:len+1; if(dut.ce_e&&dut.nres&&cyc>100) begin if(dut.RW&&(dut.Dr!=dd?0:st)<setup) setup<=dut.Dr!=dd?0:st; if(len<shortest) shortest<=len; end end
 initial begin cyc=0; bad=0; end   // the address and R/W the core saw, and that something answers every read, in every CPU cycle
 always @(posedge clk) if(dut.fall&&dut.nres) begin cyc<=cyc+1; if(dut.core.address!=dut.A||dut.core.rw_n!=dut.RW) bad<=bad+1; if(dut.RW&&dut.A<16'hff00&&dut.doe_n&&dut.sd!=0) bad<=bad+32'h10000; end
endmodule
''')
open(O + '/tb.cpp', 'w').write(r'''
#include "Vtb.h"
#include "verilated.h"
#include <cstdio>
#include <cstring>
#include <cstdlib>
static unsigned char fr[320][1024], hd[628][912][3];
int main(int c,char**v){ auto*t=new Vtb; int pk=0,L=-1,lines=0,got=0; bool on=false; const char*O=v[1]; int N=atoi(v[2]),F=atoi(v[3]),S=atoi(v[4]),first=atoi(v[5]);
 int prog=1; char p[400]; int late0=0;
 auto ppm=[&](const char*n){FILE*o=fopen(n,"wb");int H=lines>300?576:480; fprintf(o,"P6 720 %d 255\n",H);for(int y=0;y<H;y++)fwrite(hd[y],1,2160,o);fclose(o);};
 auto tick=[&]{t->clk=1;t->eval();t->clk=0;t->eval(); if(!t->pclk&&pk&&t->px<912&&t->py<628){unsigned char*q=hd[t->py][t->px];q[0]=t->prgb>>16;q[1]=t->prgb>>8;q[2]=t->prgb;} pk=t->pclk;
  if(!t->ben)return; if(t->bx==0){int n=t->by; if(n==1){ if(on){ got++; if(got>F-(prog==10?24:4)&&got<=F){ sprintf(p,"%s/o_p%d/g%03d.bin",O,prog,got); FILE*o=fopen(p,"wb"); fwrite(fr[1],1024,lines,o); fwrite(fr[0],1024,1,o); fclose(o); p[strlen(p)-8]='h'; o=fopen(p,"wb"); for(int y=0;y<576;y++)fwrite(hd[y],1,2160,o); fclose(o);} } on=true; memset(fr,0,sizeof fr);} L=n; if(n)lines=n;}
  if(L>=0&&t->bx<1024)fr[L][t->bx]=t->brgb|t->bin<<6;};
 auto frames=[&](int n){int e=got+n; while(got<e)tick();};
 auto press=[&](int b){ (b==1?t->s1:t->s2)=1; for(int i=0;i<3000;i++)tick(); if(b==1)frames(3); (b==1?t->s1:t->s2)=0; for(int i=0;i<200;i++)tick(); };
 for(;prog<=N;prog++){ if(prog>1){ press(2); for(int i=0;i<20000;i++)tick(); } got=0; on=false; late0=t->late;
  if(prog<first)continue;
  if(prog==1){ for(int s=1;s<=S;s++){ frames(s==1?110:100); sprintf(p,"%s/t5_1_%02d.ppm",O,s); ppm(p); press(1);} }
  else { int F0=F; if(prog==10)F=44; if(prog==11)F=60; frames(F+1); sprintf(p,"%s/t5_%d.ppm",O,prog); ppm(p); F=F0;
    if(prog==11){ press(1); frames(6); sprintf(p,"%s/t5_11_wrong.ppm",O); ppm(p); press(1); frames(6); sprintf(p,"%s/t5_11_again.ppm",O); ppm(p); } }
  printf("%d leds=%02x late=%d cycles=%u bad=%x read data steady %u clocks, shortest cycle %u\n",prog,63&~t->led,(t->late-late0)&65535,t->cyc,t->bad,t->setup,t->shortest); fflush(stdout); }
 _exit(0);}
''')
src = [x for x in f if not any(k in x for k in ('startup_test', 'gime_tang_ide', 'glenside', 'sd_spi'))]
p = subprocess.run(['verilator', '--cc', '--exe', '--build', '-O3', '-CFLAGS', '-O3 -march=native', '--no-timing', '--top-module', 'tb', '-Wno-fatal', '-Wno-lint', '-Wno-style', '--x-initial', '0',
    '--Mdir', O + '/obj', '-o', 'bench', O + '/tb.sv', G + '/sim/pic_prims.v', G + '/sim/prims_nopll.sv', G + '/sim/fast_startup.v', G + '/sim/ide_stub.v'] + src + ['-I' + G + '/rtl', O + '/tb.cpp'], cwd=O, capture_output=True, text=True)
if p.returncode: sys.exit(p.stdout[-2000:] + p.stderr[-3000:])
for i in range(N): os.makedirs('%s/o_p%d' % (O, i + 1), exist_ok=True)
import programs
print(subprocess.run([O + '/obj/bench', O, str(N), '34', sys.argv[2] if len(sys.argv) > 2 else '16', sys.argv[3] if len(sys.argv) > 3 else '1'], cwd=O, capture_output=True, text=True).stdout, end='')
for i, n in enumerate(t5_prep.PROGRAMS):
    d = '%s/o_%s' % (programs.OUT, n)
    if i == 0 or not os.path.isdir(d): continue
    x = max(q for q in os.listdir(d) if q[0] == 'f'); e = '%s/o_p%d/%s' % (O, i + 1, x); subprocess.run(['cp', d + '/' + x, e], check=True)
    old, programs.OUT = programs.OUT, O; r = programs.pair('p%d' % (i + 1))[2], programs.hdmi('p%d' % (i + 1)); programs.OUT = old
    print('%d %-10s dots different from the GIME87 model %d, on HDMI %d' % (i + 1, n, r[0], r[1]))
