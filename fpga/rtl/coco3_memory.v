// SPDX-License-Identifier: GPL-3.0-or-later
// Derived from CoCoTANG (https://github.com/lfantoniosi/CoCoTANG, commit 5ae5314), Copyright (c) lfantoniosi,
// GPL-3.0-or-later. Modified for GIME-TANG by Daniel Spears, 2026; the changes are described in the comments.
// CoCo 3 physical-CPU memory service.  The GIME supplies the translated
// 19-bit RAM address. The internal 32 KiB ROM is loaded from SPI flash into
// dedicated dual-port BSRAM; CPU RAM and scanline traffic alone share SDRAM
// in alternating CPU and early-E-low background slots.
module coco3_memory #(
    parameter integer ROM_BYTES = 32768,
    // GIME-TANG: 1 = no internal ROM or flash loader (motherboard ROM).
    parameter integer EXTERNAL_ROM = 0,
    // 1 = in turbo, a CPU write cycle skips its (discarded) speculative read and lets video read there instead.
    parameter integer TURBO_WRITE_SLOT = 0
) (
    input clk, input reset_n, input loader_start,
    input cpu_access_enable, input cpu_bus_valid, input cpu_address_valid,
    input e, input q, input both_low, input e_fall,
    input turbo,   // turbo E/Q timing in force (write-first rule below)
    input slow_row640,   // 0.89 MHz and the picture has rows of 640 bytes (idle_slot below)
    input cpu_mem_read, input cpu_mem_write, input cpu_mem_is_rom, input cpu_mem_window,   // the last: a RAM cycle although the address is $FFE8 or $FFE9
    input [15:0] cpu_logical_addr,
    input [22:0] cpu_mem_addr, input [7:0] cpu_wdata,
    output [7:0] cpu_rdata, output cpu_data_oe, output cpu_wait,

    input video_req, input [22:0] video_addr, input video_long, output sd_rd_long,   // video_long: this read brings four words
    output video_ack, output refresh_due, output [31:0] video_rdata,
    output loader_done,
    output flash_vector_done, output flash_vector_pass,
    output [15:0] flash_vector,
    output sdram_test_done, output sdram_test_pass,
    output [18:0] sdram_test_error_addr,
    output [7:0] sdram_test_expected, output [7:0] sdram_test_actual,
    output reg rom_verify_done, output reg rom_verify_pass,
    output reg [15:0] rom_verify_vector,

    output mspi_cs, output mspi_sclk, input mspi_miso, output mspi_mosi,
    input sdram_enabled,
    output sd_rd, output sd_wr, output sd_refresh,
    output [22:0] sd_addr, output [15:0] sd_din, output [1:0] sd_wdm,
    input [15:0] sd_dout, input [31:0] sd_dout32,
    input sd_data_ready, input sd_busy
);
    wire [22:0] selected_addr = cpu_mem_addr;

    // Decode/address are available before the atomic mux snapshot pulse.
    // Pipeline them continuously, then freeze one complete transaction for
    // the remainder of the external CPU cycle.
    reg [22:0] selected_addr_pipe=0,cycle_addr=0;
    reg pipe_read=0,pipe_write=0,cycle_read=0,cycle_write=0;
    reg pipe_rom=0,cycle_rom=0,pipe_io=0;
    reg cycle_snapshot_seen=0;
    reg cpu_req=0,cpu_wr=0;
    reg [22:0] request_addr=0;
    reg [7:0] request_wdata=0;
    reg read_invalidated=0;
    wire cpu_ack, cpu_read_now; wire [7:0] cpu_read_now_data;
    wire [7:0] cpu_read_value;
    reg [7:0] response_data=8'hff;
    reg [22:0] response_addr=23'h7fffff;
    reg response_valid=0;
    reg [7:0] rom_read_data=8'hff;
    reg [14:0] rom_read_addr_tag=15'h7fff;
    // Completed CPU writes cannot be replaced by speculative reads from the
    // next bus cycle. Keep them in a separate FIFO until SDRAM accepts them.
    // A healthy SDRAM completes a command in far less than one CPU cycle;
    // fifteen entries also cover a long burst delayed by video/refresh.
    // Leave one physical slot unused, so simultaneous push/pop never access
    // the same array location (independent of inferred RAM collision mode).
    localparam integer WRITE_QUEUE_DEPTH=16;
    localparam integer WRITE_QUEUE_CAPACITY=WRITE_QUEUE_DEPTH-1;
    reg [22:0] write_addr_queue [0:WRITE_QUEUE_DEPTH-1];
    reg [7:0] write_data_queue [0:WRITE_QUEUE_DEPTH-1];
    reg [3:0] write_head=0,write_tail=0;
    reg [4:0] write_count=0;
    // write_nonempty == (write_count!=0) at every clock: written in the same clock and under the same conditions as
    // write_count, from the value write_count takes at that edge. It feeds turbo_write_first, so the arbiter's slot
    // decisions start from a register instead of the count compare (timing, 2026-12-18). sim/pic.sv checks it.
    reg write_nonempty=0;
    reg pending_read_valid=0;
    reg [22:0] pending_read_addr=0;
    wire write_push=e_fall && cycle_write;
    wire write_pop=!cpu_req && write_count!=0;
    reg [2:0] read_hold=0;
    // Address-equality flags against selected_addr_pipe, kept as registers (timing, Gowin 2026-12-11).
    // Each flag is written in the same clock, and under the same condition, as the register it describes, with
    // the comparison done against the value selected_addr_pipe takes at that edge (selected_addr while the
    // CPU side is enabled; unchanged while disabled, when none of the compared registers move either). They
    // are therefore equal to the full comparisons at every clock; sim/boot_sync.sv checks this every clock.
    // req_eq is not tracked for write requests: every use is gated by !cpu_wr.
    // In two halves, low and high part of the address, each a register (timing, 2027-01-01).
    reg [1:0] req_h=3,pend_h=3,resp_h=0; wire req_eq=&req_h, pend_eq=&pend_h, resp_eq=&resp_h;
    function [1:0] halves; input [22:0] x,y; halves={x[22:12]==y[22:12],x[11:0]==y[11:0]}; endfunction
    // cr_eq: response_addr == cycle_addr, kept the same way. cycle_addr only changes at cpu_bus_valid, to
    // selected_addr_pipe, so its next value is req_eq or resp_eq at that clock.
    reg cr_eq=0;
    // rc_eq: request_addr == cycle_addr, kept conservatively (it may read 0 when they are equal, never 1 when they
    // differ): set at cpu_bus_valid from req_eq (or from the request issued on that clock), cleared whenever
    // request_addr changes after that. Used only by the turbo fast path below, which falls back to the normal path
    // when it is 0.
    reg rc_eq=0;
    wire req_cyc_eq = request_addr == cycle_addr;
    wire resp_takes_request = cpu_ack && !cpu_wr && !read_invalidated;
    wire [1:0] req_h_next = halves(request_addr,selected_addr);
    wire [1:0] pend_h_next = halves(pending_read_addr,selected_addr);
    wire [1:0] sel_h_next = halves(selected_addr_pipe,selected_addr);
    wire [1:0] cyc_h_next = halves(cycle_addr,selected_addr);
    wire [1:0] resp_h_next = halves(response_addr,selected_addr);
    wire pending_addr_matches_selected=pend_eq;

    wire snapshot_response_ready = pipe_read &&
        ((pipe_rom && rom_read_addr_tag == selected_addr_pipe[14:0]) ||
         (response_valid && resp_eq) ||
         (cpu_ack && !cpu_wr && !read_invalidated && req_eq));
    wire current_read_ready = cycle_snapshot_seen && cycle_read &&
        ((cycle_rom && rom_read_addr_tag == cycle_addr[14:0]) ||
         (response_valid && cr_eq));
    wire selected_read_in_flight =
        (cpu_req && !cpu_wr && !read_invalidated && req_eq) ||
        (pending_read_valid && pending_addr_matches_selected);

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            selected_addr_pipe<=0; pipe_read<=0; pipe_write<=0;
            cycle_addr<=0; cycle_read<=0; cycle_write<=0;
            pipe_rom<=0; cycle_rom<=0; pipe_io<=0;
            cycle_snapshot_seen<=0; cpu_req<=0; cpu_wr<=0;
            read_invalidated<=0;
            request_addr<=0; request_wdata<=0;
            response_data<=8'hff; response_addr<=23'h7fffff;
            response_valid<=0;
            pending_read_valid<=0; pending_read_addr<=0;
            write_head<=0; write_tail<=0; write_count<=0; write_nonempty<=0;
            read_hold<=0;
            req_h<=3; pend_h<=3; resp_h<=0; cr_eq<=0; rc_eq<=0;
        end else if (!cpu_access_enable) begin
            cpu_req<=0; response_valid<=0; read_invalidated<=0;
            cycle_read<=0; cycle_write<=0;
            cycle_rom<=0;
            cycle_snapshot_seen<=0; pending_read_valid<=0;
            write_head<=0; write_tail<=0; write_count<=0; write_nonempty<=0;
            read_hold<=0;
        end else begin
            selected_addr_pipe<=selected_addr;
            req_h<=req_h_next; pend_h<=pend_h_next; resp_h<=resp_h_next;
            if (cpu_bus_valid) cr_eq<=resp_takes_request ? req_eq : resp_eq;
            else if (resp_takes_request) cr_eq<=req_cyc_eq;
            if (cpu_bus_valid) rc_eq<=req_eq;
            else rc_eq<=rc_eq;
            pipe_read<=cpu_mem_read;
            pipe_write<=cpu_mem_write;
            pipe_rom<=cpu_mem_is_rom;
            pipe_io<=cpu_logical_addr[15:8]==8'hff && !cpu_mem_window;     // no RAM there, reads or writes ($FFE0-$FFFF is ROM, pipe_rom, without a socket)
            if (read_hold != 0) read_hold<=read_hold-1'b1;

            if (cpu_ack) begin
                cpu_req<=0;
                if (!cpu_wr && !read_invalidated) begin
                    response_data<=cpu_read_value;
                    response_addr<=request_addr; resp_h<=req_h_next;
                    response_valid<=1;
                end
            end
            if (write_push && (write_count<WRITE_QUEUE_CAPACITY || write_pop)) begin
                write_addr_queue[write_tail]<=cycle_addr;
                write_data_queue[write_tail]<=cpu_wdata;
                write_tail<=write_tail+1'b1;
            end
            if (write_pop) begin
                cpu_wr<=1; request_addr<=write_addr_queue[write_head]; req_h<=0; rc_eq<=0;
                request_wdata<=write_data_queue[write_head]; cpu_req<=1;
                read_invalidated<=0;
                write_head<=write_head+1'b1;
            end else if (!cpu_req && pending_read_valid && !e_fall) begin
                cpu_wr<=0; request_addr<=pending_read_addr; req_h<=pend_h_next; rc_eq<=cpu_bus_valid && pend_eq;
                request_wdata<=0; cpu_req<=1;
                read_invalidated<=0;
                pending_read_valid<=0;
            end
            if (write_push != write_pop) begin
                if (write_push && write_count<WRITE_QUEUE_CAPACITY) begin
                    write_count<=write_count+1'b1; write_nonempty<=1'b1;
                end else if (write_pop) begin
                    write_count<=write_count-1'b1; write_nonempty<=write_count!=5'd1;
                end
            end
            // The high address bank is trustworthy well before the control
            // bank has completed its scan.  Speculatively fetch that byte;
            // reads then have the full remainder of Q-low/Q-high to settle,
            // while writes and I/O cycles merely discard the harmless read.
            if (cpu_address_valid && !e_fall && !pipe_rom && !pipe_io && !(TURBO_WRITE_SLOT!=0 && turbo && pipe_write) &&
                !selected_read_in_flight) begin
                if (!cpu_req && write_count==0 && !pending_read_valid) begin
                    cpu_wr<=0; request_addr<=selected_addr_pipe; req_h<=sel_h_next; rc_eq<=cpu_bus_valid;
                    request_wdata<=0; cpu_req<=1;
                    read_invalidated<=0;
                end else begin
                    pending_read_addr<=selected_addr_pipe; pend_h<=sel_h_next;
                    pending_read_valid<=1;
                end
            end
            if (cpu_bus_valid) begin
                cycle_snapshot_seen<=1;
                cycle_addr<=selected_addr_pipe;
                cycle_read<=pipe_read; cycle_write<=pipe_write;
                cycle_rom<=pipe_rom;
                if (pipe_read) begin
                    if (pipe_rom) begin
                        // Internal ROM is already available from BSRAM; leave
                        // any unrelated SDRAM response alone.
                    end else if (snapshot_response_ready) begin
                        response_valid<=1;
                        if (pending_read_valid && pending_addr_matches_selected)
                            pending_read_valid<=0;
                    end else if (!selected_read_in_flight) begin
                        response_valid<=0;
                        pending_read_addr<=selected_addr_pipe; pend_h<=sel_h_next;
                        pending_read_valid<=1;
                    end else response_valid<=0;
                end else response_valid<=0;
            end
            if (cycle_snapshot_seen && cycle_read && !cycle_rom &&
                !current_read_ready &&
                !cpu_req && !pending_read_valid) begin
                pending_read_addr<=cycle_addr; pend_h<=cyc_h_next;
                pending_read_valid<=1;
            end
            if (e_fall) begin
                cycle_snapshot_seen<=0;
                pending_read_valid<=0;
                if (cycle_write) begin
                    // A speculative read from this write cycle may finish
                    // later. Its pre-write value must never serve a readback.
                    response_valid<=0;
                    if (cpu_req && !cpu_wr) read_invalidated<=1;
                end
                if (cycle_read && ((cycle_rom &&
                    rom_read_addr_tag==cycle_addr[14:0]) ||
                    (response_valid && cr_eq)))
                    read_hold<=3'd4;
            end
        end
    end

    // Keep ROM data tied to its synchronous BSRAM address tag instead of
    // freezing an untagged sample at the mux snapshot. This is important for
    // interrupt vectors, whose reads immediately follow a burst of stack
    // writes to unrelated RAM addresses.
    assign cpu_rdata=cycle_rom ? rom_read_data : fast_now ? cpu_read_now_data : fast_ack ? cpu_read_value : response_data;
    // Once the control-bank snapshot arrives, drive the CPU bus from the
    // frozen transaction tag.  Re-decoding the live address through the GIME
    // ROM/MMU mapping here put INIT0 and the complete translated-address
    // comparator on the physical DQ output-enable path.  current_read_ready
    // is equivalent for the active cycle and is entirely register based.
    // Turbo, fast ready (2026-12-11): the read for this cycle's address is delivered by the SDRAM (cpu_read_now) or
    // acknowledged by the arbiter (cpu_ack) on this clock, so its byte is used now instead of two or one clocks later
    // from response_data; after that the normal path takes over with the same byte. rc_eq is conservative, so this is
    // never taken for another address.
    wire fast_base = turbo && cycle_snapshot_seen && cycle_read && !cycle_rom && !cpu_wr && !read_invalidated && rc_eq;
    wire fast_now = fast_base && cpu_req && cpu_read_now;
    wire fast_ack = fast_base && cpu_ack;
    wire fast_ready = fast_now || fast_ack;
    assign cpu_data_oe=cpu_access_enable &&
                       (current_read_ready || fast_ready || read_hold!=0);
    assign cpu_wait=cpu_access_enable && cycle_read && !current_read_ready && !fast_ready;

    // E-low/Q-low lasts 15 clocks at 1.79 MHz and 30 at 0.895 MHz. Keep
    // the grant eligible for that full quadrant.  The arbiter also qualifies
    // it with !E&&!Q, so the count can never permit a launch after Q begins
    // the next CPU-address phase. A 15-clock limit covered only half of a
    // slow quadrant; queued CPU transfers could consume that whole window
    // and push a text-row fetch past the first HDMI scanline deadline.
    reg [4:0] video_slot_count=0,refresh_slot_count=0;
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            video_slot_count<=0; refresh_slot_count<=0;
        end else begin
            if (e_fall) begin
                video_slot_count<=5'd31;
                refresh_slot_count<=5'd31;
            end else begin
                if (video_slot_count!=0) video_slot_count<=video_slot_count-1'b1;
                if (refresh_slot_count!=0) refresh_slot_count<=refresh_slot_count-1'b1;
            end
        end
    end

    wire test_req,test_wr,test_ack,test_failed;
    wire [22:0] test_addr;
    wire [7:0] test_wdata;
    wire loader_ack;
    wire [7:0] loader_rdata;
    coco_sdram_startup_test startup_test(
        .clk(clk),.reset_n(reset_n),.start(loader_start),
        .mem_req(test_req),.mem_wr(test_wr),.mem_addr(test_addr),
        .mem_wdata(test_wdata),.mem_rdata(loader_rdata),.mem_ack(test_ack),
        .done(sdram_test_done),.passed(sdram_test_pass),.failed(test_failed),
        .error_addr(sdram_test_error_addr),
        .error_expected(sdram_test_expected),.error_actual(sdram_test_actual));

    wire flash_loader_req,flash_loader_ack,raw_loader_done;
    wire flash_tail_valid;
    wire [15:0] flash_tail_vector;
    wire [22:0] flash_loader_addr;
    wire [7:0] flash_loader_wdata;
    generate if (!EXTERNAL_ROM) begin:flash_rom
    coco_flash_loader #(.SDRAM_ADDRESS(23'd0),.BYTE_COUNT(ROM_BYTES)) loader(
        .clk(clk),.reset_n(reset_n),.start(sdram_test_pass),.done(raw_loader_done),
        .tail_vector_valid(flash_tail_valid),.tail_vector(flash_tail_vector),
        .mem_req(flash_loader_req),.mem_addr(flash_loader_addr),
        .mem_wdata(flash_loader_wdata),.mem_ack(flash_loader_ack),
        .mspi_cs(mspi_cs),.mspi_sclk(mspi_sclk),
        .mspi_miso(mspi_miso),.mspi_mosi(mspi_mosi));
    end else begin:no_flash_rom
    assign mspi_cs=1'b1; assign mspi_sclk=1'b0; assign mspi_mosi=1'b0;
    assign flash_tail_valid=1'b0; assign flash_tail_vector=16'd0;
    assign raw_loader_done=1'b0; assign flash_loader_req=1'b0;
    assign flash_loader_addr=23'd0; assign flash_loader_wdata=8'd0;
    end endgenerate
    assign flash_vector_done=flash_tail_valid;
    assign flash_vector=flash_tail_vector;
    assign flash_vector_pass=flash_tail_valid && flash_tail_vector==16'h8c1b;

    // Dedicated internal CoCo 3 ROM. Port A is written once by the SPI flash
    // loader; port B continuously follows the CPU ROM address after startup.
    // During verification, port B is temporarily directed at FFFE/FFFF.
    (* syn_ramstyle = "block_ram" *) reg [7:0] rom_memory [0:ROM_BYTES-1];
    reg [14:0] verify_rom_addr=15'd0;
    wire [14:0] rom_read_addr =
        (raw_loader_done && !rom_verify_done) ? verify_rom_addr :
                                               selected_addr_pipe[14:0];
    wire rom_loader_write = sdram_test_pass && !raw_loader_done &&
                            flash_loader_req;
    generate if (!EXTERNAL_ROM) begin:rom_bsram
    always @(posedge clk) begin
        if (rom_loader_write)
            rom_memory[flash_loader_addr[14:0]] <= flash_loader_wdata;
        rom_read_data <= rom_memory[rom_read_addr];
        rom_read_addr_tag <= rom_read_addr;
    end
    end endgenerate
    // The loader holds mem_req until it sees mem_ack. The BSRAM write occurs
    // on the same rising edge at which this combinational acknowledge is
    // observed, so every flash byte produces exactly one write.
    assign flash_loader_ack=rom_loader_write;

    // Read the reset vector back from BSRAM before releasing the CPU. Two
    // prime states account for the synchronous BSRAM read-port latency.
    localparam VERIFY_WAIT=3'd0,VERIFY_HIGH_PRIME=3'd1,
               VERIFY_HIGH_CAPTURE=3'd2,VERIFY_LOW_PRIME=3'd3,
               VERIFY_LOW_CAPTURE=3'd4,VERIFY_DONE=3'd5;
    reg [2:0] verify_state=VERIFY_WAIT;
    reg verify_high_pass=1'b0;
    wire loader_req=!sdram_test_done && test_req;
    wire loader_wr=test_wr;
    wire [22:0] loader_addr=test_addr;
    wire [7:0] loader_wdata=test_wdata;
    assign test_ack=!sdram_test_done && loader_ack;
    assign loader_done=EXTERNAL_ROM ? sdram_test_pass : rom_verify_done;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            verify_state<=VERIFY_WAIT; verify_rom_addr<=15'd0;
            verify_high_pass<=1'b0;
            rom_verify_done<=1'b0; rom_verify_pass<=1'b0;
            rom_verify_vector<=16'hffff;
        end else begin
            case (verify_state)
                VERIFY_WAIT: if (raw_loader_done) begin
                    verify_rom_addr<=ROM_BYTES-2;
                    verify_state<=VERIFY_HIGH_PRIME;
                end
                VERIFY_HIGH_PRIME:
                    verify_state<=VERIFY_HIGH_CAPTURE;
                VERIFY_HIGH_CAPTURE: begin
                    rom_verify_vector[15:8]<=rom_read_data;
                    verify_high_pass<=rom_read_data==8'h8c;
                    verify_rom_addr<=ROM_BYTES-1;
                    verify_state<=VERIFY_LOW_PRIME;
                end
                VERIFY_LOW_PRIME:
                    verify_state<=VERIFY_LOW_CAPTURE;
                VERIFY_LOW_CAPTURE: begin
                    rom_verify_vector[7:0]<=rom_read_data;
                    rom_verify_pass<=verify_high_pass && rom_read_data==8'h1b;
                    rom_verify_done<=1'b1;
                    verify_state<=VERIFY_DONE;
                end
                default: begin end
            endcase
        end
    end

    // Turbo, write first (2026-12-11): a CPU write waiting at E fall takes the early E-low slot, and that cycle's
    // video or refresh slot is skipped (they take the next cycle's). With both in that slot a turbo read could start
    // only after clock 21 and E's fall had to wait for it (measured: 0.02-0.13 % of turbo RAM reads, 2-4 clocks).
    // Only in turbo; at 0.89 and 1.79 MHz the slots are as before.
    // write_push (E fall) is not needed here: in turbo the slot count has run out by E fall (a turbo cycle is at least
    // 40 clocks, the count lasts 31), so the slot first opens the clock after, when write_count already counts the
    // write. Left out for timing (2026-12-12); sim/pic.sv checks that the slot is never open on a turbo E fall.
    wire turbo_write_first = turbo && (write_nonempty || (cpu_req && cpu_wr));
    // The video request is registered before the arbiter (timing, Gowin 2026-12-12: the renderer/capture request
    // selector fed the arbiter's same-clock decisions). Every video fetch starts one clock later and the arbiter's
    // request-drop wait lasts one clock longer. At 0.89/1.79 MHz the CPU's read data is still ready 25+ clocks early.
    // In turbo the early background slot closes one clock sooner (turbo_slot_ok), so a video or refresh operation
    // still finishes before the CPU read starts; sim/pic.sv measures every turbo RAM cycle (all must be 40 clocks).
    reg video_req_r=0, video_long_r=0; reg [22:0] video_addr_r=0;
    always @(posedge clk) begin video_req_r<=video_req; video_addr_r<=video_addr; video_long_r<=video_long; end
    // The slot count is 31 on the clock after E falls and counts down by one per clock.
    wire turbo_slot_ok = !turbo || video_slot_count >= 5'd22;
    // Turbo write cycles (2026-12-26): a run of writes takes every early E-low slot (above), so video got none and a 160-byte row
    // ran dry. The write itself goes to the SDRAM only after E falls, so the SDRAM is free from the moment the cycle is known to be a
    // write until then: a read started within WS clocks of that ends before E falls. Video then has a slot in at least every second
    // cycle. No cycle gets longer.
    localparam [1:0] WS=2'd3; reg [1:0] write_slot=0;
    // The early E-low slot from a register (timing): it opens one clock later and closes at the same clock as without it.
    reg slot_r=0; always @(posedge clk or negedge reset_n)
        if (!reset_n) slot_r<=0; else slot_r <= !e_fall && !turbo_write_first && video_slot_count >= (turbo ? 5'd23 : 5'd2);
    // A read of four words (rows of 704 bytes) takes three clocks more: in turbo its slot closes three clocks sooner, or a cycle now and then lasts 42 clocks (sim/beam/long_reads.py)
    reg slot_v=0; always @(posedge clk or negedge reset_n)     // video's own: as slot_r but for such a read, chosen before the register (timing)
        if (!reset_n) slot_v<=0; else slot_v <= !e_fall && !turbo_write_first && video_slot_count >= (turbo ? (video_long ? 5'd26 : 5'd23) : 5'd2);
    always @(posedge clk or negedge reset_n)
        if (!reset_n) write_slot<=0;
        else if (e_fall) write_slot<=0;
        else if (TURBO_WRITE_SLOT!=0 && turbo && cpu_access_enable && cpu_bus_valid && pipe_write) write_slot<=WS;
        else if (write_slot!=0) write_slot<=write_slot-1'b1;
    // Rows of 640 bytes at 0.89 MHz (2026-12-30): the early E-low slot holds fewer than three reads, 157 to 160 of the 160 words in a line. The
    // CPU's read is in when E rises, and the SDRAM then has nothing to do until E falls, 64 clocks later. Video may start reads there too, while E and Q
    // are high and nothing of the CPU's waits: that ends 32 clocks before E falls, and a read takes less than half of that. In no other mode or speed.
    reg idle_slot=0; always @(posedge clk or negedge reset_n)
        if (!reset_n) idle_slot<=0;
        else idle_slot<=slow_row640 && e && q && cycle_snapshot_seen && !cpu_req && !pending_read_valid && !write_nonempty && (!cycle_read || current_read_ready);
    cpu_sdram_arbiter arbiter(
        .clk(clk),.reset_n(reset_n),.e(e),.q(q),.both_low(both_low),
        .cpu_req(cpu_req),.cpu_wr(cpu_wr),.cpu_addr(request_addr),
        .cpu_wdata(request_wdata),.cpu_ack(cpu_ack),.cpu_rdata(cpu_read_value),
        .cpu_read_now(cpu_read_now),.cpu_read_now_data(cpu_read_now_data),
        .video_req(video_req_r),.video_addr(video_addr_r),.video_long(video_long_r),.rd_long(sd_rd_long),
        .video_slot_open(TURBO_WRITE_SLOT!=0 ? slot_v : video_slot_count!=0 && !turbo_write_first && turbo_slot_ok),.video_extra_slot(write_slot!=0 || idle_slot),
        .refresh_slot_open(TURBO_WRITE_SLOT!=0 ? slot_r : refresh_slot_count!=0 && !turbo_write_first && turbo_slot_ok),
        .video_ack(video_ack),.refresh_due(refresh_due),.video_rdata(video_rdata),
        .loader_req(loader_req),.loader_wr(loader_wr),.loader_addr(loader_addr),
        .loader_wdata(loader_wdata),.loader_ack(loader_ack),
        .loader_rdata(loader_rdata),
        .rd(sd_rd),.wr(sd_wr),.refresh(sd_refresh),.addr(sd_addr),
        .din(sd_din),.wdm(sd_wdm),.dout(sd_dout),.dout32(sd_dout32),
        .data_ready(sd_data_ready),.busy(sd_busy),.enabled(sdram_enabled));
endmodule
