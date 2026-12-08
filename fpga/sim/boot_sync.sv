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
 reg [7:0] rom[0:32767]; initial $readmemh("/tmp/coco3.hex",rom);
 reg [7:0] WD=0; always @(posedge clk) if(E) WD<=cdo;
 wire [2:0] pa={A[5],A[1:0]}; reg [7:0] pq; reg [2:0] sd,sd1,sd2; always @(posedge clk) begin sd1<=s; sd2<=sd1; sd<=sd2; end
 always @* begin pq=8'hff; if(pa[0]) pq=pr[pa]&8'h3f; if(pa==3) pq[7]=fsf; if(pa==1) pq[7]=hsf; if(!pa[0]) pq=pr[{pa[2:1],1'b1}][2]?((pr[pa]&dr[pa])|~dr[pa]):dr[pa]; end
 wire df=!doe_n&&RW; wire drom=sd==0; wire dpia=sd==2&&RW&&(E||Ed);
 always @* D = !RW?WD: df?fd: drom?rom[A[14:0]]: dpia?pq:8'hff;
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
 genvar g; generate for(g=0;g<512;g=g+1) assign scr[8*g+:8]=ram.mem[(21'h70400+g)>>2][8*(g%4)+:8]; endgenerate
 always @(posedge clk) if(cyc==64'd2400000 && Ed && !E) $writememh("/tmp/mem.hex",ram.mem);
endmodule
