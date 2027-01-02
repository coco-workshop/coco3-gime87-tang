// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// Our side of the still-screen tests: usage: bench ram.bin outdir < scenes; scene line: name addr value addr value ... (GPL-3.0-or-later)
#include "Vpic.h"
#include "verilated.h"
#include <cstdio>
#include <string>
#include <vector>
#include <fstream>
#include <iostream>
#include <sstream>
using namespace std;
static Vpic*t; static vector<unsigned char> fb(912*625*3); static int pk=0; static bool frame=false;
static inline void tick(){t->clk=1;t->eval();t->clk=0;t->eval();
 if(!t->pclk&&pk){int x=t->px,y=t->py;if(x<912&&y<625){unsigned char*p=&fb[(y*912+x)*3];p[0]=t->prgb>>16;p[1]=t->prgb>>8;p[2]=t->prgb;} if(x==0&&y==500)frame=true;} pk=t->pclk;}
static void poke(unsigned a,int d){t->pa_=a;t->pd=d;t->pwe=1;tick();tick();t->pwe=0;tick();}
static int peek(unsigned a){t->rda=a;t->eval();return t->rdd;}
static void frames(int n){while(n--){frame=false;while(!frame)tick();}}
int main(int c,char**v){Verilated::commandArgs(c,v);t=new Vpic; ifstream f(v[1],ios::binary); vector<unsigned char> ram((istreambuf_iterator<char>(f)),{}); string out=v[2],l;
 for(long i=0;i<20L*114545;i++)tick();   // the machine comes out of reset well before (until 2027-01-02: 300 ms, the same pictures)
 frames(2); fprintf(stderr,"A=%04x err=%x\n",t->Ao,t->xerr);
 for(unsigned i=0;i<ram.size();i++)poke(i,ram[i]); poke(0x77e00,0);
 while(getline(cin,l)){istringstream s(l);string n;s>>n;unsigned a,d,p=0x77e02; while(s>>hex>>a>>d){poke(p++,a>>8);poke(p++,a&255);poke(p++,d);} poke(p++,0);poke(p++,0);
  while(p<0x78000){poke(p,ram[p]);p++;} poke(0x77e01,ram[0x77e01]); poke(0x77e00,0xa5); int l0=t->blate; frames(2); unsigned r0=t->nref; frames(1); r0=t->nref-r0; int l1=t->blate; int left=peek(0x77e00);
  FILE*o=fopen((out+"/"+n+".rgb").c_str(),"wb"); for(int y=0;y<480;y++)fwrite(&fb[y*912*3],1,720*3,o); fclose(o);
  o=fopen((out+"/"+n+".low").c_str(),"wb"); for(int y=480;y<576;y++)fwrite(&fb[y*912*3],1,720*3,o); fclose(o);  // the rest of a 50 Hz frame
   printf("%s mailbox=%02x A=%04x late=%d refresh=%u\n",n.c_str(),left,t->Ao,l1-l0,r0); fflush(stdout);}
}
