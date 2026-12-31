# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
# GIME-TANG bring-up test T2: the core's clocks, as gime_tang.sdc.
create_clock -name clkin -period 34.921 [get_ports {clkin}] -add
create_clock -name clk108 -period 8.730 [get_nets {clk108}] -add
create_clock -name clk108p -period 8.730 -waveform {4.365 8.730} [get_ports {O_sdram_clk}] -add
create_clock -name clk135 -period 6.984 [get_nets {clk135}] -add
create_clock -name clk27 -period 34.921 [get_nets {clk27}] -add
set_clock_groups -asynchronous -group [get_clocks {clkin clk27 clk135}] -group [get_clocks {clk108}]
