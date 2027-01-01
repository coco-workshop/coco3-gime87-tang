#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Bring-up test T6 (test/bringup/t6_top.v, rtl/gime_sdram.v) in Verilator over a small part of the memory: with a good SDRAM, one word wrong on purpose, and with SDRAMs that have a fault the
test must find. The model also counts broken timing rules. Saves the last picture of each run. Usage: t6_sim.py <folder>"""
import os, subprocess, sys
G = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); O = os.path.abspath(sys.argv[1]); os.makedirs(O, exist_ok=True); C = os.environ.get('COCOTANG', '/home/claude/src/CoCoTANG/fpga/src')
open(O + '/tb.sv', 'w').write(r'''
module CLK108(output clkout,output lock,output clkoutp,input reset,clkin); assign clkout=clkin; assign clkoutp=~clkin; assign lock=!reset; endmodule
module CLK270(output clkout,output lock,output clkoutd,input reset,clkin); reg [1:0] d=0; always @(posedge clkin) d<=d+1; assign clkoutd=d[1]; assign clkout=0; assign lock=!reset; endmodule
module CLKDIV #(parameter DIV_MODE="5",GSREN="false")(input HCLKIN,RESETN,CALIB,output CLKOUT); assign CLKOUT=HCLKIN; endmodule
module OSER10(output Q,input D0,D1,D2,D3,D4,D5,D6,D7,D8,D9,PCLK,FCLK,RESET); assign Q=0; endmodule
module ELVDS_OBUF(input I,output O,OB); assign O=I; assign OB=!I; endmodule
// fault: 1 ignores the burst length, 2 writes bursts too, 3 bursts run on instead of wrapping in pairs, 4 a second command in an open row is lost, 5 the byte mask does nothing
module mem(input clk,ras_n,cas_n,we_n,input [10:0] a,input [1:0] ba,input [3:0] dqm,inout [31:0] dq,input [2:0] fault);
 reg [31:0] m[0:2097151]; reg [10:0] row[0:3]; reg [31:0] p1,p2,p3,p4; reg v1=0,v2=0,v3=0,v4=0; reg [10:0] mode=0; reg more=0,wmore=0,hit=0; reg [20:0] na=0; reg [31:0] wd; reg [3:0] wm;
 integer broken=0,now=0,ready[0:3]; reg [3:0] open=0; integer k; initial for(k=0;k<4;k=k+1) ready[k]=0;
 wire [20:0] ad={ba,row[ba],a[7:0]}; wire b2=mode[2:0]==1&&fault!=1; assign dq=v4?p4:32'bz;
 always @(posedge clk) begin now<=now+1; v1<=0; v2<=v1; v3<=v2; v4<=v3; p2<=p1; p3<=p2; p4<=p3; more<=0; wmore<=0; if(more) begin p1<=m[na]; v1<=1; end if(wmore) m[na]<=wd;
  case({ras_n,cas_n,we_n}) 3'b000: mode<=a;
   3'b011: begin row[ba]<=a; if(open[ba]||now<ready[ba]) broken<=broken+1; open[ba]<=1; ready[ba]<=now+8; hit<=0; end
   3'b101: begin if(!(fault==4&&hit)) begin p1<=m[ad]; v1<=1; if(b2) begin more<=1; na<=fault==3?ad+21'd1:{ad[20:1],!ad[0]}; end end hit<=1; if(!open[ba]) broken<=broken+1;
      if(a[10]) begin open[ba]<=0; if(now+5>ready[ba]) ready[ba]<=now+5; end end
   3'b100: begin if(v1||v2||v3||v4||more||!open[ba]) broken<=broken+1; for(k=0;k<4;k=k+1) if(!dqm[k]||fault==5) m[ad][8*k +: 8]<=dq[8*k +: 8]; if(b2&&(!mode[9]||fault==2)) begin wmore<=1; wd<=dq; na<={ad[20:1],!ad[0]}; end
      if(a[10]) begin open[ba]<=0; if(now+5>ready[ba]) ready[ba]<=now+5; end end
   3'b001: if(open!=0||now<ready[0]||now<ready[1]||now<ready[2]||now<ready[3]) broken<=broken+1;
  endcase end
endmodule
module tb(input clk,s1,s2,input [2:0] fault,output [23:0] pass,el,es,ea,output [15:0] ex,ac,output [31:0] broken,output pclk,output [9:0] px,py,output [23:0] rgb);
 wire sck,ras,cas,we; wire [10:0] sa; wire [1:0] sba; wire [3:0] dm; wire [31:0] dq;
 t6_top #(.DEB_BITS(6),.AW(12),.REF_BITS(10)) dut(.clkin(clk),.s1(s1),.s2(s2),.O_sdram_clk(sck),.O_sdram_ras_n(ras),.O_sdram_cas_n(cas),.O_sdram_wen_n(we),.IO_sdram_dq(dq),.O_sdram_addr(sa),.O_sdram_ba(sba),.O_sdram_dqm(dm));
 mem ram(sck,ras,cas,we,sa,sba,dm,dq,fault);
 assign pass=dut.pass,el=dut.errors,es=dut.serrors,ea=dut.err_addr,ex=dut.err_exp,ac=dut.err_act,broken=ram.broken,pclk=dut.clk27,px=dut.cx,py=dut.cy,rgb=dut.rgb;
endmodule''')
open(O + '/tb.cpp', 'w').write(r'''
#include "Vtb.h"
#include "verilated.h"
#include <cstdio>
static unsigned char hd[628][912][3];
int main(int c,char**v){ const char*N[]={"good memory","ignores the burst length","writes in bursts too","no wrap in pairs (harmless)","second command in a row lost","byte mask does nothing"};
 for(int f=0;f<6;f++){ auto*t=new Vtb; t->fault=f; int pk=0; auto tick=[&]{t->clk=1;t->eval();t->clk=0;t->eval(); if(!t->pclk&&pk&&t->px<912&&t->py<628){unsigned char*q=hd[t->py][t->px];q[0]=t->rgb>>16;q[1]=t->rgb>>8;q[2]=t->rgb;} pk=t->pclk;};
  auto till=[&](unsigned p){ for(long i=0;i<60000000&&t->pass<p;i++) tick(); }; auto show=[&](const char*s){ printf("%-30s %-34s pass %2u  long %6x  short %6x  first %06x wanted %04x got %04x  timing rules broken %u\n",N[f],s,t->pass,t->el,t->es,t->ea,t->ex,t->ac,t->broken); fflush(stdout); };
  auto press=[&](int b){ (b==1?t->s1:t->s2)=1; for(int i=0;i<2000;i++)tick(); (b==1?t->s1:t->s2)=0; for(int i=0;i<2000;i++)tick(); };
  till(f?2:9); show(""); if(!f){ for(int k=0;k<2;k++){ press(2); till(t->pass+2); show("one word wrong on purpose"); } for(int i=0;i<4500000;i++)tick(); }
  char p[300]; sprintf(p,"%s/t6_%d.ppm",v[1],f); for(int i=0;i<4500000;i++)tick(); FILE*o=fopen(p,"wb"); fprintf(o,"P6 720 480 255\n"); for(int y=0;y<480;y++)fwrite(hd[y],1,2160,o); fclose(o);
  if(!f){ press(1); till(1); show("after S1"); for(int i=0;i<4500000;i++)tick(); sprintf(p,"%s/t6_pass.ppm",v[1]); o=fopen(p,"wb"); fprintf(o,"P6 720 480 255\n"); for(int y=0;y<480;y++)fwrite(hd[y],1,2160,o); fclose(o); } } }
''')
S = [C + '/coco_clocks.v', G + '/rtl/gime_sdram.v', G + '/test/bringup/bu_hex.v', G + '/test/bringup/t6_top.v', G + '/rtl/hdmi_encoder.v', G + '/rtl/hdmi_packets.v', C + '/video/hdmi/tmds_channel.sv']
p = subprocess.run(['verilator', '--cc', '--exe', '--build', '-O3', '-CFLAGS', '-O2', '--no-timing', '--top-module', 'tb', '-Wno-fatal', '-Wno-lint', '-Wno-style', '--x-initial', '0', '--Mdir', O + '/obj', '-o', 'bench', O + '/tb.sv'] + S + [O + '/tb.cpp'], capture_output=True, text=True)
if p.returncode: sys.exit(p.stdout[-1500:] + p.stderr[-2500:])
sys.exit(subprocess.run([O + '/obj/bench', O]).returncode)
