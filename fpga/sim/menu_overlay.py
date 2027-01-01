#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""The setup menu's box (rtl/gime_menu_overlay.v) alone in Verilator, over a picture of random dots, against menu/mkmenu.py: every visible dot of every page at 60 and 50 Hz,
off, and switched on, off or to another page in the middle of a picture (which must wait for the next one). Usage: menu_overlay.py [folder]"""
import os, subprocess, sys
G = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); O = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else '/tmp/menu_overlay'); os.makedirs(O, exist_ok=True)
sys.path.insert(0, G + '/menu'); import mkmenu, numpy as np
# each picture: 50 Hz, on and page at its start, and what they become at line 250 (None: nothing)
S = [(0, 0, 0, None)] + [(h, 1, p, None) for h in (0, 1) for p in range(4)] + [(0, 0, 2, (1, 2)), (0, 1, 2, (0, 2)), (0, 0, 0, (1, 0)), (0, 1, 0, (1, 3)), (0, 1, 3, (1, 1)), (0, 1, 1, None), (1, 0, 1, None), (0, 0, 0, None)]
open(O + '/tb.cpp', 'w').write(r'''
#include "Vgime_menu_overlay.h"
#include <cstdio>
#include <cstdlib>
unsigned h(unsigned x,unsigned y,unsigned f){ unsigned v=(x*73856093u)^(y*19349663u)^(f*83492791u); v^=v>>13; v*=0x5bd1e995u; v^=v>>15; return v&0xffffff; }
int main(int c,char**v){ auto*t=new Vgime_menu_overlay; FILE*o=fopen(v[1],"wb"); int s[][5]={''' + ','.join('{%d,%d,%d,%d,%d}' % (a, b, p, *(m or (-1, 0))) for a, b, p, m in S) + r'''};
 for(int f=0;f<(int)(sizeof s/sizeof*s);f++){ int L=s[f][0]?628:526; t->hz50=s[f][0];
  for(int y=0;y<L;y++) for(int x=0;x<912;x++){ t->x=x; t->y=y; t->rgb_in=h(x,y,f);
   if(y==(L-3)&&x==0&&f+1<(int)(sizeof s/sizeof*s)){ t->on=s[f+1][1]; t->page=s[f+1][2]; } if(f==0&&y==0&&x==0){ t->on=s[0][1]; t->page=s[0][2]; }
   if(y==250&&x==400&&s[f][3]>=0){ t->on=s[f][3]; t->page=s[f][4]; }
   t->clk=0; t->eval(); if(x<720&&y<576){ unsigned r=t->rgb_out; unsigned char b[3]={(unsigned char)(r>>16),(unsigned char)(r>>8),(unsigned char)r}; fwrite(b,1,3,o); } t->clk=1; t->eval(); } }
 fclose(o); }
''')
p = subprocess.run(['verilator', '--cc', '--exe', '--build', '-O3', '--top-module', 'gime_menu_overlay', '-Wno-fatal', '-Wno-lint', '-Wno-style', '--Mdir', O + '/obj', '-o', 'bench', '-I' + G + '/rtl', G + '/rtl/gime_menu_overlay.v', O + '/tb.cpp'], capture_output=True, text=True)
if p.returncode: sys.exit(p.stdout[-2000:] + p.stderr[-3000:])
subprocess.run([O + '/obj/bench', O + '/out'], check=True); d = open(O + '/out', 'rb'); bad = 0
x, y = np.meshgrid(np.arange(720, dtype=np.uint32), np.arange(576, dtype=np.uint32))
for f, (hz, on, page, mid) in enumerate(S):
    n = 576 if hz else 526; v = (x * np.uint32(73856093)) ^ (y * np.uint32(19349663)) ^ np.uint32(f * 83492791 & 0xffffffff); v ^= v >> np.uint32(13); v = v * np.uint32(0x5bd1e995); v ^= v >> np.uint32(15)
    e = np.stack([v >> np.uint32(k) & 255 for k in (16, 8, 0)], 2).astype(np.uint8)[:n]; g = np.frombuffer(d.read(n * 2160), np.uint8).reshape(n, 720, 3)
    if on: e = mkmenu.overlay(e, page, bool(hz))
    w = int((g != e).any(2).sum()); bad += w > 0; print('%2d  %s Hz  %s%s: %s' % (f, 50 if hz else 60, 'page %d' % page if on else 'off   ', '' if mid is None else ', at line 250 ' + ('page %d' % mid[1] if mid[0] else 'off'), 'right, every dot' if not w else 'WRONG, %d dots, first at %s' % (w, np.argwhere((g != e).any(2))[0])))
print(len(S), 'pictures,', bad, 'wrong'); sys.exit(bad > 0)
