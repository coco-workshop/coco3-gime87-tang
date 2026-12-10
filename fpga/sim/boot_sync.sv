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
 // Speed test stub (requirement 8), done the way a program does it: the reset vector points at a cartridge ROM at
 // $C410 (via /CTS; every other cartridge read stays $FF). It sets the speed, reads the FPGA-driven registers ($FFA0-
 // $FFBF, $FF92, then the $FFF0 knock and two reads), and jumps to BASIC's reset code ($8C1B). The CoCo 3's internal
 // ROM has no free bytes. (A Verilator 'force' on the speed register was accepted but not applied.)
 //   C410 86 nn LDA #nn ; C412 B7 FF D8/D9 STA $FFD8/$FFD9 ; C415 8E FF A0 LDX #$FFA0 ; C418 A6 80 LDA ,X+
 //   C41A 8C FF C0 CMPX #$FFC0 ; C41D 26 F9 BNE $C418 ; C41F B6 FF 92 LDA $FF92 ; C422 86 47 LDA #$47
 //   C424 B7 FF F0 STA $FFF0 ; C427 86 54 LDA #$54 ; C429 B7 FF F0 STA $FFF0 ; C42C B6 FF F0 LDA $FFF0 (setting)
 //   C42F B6 FF F0 LDA $FFF0 (ID) ; C432 7E 8C 1B JMP $8C1B
`ifdef TURBO
 localparam [7:0] SPD_A=8'h5a, SPD_REG=8'hd9;   // 2.86 MHz turbo
`elsif FAST
 localparam [7:0] SPD_A=8'h00, SPD_REG=8'hd9;   // 1.79 MHz
`else
 localparam [7:0] SPD_A=8'h00, SPD_REG=8'hd8;   // 0.89 MHz
`endif
 wire [8*37-1:0] stub={8'h86,SPD_A,8'hb7,8'hff,SPD_REG,8'h8e,8'hff,8'ha0,8'ha6,8'h80,8'h8c,8'hff,8'hc0,8'h26,8'hf9,
  8'hb6,8'hff,8'h92,8'h86,8'h47,8'hb7,8'hff,8'hf0,8'h86,8'h54,8'hb7,8'hff,8'hf0,8'hb6,8'hff,8'hf0,8'hb6,8'hff,8'hf0,
  8'h7e,8'h8c,8'h1b};
 wire [15:0] co=A-16'hc410;
 wire [7:0] cart=(A>=16'hc410 && A<16'hc435) ? stub[8*(36-co)+:8] : 8'hff;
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
 gime_tang_top #(.RESET_HOLD_CYCLES(2000)) dut(.clkin(clk),.s1(1'b0),.mp(mp),.mp_lo_oe_n(lo_n),.mp_hi_oe_n(hi_n),.cpu_data(fd),.data_oe_n(doe_n),.rw_pin(RW),.reset_pin(nres),.il_n(3'b111),.e_out(e),.q_out(q),.sam_s(s),.hs_n(hs_n),.fs_n(fs_n),.irq_drive(irqd),.firq_drive(firqd),.reset_drive(rstd),.O_sdram_clk(sck),.O_sdram_ras_n(ras),.O_sdram_cas_n(cas),.O_sdram_wen_n(we),.IO_sdram_dq(dq),.O_sdram_addr(sa),.O_sdram_ba(sba),.O_sdram_dqm(sdqm));
 sdram_model ram(sck,ras,cas,we,sa,sba,sdqm,dq);
 assign Ao=A; assign fast=dut.machine.fast_mode;
 // Cycle signature (requirement 8): every bus cycle's address, R/W, data and its length in FPGA clocks, folded into
 // one number. Two builds whose signatures match ran the same cycles with the same timing.
 reg [63:0] sig=0; reg [15:0] len=0;
 // Read-data margin: FPGA clocks between the data on the CPU side last changing and the CPU sampling it, for FPGA-driven
 // reads; smallest seen, for RAM and for $FFxx (GIME, device switch, virtual carts).
 reg [7:0] Dp=0; reg [15:0] stable=0, min_ram=16'hffff, min_io=16'hffff;
 always @(posedge clk) begin Dp<=D; stable<=(D!=Dp)?16'd0:stable+1'b1;
  if(Ed&!E&nres&&RW&&df) begin if(A>=16'hff00) begin if(stable<min_io) min_io<=stable; end else if(stable<min_ram) min_ram<=stable; end end
 always @(posedge clk) if(nres) begin
  if(Ed&!E) begin sig<=(sig<<5)+(sig>>59)+{31'd0,len,A,RW,D}; len<=0; end else len<=len+1'b1;
  if(Ed&!E&&cyc%64'd100000==0&&cyc!=0) $display("sig cyc=%0d %h  margin ram=%0d io=%0d",cyc,sig,min_ram,min_io);
 end
 genvar g; generate for(g=0;g<512;g=g+1) assign scr[8*g+:8]=ram.mem[(21'h70400+g)>>2][8*(g%4)+:8]; endgenerate
 always @(posedge clk) if(cyc==64'd2400000 && Ed && !E) $writememh("/tmp/mem.hex",ram.mem);
endmodule
