// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`ifdef TURBO
`define FAST
`endif
`ifndef TR
`define TR 0
`endif
// Fast whole-machine boot check (Verilator, one 108 MHz clock, bus delays in clocks).
module CLK108(output clkout,output lock,output clkoutp,input reset,clkin); assign clkout=clkin; assign clkoutp=~clkin; assign lock=!reset; endmodule
module CLK270(output clkout,output lock,output clkoutd,input reset,clkin); reg [1:0] d=0; always @(posedge clkin) d<=d+1; assign clkoutd=d[1]; assign clkout=0; assign lock=!reset; endmodule
module boot_sync(input clk, output reg [31:0] xerr, output reg [31:0] cont, output reg [63:0] cyc, output [15:0] Ao, output fast, output [8*512-1:0] scr);
 wire e,q; wire [2:0] s; wire hs_n,fs_n,irqd,firqd,rstd,lo_n,hi_n,doe_n; wire [7:0] fd; wire [31:0] dq; wire [10:0] sa; wire [1:0] sba; wire [3:0] sdqm; wire sck,ras,cas,we;
 reg [2:0] ep=0,qp=0; always @(posedge clk) begin ep<={ep[1:0],e}; qp<={qp[1:0],q}; end
 wire E=ep[1],Q=qp[1]; reg Ed=0,Qd=0; always @(posedge clk) begin Ed<=E; Qd<=Q; end
 wire fall=Ed&!E;
 wire [15:0] ca; wire crw; wire [7:0] cdo; reg [15:0] A=0; reg RW=1; reg [7:0] D; reg [3:0] dl=0;
 reg [20:0] por=0; always @(posedge clk) if(!por[12]) por<=por+1;
 wire nres=por[12]&!rstd; reg fsf=0,hsf=0; reg [7:0] pr[0:7]; reg [7:0] dr[0:7];
 wire nirq=!(irqd|(fsf&pr[3][0])|(hsf&pr[1][0]));
 mc6809i cpu(.D(D),.DOut(cdo),.ADDR(ca),.RnW(crw),.E(E),.Q(Q),.BS(),.BA(),.nIRQ(nirq),.nFIRQ(!firqd),.nNMI(1'b1),.AVMA(),.BUSY(),.LIC(),.nHALT(1'b1),.nRESET(nres),.nDMABREQ(1'b1));
 always @(posedge clk) begin if(fall) dl<=11; else if(dl!=0) dl<=dl-1; if(dl==1) begin A<=ca; RW<=crw; end end
 reg [7:0] rom[0:32767];
 initial begin $readmemh("/tmp/coco3.hex",rom);
  rom[15'h7ffe]=8'hc4; rom[15'h7fff]=8'h10;   // reset vector -> the speed test stub
 end
 reg [7:0] WD=0; always @(posedge clk) if(E) WD<=cdo;
 wire [2:0] pa={A[5],A[1:0]}; reg [7:0] pq; reg [2:0] sd,sd1,sd2; always @(posedge clk) begin sd1<=s; sd2<=sd1; sd<=sd2; end
 always @* begin pq=8'hff; if(pa[0]) pq=pr[pa]&8'h3f; if(pa==3) pq[7]=fsf; if(pa==1) pq[7]=hsf; if(!pa[0]) pq=pr[{pa[2:1],1'b1}][2]?((pr[pa]&dr[pa])|~dr[pa]):dr[pa]; end
 wire df=!doe_n&&RW; wire drom=sd==0; wire dpia=sd==2&&RW&&(E||Ed);
 // Timing test stub (requirement 8), run the way a program would: the reset vector points at a cartridge ROM at $C410
 // (via /CTS; every other cartridge read stays $FF). It sets the speed; reads $FFA0-$FFBF, $FF92, the $FF8A knock and
 // two reads, $FF22, $FF40, $FF7E; then with GIME IRQs on, waits for 300 HBORD, 4 VBORD and 100 timer interrupts
 // (reload 99, fast timer clock) by polling $FF92; turns it all off and jumps to BASIC's reset code ($8C1B). Source:
 // sim/timing_stub.py. The CoCo 3's internal ROM has no free bytes. (A Verilator 'force' on the speed register was
 // accepted but not applied.)
`ifdef TURBO
 localparam [7:0] SPD_A=8'h5a, SPD_REG=8'hd9;   // 2.86 MHz turbo
`elsif FAST
 localparam [7:0] SPD_A=8'h00, SPD_REG=8'hd9;   // 1.79 MHz
`else
 localparam [7:0] SPD_A=8'h00, SPD_REG=8'hd8;   // 0.89 MHz
