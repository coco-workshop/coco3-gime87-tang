# GIME-TANG bring-up test T3: the core's clocks, without the SDRAM clock.
create_clock -name clkin -period 34.921 [get_ports {clkin}] -add
create_clock -name clk135 -period 6.984 [get_nets {clk135}] -add
create_clock -name clk27 -period 34.921 [get_nets {clk27}] -add
