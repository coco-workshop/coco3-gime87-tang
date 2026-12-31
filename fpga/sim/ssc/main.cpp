// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// Random but valid command streams to both cartridges; compares what they do, in order. Usage: bench <runs> <seed>
#include "Vbench.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
#include <random>
using namespace std; typedef vector<int> V;
static Vbench*b; static mt19937 R; static int rnd(int n){return R()%n;}
static V w[2],al[2],bp[2]; static long T=0,tickn=0; static int tickp=2386; static bool tk=false; static long nz[2];
static void clk(){ b->clk=1;b->eval();b->clk=0; if(++tickn>=tickp){tickn=0;tk=!tk;} b->tick=(tickn<2); b->eval(); T++;
 if(b->pw&1)w[0].push_back(b->p0); if(b->pw&2)w[1].push_back(b->p1); if(b->al&1)al[0].push_back(b->a_0); if(b->al&2)al[1].push_back(b->a_1);
 nz[0]+=b->s0!=0; nz[1]+=b->s1!=0; }
static int EC=64,st0,st1; static long bytes=0,late=0,poll=0,acc=0; static int run_=0,maxrun=0;
static void cyc(bool sel,bool a0,bool rw,int d){ // one CPU cycle; the status is taken as E falls
 b->sel=sel;b->a0=a0;b->rw=rw;b->d=d; for(int i=0;i<EC;i++){ b->e=i>=EC/2; b->e_fall=(i==EC-1); b->eval(); if(i==EC-1){st0=b->st0;st1=b->st1;} clk(); } b->e_fall=0; b->sel=0;
 if(sel&&rw&&!a0){ poll++; if(st0!=st1){late++; if(++run_>maxrun)maxrun=run_;} else run_=0; } }
static void put(int d){ if(rnd(8)) for(int i=0;i<4000;i++){ cyc(1,0,1,0); if(st0&0x80)break; } else if(rnd(3)) for(int i=rnd(4);i--;)cyc(0,0,1,0);
 bytes++; cyc(1,0,0,d); if(rnd(3)==0) cyc(1,0,1,0); }
static void idle(int n){ while(n--) cyc(rnd(4)==0,0,1,0); }
static void event(){ int h=rnd(256); if(h==255)h=0x7f; put(h); put(rnd(256)); put(h>>7&&((h>>5)&3)!=3||0?rnd(3):rnd(256)); if(!(h&0x80)) put(rnd(3)); }
int main(int c,char**v){ int N=atoi(v[1]),seed=atoi(v[2]),bad=0; long tw=0,ta=0,tb=0; b=new Vbench;
 int kinds[14]={0};
 for(int r=0;r<N;r++){ R.seed(seed+r); w[0].clear();w[1].clear();al[0].clear();al[1].clear(); run_=0; maxrun=0; long l0=late;
  EC=(int[]){40,64,128}[rnd(3)]; tickp=(int[]){40,97,2386}[rnd(3)];
  b->rst_n=0; for(int i=0;i<20;i++)clk(); b->rst_n=1; for(int i=0;i<200;i++)clk();
  int n=25+rnd(30); while(n--){ int k=rnd(14); kinds[k]++; switch(k){
   case 0: put(0xaf); for(int i=rnd(8);i--;){put(rnd(14));put(rnd(256));} if(rnd(4))put(0xff); break;
   case 1: put(0xb8+rnd(8)); for(int i=rnd(40);i--;){put(rnd(14));put(rnd(256));} if(rnd(8))put(0xff); break;
   case 2: put(0xa8+rnd(7)); for(int i=rnd(90);i--;){put(rnd(14));put(rnd(256));} if(rnd(8))put(0xff); break;
   case 3: put(0x98+rnd(8)); for(int i=rnd(22);i--;)event(); if(rnd(8))put(0xff); break;
   case 4: put(0x88+rnd(7)); for(int i=rnd(40);i--;)event(); if(rnd(8))put(0xff); break;
   case 5: put(0xf8+rnd(8)); break; case 6: put(0xe8+rnd(8)); break;
   case 7: put((rnd(2)?0xc8:0xd8)+rnd(8)); break;
   case 8: if(rnd(3)){put(0x8f);put((int[]){0xa1,0xb2,0x48,0xc7,0xf0,0x0d,0xff}[rnd(7)]);if(rnd(2))for(const char*p="AB\r";*p;p++)put(*p);} put(0x8f); put(rnd(3)); break;
   case 9: put((int[]){0,0xc7,0xcf}[rnd(3)]); break;
   case 10:{ const char*t[]={"HELLO","TANDY COLOR COMPUTER 3","THE LONG DUSK","1987","A"}; for(const char*p=t[rnd(5)];*p;p++)put(*p); put(13); break; }
   case 11: put((rnd(2)?0xa0:0xb0)+rnd(7)); for(int i=rnd(20);i--;)put(rnd(64)); put(0xff); if(rnd(2))put((rnd(2)?0xe0:0xf0)+rnd(8)); break;
   case 12: cyc(1,1,0,1); idle(rnd(5)); if(rnd(3)==0)put(rnd(256)); cyc(1,1,0,0); break;
   case 13: put(rnd(256)); if(rnd(2)) cyc(1,0,0,rnd(256)); break; }
   idle(rnd(rnd(6)?20:3000)); }
  if(r%10==0){ cyc(1,1,0,1); idle(3); cyc(1,1,0,0); idle(9); for(const char*p="GIME 87";*p;p++)put(*p); put(13); long t=T; do{for(int i=0;i<2000;i++)clk(); cyc(1,0,1,0);}while(!(st0&0x40)&&T-t<150000000); } // speech to its end
  for(int i=0;i<3000;i++)clk(); cyc(1,0,1,0); int why=0;
  if(w[0]!=w[1])why|=1; size_t m=min(al[0].size(),al[1].size()); if(abs((int)al[0].size()-(int)al[1].size())>1||V(al[0].begin(),al[0].begin()+m)!=V(al[1].begin(),al[1].begin()+m))why|=2;
  if(b->fin0!=b->fin1)why|=4; for(int i=0;i<512;i++){clk(); if(b->b0!=b->b1||b->bs)why|=8;} if(maxrun>1)why|=16;
  tw+=w[0].size(); ta+=al[0].size();
  if(why){bad++; size_t i=0; while(i<w[0].size()&&i<w[1].size()&&w[0][i]==w[1][i])i++; printf("run %d seed %d E %d tick %d differs:%s%s%s%s%s (writes %zu/%zu first at %zu, status off %d in a row)\n",r,seed+r,EC,tickp,why&1?" sound-chip writes":"",why&2?" allophones":"",why&4?" state":"",why&8?" buffers":"",why&16?" status":"",w[0].size(),w[1].size(),i,maxrun);} }
 printf("%d runs, %ld bytes sent, %ld sound-chip writes, %ld speech sounds, %ld status reads (%ld read during a change, one cycle apart), %.1f s of machine time; non-zero speech samples %ld / %ld; %d runs differ\n",N,bytes,tw,ta,poll,late,T/114.545e6,nz[0],nz[1],bad); return bad!=0; }