`endif
 wire [8*136-1:0] stub={8'h86,SPD_A,8'hb7,8'hff,SPD_REG,8'h8e,8'hff,8'ha0,8'ha6,8'h80,8'h8c,8'hff,8'hc0,8'h26,8'hf9,8'hb6,8'hff,8'h92,8'h86,8'h47,8'hb7,8'hff,8'h8a,8'h86,8'h54,8'hb7,8'hff,8'h8a,8'hb6,8'hff,8'h8a,8'hb6,8'hff,8'h8a,8'hb6,8'hff,8'h22,8'hb6,8'hff,8'h40,8'hb6,8'hff,8'h7e,8'h86,8'h20,8'hb7,8'hff,8'h90,8'h86,8'h10,8'hb7,8'hff,8'h92,8'h10,8'h8e,8'h01,8'h2c,8'hb6,8'hff,8'h92,8'h27,8'hfb,8'h31,8'h3f,8'h26,8'hf7,8'h86,8'h08,8'hb7,8'hff,8'h92,8'h10,8'h8e,8'h00,8'h04,8'hb6,8'hff,8'h92,8'h27,8'hfb,8'h31,8'h3f,8'h26,8'hf7,8'h86,8'h20,8'hb7,8'hff,8'h91,8'h86,8'h20,8'hb7,8'hff,8'h92,8'h86,8'h63,8'hb7,8'hff,8'h95,8'h86,8'h00,8'hb7,8'hff,8'h94,8'h10,8'h8e,8'h00,8'h64,8'hb6,8'hff,8'h92,8'h27,8'hfb,8'h31,8'h3f,8'h26,8'hf7,8'h4f,8'hb7,8'hff,8'h92,8'hb7,8'hff,8'h90,8'hb7,8'hff,8'h91,8'hb7,8'hff,8'h95,8'hb7,8'hff,8'h94,8'h7e,8'h8c,8'h1b};
 wire [15:0] co=A-16'hc410;
`ifdef GTEST
 // GTEST: run the hardware test program test/gtiming (requirement 8). A loader at $C410 copies GTIMING from cartridge
 // $C500 to $3000 and jumps there, as LOADM / EXEC would; the program then runs forever.
 `ifdef GVPOS
 reg [7:0] gprog[0:4095]; initial $readmemh("test/gtiming/gvpos.hex",gprog);
`elsif GTIMW
 reg [7:0] gprog[0:4095]; initial $readmemh("test/gtiming/gtimw.hex",gprog);
