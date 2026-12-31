#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Runs T5 with SET=sound (t5_prep.py) in Verilator and saves what goes to HDMI, picture (s<n>.ppm) and sound (s<n>.wav, 48 kHz stereo).
Usage: SET=sound snd_sim.py <folder> <first> <last> [seconds, 6]; on screen 6 S1 is pressed every 0.35 s. A second of sound takes a minute or so."""
import os, subprocess, sys
B = os.path.dirname(os.path.abspath(__file__)); G = os.path.dirname(os.path.dirname(B)); os.environ.setdefault('SET', 'sound'); sys.path[:0] = [B]
import t5_prep
O = os.path.abspath(sys.argv[1]); f = t5_prep.prep(O); s = open(B + '/t5_sim.py').read(); i = s.index("open(O + '/tb.sv'"); j = s.index("open(O + '/tb.cpp'"); exec(s[i:j])
s = open(O + '/tb.sv').read().replace('module tb(', 'module tb(output tick, output [31:0] snd, ', 1).replace(' initial begin cyc=0;', ' assign tick=dut.core.tick48, snd={dut.core.hdmi_pcm_right,dut.core.hdmi_pcm_left};\n initial begin cyc=0;', 1); open(O + '/tb.sv', 'w').write(s)
open(O + '/tb.cpp', 'w').write(r'''
#include "Vtb.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
static unsigned char hd[628][912][3];
int main(int c,char**v){ auto*t=new Vtb; int pk=0,prog=1,from=atoi(v[2]),to=atoi(v[3]); double sec=atof(v[4]); char p[400]; std::vector<unsigned> w; int tp=0;
 auto tick=[&]{t->clk=1;t->eval();t->clk=0;t->eval(); if(!t->pclk&&pk&&t->px<912&&t->py<628){unsigned char*q=hd[t->py][t->px];q[0]=t->prgb>>16;q[1]=t->prgb>>8;q[2]=t->prgb;} pk=t->pclk; if(t->tick&&!tp)w.push_back(t->snd); tp=t->tick;};
 auto run=[&](double s){size_t e=w.size()+size_t(s*48000); while(w.size()<e)tick();};
 auto press=[&](int b){ (b==1?t->s1:t->s2)=1; for(int i=0;i<3000;i++)tick(); if(b==1)run(0.05); (b==1?t->s1:t->s2)=0; for(int i=0;i<200;i++)tick(); };
 for(;prog<=to;prog++){ if(prog>1){ press(2); for(int i=0;i<20000;i++)tick(); } if(prog<from)continue; w.clear(); int bad0=t->bad;
  if(prog==6) for(int i=0;i<9;i++){ run(i?0.35:0.75); press(1); } else run(sec);
  sprintf(p,"%s/s%d.ppm",v[1],prog); FILE*o=fopen(p,"wb"); fprintf(o,"P6 720 480 255\n"); for(int y=0;y<480;y++)fwrite(hd[y],1,2160,o); fclose(o);
  if(prog<3){ press(1); run(0.2); press(1); run(0.15); press(1); run(0.2); press(1); run(0.3); }   // S1: silent, S1: from the start, S1 again within the
                                                                                                              // first note: silent, S1: from the start
  unsigned n=w.size()*4, h[11]={0x46464952,n+36,0x45564157,0x20746d66,16,0x20001,48000,192000,0x100004,0x61746164,n};
  sprintf(p,"%s/s%d.wav",v[1],prog); o=fopen(p,"wb"); fwrite(h,4,11,o); fwrite(w.data(),4,w.size(),o); fclose(o);
  printf("%d leds=%02x late=%d bad=%x read data steady %u clocks, shortest cycle %u\n",prog,63&~t->led,t->late,t->bad-bad0,t->setup,t->shortest); fflush(stdout); }
 _exit(0);}
''')
src = [x for x in f if not any(k in x for k in ('startup_test', 'gime_tang_ide', 'glenside', 'sd_spi'))]
s = open(B + '/t5_sim.py').read(); s = s[s.index("p = subprocess.run(['verilator'"):]; exec(s[:s.index("for i in range(N)")])
print(subprocess.run([O + '/obj/bench', O] + sys.argv[2:4] + [sys.argv[4] if len(sys.argv) > 4 else '6'], cwd=O, capture_output=True, text=True).stdout, end='')
