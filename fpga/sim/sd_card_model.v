// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
`timescale 1ns/1ps
// SD card in SPI mode for simulation: an SDHC card (v2, block addressing) that answers CMD0, CMD8, CMD55/ACMD41
// (busy once, then ready), CMD58 (OCR with CCS), CMD16, CMD17 (read one block) and CMD24 (write one block).
// SPI mode 0: MOSI sampled on SCLK rising, MISO changes on SCLK falling. Unwritten sectors read as pattern(s,i);
// written sectors (any sector number, up to 16 different ones) read back what was written.
module sd_card_model(input sclk, input mosi, input cs_n, output miso);
 function [7:0] pattern(input [31:0] s, input integer i); pattern = (s*7 + i*3 + (i>>8)) & 8'hff; endfunction
 function [15:0] crc16(input [15:0] c, input [7:0] b); integer t; begin   // SD data CRC: x^16+x^12+x^5+1, MSB first
   crc16=c; for (t=7;t>=0;t=t-1) crc16 = (crc16[15]^b[t]) ? {crc16[14:0],1'b0}^16'h1021 : {crc16[14:0],1'b0}; end endfunction
 reg [15:0] crc; reg [7:0] db;
 reg [7:0] q [0:1023]; integer qh=0, qt=0;          // bytes queued for the host
 task put(input [7:0] b); begin q[qt]=b; qt=(qt+1)%1024; end endtask
 reg [7:0] out=8'hff, in=0; integer bits=0;
 assign miso = cs_n ? 1'b1 : out[7];
 reg [7:0] cmd [0:5]; integer cn=0; reg app=0; integer acmd41_tries=0;
 // write state
 integer wstate=0, wcount=0; reg [31:0] wsector=0; reg [7:0] wbuf [0:511];
 reg [31:0] wsec [0:15]; reg [7:0] wdata [0:16*512-1]; integer nw=0, k;
 integer reads=0, writes=0;
 function integer find(input [31:0] s); integer j; begin find=-1; for (j=0;j<nw;j=j+1) if (wsec[j]==s) find=j; end endfunction
 always @(negedge cs_n) begin bits=0; out=8'hff; end
 always @(posedge cs_n) begin cn=0; qh=qt; end
 // SCLK rate, counted in FPGA clocks (the testbench crystal is not 28.636 MHz, so times would be off): shortest
 // period during start-up (until CMD58) and after it. Real rate = 114.545 MHz / clocks.
 integer fclk=0, last_rise=-1, min_init=1<<30, min_data=1<<30; reg started=0;
 always @(posedge tb_boot.dut.clk108) fclk=fclk+1;
 always @(posedge sclk) begin if (last_rise>=0) begin if (!started) begin if (fclk-last_rise<min_init) min_init=fclk-last_rise; end
   else if (fclk-last_rise<min_data) min_data=fclk-last_rise; end last_rise=fclk; end
 always @(posedge sclk) if (!cs_n) begin
   in={in[6:0],mosi}; bits=bits+1;
 end
 always @(negedge sclk) if (!cs_n) begin
   if (bits==8) begin
     bits=0; byte_in(in);
     if (qh!=qt) begin out=q[qh]; qh=(qh+1)%1024; end else out=8'hff;
   end else out={out[6:0],1'b1};
 end
 task byte_in(input [7:0] b); integer j, idx; reg [31:0] arg; begin
   if (wstate==1) begin if (b==8'hfe) begin wstate=2; wcount=0; end end          // waiting for the data token
   else if (wstate==2) begin wbuf[wcount]=b; wcount=wcount+1; if (wcount==514) begin   // 512 data + 2 CRC
       idx=find(wsector); if (idx<0) begin idx=nw; wsec[nw]=wsector; nw=nw+1; end
       for (j=0;j<512;j=j+1) wdata[idx*512+j]=wbuf[j];
       writes=writes+1; put(8'h05); put(8'h00); put(8'h00); put(8'hff); wstate=0; end end   // accepted, busy, done
   else if (cn==0) begin if (b[7:6]==2'b01) begin cmd[0]=b; cn=1; end end
   else begin
     cmd[cn]=b; cn=cn+1;
     if (cn==6) begin
       cn=0; arg={cmd[1],cmd[2],cmd[3],cmd[4]};
       put(8'hff);                                                                  // NCR
       case (cmd[0][5:0])
         0: begin put(8'h01); app=0; end
         8: begin put(8'h01); put(8'h00); put(8'h00); put(8'h01); put(cmd[4]); end
         55: begin put(acmd41_tries>=2 ? 8'h00 : 8'h01); app=1; end
         41: if (app) begin acmd41_tries=acmd41_tries+1; put(acmd41_tries>=2 ? 8'h00 : 8'h01); app=0; end else put(8'h05);
         58: begin started=1; put(8'h00); put(8'hc0); put(8'hff); put(8'h80); put(8'h00); end   // powered up, CCS = SDHC
         16: put(8'h00);
         17: begin put(8'h00); put(8'hff); put(8'hff); put(8'hfe); idx=find(arg);
               crc=0; for (j=0;j<512;j=j+1) begin db=(idx>=0) ? wdata[idx*512+j] : pattern(arg,j); put(db); crc=crc16(crc,db); end
               put(crc[15:8]); put(crc[7:0]); reads=reads+1; end
         24: begin put(8'h00); wstate=1; wsector=arg; end
         default: put(8'h04);                                                       // illegal command
       endcase
     end
   end
 end endtask
endmodule
