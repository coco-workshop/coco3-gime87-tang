#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Runs T5 with SET=mod (modplay.asm) in Verilator: the whole machine, song included. Usage: SONG=<file.mod> [FLASH=1] mod_sim.py <folder> [frames] [frame at which S1 is pressed]
Writes sound.raw (48,000 a second, left and right, 16 bits, as HDMI gets it) and a picture every 50 frames."""
import os, subprocess, sys
B = os.path.dirname(os.path.abspath(__file__)); G = os.path.dirname(os.path.dirname(B)); os.environ['SET'] = 'mod'; sys.path[:0] = [B]
import t5_prep
O = os.path.abspath(sys.argv[1]); f = t5_prep.prep(O); s = open(B + '/t5_sim.py').read(); i = s.index("open(O + '/tb.sv'"); j = s.index("open(O + '/tb.cpp'"); exec(s[i:j])
t = open(O + '/tb.sv').read(); FL = os.environ.get('FLASH') == '1'
t = t.replace('output reg [31:0] cyc,', 'output [15:0] sl, sr, output stick, pstart, pupd, output [7:0] pwhich, plate, output reg [31:0] cyc,').replace(' assign pclk=', ' assign sl=dut.core.sound_mix.left, sr=dut.core.sound_mix.right, stick=dut.core.tick48, pstart=dut.core.sample_player.samples.start, pupd=dut.core.sample_player.samples.update, pwhich=dut.core.sample_player.samples.which, plate=dut.core.sample_player.samples.late;\n assign pclk=', 1)
if FL:                                       # a flash chip that knows one command, $03
    t = t.replace('dut(.clkin(clk),', 'dut(.mspi_sclk(fc),.mspi_cs(fs),.mspi_mosi(fo),.mspi_miso(fi),.clkin(clk),').replace(' t5_top #(', ''' wire fc,fs,fo; reg fi=1, fcd=0; reg [7:0] fm[0:1048575]; initial $readmemh("song.hex",fm); reg [31:0] fsh=0; integer fn=0; reg [23:0] fa=0;
 always @(posedge clk) begin fcd<=fc; if(fs) fn<=0; else if(fc&&!fcd) begin fsh<={fsh[30:0],fo}; fn<=fn+1; if(fn==31) begin fa<={fsh[22:0],fo}; if(fsh[30:23]!=8'h03) $display("flash: command %h",fsh[30:23]); end end
  else if(!fc&&fcd&&fn>=32) fi<=fm[fa-24'h200000+((fn-32)>>3)][7-((fn-32)&7)]; end
 t5_top #(''', 1)
open(O + '/tb.sv', 'w').write(t)
open(O + '/tb.cpp', 'w').write(r'''
#include "Vtb.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
static unsigned char hd[628][912][3];
int main(int c,char**v){ auto*t=new Vtb; int pk=0,got=0,sp=0,N=atoi(v[2]),key=atoi(v[3]),last=-1; char p[400]; sprintf(p,"%s/sound.raw",v[1]); FILE*o=fopen(p,"wb"); long n=0,first=-1;
 while(got<N){ t->clk=1;t->eval();t->clk=0;t->eval(); if(!t->pclk&&pk&&t->px<912&&t->py<628){unsigned char*q=hd[t->py][t->px];q[0]=t->prgb>>16;q[1]=t->prgb>>8;q[2]=t->prgb;if(t->px==0&&t->py==500)got++;} pk=t->pclk; t->s1=key&&got>=key&&got<key+3;
  if(t->stick&&!sp){ short x[2]={(short)t->sl,(short)t->sr}; fwrite(x,2,2,o); n++; } sp=t->stick; if(t->pstart&&first<0){first=n;printf("first note at frame %d, sample %ld\n",got,n);}
  if(got!=last){ last=got; if(got%50==0||got==20){ sprintf(p,"%s/f%04d.ppm",v[1],got); FILE*g=fopen(p,"wb"); fprintf(g,"P6 720 480 255\n"); for(int y=0;y<480;y++)fwrite(hd[y],1,2160,g); fclose(g); printf("frame %d, %ld samples, late pictures %d, late sounds %d, bus errors %x\n",got,n,t->late,t->plate,t->bad); fflush(stdout); fflush(o);} } }
 fclose(o); fflush(stdout); _exit(0);}
''')
src = [x for x in f if not any(k in x for k in ('startup_test', 'gime_tang_ide', 'glenside', 'sd_spi'))]
s = s[s.index("p = subprocess.run(['verilator'"):]; exec(s[:s.index("for i in range(N)")])
sys.exit(subprocess.run([O + '/obj/bench', O, (sys.argv[2:] + ['300'])[0], (sys.argv[3:] + ['0'])[0]], cwd=O).returncode)
