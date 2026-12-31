// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// usage: vpic <script>   script lines: run <ms> | type <text> | keys.. | bas <hexfile of addr byte> | shot <file.ppm> (shot576 for 50 Hz) | load <raw> <physhex> | save/restore <file>: the whole machine | exec state
#include "Vpic.h"
#include "verilated.h"
#include "verilated_save.h"
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
using namespace std;
static Vpic*t; static vector<unsigned char> fb(912*625*3); static long ticks=0; static int pk=0; static bool frame=false;
static inline void tick(){t->clk=1;t->eval();t->clk=0;t->eval();ticks++; if(t->pclk&&!pk){} 
 if(!t->pclk&&pk){int x=t->px,y=t->py;if(x<912&&y<625){unsigned char*p=&fb[(y*912+x)*3];p[0]=t->prgb>>16;p[1]=t->prgb>>8;p[2]=t->prgb;} if(x==0&&y==500)frame=true;} pk=t->pclk;}
static void run(double ms){long n=ms*114545;while(n--)tick();}
static int kcode(char c,bool&sh){sh=false; const char*R[7]={"@ABCDEFG","HIJKLMNO","PQRSTUVW","XYZ^\x01\x08\x09 ","01234567","89:;,-./","\n\x0c\x03"}; 
 const char*s="!\"#$%&'()*+<=>?";const char*u="123456789:;,-./"; const char*q=strchr(s,c); if(q){sh=true;c=u[q-s];}
 for(int r=0;r<7;r++){const char*f=strchr(R[r],c);if(f)return r*8+(f-R[r]);} return -1;}
static void typec(char c,double h,double g){bool sh;int k=kcode(c,sh);if(k<0)return;uint64_t m=1ULL<<((k%8)*8+k/8); if(sh)m|=1ULL<<(7*8+6); t->kb=m;run(h);t->kb=0;run(g);}
static void poke(unsigned a,int d){t->pa_=a;t->pd=d;t->pwe=1;tick();tick();t->pwe=0;tick();}
static int peek(unsigned a){t->rda=a;t->eval();return t->rdd;}
int main(int c,char**v){Verilated::commandArgs(c,v);t=new Vpic;ifstream f(v[1]);string l;while(getline(f,l)){istringstream s(l);string op;s>>op;
 if(op=="run"){double m;s>>m;run(m);}
 else if(op=="type"){string x=l.substr(5);for(char ch:x){if(ch=='~')ch='\n';typec(ch,40,40);}}
 else if(op=="pokes"){string fn;s>>fn;ifstream g(fn);unsigned a,d;while(g>>hex>>a>>d)poke(a,d);}
 else if(op=="shot"||op=="shot576"){int h=op=="shot"?480:576;string fn;s>>fn;frame=false;while(!frame)tick();frame=false;while(!frame)tick();FILE*o=fopen(fn.c_str(),"wb");fprintf(o,"P6 720 %d 255\n",h);for(int y=0;y<h;y++)fwrite(&fb[y*912*3],1,720*3,o);fclose(o);}
 else if(op=="save"){string fn;s>>fn;VerilatedSave o;o.open(fn.c_str());o<<*t;o.write(&ticks,sizeof ticks);o.write(&pk,sizeof pk);o.write(fb.data(),fb.size());o.close();}
 else if(op=="restore"){string fn;s>>fn;VerilatedRestore o;o.open(fn.c_str());o>>*t;o.read(&ticks,sizeof ticks);o.read(&pk,sizeof pk);o.read(fb.data(),fb.size());o.close();}   // same build only
 else if(op=="dump"){unsigned a,n;s>>hex>>a>>n;for(unsigned i=0;i<n;i++)printf("%02x%c",peek(a+i),i%32==31?'\n':' ');puts("");}
 printf("[%.0f ms] %s  A=%04x fast=%d cyc=%lu err=%x cont=%u\n",ticks/114545.0,l.substr(0,40).c_str(),t->Ao,t->fast,(unsigned long)t->cyc,t->xerr,t->cont);fflush(stdout);}}
