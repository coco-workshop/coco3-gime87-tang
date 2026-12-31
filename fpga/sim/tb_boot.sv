// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`timescale 1ns/1ps
// CoCo 3 motherboard model (netlist: qbancoffee 26-3334) around GIME-TANG,
// running the real Super Extended BASIC ROM on a cycle-accurate 6809E core.
module tb_boot;
 parameter real T_E=18;      // FPGA pad -> CPU E/Q pin (HCT buffer + R9/C10)   ASSUMED
 parameter real T_AV=110;    // 68B09E address valid after E fall (max)
 parameter real T_AH=20;     // address / R/W hold after E fall (min)
 parameter real T_RWL=110;   // when R/W reaches its new level
 parameter real T_DQ=110;    // write data after Q rise (max)
 parameter real T_138=30, T_ROMCE=200, T_ROMOFF=50; // LS138, ROM /CE access, ROM float  ASSUMED
 parameter real T_245=10, T_LVCOE=8;
 parameter real T_RIB=0;      // one-way delay added by a ribbon between the socket and the Tang board
 parameter integer MAXMS=1500; parameter integer FASTPOKE=0;
 parameter integer SSC=0, IDE=0;   // builds with the two older cartridges still in, for bfm_ssc.v and bfm_ide.v
 reg ck27=0; always #18.5 ck27=~ck27;
 integer badaddr=0;
 wire e_o,q_o; wire [2:0] s_o; wire hs_n,fs_n,irqd,firqd,rstd; wire lo_n,hi_n,doe_n;
 wire [7:0] fd; wire [7:0] mp; wire [31:0] dq; wire [10:0] sa; wire [1:0] sba; wire [3:0] sdqm; wire sck,ras,cas,we;
 wire Ep,Qp; assign #(T_E+T_RIB) Ep=e_o; assign #(T_E+T_RIB) Qp=q_o;
 reg [15:0] A=16'hffff; reg RW=1; reg [7:0] WD=8'hxx;
 wire [15:0] ca; wire crw; wire [7:0] cdo; reg rst_n=0;
 wire [7:0] D;
 wire [15:0] Af; wire RWf; wire [7:0] Df,fdr; assign #(T_RIB) Af=A; assign #(T_RIB) RWf=RW;
 // ---- CPU
 reg pia_irq=0; wire nirq=!(irqd|pia_irq);
 wire nres=rst_n & ~rstd;
 mc6809i cpu(.D(D),.DOut(cdo),.ADDR(ca),.RnW(crw),.E(Ep),.Q(Qp),.BS(),.BA(),.nIRQ(nirq),.nFIRQ(!firqd),.nNMI(1'b1),.AVMA(),.BUSY(),.LIC(),.nHALT(1'b1),.nRESET(nres),.nDMABREQ(1'b1));
 always @(negedge Ep) begin fork
   begin #(T_AH) A=16'hxxxx; #(T_AV-T_AH) A=ca; end
   begin #(T_RWL) RW=crw; end
   join_none end
 always @(posedge Qp) begin WD=8'hxx; WD<= #(T_DQ) cdo; end
 // ---- address mux 74LVC245s
 wire lo_d,hi_d; assign #(T_LVCOE) lo_d=lo_n; assign #(T_LVCOE) hi_d=hi_n;
 assign mp = !lo_d ? Af[7:0] : 8'hzz; assign mp = !hi_d ? Af[15:8] : 8'hzz;
 // ---- data transceiver, direction from R/W
 wire doe_d; assign #(T_LVCOE) doe_d=doe_n;
 wire rw_d; assign #(5) rw_d=RWf; assign #(T_RIB) Df=D;
 assign fd = (!doe_d && !rw_d) ? Df : 8'hzz;
 wire drv_fpga; assign #(T_RIB) drv_fpga = !doe_d && rw_d; assign #(T_RIB) fdr=fd;
 // ---- IC9, IC2 ROM
 wire [2:0] sd; assign #(T_138+T_RIB) sd=s_o;
 reg [7:0] rom[0:32767]; reg drv_rom=0;
 always @(sd) if(sd==0) drv_rom<= #(5) 1; else drv_rom<= #(T_ROMOFF) 0;   // pessimistic: turns on fast, off slowly
 wire rom_ce=(sd==0); wire rom_ok; assign #(T_ROMCE,0) rom_ok=rom_ce; wire [15:0] Ad; assign #(T_ROMCE) Ad=A;
 wire [7:0] romq=(rom_ok && Ad===A)?rom[A[14:0]]:8'hxx;
 // ---- PIAs (6821): E-qualified
 reg [7:0] pr[0:7]; reg [7:0] dr[0:7]; integer i; reg fsflag=0,hsflag=0;
 wire pia_sel=(sd==2); wire Eph; assign #15 Eph=Ep; wire drv_pia=pia_sel&&RW&&(Ep|Eph); wire [2:0] pa={A[5],A[1:0]};
 reg [7:0] pq; always @* begin pq=8'hff; if(pa[0]) pq=pr[pa]&8'h3f; if(pa==3) pq[7]=fsflag; if(pa==1) pq[7]=hsflag;
   if(!pa[0]) pq = pr[{pa[2:1],1'b1}][2] ? ((pr[pa]&dr[pa])|(~dr[pa]&8'hff)) : dr[pa]; end
 wire [7:0] pqd; assign #100 pqd=pq;
 always @(negedge fs_n) begin fsflag=1; end  always @(negedge hs_n) hsflag=1;
 always @(negedge Ep) if(pia_sel) begin
   if(!RW) begin if(pa[0]) pr[pa]=D; else if(pr[{pa[2:1],1'b1}][2]) pr[pa]=D; else dr[pa]=D; end
   else begin if(pa==2&&pr[3][2]) fsflag=0; if(pa==0&&pr[1][2]) hsflag=0; end end
 always @* pia_irq=(fsflag&pr[3][0])|(hsflag&pr[1][0]);
 wire drv_cpu; assign #(T_245) drv_cpu=!RW;
 assign D = drv_cpu ? WD : drv_fpga ? fdr : drv_rom ? romq : drv_pia ? pqd : 8'hff;
 // ---- checks
 real t0,cont=0,worst=0; integer ncont=0; wire [2:0] nd=drv_cpu+drv_fpga+drv_rom+drv_pia; reg [3:0] who; 
 integer pairs[0:15]; initial for(i=0;i<16;i=i+1) pairs[i]=0;
 always @(nd) if(nres) begin if(nd>1) begin t0=$realtime; who={drv_cpu,drv_fpga,drv_rom,drv_pia}; pairs[who]=pairs[who]+1; end
   else if(t0>0) begin ncont=ncont+1; cont=$realtime-t0; if(cont>worst) worst=cont; t0=0; end end
 integer xread=0,wbad=0; longint cyc=0;
 always @(negedge Ep) if(nres) begin cyc=cyc+1; if(crw && ^D===1'bx) begin xread=xread+1; if(xread<5) $display("X read A=%h S=%0d t=%t",A,s_o,$realtime); end
   if(^A===1'bx) $display("A unknown"); if(crw && nd==0 && A<16'hff00) begin wbad=wbad+1; if(wbad<5) $display("undriven read A=%h",A); end
   if(dut.address!==A || dut.rw_n!==RW) begin badaddr=badaddr+1; if(badaddr<5) $display("latched %h/%b, bus %h/%b",dut.address,dut.rw_n,A,RW); end
 end
 real tS,smin=1e9; always @(s_o) tS=$realtime; always @(posedge Ep) if(nres&&s_o!=7&&Ep===1&&$realtime-tS<smin) smin=$realtime-tS;
 // read data setup at the CPU-side bus
 real tD,dsmin=1e9; always @(D) tD=$realtime; always @(negedge Ep) if(nres&&crw&&cyc>20&&$realtime-tD<dsmin) dsmin=$realtime-tD;
 real hld,hmin=1e9; real tE; always @(negedge Ep) tE=$realtime; always @(negedge drv_fpga) if(nres&&Ep==0) begin hld=$realtime-tE; if(hld<hmin) hmin=hld; end else if(nres&&Ep==1&&RW) hmin=-1;
 wire sd_sclk,sd_mosi,sd_cs_n,sd_miso; sd_card_model sdcard(.sclk(sd_sclk),.mosi(sd_mosi),.cs_n(sd_cs_n),.miso(sd_miso));   // TF card
 gime_tang_top #(.RESET_HOLD_CYCLES(2000),.ENABLE_SSC(SSC),.ENABLE_IDE(IDE)) dut(.sd_sclk(sd_sclk),.sd_cmd(sd_mosi),.sd_dat3(sd_cs_n),.sd_dat0(sd_miso),.clkin(ck27),.s1(1'b0),.mp(mp),.mp_lo_oe_n(lo_n),.mp_hi_oe_n(hi_n),.cpu_data(fd),.data_oe_n(doe_n),.rw_pin(RWf),.reset_pin(nres),.il_n(3'b111),.e_out(e_o),.q_out(q_o),.sam_s(s_o),.hs_n(hs_n),.fs_n(fs_n),.irq_drive(irqd),.firq_drive(firqd),.reset_drive(rstd),
  .O_sdram_clk(sck),.O_sdram_ras_n(ras),.O_sdram_cas_n(cas),.O_sdram_wen_n(we),.IO_sdram_dq(dq),.O_sdram_addr(sa),.O_sdram_ba(sba),.O_sdram_dqm(sdqm));
 initial if(FASTPOKE) begin if(FASTPOKE==2) force dut.machine.registers.turbo=1; force dut.machine.registers.selected_fast_mode=1; force dut.machine.registers.speed_explicit=1; end
 sdram_model ram(sck,ras,cas,we,sa,sba,sdqm,dq);

 function [7:0] rd(input [22:0] a); rd=ram.mem[a>>2][8*a[1:0] +: 8]; endfunction
 integer r,c; reg [7:0] ch;
 task screen; begin for(r=0;r<16;r=r+1) begin for(c=0;c<32;c=c+1) begin ch=rd(23'h70400+r*32+c); ch=ch&8'h3f; if(ch<32) ch=ch+64; $write("%c",(^ch===1'bx)?"?":ch); end $write("|\n"); end end endtask
 task report; begin $display("t=%0.1f ms  CPU cycles=%0d  PC-area A=%h fast=%b",$realtime/1e6,cyc,A,dut.machine.fast_mode);
  $display("  X reads %0d, undriven reads %0d, address/RW capture errors %0d",xread,wbad,badaddr);
  $display("  contention events %0d, longest %0.1f ns  [cpu+rom %0d cpu+fpga %0d fpga+rom %0d cpu+pia %0d rom+pia %0d]",ncont,worst,pairs[10],pairs[12],pairs[6],pairs[9],pairs[3]);
  $display("  min: S valid before E %0.1f ns, read setup %0.1f ns, FPGA data hold %0.1f ns",smin,dsmin,hmin); end endtask
 integer fh,n; initial begin for(i=0;i<8;i=i+1) begin pr[i]=0; dr[i]=0; end
  for(i=0;i<2097152;i=i+1) ram.mem[i]=0;
  fh=$fopen("/home/claude/src/CoCoTANG/fpga/roms/coco3.rom","rb"); n=$fread(rom,fh);
  #3000 rst_n=1;
  for(i=0;i<MAXMS;i=i+25) begin #25000000 report; if(i%100==0) screen; $fflush; end $finish; end
 // CPU-pin clock checks and ROM data hold (ROM float taken as 0 here: worst case for hold)
 real te0=0,te1=0,tq0=0,tq1=0,mEL=1e9,mEH=1e9,mQH=1e9,m1=1e9,m2=1e9,m3=1e9,m4=1e9,romh=1e9; reg on=0;
 always @(posedge Ep) if(nres) begin te1=$realtime; if(on) begin if(te1-te0<mEL) mEL=te1-te0; if(te1-tq1<m2) m2=te1-tq1; end end
 always @(posedge Qp) if(nres) begin tq1=$realtime; if(on&&tq1-te0<m1) m1=tq1-te0; end
 always @(negedge Qp) if(nres) begin tq0=$realtime; if(on) begin if(tq0-tq1<mQH) mQH=tq0-tq1; if(tq0-te1<m3) m3=tq0-te1; end end
 always @(negedge Ep) if(nres) begin te0=$realtime; if(on) begin if(te0-te1<mEH) mEH=te0-te1; if(te0-tq0<m4) m4=te0-tq0; end on=(cyc>50); end
 always @(s_o) if(nres&&on&&s_o==7&&!Ep&&$realtime-te0<60&&$realtime-te0+20>0) if($realtime-te0<romh) romh=$realtime-te0;
 always @(posedge ck27) if($realtime>24900000&&!fin) begin fin=1; $display("  CPU pins: E low %0.1f high %0.1f, Q high %0.1f, E-Q gaps %0.1f %0.1f %0.1f %0.1f; S released %0.1f ns after E",mEL,mEH,mQH,m1,m2,m3,m4,romh); end reg fin=0;
endmodule
