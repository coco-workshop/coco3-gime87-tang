// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`ifndef TR
`define TR 0
`endif
// Fast whole-machine boot check (Verilator, one 108 MHz clock, bus delays in clocks).
module CLK108(output clkout,output lock,output clkoutp,input reset,clkin); assign clkout=clkin; assign clkoutp=~clkin; assign lock=!reset; endmodule
module CLK270(output clkout,output lock,output clkoutd,input reset,clkin); reg [1:0] d=0; always @(posedge clkin) d<=d+1; assign clkoutd=d[1]; assign clkout=0; assign lock=!reset; endmodule
module pic(input clk, output reg [31:0] xerr, output reg [31:0] cont, output reg [63:0] cyc, output [15:0] Ao, output fast, output [15:0] Ao2, input [63:0] kb, input pwe, input [22:0] pa_, input [7:0] pd, input [22:0] rda, output [7:0] rdd, output pclk, output [9:0] px, output [9:0] py, output [23:0] prgb, output gk);
 wire e,q; wire [2:0] s; wire hs_n,fs_n,irqd,firqd,rstd,lo_n,hi_n,doe_n; wire [7:0] fd; wire [31:0] dq; wire [10:0] sa; wire [1:0] sba; wire [3:0] sdqm; wire sck,ras,cas,we;
 reg [2:0] ep=0,qp=0; always @(posedge clk) begin ep<={ep[1:0],e}; qp<={qp[1:0],q}; end
 wire E=ep[1],Q=qp[1]; reg Ed=0,Qd=0; always @(posedge clk) begin Ed<=E; Qd<=Q; end
 wire fall=Ed&!E;
 wire nhalt,nnmi; // the disk controller's, or neither
 wire [15:0] ca; wire crw; wire [7:0] cdo; reg [15:0] A=0; reg RW=1; reg [7:0] D; reg [3:0] dl=0;
 reg [20:0] por=0; always @(posedge clk) if(!por[12]) por<=por+1;
 wire nres=por[12]&!rstd; reg fsf=0,hsf=0; reg [7:0] pr[0:7]; reg [7:0] dr[0:7];
 wire nirq=!(irqd|(fsf&pr[3][0])|(hsf&pr[1][0]));
 mc6809i cpu(.D(D),.DOut(cdo),.ADDR(ca),.RnW(crw),.E(E),.Q(Q),.BS(),.BA(),.nIRQ(nirq),.nFIRQ(!firqd),.nNMI(nnmi),.AVMA(),.BUSY(),.LIC(),.nHALT(nhalt),.nRESET(nres),.nDMABREQ(1'b1));
 always @(posedge clk) begin if(fall) dl<=11; else if(dl!=0) dl<=dl-1; if(dl==1) begin A<=ca; RW<=crw; end end
 reg [7:0] rom[0:32767]; initial $readmemh("/tmp/coco3.hex",rom);
 reg [7:0] WD=0; always @(posedge clk) if(E) WD<=cdo;
 reg [7:0] krow; integer kc; always @* begin krow=0; for(kc=0;kc<8;kc=kc+1) if(!(pr[2][kc]&dr[2][kc])) krow=krow|kb[8*kc+:8]; end
 wire [2:0] pa={A[5],A[1:0]}; reg [7:0] pq; reg [2:0] sd,sd1,sd2; always @(posedge clk) begin sd1<=s; sd2<=sd1; sd<=sd2; end
 always @* begin pq=8'hff; if(pa[0]) pq=pr[pa]&8'h3f; if(pa==3) pq[7]=fsf; if(pa==1) pq[7]=hsf; if(!pa[0]) pq=pr[{pa[2:1],1'b1}][2]?((pr[pa]&dr[pa])|~dr[pa]):dr[pa]; if(pa==0&&pr[1][2]) pq={1'b1,~krow[6:0]}; end
 wire df=!doe_n&&RW; wire drom=sd==0; wire dpia=sd==2&&RW&&(E||Ed);
`ifdef DISKSIM   // a disk controller with Disk BASIC's ROM and one disk: +disk=<image as hex bytes>
 reg [7:0] cart[0:8191]; initial $readmemh("/tmp/disk11.hex",cart); wire [7:0] fq; wire dcart=sd==1&&RW, ddisk=sd==6&&RW&&(E||Ed);
 fdc_sim fdc(.clk(clk),.fall(fall&&nres),.sel(sd==6&&A[7:4]==4),.rw(RW),.a(A),.wd(WD),.q(fq),.nhalt(nhalt),.nnmi(nnmi));
`else
 reg [7:0] cart[0:0]; wire [7:0] fq=8'hff; wire dcart=0,ddisk=0; assign nhalt=1, nnmi=1;
`endif
 always @* D = !RW?WD: df?fd: drom?rom[A[14:0]]: dpia?pq: ddisk?fq: dcart?cart[A[12:0]]:8'hff;
 assign fd=(!doe_n&&!RW)?WD:8'hzz;
 wire [7:0] mp=!hi_n?A[15:8]:A[7:0]; reg fsd=1,hsd=1; integer i;
 always @(posedge clk) begin fsd<=fs_n; hsd<=hs_n; if(fsd&!fs_n) fsf<=1; if(hsd&!hs_n) hsf<=1;
  if(nres&&((!RW)+df+drom+dpia>1)) cont<=cont+1;
  if(Ed&!E&nres&&cyc<`TR) $display("%0d A=%h %s D=%h S=%0d wd=%h i0=%h pa=%h sd=%0d dr2=%h pr2=%h pr3=%h",cyc,A,RW?"R":"W",D,s,dut.cpu_write_data,dut.machine.registers.init0,dut.cpu_mem_addr,sd,dr[2],pr[2],pr[3]);
  if(Ed&!E&nres) begin cyc<=cyc+1; if(dut.address!=A||dut.rw_n!=RW) xerr<=xerr+1; if(RW&&A<16'hff00&&!df&&!drom&&sd!=1) xerr<=xerr+32'h10000;
   if(sd==2) begin if(!RW) begin if(pa[0]||!pr[{pa[2:1],1'b1}][2]&&0) pr[pa]<=WD; else if(pr[{pa[2:1],1'b1}][2]) pr[pa]<=WD; else dr[pa]<=WD; end
    else begin if(pa==2) fsf<=0; if(pa==0) hsf<=0; end end end end
 gime_tang_top #(.RESET_HOLD_CYCLES(2000)) dut(.clkin(clk),.s1(1'b0),.mp(mp),.mp_lo_oe_n(lo_n),.mp_hi_oe_n(hi_n),.cpu_data(fd),.data_oe_n(doe_n),.rw_pin(RW),.reset_pin(nres),.il_n(3'b111),.e_out(e),.q_out(q),.sam_s(s),.hs_n(hs_n),.fs_n(fs_n),.irq_drive(irqd),.firq_drive(firqd),.reset_drive(rstd),.O_sdram_clk(sck),.O_sdram_ras_n(ras),.O_sdram_cas_n(cas),.O_sdram_wen_n(we),.IO_sdram_dq(dq),.O_sdram_addr(sa),.O_sdram_ba(sba),.O_sdram_dqm(sdqm));
 sdram_model ram(sck,ras,cas,we,sa,sba,sdqm,dq);
 assign Ao=A; assign fast=dut.machine.fast_mode;
 always @(posedge sck) if(pwe) ram.mem[pa_>>2][8*pa_[1:0]+:8]<=pd;
 assign rdd=ram.mem[rda>>2][8*rda[1:0]+:8];
 assign pclk=dut.hdmi_output.pixel_clk; assign px=dut.hdmi_output.x; assign py=dut.hdmi_output.y; assign prgb=dut.hdmi_output.rgb; assign Ao2=A; assign gk=irqd;
 integer ce=0,lastn=0; reg fso=1; reg [31:0] nl=0; reg hso=1; integer lines=0;
 always @(posedge clk) begin fso<=fs_n; hso<=hs_n; if(Ed&!E) ce<=ce+1; if(hso&!hs_n) lines<=lines+1;
  if(fso&!fs_n) begin if(ce!=lastn) $display("field: %0d E cycles, %0d lines, compat=%b fast=%b HDMI at x=%0d y=%0d",ce,lines,dut.machine.compatibility_mode,fast,px,py); lastn<=ce; ce<=0; lines<=0; end end
 // turbo statistics: cycle lengths and read-data setup at the bus, in clocks
 reg [7:0] Dl=0; integer since=0,clen=0,smin=999,n40=0,nmid=0,n64=0,nlong=0,nt=0; reg dfl=0; wire tb=dut.turbo_active;
 always @(posedge clk) begin Dl<=D; dfl<=df; if(D!=Dl||df!=dfl) since<=0; else since<=since+1; clen<=clen+1;
  if(Ed&!E) begin clen<=1; if(tb) begin nt<=nt+1; if(clen<=40) n40<=n40+1; else if(clen<64) nmid<=nmid+1; else if(clen==64) n64<=n64+1; else nlong<=nlong+1;
    if(RW&&dfl&&since<smin) smin<=since;
    if(nt%300000==299999) $display("turbo: 40clk %0d, 41-63 %0d, 64 %0d, longer %0d, min read setup %0d clk",n40,nmid,n64,nlong,smin); end end end
 // Read-data margin as in boot_sync.sv, here with the real renderer's SDRAM fetches running: FPGA clocks between the
 // data on the CPU side last changing and the CPU sampling it, smallest seen, for RAM and $FFxx; printed every 60 fields
 // and reset then, with the speed in force.
 reg [7:0] Dm=0; reg [15:0] mstable=0, mmin_ram=16'hffff, mmin_io=16'hffff; integer mfields=0;
 always @(posedge clk) begin Dm<=D; mstable<=(D!=Dm)?16'd0:mstable+1'b1;
  if(Ed&!E&nres&&RW&&df) begin if(A>=16'hff00) begin if(mstable<mmin_io) mmin_io<=mstable; end else if(mstable<mmin_ram) mmin_ram<=mstable; end
  if(fso&!fs_n) begin mfields<=mfields+1;
   if(mfields%60==59) begin $display("margin: ram %0d io %0d clocks (fast=%b turbo=%b)",mmin_ram,mmin_io,dut.machine.fast_mode,dut.turbo_active);
    mmin_ram<=16'hffff; mmin_io<=16'hffff; end end end
 // Turbo cycle lengths for FPGA RAM cycles only (S=7, below $FF00), with the renderer running: shortest, longest and how
 // many exceed 45 clocks (the longest seen without video in boot_sync.sv). Printed with the margin line.
 integer rl=0,rmin=999,rmax=0,rover=0,rcnt=0;
 always @(posedge clk) begin rl<=rl+1;
  if(Ed&!E) begin rl<=1;
   if(nres&&dut.turbo_active&&sd==7&&A<16'hff00) begin rcnt<=rcnt+1; if(rl<rmin) rmin<=rl; if(rl>rmax) rmax<=rl; if(rl>40) rover<=rover+1; end end
  if(fso&!fs_n&&mfields%60==59&&rcnt!=0) $display("turbo RAM cycles: %0d, length %0d-%0d clocks, %0d over 40",rcnt,rmin,rmax,rover); end
 // Turbo RAM reads: when the read data is first ready, in clocks after E fell, and a per-clock trace of the slowest
 // cycle so far (arbiter state and owner, CPU request, write-queue depth, video request), to see what delays it.
 integer tt=0, tready=-1, worst=0, hist[0:79], hk; reg [15:0] tr[0:79];
 initial for(hk=0;hk<80;hk=hk+1) hist[hk]=0;
 wire [15:0] trnow={dut.memory.arbiter.state,dut.memory.arbiter.owner,dut.memory.cpu_req,dut.memory.cpu_wr,
   dut.memory.write_count[3:0],dut.memory.arbiter.video_req,dut.memory.arbiter.refresh,dut.address_valid,dut.memory_data_oe,1'b0};
 always @(posedge clk) begin
  tt<=tt+1; if(tt<80) tr[tt]<=trnow;
  if(tready<0 && dut.memory_data_oe && dut.cycle_open && tt>2) tready<=tt;
  if(Ed&!E) begin tt<=1; tready<=-1;
   if(nres&&dut.turbo_active&&RW&&sd==7&&A<16'hff00&&tready>=0) begin
    if(tready<80) hist[tready]<=hist[tready]+1;
    if(tready>worst) begin worst<=tready;
     $display("TRD new worst: ready at t=%0d (A=%h)",tready,A);
     for(hk=0;hk<48;hk=hk+1) $display("TRD t=%0d st=%0d own=%0d req=%b wr=%b wq=%0d vreq=%b ref=%b av=%b oe=%b",hk,
      tr[hk][15:13],tr[hk][12:11],tr[hk][10],tr[hk][9],tr[hk][8:5],tr[hk][4],tr[hk][3],tr[hk][2],tr[hk][1]); end end end
  if(fso&!fs_n&&mfields%60==59) begin $write("TRD hist:"); for(hk=0;hk<80;hk=hk+1) if(hist[hk]!=0) $write(" %0d:%0d",hk,hist[hk]); $display(""); end
 end
 integer slot_err=0;
 // Picture reads that came too late for their place in the line (gime_beam_video.v): none may.
`ifndef OLD_RENDERER
 always @(posedge clk) if(fso&!fs_n&&mfields%60==59) $display("checks: picture reads too late %0d, slot errors %0d",dut.machine.beam.late,slot_err);
`endif
 // Turbo write-first relies on the background slot being closed on every turbo E fall (coco3_memory.v).
 
 always @(posedge clk) if(dut.turbo_active && dut.memory.e_fall && dut.memory.video_slot_count!=0) begin
  if(slot_err<5) $display("SLOTERR at cyc %0d: slot count %0d on a turbo E fall", cyc, dut.memory.video_slot_count); slot_err<=slot_err+1; end
`ifdef OLD_RENDERER
 // The renderer's registered artifact decision must equal the live one where it is used (end of a fill line).
 integer art_err=0, art_n=0;
 always @(posedge clk) if(dut.machine.scanlines.state==dut.machine.scanlines.WRITE_PIXEL &&
   dut.machine.scanlines.out_x==dut.machine.scanlines.CANONICAL_WIDTH-1) begin art_n<=art_n+1;
  if(dut.machine.scanlines.artifact_active_r!=dut.machine.scanlines.artifact_active) begin
   if(art_err<5) $display("ARTERR at cyc %0d",cyc); art_err<=art_err+1; end end
 always @(posedge clk) if(fso&!fs_n&&mfields%60==59) $display("checks: artifact %0d/%0d errors, slot errors %0d",art_n,art_err,slot_err);
`endif
 // write_nonempty must equal write_count!=0 at every clock (coco3_memory.v).
 integer wne_err=0;
 always @(posedge clk) if(dut.memory.write_nonempty !== (dut.memory.write_count!=0)) begin
  if(wne_err<5) $display("WNEERR at cyc %0d: write_nonempty %0d write_count %0d",cyc,dut.memory.write_nonempty,dut.memory.write_count); wne_err<=wne_err+1; end
 always @(posedge clk) if(fso&!fs_n&&mfields%60==59) $display("checks: write_nonempty errors %0d",wne_err);
 // Text blink (GBLINK): timer expiries and time between blink changes. One line per change up to 12 a field, and the
 // changes and expiries of every 60 fields.
 integer bl_t=0, bl_exp=0, bl_n=0, bl_f=0, bl_nx=0; reg bl_d=0; integer bl_last=0;
 wire bl_expiry=dut.machine.registers.timer_expiry;
 always @(posedge clk) begin bl_t<=bl_t+1; bl_d<=dut.machine.text_blink;
  if(bl_expiry) begin bl_exp<=bl_exp+1; bl_nx<=bl_nx+1; end
  if(bl_d!=dut.machine.text_blink) begin bl_n<=bl_n+1; bl_f<=bl_f+1; bl_last<=bl_t; bl_exp<=bl_expiry;
   if(bl_f<12 && bl_n<400) $display("BLINK %0d after %0d expiries, %0d us",dut.machine.text_blink,bl_exp,(bl_t-bl_last)/115); end
  if(fso&!fs_n) begin bl_f<=0; if(mfields%60==59) begin $display("BLINK 60 fields: %0d changes, %0d expiries",bl_n,bl_nx); bl_n<=0; bl_nx<=0; end end end
`ifdef OLD_RENDERER
 // Palette-access mark: a palette change the replay sees must come with the access pulse on the same clock, and a
 // write access that changes its entry must show as a change there (alignment of replay_acc3 and replay_changed3).
 integer pacc_err=0, pacc_n=0;
 always @(posedge clk) begin
  if(dut.machine.scanlines.replay_acc3) pacc_n<=pacc_n+1;
  if((dut.machine.scanlines.replay_changed3 && dut.machine.scanlines.replay_idx3!=5'd16 && !dut.machine.scanlines.replay_acc3) ||
     (dut.machine.scanlines.replay_acc3 && dut.machine.scanlines.replay_changed3 &&
      dut.machine.scanlines.replay_idx3!={1'b0,dut.machine.scanlines.replay_acci3})) begin
   if(pacc_err<5) $display("PACCERR at cyc %0d",cyc); pacc_err<=pacc_err+1; end end
 always @(posedge clk) if(fso&!fs_n&&mfields%60==59) $display("checks: palette accesses %0d, alignment errors %0d",pacc_n,pacc_err);
`endif
 // S0-S2 decode: the registered low-address-byte terms must equal the live compares at every S0-S2 load.
 integer slo_err=0, slo_n=0;
 always @(posedge clk) if(dut.s_load && dut.cpu_release) begin slo_n<=slo_n+1;
  if(dut.idle_cycle_s!==dut.idle_cycle || dut.ide_s_pad!==dut.ide_s ||
     dut.machine.registers.rom_selected_s_pad!==dut.machine.registers.rom_selected_s ||
     dut.machine.registers.s_lo_pia!==(dut.machine.registers.lo[7:6]==2'b00) ||
     dut.machine.registers.s_lo_scs!==(dut.machine.registers.lo[7:5]==3'b010)) begin
   if(slo_err<5) $display("SLOERR at cyc %0d addr %h",cyc,dut.address); slo_err<=slo_err+1; end end
 always @(posedge clk) if(fso&!fs_n&&mfields%60==59) $display("checks: S0-S2 low-byte terms %0d loads, %0d errors",slo_n,slo_err);
`ifdef OLD_RENDERER
 // Fill timing: per row, fill start/end and HDMI display start (clocks); every row must be filled before HDMI shows it.
 integer ft=0, fs_t[0:255], fe_t[0:255], fdur_max=0, fmarg_min=1<<30; reg [19:0] st_d=20'd1; reg [7:0] hy_d=0; reg hv_d=0;
 reg [9:0] fs_hx[0:255]; reg [8:0] fs_ln[0:255]; integer refills=0, fill_err=0; integer fteq_err=0, fteq_changes=0; reg ft_eq_d=1;   // ft_eq vs the live fill_y==take_y
 always @(posedge clk) begin ft<=ft+1; st_d<=dut.machine.scanlines.state; hv_d<=dut.machine.scanlines.hd_v_s; hy_d<=dut.machine.scanlines.hd_y_s;
  if(st_d==dut.machine.scanlines.IDLE && dut.machine.scanlines.state!=dut.machine.scanlines.IDLE) begin fs_t[dut.machine.scanlines.h_pending_y]<=ft;
    fs_hx[dut.machine.scanlines.h_pending_y]<=dut.machine.raster_hx; fs_ln[dut.machine.scanlines.h_pending_y]<=dut.machine.raster_line; end
  if(st_d!=dut.machine.scanlines.IDLE && dut.machine.scanlines.state==dut.machine.scanlines.IDLE) begin fe_t[dut.machine.scanlines.fill_y]<=ft;
    if(ft-fs_t[dut.machine.scanlines.fill_y]>fdur_max) fdur_max<=ft-fs_t[dut.machine.scanlines.fill_y]; end
  if(dut.machine.scanlines.state==dut.machine.scanlines.ROW_ADDRESS && st_d!=dut.machine.scanlines.DIVIDE_ROW && st_d!=dut.machine.scanlines.ROW_ADDRESS) refills<=refills+1;
  if(dut.machine.scanlines.hd_v_s && (!hv_d || dut.machine.scanlines.hd_y_s!=hy_d) &&
     ((dut.machine.scanlines.state!=dut.machine.scanlines.IDLE && dut.machine.scanlines.fill_y==dut.machine.scanlines.hd_y_s) || fe_t[dut.machine.scanlines.hd_y_s]<fs_t[dut.machine.scanlines.hd_y_s])) begin
    if(fill_err<5) $display("FILLERR row %0d displayed before its fill ended",dut.machine.scanlines.hd_y_s); fill_err<=fill_err+1; end
  if(dut.machine.scanlines.hd_v_s && (!hv_d || dut.machine.scanlines.hd_y_s!=hy_d)) begin
    if(ft-fe_t[dut.machine.scanlines.hd_y_s]<fmarg_min) fmarg_min<=ft-fe_t[dut.machine.scanlines.hd_y_s];
    if(dut.machine.scanlines.hd_y_s<=8'd2||dut.machine.scanlines.hd_y_s==8'd40) $display("FILLT row%0d fill start line %0d hx %0d, dur %0d clk, display start %0d clk after fill start (raster line %0d hx %0d)",
      dut.machine.scanlines.hd_y_s,fs_ln[dut.machine.scanlines.hd_y_s],fs_hx[dut.machine.scanlines.hd_y_s],fe_t[dut.machine.scanlines.hd_y_s]-fs_t[dut.machine.scanlines.hd_y_s],ft-fs_t[dut.machine.scanlines.hd_y_s],dut.machine.raster_line,dut.machine.raster_hx); end
  if(dut.machine.scanlines.ft_eq !== (dut.machine.scanlines.fill_y==dut.machine.scanlines.take_y)) begin
    if(fteq_err<5) $display("FTEQ ft_eq %0d but fill_y %0d take_y %0d",dut.machine.scanlines.ft_eq,dut.machine.scanlines.fill_y,dut.machine.scanlines.take_y); fteq_err<=fteq_err+1; end
  if(dut.machine.scanlines.ft_eq !== ft_eq_d) fteq_changes<=fteq_changes+1; ft_eq_d<=dut.machine.scanlines.ft_eq;
  if(fso&!fs_n) begin $display("FILLT frame: longest fill %0d clk, least fill-end to display %0d clk, refills %0d, display-before-fill errors %0d, ft_eq errors %0d (changes %0d)",fdur_max,fmarg_min,refills,fill_err,fteq_err,fteq_changes); refills<=0; fdur_max<=0; fmarg_min<=1<<30; end
 end
`endif
endmodule
