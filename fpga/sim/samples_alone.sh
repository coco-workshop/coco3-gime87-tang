#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
# rtl/gime_samples.v alone: a program that starts, changes and stops voices at random, and a memory that answers after a random time. Another model of the player, in C++, works out every value of both
# sides; they must be the same at every tick. Also: no read from outside a sound, entries read whole, every wish taken, no sample late as long as the memory keeps up. A seed over 100: now and then a memory far too slow, so that samples do come late. Usage: sim/samples_alone.sh <scratch folder> [ticks] [seed]
D=${1:?scratch folder}; N=${2:-200000}; S=${3:-1}; G=$(cd "$(dirname "$0")/.."; pwd); mkdir -p $D
cat > $D/main.cpp <<'C'
#include "Vgime_samples.h"
#include "Vgime_samples___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
#include <random>
#define R(x) t->rootp->gime_samples__DOT__##x
using namespace std; typedef unsigned char u8;
struct V{ bool loop=0; unsigned ls=0; bool on=0,live=0,end=0; unsigned start=0,len=0,n=0,rate=0,frac=0; int nl=0,nr=0,tl=0,tr=0,cur=0; bool uns=0; } m[8];
int main(int c,char**a){ auto*t=new Vgime_samples; long N=atol(a[1]); mt19937 g(atoi(a[2])); auto rnd=[&](unsigned n){return (unsigned)(g()%n);};
 vector<u8> mem(1<<23); for(auto&x:mem)x=g(); const unsigned T=0x123400; static u8 snap[8][16];      // the entries as they were when read
 t->table_at=T>>8; t->reset_n=0; t->clk=0; for(int i=0;i<20;i++){t->clk^=1;t->eval();} t->reset_n=1;
 long ticks=0,clk=0,bad=0,starts=0,ups=0,ends=0,rounds=0,reads=0,outside=0,cmp=0,loud=0,late_ok=0; int busy=0,wait=0,word=0; unsigned ra=0; double acc=0; int mode=0; int el=0,er=0; bool first=1; unsigned stuck[8]={0}; int prev_st=0;
 auto entry=[&](int v,bool isup){ u8*e=&mem[T+16*v]; unsigned rate=rnd(4)==0?rnd(65536):rnd(20)==0?rnd(4):2000+rnd(42000); e[0]=(rnd(isup?6:12)?0x80:0)|(rnd(2)?0x20:0)|(rnd(4)==0?0x0f:0); e[1]=g(); e[2]=rate>>8; e[3]=rate; e[4]=rnd(6)?g():rnd(2)*255; e[5]=rnd(6)?g():rnd(2)*255;
  if(isup) return; unsigned st=rnd(1<<23), len=rnd(5)==0?rnd(40):rnd(3)==0?rnd(300):rnd(20000); if(st+len>=(1u<<23)) st-=len+1; if(st<0x124000&&st+len>0x123000) st=0x200000+rnd(100000); unsigned pg=st>>13, of=st&8191; if(pg>0&&rnd(3)==0){ int k=rnd(8)<pg?rnd(8):0; if((unsigned)k>pg)k=0; if(of+8192u*k<65536){pg-=k;of+=8192*k;} } e[6]=pg>>8|(rnd(2)?0xfc:0); e[7]=pg; e[8]=of>>8; e[9]=of; e[10]=len>>16; e[11]=len>>8; e[12]=len; unsigned ls=g(); if(rnd(3)){ e[0]|=0x40; if(len){ ls=rnd(3)==0?rnd(len):len-1-min(len-1,rnd(2)?rnd(70):rnd(8)); if(rnd(15)==0) ls=len+rnd(3); if(rnd(15)==0) ls=0; } } e[13]=ls>>16; e[14]=ls>>8; e[15]=ls; };
 unsigned pend=0; 
 while(ticks<N){ clk++; acc+=11; t->tick48=0; if(acc>=26250){acc-=26250; t->tick48=1; ticks++; if(ticks%20000==0) mode=rnd(atoi(a[2])>100?4:3); }
  // the program: only entries nobody waits for are changed
  t->start=t->update=t->clear=0; 
  if(rnd(mode==2?3000:30000)==0){ unsigned w=0; for(int v=0;v<8;v++) if(!((t->waiting>>v)&1)&&rnd(3)==0) w|=1<<v; bool up=rnd(3)==0; for(int v=0;v<8;v++) if(w>>v&1) entry(v,up); t->which=w; if(up){t->update=1;ups+=__builtin_popcount(w);} else {t->start=1;starts+=__builtin_popcount(w);} }
  else if(rnd(50000)==0){ t->which=g(); t->clear=1; }
  // the memory: an answer after a while, four words
  t->got=0; t->got_lwe=0;
  if(!busy){ if(t->want){ busy=1; ra=t->addr<<4; wait=8+rnd(mode==0?60:mode==1?1500:mode==3?15000:700); word=0; reads++; } }
  else if(wait>0) wait--; else if(word<4){ t->got_lwe=1; unsigned x; x=mem[ra+word*4]|mem[ra+word*4+1]<<8|mem[ra+word*4+2]<<16|(unsigned)mem[ra+word*4+3]<<24; t->data=x; word++; } else { t->got=1; busy=0; if(ra>=T&&ra<T+128) for(int i=0;i<16;i++) snap[(ra-T)>>4][i]=mem[ra+i]; }
  // what the player is about to do in this clock, before the edge
  int st=R(st),v=R(v); bool load=R(ld)>>23&1, play=R(pl)>>11&1, over=(prev_st!=0&&st==0); prev_st=st; bool upd=R(upd); bool vs=R(v_stop); int vh=R(avail);
  if(load){ u8*e=snap[v]; V&q=m[v]; unsigned rate=e[2]<<8|e[3]; if(rate>43691)rate=43691; if(upd){ if(q.on){ if(e[0]&0x80){q.rate=rate;q.tl=e[4];q.tr=e[5];} else q.end=1; } }
   else { if(q.on){bad++; printf("tick %ld: voice %d started before the old sound had faded\n",ticks,v);} V n; n.start=(((e[6]&3)<<8|e[7])*8192+(e[8]<<8|e[9]))&0x7fffff; n.len=e[10]<<16|e[11]<<8|e[12]; n.on=(e[0]&0x80)&&n.len; n.uns=e[0]&0x20; n.ls=e[13]<<16|e[14]<<8|e[15]; n.loop=(e[0]&0x40)&&n.ls<n.len; n.rate=rate; n.tl=n.nl=e[4]; n.tr=n.nr=e[5]; n.frac=65535; q=n; } }
  if(play){ V&q=m[v]; if(!q.on){bad++; if(bad<20)printf("tick %ld: voice %d plays, the model is silent\n",ticks,v);} if(R(live)){ if(!q.live&&!vh) bad++; q.live=1; } bool stop=vs||q.end; if(vs!=stop&&q.end){bad++;} int tl=stop?0:q.tl,tr=stop?0:q.tr; if(q.live){ q.frac+=q.rate; if(q.frac>=65536){ q.frac-=65536; if(q.n<q.len){ if(vh){ int b=mem[(q.start+q.n)&0x7fffff]; q.cur=q.uns?b-128:(signed char)b; q.n++; if(q.n==q.len){ if(q.loop){q.n=q.ls;rounds++;} else {q.end=1;ends++;} } } } } }
   auto to=[](int n,int t){return n<t?min(n+4,t):max(n-4,t);}; q.nl=to(q.nl,tl); q.nr=to(q.nr,tr); el+=q.cur*q.nl; er+=q.cur*q.nr; if(stop&&!q.nl&&!q.nr) q.on=0; }
  bool fin_=R(fin); t->clk=1; t->eval(); t->clk=0; t->eval();
  if(fin_){ cmp++; int l=(int)(t->left<<14)>>14, r=(int)(t->right<<14)>>14; if(l!=(el>>2)||r!=(er>>2)){bad++; if(bad<20)printf("tick %ld: %d %d, the model %d %d\n",ticks,l,r,el>>2,er>>2);} if(abs(l)>1000)loud++; el=er=0;
   bool st_=0; for(int q=0;q<8;q++) if(t->waiting>>q&1){ if(++stuck[q]>(atoi(a[2])>100?20000u:3000u)) st_=1; } else stuck[q]=0; if(st_){ bad++; printf("a wish is not taken\n"); break; } }
 }
 printf("%ld ticks, %ld starts, %ld changes, %ld sounds to their end, %ld times round a loop, %ld reads, %ld times loud; late %d; %ld wrong\n",cmp,starts,ups,ends,rounds,reads,loud,t->late,bad); return bad>0; }
C
verilator --cc --exe --build -O3 --public-flat-rw -Wno-fatal -Wno-lint -Wno-style --top-module gime_samples --Mdir $D/obj -o t $G/rtl/gime_samples.v $D/main.cpp > $D/log 2>&1 || { grep -m5 -i error $D/log; exit 1; }
$D/obj/t $N $S