`elsif GKEY
 reg [7:0] gprog[0:4095]; initial $readmemh("test/gtiming/gkey.hex",gprog);
`elsif GRACEX
 reg [7:0] gprog[0:16'h3a00-1]; initial $readmemh("test/gtiming/gracexs.hex",gprog);
`elsif GCOCOS
 reg [7:0] gprog[0:4095]; initial $readmemh("test/gtiming/gcocos.hex",gprog);
`elsif GWIDES
 reg [7:0] gprog[0:4095]; initial $readmemh("test/gtiming/gwides.hex",gprog);
`elsif GCOCO
 reg [7:0] gprog[0:4095]; initial $readmemh("test/gtiming/gcoco.hex",gprog);
`elsif GRACEB
 reg [7:0] gprog[0:4095]; initial $readmemh("test/gtiming/graceb.hex",gprog);
`elsif GRACE
 reg [7:0] gprog[0:4095]; initial $readmemh("test/gtiming/grace.hex",gprog);
`elsif GWIDE
 reg [7:0] gprog[0:4095]; initial $readmemh("test/gtiming/gwide.hex",gprog);
`elsif GZIO
 reg [7:0] gprog[0:4095]; initial $readmemh("test/gtiming/gzio.hex",gprog);
`elsif GRASTER2
 reg [7:0] gprog[0:4095]; initial $readmemh("test/gtiming/graster2.hex",gprog);
`elsif GRASTER
 reg [7:0] gprog[0:4095]; initial $readmemh("test/gtiming/graster.hex",gprog);
`elsif GPHASE
 reg [7:0] gprog[0:4095]; initial $readmemh("test/gtiming/gphase.hex",gprog);
`else
 reg [7:0] gprog[0:4095]; initial $readmemh("test/gtiming/gtiming.hex",gprog);
`endif
 `ifdef GRACEX
 localparam [15:0] GLEN=16'h3a00;   // GRACEX is about 14K: copy $C500-$FEFF
 `else
 localparam [15:0] GLEN=16'h1000;
 `endif
 wire [8*21-1:0] loader={8'h8e,8'hc5,8'h00, 8'hce,8'h30,8'h00, 8'h10,8'h8e,GLEN[15:8],GLEN[7:0], 8'ha6,8'h80, 8'ha7,8'hc0,
  8'h31,8'h3f, 8'h26,8'hf8, 8'h7e,8'h30,8'h00};
 wire [7:0] cart=(A>=16'hc410 && A<16'hc425) ? loader[8*(20-co)+:8] : (A>=16'hc500 && A<16'hc500+GLEN) ? gprog[A-16'hc500] : 8'hff;
`else
 wire [7:0] cart=(A>=16'hc410 && A<16'hc410+136) ? stub[8*(135-co)+:8] : 8'hff;
`endif
 wire dcart=sd==1&&RW;
 always @* D = !RW?WD: df?fd: drom?rom[A[14:0]]: dpia?pq: dcart?cart:8'hff;
 assign fd=(!doe_n&&!RW)?WD:8'hzz;
 wire [7:0] mp=!hi_n?A[15:8]:A[7:0]; reg fsd=1,hsd=1; integer i;
 always @(posedge clk) begin fsd<=fs_n; hsd<=hs_n; if(fsd&!fs_n) fsf<=1; if(hsd&!hs_n) hsf<=1;
  if(nres&&((!RW)+df+drom+dpia>1)) cont<=cont+1;
  if(Ed&!E&nres&&cyc<`TR) $display("%0d A=%h %s D=%h S=%0d wd=%h i0=%h pa=%h sd=%0d dr2=%h pr2=%h pr3=%h",cyc,A,RW?"R":"W",D,s,dut.cpu_write_data,dut.machine.registers.init0,dut.cpu_mem_addr,sd,dr[2],pr[2],pr[3]);
  if(Ed&!E&nres) begin cyc<=cyc+1; if(dut.address!=A||dut.rw_n!=RW) xerr<=xerr+1; if(RW&&A<16'hff00&&!df&&!drom&&sd!=1) xerr<=xerr+32'h10000;
   if(sd==2) begin if(!RW) begin if(pa[0]||!pr[{pa[2:1],1'b1}][2]&&0) pr[pa]<=WD; else if(pr[{pa[2:1],1'b1}][2]) pr[pa]<=WD; else dr[pa]<=WD; end
    else begin if(pa==2) fsf<=0; if(pa==0) hsf<=0; end end end end
 `ifndef RH
 `define RH 3
 `endif
 gime_tang_top #(.RESET_HOLD_CYCLES(2000),.READ_HOLD(`RH)) dut(.clkin(clk),.s1(1'b0),.mp(mp),.mp_lo_oe_n(lo_n),.mp_hi_oe_n(hi_n),.cpu_data(fd),.data_oe_n(doe_n),.rw_pin(RW),.reset_pin(nres),.il_n(ilv),.e_out(e),.q_out(q),.sam_s(s),.hs_n(hs_n),.fs_n(fs_n),.irq_drive(irqd),.firq_drive(firqd),.reset_drive(rstd),.O_sdram_clk(sck),.O_sdram_ras_n(ras),.O_sdram_cas_n(cas),.O_sdram_wen_n(we),.IO_sdram_dq(dq),.O_sdram_addr(sa),.O_sdram_ba(sba),.O_sdram_dqm(sdqm));
 sdram_model ram(sck,ras,cas,we,sa,sba,sdqm,dq);
 assign Ao=A; assign fast=dut.machine.fast_mode;
 // Cycle signature (requirement 8): every bus cycle's address, R/W, data and its length in FPGA clocks, folded into
 // one number. Two builds whose signatures match ran the same cycles with the same timing.
 reg [63:0] sig=0; reg [15:0] len=0; reg [7:0] es=8'hff,dmax=0,omax=0;
 // Timing suite monitors (requirement 8). Cycle length (FPGA clocks, E fall to E fall) per access class, smallest and
 // largest: 0 RAM, 1 ROM, 2 cartridge /CTS, 3 PIA, 4 cartridge /SCS, 5 GIME $FF90-$FFBF, 6 SAM $FFC0-$FFDF,
 // 7 other $FFxx (virtual devices, $FFE0+), excluding idle $FFFF cycles.
 // Interrupts: clocks from /HS fall to the IRQ line (HBORD), /FS fall to IRQ (VBORD), and IRQ-to-IRQ (timer).
 reg [63:0] now=0; always @(posedge clk) now<=now+1;
 // /IL1 (keyboard interrupt input): GKEY holds it low from 300 to 600 ms of simulated time, as a key held down
 wire [2:0] ilv;
`ifdef GKEY
 assign ilv={1'b1,!(now>=64'd34363500 && now<64'd68727000),1'b1};
`else
 assign ilv=3'b111;
`endif
 reg [15:0] cmin[0:7], cmax[0:7]; reg [31:0] ccnt[0:7]; initial for(i=0;i<8;i=i+1) begin cmin[i]=16'hffff; cmax[i]=0; ccnt[i]=0; end
 wire [2:0] cls= (A>=16'hff90&&A<16'hffc0)?3'd5: (A>=16'hffc0&&A<16'hffe0)?3'd6: (sd==0)?3'd1: (sd==1)?3'd2: (sd==2)?3'd3:
   (sd==6)?3'd4: (A>=16'hff00)?3'd7: 3'd0;
 always @(posedge clk) if(Ed&!E&nres&&cyc>2&&!(A==16'hffff)) begin
  if(len+1<cmin[cls]) cmin[cls]<=len+1; if(len+1>cmax[cls]) cmax[cls]<=len+1; ccnt[cls]<=ccnt[cls]+1; end
 reg [63:0] hsf_t=0, fsf_t=0, irq_t=0; reg irqp=0, hsp=1, fsp=1;
 reg [31:0] hb_min=~0, hb_max=0, vb_min=~0, vb_max=0, tm_min=~0, tm_max=0, hb_n=0, vb_n=0, tm_n=0;
 // lead: IRQ to the NEXT sync fall; tm_list: the first timer intervals
 reg [31:0] hl_min=~0, hl_max=0, vl_min=~0, vl_max=0, tm_list[0:7]; reg hwait=0, vwait=0; reg [63:0] irq_h=0, irq_v=0;
 always @(posedge clk) begin
  if(!irqp&irqd&&ien==6'h10) begin hwait<=1; irq_h<=now; end
  else if(hwait&&hsp&!hs_n) begin hwait<=0; if(now-irq_h<hl_min) hl_min<=now-irq_h; if(now-irq_h>hl_max) hl_max<=now-irq_h; end
  if(!irqp&irqd&&ien==6'h08) begin vwait<=1; irq_v<=now; end
  else if(vwait&&fsp&!fs_n) begin vwait<=0; if(now-irq_v<vl_min) vl_min<=now-irq_v; if(now-irq_v>vl_max) vl_max<=now-irq_v; end
  if(!irqp&irqd&&ien==6'h20&&tm_n!=0&&tm_n<9) tm_list[tm_n-1]<=now-irq_t; end
 wire [5:0] ien=dut.machine.registers.irq_enable;
 always @(posedge clk) begin hsp<=hs_n; fsp<=fs_n; irqp<=irqd;
  if(hsp&!hs_n) hsf_t<=now; if(fsp&!fs_n) fsf_t<=now;
  if(!irqp&irqd) begin irq_t<=now;
   if(ien==6'h10) begin hb_n<=hb_n+1; if(now-hsf_t<hb_min) hb_min<=now-hsf_t; if(now-hsf_t>hb_max) hb_max<=now-hsf_t; end
   if(ien==6'h08) begin vb_n<=vb_n+1; if(now-fsf_t<vb_min) vb_min<=now-fsf_t; if(now-fsf_t>vb_max) vb_max<=now-fsf_t; end
   if(ien==6'h20 && tm_n!=0) begin if(now-irq_t<tm_min) tm_min<=now-irq_t; if(now-irq_t>tm_max) tm_max<=now-irq_t; end
   if(ien==6'h20) tm_n<=tm_n+1; end end
 // timer expiries inside the GIME during the timer phase, to compare with the IRQs the CPU saw
 reg [31:0] tm_exp=0; always @(posedge clk) if(ien==6'h20 && dut.machine.registers.timer_expiry) tm_exp<=tm_exp+1;
 `ifdef WDBG
 // Width / mode pass monitor (GTIMING): marker B bursts with marker A low name the phase; while marker A is high,
 // print the first HBORD and VBORD of each phase as time before the next /HS or /FS fall (8 clocks a dot).
 reg [7:0] pa_prev=0; reg [4:0] burst=0, phase_id=0; reg [63:0] last_mb=0, hsf_last=0, fsf_last=0; reg hb_done=0, vb_seen=0; reg [3:0] hb_k=0;
 always @(posedge clk) begin
  pa_prev<=pr[4];   // PIA1 port A ($FF20) is slot 4 here
  if(hsp&!hs_n) hsf_last<=now; if(fsp&!fs_n) fsf_last<=now;
  if(!pa_prev[6]&&pr[4][6]&&!pr[4][7]) begin burst<=(now-last_mb>64'd2000)?5'd1:burst+1'b1; last_mb<=now; end
  if(!pa_prev[7]&&pr[4][7]) begin phase_id<=burst; hb_done<=0; vb_seen<=0; hb_k<=0; end
  if(pr[4][7]&&!irqp&&irqd) begin
   if(ien==6'h10&&hb_k<4) hb_k<=hb_k+1'b1;
   if(ien==6'h10&&!hb_done&&hb_k==3) begin hb_done<=1;   // the 4th: the first may be enable-while-active
     $display("WIDTH %0d vmode=%h vres=%h: HBORD %0d clocks (%0d dots) before /HS fall", phase_id,
       dut.machine.registers.vmode, dut.machine.registers.vres, 64'd7296-(now-hsf_last), (64'd7296-(now-hsf_last))/8); end
   if(ien==6'h08) begin vb_seen<=1;   // both; the first may be enable-while-active
     $display("WIDTH %0d: VBORD %0d clocks before /FS fall", phase_id, 64'd1918848-(now-fsf_last)); end
  end
 end
 `endif
 `ifdef GWIDE
 // GWIDE: for the 4th HBORD and the 2 VBORDs of each setting, time from the IRQ to the next /HS and /FS fall (valid at
 // any line and frame length, 50 Hz included), and the on-screen counts as the program stores them (CNTS $2F00).
 reg gw_hp=0, gw_vp=0; reg [63:0] gw_ht=0, gw_vt=0; reg [3:0] gw_k=0; reg [7:0] gw_hi=0;
 reg gw_irqd=0; reg [63:0] gw_efall=0;
 always @(posedge clk) begin gw_irqd<=irqd; if(Ed&!E) gw_efall<=now; end
 always @(posedge clk) begin
  if(!pa_prev[7]&&pr[4][7]) gw_k<=0;
  if(pr[4][7]&&!irqp&&irqd) begin
   if(ien==6'h10) begin if(gw_k<4) gw_k<=gw_k+1'b1; if(gw_k==3) begin gw_hp<=1; gw_ht<=now; end end
   if(ien==6'h08) begin gw_vp<=1; gw_vt<=now; end
  end
  if(fsp&&!fs_n&&pr[4][7]) $display("GWFS %0d /FS fall %0d clocks after /HS fall vres=%h",phase_id,now-hsf_last,dut.machine.registers.vres);
  if(irqd&&!gw_irqd&&ien==6'h10&&pr[4][7]) $display("GWPH %0d irq pin %0d clocks after the CPU E fall",phase_id,now-gw_efall);
  if(gw_hp&&hsp&&!hs_n) begin gw_hp<=0; $display("GWIDE %0d vmode=%h vres=%h init0=%h: HBORD %0d dots before /HS fall",
    phase_id,dut.machine.registers.vmode,dut.machine.registers.vres,dut.machine.registers.init0,(now-gw_ht)/8); end
  if(gw_vp&&fsp&&!fs_n) begin gw_vp<=0; $display("GWIDE %0d: VBORD %0d clocks (%0d lines) before /FS fall",
    phase_id,now-gw_vt,(now-gw_vt)/7296); end
  if(Ed&!E&nres&&!RW&&A>=16'h0400&&A<16'h0600&&WD!=8'h60) $display("GWSCR %0d %02h",A-16'h0400,WD);
  if(Ed&!E&nres&&!RW&&A>=16'h2f00&&A<16'h2f22) begin
   if(!A[0]) gw_hi<=WD; else $display("GWIDE count P%0d = %04h",(A-16'h2f00)/2+1,{gw_hi,WD}); end
 end
 `endif
 `ifdef GRACEX
 // GRACEX: screen writes (to read each configuration's counts back) and, while marker A is high (calibration),
 // where /IRQ falls against the CPU's E fall
 reg gx_irqd=0; reg [63:0] gx_efall=0;
 always @(posedge clk) begin gx_irqd<=irqd; if(Ed&!E) gx_efall<=now;
  if(Ed&!E&nres&&!RW&&A>=16'h0400&&A<16'h0600&&WD!=8'h60) $display("GWSCR %0d %02h",A-16'h0400,WD);
  if(irqd&&!gx_irqd&&pr[4][7]) $display("GXPH irq pin %0d clocks after the CPU E fall",now-gx_efall);
 end
 `endif
 `ifdef GRACE
 // GRACE: the text screen as the program writes it (non-blank characters), to read the counts back
 always @(posedge clk) if(Ed&!E&nres&&!RW&&A>=16'h0400&&A<16'h0600&&WD!=8'h60) $display("GWSCR %0d %02h",A-16'h0400,WD);
 always @(posedge clk) if(Ed&!E&nres&&!RW&&A>=16'h0600&&A<16'h0700) $display("GWOUT write past the text screen at %h",A);
 // GRACE: for each $FF92 read near an HBORD, where the HBORD flag was set and where /IRQ fell at the pin, in clocks
 // relative to this read's E fall at the CPU (negative = before), and what the read returned
 reg [63:0] gr_set=0, gr_pin=0; reg gr_p4=0, gr_irq=0;
 reg [63:0] gr_rd=0;
 always @(posedge clk) begin
  if(Ed&!E&nres&&RW&&A==16'hff92) gr_rd<=now;
  if(dut.machine.registers.irq_pending[4]&&!gr_p4) $display("GRSET HBORD flag set %0d clocks after the last $FF92 read's E fall",now-gr_rd);
  gr_p4<=dut.machine.registers.irq_pending[4]; gr_irq<=irqd;
  if(dut.machine.registers.irq_pending[4]&&!gr_p4) gr_set<=now;
  if(irqd&&!gr_irq) gr_pin<=now;
  if(Ed&!E&nres&&RW&&A==16'hff92&&now-gr_set<64'd120) $display("GRREAD set %0d pin %0d D4=%0d",
    $signed(gr_set-now),$signed(gr_pin-now),D[4]);
 end
 `endif
 `ifdef GZIO
 // GZIO: each count the program stores (TMP = $2F80-$2F81), with the cycle classes seen so far
 reg [7:0] gz_hi=0;
 always @(posedge clk) if(Ed&!E&nres&&!RW) begin
  if(A==16'h2f80) gz_hi<=WD;
  if(A==16'h2f81) $display("GZIO %0d ms count %04h  RAM %0d-%0d ROM %0d-%0d CTS %0d-%0d PIA %0d-%0d", now/114545, {gz_hi,WD},
    cmin[0],cmax[0],cmin[1],cmax[1],cmin[2],cmax[2],cmin[3],cmax[3]); end
 `endif
 `ifdef GPHASE
 // GPHASE: phase of E against /HS (first E fall after each /HS fall, in clocks) for every video-register write
 reg [63:0] hsl3=0; reg hsp3=1; reg wantE=0; integer lines3=0; reg [7:0] r98=0,r99=0,r90=0;
 always @(posedge clk) begin hsp3<=hs_n;
  if(hsp3&!hs_n) begin hsl3<=now; wantE<=1; lines3<=lines3+1;
    if(lines3>0 && now-hsl3!=7296) $display("GPH %0d ms line %0d clocks (%0d dots)", now/114545, now-hsl3, (now-hsl3)/8); end
  if(wantE&&Ed&!E) begin wantE<=0; if(lines3%200==100) $display("GPH %0d ms FF90=%h FF98=%h FF99=%h: E falls %0d clocks after /HS", now/114545, r90,r98,r99, now-hsl3); end
  if(Ed&!E&nres&&!RW&&A==16'hff98) r98<=WD;
  if(Ed&!E&nres&&!RW&&A==16'hff99) r99<=WD;
  if(Ed&!E&nres&&!RW&&A==16'hff90) r90<=WD;
 end
 `endif
 `ifdef GRASTER
 // GRASTER: when each palette-0 write to white lands, in dots after the last /HS fall (first 600 writes)
 integer rw_n_=0; reg [63:0] hsl=0; reg hsp2=1;
 always @(posedge clk) begin hsp2<=hs_n; if(hsp2&!hs_n) hsl<=now;
  if(Ed&!E&nres&&!RW&&A==16'hffb0&&rw_n_<600) begin rw_n_<=rw_n_+1;
   $display("PALW %0d dots after /HS fall (%0d clocks) wd=%h", (now-hsl)/8, now-hsl, WD); end end
 `endif
 `ifdef GDBG
 integer gdn=0; reg [5:0] pp=0; always @(posedge clk) begin pp<=dut.machine.registers.irq_pending;
  if(ien==6'h38 && dut.machine.fast_mode && gdn<80) begin
   if(!pp[4]&&dut.machine.registers.irq_pending[4]) begin gdn<=gdn+1; $display("%0d HB-SET E=%b A=%h",now,E,A); end
   if(pp[4]&&!dut.machine.registers.irq_pending[4]) begin gdn<=gdn+1; $display("%0d HB-CLR E=%b A=%h RW=%b",now,E,A,RW); end
   if(Ed&!E&&A==16'hff92&&RW&&D!=0) begin gdn<=gdn+1; $display("%0d READ $FF92 D=%h",now,D); end end end
 `endif
 `ifdef TMRDBG
 integer tdn=0; always @(posedge clk) if(ien==6'h20 && tdn<60) begin
  if(dut.machine.registers.timer_expiry) begin
   tdn<=tdn+1; $display("%0d EXPIRE pend=%h irq=%b E=%b A=%h",now,dut.machine.registers.irq_pending,irqd,E,A); end
  if(Ed&!E&&A==16'hff92&&RW) begin tdn<=tdn+1; $display("%0d READ  $FF92 D=%h pend=%h",now,D,dut.machine.registers.irq_pending); end end
 `endif
 task report_timing; begin
  for(i=0;i<8;i=i+1) if(ccnt[i]!=0) $display("cycle class %0d: %0d cycles, length %0d-%0d clocks",i,ccnt[i],cmin[i],cmax[i]);
  $display("HBORD IRQ: %0d, /HS fall to IRQ %0d-%0d clocks, IRQ to next /HS fall %0d-%0d",hb_n,hb_min,hb_max,hl_min,hl_max);
  $display("VBORD IRQ: %0d, /FS fall to IRQ %0d-%0d clocks, IRQ to next /FS fall %0d-%0d",vb_n,vb_min,vb_max,vl_min,vl_max);
  $display("Enables and timer clock select a clock ahead: %0d writes to $FF91-$FF93, %0d changes, %0d differences from the live form",en_live,en_chg,en_err);
  $display("timer IRQ: %0d, interval %0d-%0d clocks; first: %0d %0d %0d %0d %0d %0d %0d %0d",tm_n,tm_min,tm_max,
   tm_list[0],tm_list[1],tm_list[2],tm_list[3],tm_list[4],tm_list[5],tm_list[6],tm_list[7]);
  $display("timer expiries in the GIME during that phase: %0d",tm_exp); end endtask
 // Read-data margin: FPGA clocks between the data on the CPU side last changing and the CPU sampling it, for FPGA-driven
 // reads; smallest seen, for RAM and for $FFxx (GIME, device switch, virtual carts).
 reg [7:0] Dp=0; reg [15:0] stable=0, min_ram=16'hffff, min_io=16'hffff;
 always @(posedge clk) begin Dp<=D; stable<=(D!=Dp)?16'd0:stable+1'b1;
  if(Ed&!E&nres&&RW&&df) begin if(A>=16'hff00) begin if(stable<min_io) min_io<=stable; end else if(stable<min_ram) min_ram<=stable; end end
 always @(posedge clk) if(nres) begin
  // Data-bus drive after E falls (independent review 2026-12-19): the most clocks after the E pad falls that the FPGA
  // still drives D0-D7 (pins enabled) and that the transceiver is still enabled (data_oe_n low).
  if(Ed&!E) es<=0; else if(es!=8'hff) es<=es+1'b1;
  if(nres&&dut.cpu_pin_oen!=8'hff&&!(Ed&!E)&&es<8'd40&&es+1>dmax) dmax<=es+1;
  if(nres&&!doe_n&&!(Ed&!E)&&es<8'd40&&es+1>omax) omax<=es+1;
  if(Ed&!E) begin sig<=(sig<<5)+(sig>>59)+{31'd0,len,A,RW,D}; len<=0; end else len<=len+1'b1;
  if(Ed&!E&&cyc%64'd100000==0&&cyc!=0) begin $display("sig cyc=%0d %h  margin ram=%0d io=%0d  drive after E fall: pins %0d oe %0d clocks",cyc,sig,min_ram,min_io,dmax,omax); report_timing; $display("checks meq=%0d err=%0d flag_err=%0d reg_err=%0d s=%0d/%0d pg=%0d/%0d fast=%0d/%0d tf_err=%0d tm_err=%0d",meq_checks,meq_err,flag_err,reg_err,s_checks,s_err,pg_checks,pg_err,fn_n,fn_err,tf_err,tm_err); end
 end
 // The screen as the core displays it: 512 bytes from the core's own video start address (not a fixed $70400, which
 // hid a wrong $FF9D in GTIMING's first version).
 wire [20:0] vbase={2'b00,dut.machine.effective_screen_base};
 genvar g; generate for(g=0;g<512;g=g+1) begin: sc wire [20:0] va=vbase+g; assign scr[8*g+:8]=ram.mem[va>>2][8*va[1:0]+:8]; end endgenerate
 always @(posedge clk) if(cyc==64'd2400000 && Ed && !E) $writememh("/tmp/mem.hex",ram.mem);
 // The decode flags must equal the address's high byte at every clock (equivalence of the timing restructure).
 integer flag_err=0;
 always @(posedge clk) if(dut.a_hi_ff!=(dut.address[15:8]==8'hff) || dut.a_hi_fe!=(dut.address[15:8]==8'hfe)) begin
  if(flag_err<5) $display("FLAGERR at %0d: address %h ff=%b fe=%b", now, dut.address, dut.a_hi_ff, dut.a_hi_fe);
  flag_err<=flag_err+1; end
 // The memory's registered address-equality flags must equal the full comparisons at every clock (req_eq only
 // while the request is a read, as every use is gated by !cpu_wr).
 integer meq_err=0, meq_checks=0;
 always @(posedge clk) begin
  meq_checks<=meq_checks+1;
  if((!dut.memory.cpu_wr && dut.memory.req_eq!=(dut.memory.request_addr==dut.memory.selected_addr_pipe)) ||
     dut.memory.pend_eq!=(dut.memory.pending_read_addr==dut.memory.selected_addr_pipe) ||
     dut.memory.resp_eq!=(dut.memory.response_addr==dut.memory.selected_addr_pipe) ||
     dut.memory.cr_eq!=(dut.memory.response_addr==dut.memory.cycle_addr) ||
     (!dut.memory.cpu_wr && dut.memory.rc_eq && dut.memory.request_addr!=dut.memory.cycle_addr)) begin
   if(meq_err<5) $display("MEQERR at %0d: req %b/%b pend %b/%b resp %b/%b wr=%b", now,
     dut.memory.req_eq,dut.memory.request_addr==dut.memory.selected_addr_pipe,
     dut.memory.pend_eq,dut.memory.pending_read_addr==dut.memory.selected_addr_pipe,
     dut.memory.resp_eq,dut.memory.response_addr==dut.memory.selected_addr_pipe,dut.memory.cpu_wr);
   meq_err<=meq_err+1; end
 end
 // Registered copies used while a cycle is open must equal the live decode (IDE page and address).
 integer reg_err=0;
 wire live_ide=dut.ide_on && dut.cpu_release && dut.cycle_open && dut.ide_page;
 wire live_ssc=dut.ssc_on && dut.cpu_release && dut.cycle_open && dut.a_hi_ff && (dut.address[7:0]==8'h7d || dut.address[7:0]==8'h7e);
 wire live_dev=dut.cpu_release && dut.cycle_open && dut.a_hi_ff && dut.address[7:0]==8'h8a;
 wire w_bad=dut.machine.registers.e_fall && (dut.machine.registers.w_ff!=dut.a_hi_ff || dut.machine.registers.w_lo!=dut.address[7:0] ||
   dut.machine.registers.w_rw_n!=dut.rw_n || dut.machine.registers.w_gime!=dut.machine.registers.gime_selected);
 always @(posedge clk) if(w_bad || dut.ide_selected!=live_ide || (dut.ENABLE_SSC!=0 && dut.ssc_selected!=live_ssc) || dut.dev_access!=live_dev ||
   (dut.cycle_open && (dut.ide_page_r!=dut.ide_page || dut.ide_addr_r!=dut.address))) begin
  if(reg_err<5) $display("REGERR at %0d: address %h ide_addr_r %h", now, dut.address, dut.ide_addr_r);
  reg_err<=reg_err+1; end
 // S0-S2 from the per-block tables must equal the full ROM decodes at every S0-S2 load.
 integer s_err=0, s_checks=0;
 always @(posedge clk) if(dut.s_load) begin
  s_checks<=s_checks+1;
  if(dut.machine.registers.rom_selected_s!=dut.machine.registers.rom_selected ||
     dut.machine.registers.external_rom_selected_s!=dut.machine.registers.external_rom_selected) begin
   if(s_err<5) $display("SERR at %0d: address %h rom %b/%b ext %b/%b", now, dut.address,
     dut.machine.registers.rom_selected_s,dut.machine.registers.rom_selected,
     dut.machine.registers.external_rom_selected_s,dut.machine.registers.external_rom_selected);
   s_err<=s_err+1; end
 end
 // The RAM address from the per-block page table must equal the full MMU translation while a cycle is open.
 integer pg_err=0, pg_checks=0;
 always @(posedge clk) if(dut.cycle_open) begin
  pg_checks<=pg_checks+1;
  if(dut.machine.registers.ram_address!=dut.machine.registers.ram_address_full) begin
   if(pg_err<5) $display("PGERR at %0d: address %h fast %h full %h", now, dut.address,
     dut.machine.registers.ram_address, dut.machine.registers.ram_address_full);
   pg_err<=pg_err+1; end
 end
 // Turbo fast path: the byte taken on the SDRAM's delivery clock must be the byte the arbiter acknowledges next clock.
 integer fn_err=0, fn_n=0; reg fn_d=0; reg [7:0] fn_b=0;
 always @(posedge clk) begin fn_d<=dut.memory.fast_now; fn_b<=dut.memory.cpu_read_now_data;
  if(dut.memory.fast_now) fn_n<=fn_n+1;
  if(fn_d && (!dut.memory.cpu_ack || dut.memory.cpu_read_value!=fn_b)) begin
   if(fn_err<5) $display("FNERR at %0d: now %h ack %b value %h",now,fn_b,dut.memory.cpu_ack,dut.memory.cpu_read_value); fn_err<=fn_err+1; end end
 // The timing generator's registered threshold flags must equal the live compares at every clock.
 integer tf_err=0;
 wire [5:0] tf_live={dut.machine.timing.t>=dut.machine.timing.T_Q, dut.machine.timing.t>=dut.machine.timing.T_E,
   dut.machine.timing.t>=dut.machine.timing.T_QF, dut.machine.timing.t>=dut.machine.timing.T_EF-1,
   dut.machine.timing.t>=dut.machine.timing.T_LIMIT, dut.machine.timing.t==dut.machine.timing.T_SCAN};
 always @(posedge clk) if(dut.machine.registers.reset_n&&{dut.machine.registers.age[3]||dut.machine.registers.e_fall,dut.machine.registers.age[2]||dut.machine.registers.e_fall,dut.machine.registers.age[1]||dut.machine.registers.e_fall,dut.machine.registers.age[0]||dut.machine.registers.e_fall}!=({4{dut.machine.registers.e_fall}}|(dut.machine.registers.e?{dut.machine.registers.e_age>=9,dut.machine.registers.e_age>=8,dut.machine.registers.e_age>=6,dut.machine.registers.e_age>=5}:4'd0))) begin $display("ERROR: age flags"); $finish; end
 always @(posedge clk) if(dut.machine.timing.both_low!=(!dut.machine.timing.e&&!dut.machine.timing.q)) begin $display("ERROR: both_low is not !e && !q"); $finish; end
 always @(posedge clk) if({dut.machine.timing.ge_q,dut.machine.timing.ge_e,dut.machine.timing.ge_qf,dut.machine.timing.ge_ef,dut.machine.timing.ge_lim,dut.machine.timing.eq_scan}!=tf_live) begin
  if(tf_err<5) $display("TFERR at %0d: t=%0d flags %b live %b",now,dut.machine.timing.t,
    {dut.machine.timing.ge_q,dut.machine.timing.ge_e,dut.machine.timing.ge_qf,dut.machine.timing.ge_ef,dut.machine.timing.ge_lim,dut.machine.timing.eq_scan},tf_live);
  tf_err<=tf_err+1; end
 // Flags lost in the clear after a $FF92/$FF93 read, by source (bit 5 timer, 4 HBORD, 3 VBORD, 2 serial, 1 keyboard, 0 cartridge)
 integer lost[0:5]; integer lk; initial for(lk=0;lk<6;lk=lk+1) lost[lk]=0;
 wire [5:0] lostb=((dut.machine.registers.rd92||dut.machine.registers.clr92!=0)?dut.machine.registers.irq_set:6'd0)|((dut.machine.registers.rd93||dut.machine.registers.clr93!=0)?dut.machine.registers.firq_set:6'd0);
 always @(posedge clk) for(lk=0;lk<6;lk=lk+1) if(lostb[lk]) begin lost[lk]<=lost[lk]+1; if(lk!=4) $display("LOST source bit %0d at %0d",lk,now); end
 // The timer's clock select and the interrupt enables, taken a clock ahead, must equal their live forms at every clock.
 integer en_err=0,en_live=0,en_chg=0; reg [12:0] en_p=0; wire [12:0] en_q={dut.machine.registers.tins,dut.machine.registers.irq_en,dut.machine.registers.firq_en};
 always @(posedge clk) if(nres) begin en_p<=en_q; if(en_q!==en_p) en_chg<=en_chg+1;
  if((|dut.machine.registers.w_at[1+:3]) && Ed&!E) en_live<=en_live+1;
  if(en_q!=={dut.machine.registers.tins_live,dut.machine.registers.irq_en_live,dut.machine.registers.firq_en_live} ||
     (dut.machine.registers.wr91 && dut.machine.registers.d5_r!==dut.machine.registers.cpu_data[5])) begin en_err<=en_err+1;
   if(en_err<5) $display("ENERR at %0d: tins/irq/firq enables %h live %h",now,en_q,{dut.machine.registers.tins_live,dut.machine.registers.irq_en_live,dut.machine.registers.firq_en_live}); end end
 // Timer: the write data must be unchanged over the clock before each register write's E fall (n94_zero relies on it).
 integer tm_err=0; reg [7:0] cd_prev=0;
 always @(posedge clk) begin cd_prev<=dut.machine.registers.cpu_data;
  if(dut.machine.registers.e_fall && !dut.machine.registers.w_rw_n && dut.machine.registers.cpu_data!=cd_prev) begin
   if(tm_err<5) $display("TMERR at %0d: data %h prev %h",now,dut.machine.registers.cpu_data,cd_prev); tm_err<=tm_err+1; end
  // The 279 ns timer step formed a clock ahead (step_r, div_rst) must equal its live form at every clock.
  if((dut.machine.registers.step_r && !dut.machine.registers.div_rst) !== (dut.machine.registers.tins && dut.machine.registers.timer_divider==13'd1 &&
     dut.machine.registers.mt_cnt==3'd3 && !dut.machine.registers.master_tick)) begin
   if(tm_err<5) $display("TMERR at %0d: timer step %b live %b",now,dut.machine.registers.step_r && !dut.machine.registers.div_rst,
     dut.machine.registers.timer_divider==13'd1 && dut.machine.registers.mt_cnt==3'd3); tm_err<=tm_err+1; end
  if(dut.machine.registers.step_r && !dut.machine.registers.div_rst) tstep_n<=tstep_n+1;
 end
 integer tstep_n=0;
 always @(posedge clk) if(Ed&!E&&cyc%64'd100000==0&&cyc!=0) $display("timer steps (279 ns) so far %0d",tstep_n);
 // VBORD phase (GRACEX calibration's measure): /IRQ drive rising for a VBORD, in clocks after the previous E fall.
 reg [5:0] ph_pend=0; reg vb_new=0; reg vb_irqd=0; reg [63:0] vb_efall=0;
 always @(posedge clk) begin vb_irqd<=irqd; if(Ed&!E) vb_efall<=now; end
 always @(posedge clk) begin ph_pend<=dut.machine.registers.irq_pending;
  if(dut.machine.registers.irq_pending[3]&&!ph_pend[3]) vb_new<=1;
  if(irqd&&!vb_irqd&&vb_new) vb_new<=0;
  if(irqd&&!vb_irqd&&ien==6'h10)
   $display("HBPH /IRQ %0d clocks (%0.0f ns) after the E fall, fast=%0d turbo=%0d",now-vb_efall,(now-vb_efall)*8.7302,
     dut.machine.registers.fast_mode,dut.machine.timing.turbo_active);
  if(irqd&&!vb_irqd&&ien==6'h08)
   $display("VBPH /IRQ %0d clocks (%0.0f ns) after the E fall, fast=%0d turbo=%0d",now-vb_efall,(now-vb_efall)*8.7302,
     dut.machine.registers.fast_mode,dut.machine.timing.turbo_active); end
endmodule
