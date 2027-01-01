# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""PMODE 4's artifact colours and $FF98 bits 5 (burst turned round) and 4 (no burst), on HDMI, every dot, with ARTIFACT_MODE 0, 1 and 2. The expected picture
is worked out here from the bytes in memory: the six dots round each pair, the correction table of CoCoTANG's ntsc_artifact_decode.v (MAME's) and the colours of
coco3_dvi.sv. All other modes must not change with the two bits. Then the picture's last stage alone: the bits changed at every place in a line, which may only
count from the next line's burst on. `artifacts.py build` builds the three benches first."""
import os, re, subprocess, sys
import numpy as np
import build as B, enhanced as E
from semi import scene, BANK, RAM
if 'build' in sys.argv: os.makedirs(B.OUT, exist_ok=True); B.rom('still'); B.rundir(); [B.ours(t, 'still', 'still_main.cpp', a) for t, a in (('still_calm', 0), ('artifact', 1), ('artifact2', 2))]
BENCH = {0: 'still_calm', 1: 'artifact', 2: 'artifact2'}; bad = 0
def tell(n, ok): global bad; bad += not ok; print('%-52s %s' % (n, 'ok' if ok else 'WRONG'))
hx = re.findall(r"256'h([0-9a-f]{64})", open(B.COCOTANG + '/video/ntsc_artifact_decode.v').read()); COR = [int(c, 16) for c in reversed(''.join(hx))]; assert len(COR) == 128
src = open(B.FPGA + '/rtl/coco3_dvi.sv').read(); COL = [int(x, 16) for x in re.findall(r"artifact_rgb888=24'h([0-9a-f]{6})", src)]; assert len(COL) == 32   # CSS 1 first
def lookup(six, odd, swap): c = COR[six << 1 | odd]; return c if c in (0, 15) or swap else ((c - 1) ^ 1) + 1
def line(bits, swap, css):                                  # 256 dots as 512 HDMI dots; outside the picture a dot counts as set
    b = [1, 1, 1] + list(bits) + [1] * 4; out = []
    for i in range(0, 256, 2):
        for o in (0, 1):                                    # both dots of the pair from the same six: two before the pair, the pair, two after it
            six = int(''.join(str(b[3 + i + k]) for k in range(-2, 4)), 2); out += [COL[(0 if css else 16) + lookup(six, o, swap)]] * 2
    return out
# the picture: every byte once, alternating dots both ways, solids, random
pic = bytes(range(256)) + b'\x55' * 64 + b'\xaa' * 64 + b'\0' * 32 + b'\xff' * 32 + bytes(np.random.RandomState(5).randint(0, 256, 6144 - 448, dtype=np.uint8)); AT = 0x8000
RAM[BANK + AT:BANK + AT + 6144] = pic
def want(swap, css):
    z = np.zeros((192, 512, 3), np.uint8)
    for y in range(192):
        v = np.array(line(np.unpackbits(np.frombuffer(pic[y * 32:y * 32 + 32], np.uint8)).tolist(), swap, css)); z[y] = np.stack([v >> 16, v >> 8 & 255, v & 255], 1)
    return z
def p4(css, v98, at=AT, ff22=0xf0): w = scene(6, at, ff22 | css << 3); return [(a, v98 if a == 0xff98 else v) for a, v in w]
def load(n): return np.fromfile(B.OUT + '/enh/%s.rgb' % n, np.uint8).reshape(480, 720, 3)
Z = np.zeros((240, 720, 3), np.uint8); got = {}
OTHER = [('pmode3', lambda b: p4(0, b, AT, 0xe0)), ('pmode2', lambda b: p4(1, b, AT, 0xd0)), ('text', lambda b: [(a, b if a == 0xff98 else v) for a, v in scene(0, 0)]),
         ('320x16', lambda b: E.screen(0x80 | b, 0x1e)), ('640x4', lambda b: E.screen(0x80 | b, 0x1d)), ('640x2', lambda b: E.screen(0x80 | b, 0x14)), ('80text', lambda b: E.screen(3 | b, 0x15))]
