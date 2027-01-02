#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
# rtl/gime_sprites.v alone: the pointer moved at any moment, up to several times a frame. Every frame has to show one whole pointer, at the last place given before dot 298 of
# the last line above the picture, and nothing of an earlier one; every other value has to come through unchanged, 4 clocks later. Usage: sim/sprites_move.sh <scratch folder> [frames]
G=$(cd "$(dirname "$0")/.."; pwd); O=${1:?scratch folder}; mkdir -p $O; cd $G; python3 menu/mkpointer.py
python3 -c "
import sys; sys.path.insert(0,'menu'); from mkpointer import ROWS
print('static const int IMG[16][16]={'+','.join('{'+','.join(map(str,r))+'}' for r in ROWS)+'};')" > $O/img.h
cat > $O/main.cpp <<'C'
#include "Vgime_sprites.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include "img.h"
static Vgime_sprites *t; static void tick(){ t->clk=0; t->eval(); t->clk=1; t->eval(); }
int main(int c,char**v){ int frames=atoi(v[1]); srand(7); t=new Vgime_sprites; t->reset_n=0; t->on=1; for(int i=0;i<4;i++)tick(); t->reset_n=1;
 const int TOTAL=70; long bad=0,dots=0,moves=0; int lx=0,ly=0,qx=0,qy=0,X=0,Y=0; long hits=0;       // 0,0 until the first move
 for(int f=0;f<frames;f++){ int top=3+rand()%8,n=20+rand()%35,x0=(rand()&1)?136:(rand()&1)?168:232,w=x0==136?704:x0==168?640:512; bool two=rand()&1;
  for(int l=0;l<TOTAL;l++){ bool pl=l>=top&&l<top+n;
   for(int d=0;d<912;d++) for(int k=0;k<8;k++){
    bool in=pl&&d>=x0&&d<x0+w; if(k==0){ t->in_x=d; t->in_y=l; t->in_rgb=rand()&4095; t->in_rgb2=rand()&4095; t->in_inside=in; t->in_mono=rand()&1; t->in_pmode4=rand()&1; t->in_css=rand()&1; t->in_bpi=rand()&1; t->in_moch=rand()&1; t->in_two=two; }
    t->in_en=k==0; t->new_xy=0;
    if(rand()%(f%3==0?60000:400000)==0){ t->new_x=(rand()%4)?rand()%w:(short)(rand()%1100-60); t->new_y=rand()%(n+6); t->new_xy=1; lx=(short)t->new_x; ly=t->new_y; moves++; }
    tick();
    if(k==0&&d==298&&!pl){ X=qx; Y=qy; } qx=lx; qy=ly;           // what counts is taken here; one given in this very clock waits
    if(t->out_en!=(k==4-1)) { bad++; }
    if(t->out_en){ dots++; int r=l-top-Y,cc=d-x0-X,p=in&&r>=0&&r<16&&cc>=0&&cc<16?IMG[r][cc]:0; int a=p==0?t->in_rgb:p==1?0:4095,b=p==0?t->in_rgb2:p==1?0:4095; hits+=p!=0;
     if(t->out_rgb!=a||t->out_rgb2!=b||t->out_x!=d||t->out_y!=l||t->out_inside!=in||t->out_mono!=t->in_mono||t->out_pmode4!=(t->in_pmode4&&!p)||t->out_css!=t->in_css||t->out_bpi!=t->in_bpi||t->out_moch!=t->in_moch||t->out_two!=two){
      if(bad<5)printf("WRONG frame %d line %d dot %d: %03x, want %03x; place %d,%d\n",f,l-top,d-x0,t->out_rgb,a,X,Y); bad++; } }
   } } }
 printf("%d frames, %ld moves, %ld dots, %ld of them the pointer's, %ld wrong\n",frames,moves,dots,hits,bad); return bad!=0; }
C
verilator --cc --exe --build -O3 -CFLAGS "-O3 -I$O" -Wno-fatal -Wno-lint -Irtl --top-module gime_sprites --Mdir $O/obj -o bench rtl/gime_sprites.v $O/main.cpp > $O/build.log 2>&1 || { tail -5 $O/build.log; exit 1; }
$O/obj/bench ${2:-300}
