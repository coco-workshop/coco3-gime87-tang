// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// Our side of the program tests: runs a program on the whole core and saves every frame of gime_beam_video.v's output (GPL-3.0-or-later).
#include "Vpic.h"
#include "verilated.h"
#include <cstdio>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#include <cstring>
using namespace std;
static unsigned char fr[320][1024], hd[628][912][3]; static int pk=0;   // the module's dots; the HDMI picture

// stdin: ram outdir frames keep keys(or -)   one job a line; the machine is started once and copied for each job, two at a time
#include <unistd.h>
#include <sys/wait.h>
#include <iostream>
int main(int c,char**v){Verilated::commandArgs(c,v);auto*t=new Vpic; auto tick=[&]{t->clk=1;t->eval();t->clk=0;t->eval(); if(!t->pclk&&pk&&t->px<912&&t->py<628){unsigned char*p=hd[t->py][t->px];p[0]=t->prgb>>16;p[1]=t->prgb>>8;p[2]=t->prgb;} pk=t->pclk;};
 for(long i=0;i<20L*114545;i++)tick();   // the machine comes out of reset well before (until 2027-01-02: 300 ms, the same pictures)
 string l; int running=0; while(getline(cin,l)){ if(running>=2){wait(0);running--;} if(fork()){running++;continue;}
  stringstream js(l); string rf,out,kk; int last,keep; js>>rf>>out>>last>>keep>>kk; ifstream f(rf,ios::binary); vector<unsigned char> ram((istreambuf_iterator<char>(f)),{}); vector<int> ks; if(kk!="-"){stringstream s(kk);string x;while(getline(s,x,','))ks.push_back(atoi(x.c_str()));}
  ram[0x77e00]=0; for(unsigned i=0x70000;i<ram.size();i++){t->pa_=i;t->pd=ram[i];t->pwe=1;tick();tick();t->pwe=0;tick();}
  t->pa_=0x77e00;t->pd=0xa5;t->pwe=1;tick();tick();t->pwe=0;tick();
  int L=-1,got=0,lines=0; bool on=false; int late0=t->blate;
  while(got<last){tick(); if(!t->ben)continue; if(t->bx==0){int n=t->by; if(n==1){ if(getenv("TR"))printf("[f%d A=%04x cyc=%lu fast=%d] ",got,t->Ao,(unsigned long)t->cyc,t->fast); if(on){ if(got>=last-keep){char p[300];snprintf(p,300,"%s/g%03d.bin",out.c_str(),got);FILE*o=fopen(p,"wb");fwrite(fr[1],1024,lines,o);fwrite(fr[0],1024,1,o);fclose(o);p[strlen(p)-8]='h';o=fopen(p,"wb");for(int y=0;y<576;y++)fwrite(hd[y],1,2160,o);fclose(o);}got++;} on=true; memset(fr,0,sizeof fr);} L=n; if(n)lines=n;}
   if(L>=0&&t->bx<1024)fr[L][t->bx]=t->brgb|t->bin<<6; uint64_t k=0; for(int x:ks)if(got+1>=x&&got+1<x+4)k=1ull<<8; t->kb=k;}
  if(getenv("TR")){unsigned long pc=0;for(int n=0;n<atoi(getenv("TR"));){tick(); if(t->cyc!=pc){pc=t->cyc;printf("%04x ",t->Ao);n++;}} puts("");}
  auto peek=[&](unsigned a){t->rda=a;t->eval();return (int)t->rdd;};
  {string o; for(int i=0;i<0x8000;i++)o+=(char)peek(0x70000+i); ofstream(out+"/ram_ours",ios::binary)<<o;}   // for regs.py
  printf("%s late=%d err=%x ram7D00=%02x%02x%02x%02x refresh=%u turbo cycles: n=%u longest=%u over40=%u\n",out.c_str(),t->blate-late0,t->xerr,peek(0x77d00),peek(0x77d01),peek(0x77d02),peek(0x77d03),t->nref,t->tcn,t->tcmax,t->tcover); fflush(stdout); _exit(0);}
 while(running--)wait(0);}
