# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
# GIME-TANG bring-up test T5: the core's clocks, as gime_tang.sdc.
create_clock -name clkin -period 34.921 [get_ports {clkin}] -add
create_clock -name clk108 -period 8.730 [get_nets {clk}] -add
create_clock -name clk108p -period 8.730 -waveform {4.365 8.730} [get_ports {O_sdram_clk}] -add
create_clock -name clk135 -period 6.984 [get_nets {core/clk135}] -add
create_clock -name clk27 -period 34.921 [get_nets {core/clk27}] -add
set_clock_groups -asynchronous -group [get_clocks {clkin clk27 clk135}] -group [get_clocks {clk108}]
# The built-in 6809 changes state only at E's fall: at least 40 clocks apart (turbo), its new address is taken 11 clocks later, and
# the data it reads is steady 6 clocks or more before E falls (t5_sim.py prints both figures).
set_multicycle_path -from [get_regs {cpu/*}] -to [get_regs {cpu/*}] -setup -end 20
set_multicycle_path -from [get_regs {cpu/*}] -to [get_regs {cpu/*}] -hold -end 19
set_multicycle_path -from [get_regs {cpu/*}] -to [get_regs {A_* RW* WD_*}] -setup -end 10
set_multicycle_path -from [get_regs {cpu/*}] -to [get_regs {A_* RW* WD_*}] -hold -end 9
set_multicycle_path -from [get_regs {Dr_*}] -setup -end 5
set_multicycle_path -from [get_regs {Dr_*}] -hold -end 4
