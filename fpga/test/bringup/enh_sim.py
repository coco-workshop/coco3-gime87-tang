#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Runs T5 with SET=enhanced, SET=modes, SET=text, SET=border, SET=border2, SET=btext, SET=menu, SET=tv, SET=long, SET=double, SET=pointer, SET=samples or SET=text2 (t5_prep.py) in Verilator, buttons included, and saves what HDMI shows of every screen as PNG: the card, the picture, and
for screens that move a second frame. Usage: SET=enhanced enh_sim.py <folder>. Also prints late picture reads and bus errors."""
import os, re, subprocess, sys
B = os.path.dirname(os.path.abspath(__file__)); G = os.path.dirname(os.path.dirname(B)); os.environ.setdefault('SET', 'enhanced'); sys.path[:0] = [B]
import t5_prep
O = os.path.abspath(sys.argv[1]); f = t5_prep.prep(O); s = open(B + '/t5_sim.py').read(); i = s.index("open(O + '/tb.sv'"); j = s.index("open(O + '/tb.cpp'"); exec(s[i:j])
open(O + '/tb.cpp', 'w').write(r'''
#include "Vtb.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
static unsigned char hd[628][912][3];
int main(int c,char**v){ auto*t=new Vtb; int pk=0,got=0,prog=1,from=atoi(v[2]),to=atoi(v[3]); char p[400];
 auto tick=[&]{t->clk=1;t->eval();t->clk=0;t->eval(); if(!t->pclk&&pk&&t->px<912&&t->py<628){unsigned char*q=hd[t->py][t->px];q[0]=t->prgb>>16;q[1]=t->prgb>>8;q[2]=t->prgb;if(t->px==0&&t->py==500)got++;} pk=t->pclk;};
 auto frames=[&](int n){int e=got+n; while(got<e)tick();};
 auto press=[&](int b){ (b==1?t->s1:t->s2)=1; for(int i=0;i<3000;i++)tick(); if(b==1)frames(3); (b==1?t->s1:t->s2)=0; for(int i=0;i<200;i++)tick(); };
 auto shot=[&](const char*n){ sprintf(p,"%s/s%d_%s.ppm",v[1],prog,n); FILE*o=fopen(p,"wb"); fprintf(o,"P6 720 480 255\n"); for(int y=0;y<480;y++)fwrite(hd[y],1,2160,o); fclose(o); };
 for(;prog<=to;prog++){ if(prog>1){ press(2); for(int i=0;i<20000;i++)tick(); } if(prog<from)continue; int late0=t->late, bad0=t->bad;
  if(prog==8){ frames(140); shot("pic"); frames(1); shot("next"); frames(1); shot("third"); }
  else if(prog==10){ frames(170); shot("pic"); frames(40); shot("next"); press(1); frames(4); shot("results"); press(1); frames(8); shot("wrong"); press(1); frames(4); shot("again"); press(1); frames(6); shot("results2"); }
  else if(prog==13){ frames(20); shot("card"); press(1); frames(12); shot("sg8"); press(1); frames(12); shot("sg12"); press(1); frames(12); shot("sg24"); frames(1); shot("next"); press(1); frames(4); shot("back"); }
  else { frames(20); shot("card"); frames(150); press(1); frames(3); shot("pic"); frames(1); shot("next"); if(prog==9){ frames(130); shot("locked"); frames(130); shot("open"); } press(1); frames(3); shot("back"); }
  printf("%d leds=%02x late=%d bad=%x read data steady %u clocks, shortest cycle %u\n",prog,63&~t->led,(t->late-late0)&65535,t->bad-bad0,t->setup,t->shortest); fflush(stdout); }
 _exit(0);}
''')
if t5_prep.MODES:                                       # its fifth screen is the memory test; the big pictures take longer to draw
    s2 = open(O + '/tb.cpp').read()
    for a, b in (('prog==8', 'prog==88'), ('prog==13', 'prog==88'), ('prog==9', 'prog==88'), ('prog==10', 'prog==5'), ('frames(150)', 'frames(330)'), ('frames(170)', 'frames(330)')): assert a in s2; s2 = s2.replace(a, b)
    open(O + '/tb.cpp', 'w').write(s2)
if t5_prep.LONG or t5_prep.DOUBLE or t5_prep.POINTER or t5_prep.SAMPLES:                                        # its third screen is the memory test
    s2 = open(O + '/tb.cpp').read()
    for a, b in (('prog==8', 'prog==88'), ('prog==13', 'prog==88'), ('prog==9', 'prog==88'), ('prog==10', 'prog==88' if t5_prep.POINTER else 'prog==2' if t5_prep.SAMPLES else 'prog==3'), ('frames(150); press(1); frames(3);', 'frames(463);'), ('frames(170)', 'frames(460)')): assert a in s2; s2 = s2.replace(a, b)
    open(O + '/tb.cpp', 'w').write(s2)
if t5_prep.POINTER:                                     # the pointer is there from the end of the drawing on: the picture at six places, then the card
    s2 = open(O + '/tb.cpp').read(); a, b = s2.index('  else { frames(20); shot("card");'), s2.index('  printf(')
    s2 = s2[:a] + '''  else { frames(20); shot("card"); frames(420); for(int k=1;k<7;k++){ char n[9]; snprintf(n,9,"place%d",k); shot(n); frames(37); } press(1); frames(3); shot("back"); }
''' + s2[b:]
    open(O + '/tb.cpp', 'w').write(s2)
if t5_prep.SAMPLES:                                     # what the player gives, 48,000 a second, in sN.raw (16 bits)
    s2 = open(O + '/tb.cpp').read(); a = 'auto tick=[&]{t->clk=1;t->eval();'; assert a in s2
    s2 = s2.replace(a, 'static FILE*sf=0; static int sp=0; static int sq=0; ' + a + ' if(t->stick&&!sp){ if(sq!=prog){ if(sf)fclose(sf); sprintf(p,"%s/s%d.raw",v[1],sq=prog); sf=fopen(p,"wb"); } short x=t->snd; fwrite(&x,2,1,sf); } sp=t->stick;').replace(' _exit(0);', ' if(sf)fclose(sf); _exit(0);').replace('frames(463);', 'frames(463); frames(70);')
    open(O + '/tb.cpp', 'w').write(s2); p2 = O + '/tb.sv'; s2 = open(p2).read()
    s2 = s2.replace('output reg [31:0] cyc,', 'output [15:0] snd, output stick, output reg [31:0] cyc,').replace(' assign pclk=', ' assign snd=dut.core.sample_left[17:2], stick=dut.core.tick48;\n assign pclk=', 1); open(p2, 'w').write(s2)
if t5_prep.BORDER:
    s2 = open(O + '/tb.cpp').read()
    for a, b in (('prog==8', 'prog==88'), ('prog==13', 'prog==88'), ('prog==9', 'prog==88'), ('prog==10', 'prog==88'), ('frames(150)', 'frames(230)')): assert a in s2; s2 = s2.replace(a, b)
    open(O + '/tb.cpp', 'w').write(s2)
if t5_prep.TEXT:                                        # its steps are the program's own: S1 once for each
    s2 = open(O + '/tb.cpp').read(); a, b = s2.index('  if(prog==8)'), s2.index('  printf(')
    s2 = s2[:a] + '''  if(prog==1&&!BTEXT){ frames(20); shot("card"); frames(200); press(1); frames(3); shot("pic"); frames(1); shot("next"); }
  else if(prog<5){ frames(60); shot("card"); for(int k=1;k<(prog==2&&!BTEXT?3:4);k++){ press(1); frames(4); sprintf(p,"step%d",k); char n[9]; snprintf(n,9,"%s",p); shot(n); } press(1); frames(4); shot("back"); }
  else { frames(120); shot("running"); press(1); frames(20); shot("wrong"); press(1); frames(20); shot("again"); }
''' + s2[b:]
    open(O + '/tb.cpp', 'w').write(s2.replace('BTEXT', str(int(t5_prep.BTEXT))))
if t5_prep.TEXT2:                                       # the card, then its three steps; the moving band at two frames in a row, eight frames on, and the card again
    s2 = open(O + '/tb.cpp').read(); a, b = s2.index('  if(prog==8)'), s2.index('  printf(')
    s2 = s2[:a] + '''  frames(20); shot("card"); for(int k=1;k<4;k++){ press(1); frames(5); char n[9]; snprintf(n,9,"step%d",k); shot(n); } frames(1); shot("next"); frames(8); shot("later"); press(1); frames(4); shot("back");
''' + s2[b:]
    open(O + '/tb.cpp', 'w').write(s2)
if t5_prep.MENU:                                        # the picture comes by itself; then S1 through the box's five states
    s2 = open(O + '/tb.cpp').read(); a, b = s2.index('  if(prog==88)'), s2.index('  printf(')
    s2 = s2[:a] + '''  frames(20); shot("card"); frames(prog==3?330:420); shot("pic"); for(int k=1;k<6;k++){ press(1); frames(3); char n[9]; snprintf(n,9,"step%d",k); shot(n); }
''' + s2[b:]
    open(O + '/tb.cpp', 'w').write(s2)
if t5_prep.TV:                                          # screen 1: the program's own steps; 2-5: the picture, then S1 through the strengths
    s2 = open(O + '/tb.cpp').read(); a, b = s2.index('  if(prog==8)'), s2.index('  printf(')
    s2 = s2[:a] + '''  frames(20); shot("card"); if(prog>2)frames(prog==5?640:440); for(int k=prog==1?1:0;k<5;k++){ if(k){ press(1); frames(4); } char n[9]; snprintf(n,9,"step%d",k); shot(n); }
''' + s2[b:]
    open(O + '/tb.cpp', 'w').write(s2)
src = [x for x in f if not any(k in x for k in ('startup_test', 'gime_tang_ide', 'glenside', 'sd_spi'))]
s = s[s.index("p = subprocess.run(['verilator'"):]; exec(s[:s.index("for i in range(N)")])
ps = [subprocess.Popen([O + '/obj/bench', O, a, b], cwd=O, stdout=subprocess.PIPE, text=True) for a, b in (sys.argv[2:4] and [sys.argv[2:4]] or ([(str(k), str(k)) for k in range(1, 5 if t5_prep.POINTER else 4)] if t5_prep.POINTER or t5_prep.SAMPLES else [('1', '1'), ('2', '2')] if t5_prep.BTEXT or t5_prep.TEXT2 else [('1', '2'), ('3', '5')] if t5_prep.MODES or t5_prep.TEXT else [('1', '2'), ('3', '3')] if t5_prep.LONG or t5_prep.DOUBLE else [('1', '3'), ('4', '5')] if t5_prep.TV else [('1', '1'), ('2', '3')] if t5_prep.MENU else [('1', '4'), ('5', '7')] if t5_prep.BORDER2 else [('1', '3')] if t5_prep.BORDER else [('1', '7'), ('8', '13')]))]
for q in ps: print(q.communicate()[0], end='')