for m, bench in BENCH.items():
    S = [('p4_%d_%d_%02x' % (m, c, b), p4(c, b)) for c in (0, 1) for b in (0, 0x20, 0x10, 0x30)] + [('%s_%d_%02x' % (n, m, b), f(b)) for n, f in OTHER for b in (0, 0x20, 0x10, 0x30)]
    E.shots([(n, E.PAL16 + E.LOCK + w, Z) for n, w in S], bench, quiet=True)
    for n, _ in S: got[n] = load(n)
for m in BENCH:
    for c in (0, 1):
        for b in (0, 0x20, 0x10, 0x30):
            g = got['p4_%d_%d_%02x' % (m, c, b)]
            if m == 0 or b & 0x10: ok = (g == got['p4_0_%d_00' % c]).all() and len(np.unique(g[52:436, 104:616].reshape(-1, 3), axis=0)) == 2
            else: e = want((m == 2) != bool(b & 0x20), c); ok = (g[52:436:2, 104:616] == e).all() and (g[53:437:2, 104:616] == e).all()
            tell('ARTIFACT_MODE %d, PMODE 4, CSS %d, $FF98 = $%02x' % (m, c, b), ok)
    for n, _ in OTHER: tell('ARTIFACT_MODE %d, %s: the bits change nothing' % (m, n), all((got['%s_%d_%02x' % (n, m, b)] == got['%s_0_00' % n]).all() for b in (0, 0x20, 0x10, 0x30)))
# ---- the last stage alone: each line with the bits changed at dot n of the line before; read back through its own memory
D = B.OUT + '/stage'; os.makedirs(D, exist_ok=True)
open(D + '/tb.cpp', 'w').write(r'''
#include "Vgime_beam_output.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
int main(){ auto*t=new Vgime_beam_output; int bad=0,n=0; srand(3); unsigned char dot[912]; for(int i=0;i<912;i++)dot[i]=(rand()>>5)&1; for(int i=0;i<912;i+=2)dot[i+1]=dot[i];
 auto ck=[&]{t->clk=1;t->rd_clk=1;t->eval();t->clk=0;t->rd_clk=0;t->eval();}; int y=0; std::vector<int> ref[4];
 auto line=[&](int b0,int at,int b1){ for(int x=0;x<912;x++){ int b=x<at?b0:b1; t->in_bpi=b>>1; t->in_moch=b&1; t->in_x=x; t->in_y=y; t->in_mono=dot[x]; t->in_inside=x>=240&&x<752; t->in_rgb=t->in_rgb2=dot[x]?0xfff:0; t->in_en=1; ck(); t->in_en=0; for(int k=0;k<7;k++)ck(); } y++; };
 auto read=[&]{ std::vector<int> v; int b=(y-1)&1; for(int x=0;x<720;x++){ t->rd_addr=b<<10|x; ck(); ck(); v.push_back(t->rd_data&0x1fff); } return v; };
 t->artifact_mode=1; t->in_pmode4=1; t->in_css=1; t->in_en=0; for(int i=0;i<10;i++)ck();
 for(int b=0;b<4;b++){ line(b,0,b); line(b,0,b); ref[b]=read(); } if(ref[0]==ref[2]||ref[0]==ref[1]||ref[1]!=ref[3])bad+=1000;
 for(int a=0;a<4;a++)for(int b=0;b<4;b++)for(int at=0;at<912;at+=(at<90||at>110?37:1)){ line(a,0,a); line(a,at,b); n++; if(read()!=ref[at<=100?b:a]){bad++; if(bad<5)printf("from %d to %d at %d\n",a,b,at);} }
 printf("%d lines, %d wrong\n",n,bad); return bad!=0; }
''')
p = subprocess.run(['verilator', '--cc', '--exe', '--build', '-O3', '--top-module', 'gime_beam_output', '-Wno-fatal', '-Wno-lint', '-Wno-style', '--Mdir', D + '/obj', '-o', 'bench', B.FPGA + '/rtl/gime_beam_output.v', B.COCOTANG + '/video/ntsc_artifact_decode.v', D + '/tb.cpp'], capture_output=True, text=True)
if p.returncode: sys.exit(p.stderr[-3000:])
q = subprocess.run([D + '/obj/bench'], capture_output=True, text=True); print(q.stdout, end=''); tell('bits changed within a line', q.returncode == 0)
print('%d wrong' % bad); sys.exit(bad > 0)
