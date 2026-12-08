create_clock -name clkin -period 34.921 [get_ports {clkin}] -add
create_clock -name clk108 -period 8.730 [get_nets {clk108}] -add
create_clock -name clk108p -period 8.730 -waveform {4.365 8.730} [get_ports {O_sdram_clk}] -add
create_clock -name clk135 -period 6.984 [get_nets {clk135}] -add
create_clock -name clk27 -period 34.921 [get_nets {clk27}] -add
create_clock -name audio48k -period 20833.333 [get_nets {pia1_audio_clk}] -add
set_clock_groups -asynchronous -group [get_clocks {clkin clk27 clk135}] -group [get_clocks {clk108}] -group [get_clocks {audio48k}]
