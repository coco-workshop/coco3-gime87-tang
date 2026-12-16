# GIME-TANG timing constraints (Gowin EDA). pia1_audio_clk is not a clock here: the HDMI audio path samples the PCM
# value on its own clock and leaves audio_clk unused, so synthesis removes the net (no audio48k clock).
create_clock -name clkin -period 34.921 [get_ports {clkin}] -add
create_clock -name clk108 -period 8.730 [get_nets {clk108}] -add
# clk57: clk108 divided by 2 (CLKDIV), so paths between the two are checked as related clocks.
create_generated_clock -name clk57 -source [get_nets {clk108}] -divide_by 2 [get_nets {clk57}]
create_clock -name clk108p -period 8.730 -waveform {4.365 8.730} [get_ports {O_sdram_clk}] -add
create_clock -name clk135 -period 6.984 [get_nets {clk135}] -add
create_clock -name clk27 -period 34.921 [get_nets {clk27}] -add
set_clock_groups -asynchronous -group [get_clocks {clkin clk27 clk135}] -group [get_clocks {clk108 clk57}]
