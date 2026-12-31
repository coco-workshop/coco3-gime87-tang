// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
#include "Vboot_sync.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
int main(int c,char**v){Verilated::commandArgs(c,v);auto*t=new Vboot_sync;double ms=atof(v[1]);long N=(long)(ms*108000),st=(long)(108000*50);
for(long i=1;i<=N;i++){t->clk=1;t->eval();t->clk=0;t->eval(); if(i%st==0){printf("%.0f ms cyc=%lu A=%04x fast=%d capture/undriven err=%x contention clks=%u\n",i/108000.0,(unsigned long)t->cyc,t->Ao,t->fast,t->xerr,t->cont);
 if(i%(st*4)==0||i+st>N){for(int r=0;r<16;r++){for(int k=0;k<32;k++){int g=r*32+k;int ch=(t->scr[g/4]>>(8*(g%4)))&0x3f;if(ch<32)ch+=64;putchar(ch);}puts("|");}}fflush(stdout);}}}
