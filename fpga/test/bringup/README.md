# Bring-up test bitstreams

For the bare Tang Nano 20K, before anything is ordered (`docs/BRINGUP.md`, part A). Each test uses the core's own clock
module and HDMI encoder, so a pass here means the real design's clocking and HDMI path work on this board.

Build: `build.sh t1|t2|t3 [out dir]` (Gowin EDA; needs `$GOWIN` and `$COCOTANG`). T4 is the normal core build
(`gowin/build.sh`, base variant). Load each to SRAM with the Gowin Programmer; nothing here needs the flash.

**All need the MS5351 set to 28.63636 MHz on CLK0 first (test A5).** With it unset, the picture may not appear.

| Test | Bitstream | Buttons | Pass |
|---|---|---|---|
| T1, HDMI, clocks, sound (A5-A9) | colour bars, a white 1-pixel frame round the picture, a 16-bit frame counter (white = 1), a 50/60 Hz box (green 60, yellow 50), a tone box | S2: 60 / 50 Hz. S1: test tone on/off (left 1000 Hz, right 750 Hz) | picture stable in both modes, all four edges of the frame visible, tone in both channels. Pin 73 = clkin / 1024 (27.965 kHz), pin 74 = core clock / 4096 (27.965 kHz) |
| T2, SDRAM (A10) | all 8 MB through the core's SDRAM controller and settings (114.545 MHz, T_RCD 3, T_RP 3, T_RC 8, refresh every 8.9 us). One pass (about a second) writes every 16-bit word and reads it back; data depends on the address and the pass; every 4th-7th pass of 8 writes each word as two single-byte writes | S1: clear and restart. S2: write one word wrong on purpose | status bar green, error count (red key) 000000 after 30 minutes. S2 must raise the count by exactly 1 and show that word (yellow: address, cyan: expected, magenta: read) |
| T3, header pins (A11-A12) | **bare Tang only: it drives every header pin.** Self test: watch 10 ms with all pins released, then drive each pin low and high in turn while reading all pins. Two rows of boxes = J6 pins 1-20 and J5 pins 1-20, labelled with the FPGA pin number | S1: clear the marks. S2: identify mode (magenta bar): every pin sends bursts of 5 us pulses, the count being its pin number (J6 1-20, J5 21-40), then 500 us low | all boxes green after a few minutes. Red = joined to another pin (first pair shown at the bottom); yellow = doesn't follow its drive; blue = changes by itself. In identify mode, each pin's count on the analyser matches its place |
| T4, full core (A14) | the `dev` base core | as the core | loads, HDMI picture, nothing gets hot |

What the module itself has on our header pins (Sipeed schematics Tang_Nano_20K_3921 and _3923, rev 1.31; the same on these pins in both): LEDs
with 510 ohm to 3.3 V on 15-20 (they flicker in T3), HDMI CEC on 25 (100 ohm, 27 k pull-up), HDMI hot-plug on 26
(2.2 k to the connector, 5.1 k to ground), HDMI DDC on 52-53 (level shifters, 2.2 k pull-ups), the RGB LED's data input
on 79 (it may change colour in T3), the TF slot on 80 and 85 (10 k pull-ups), the audio amplifier on 51 and 54-56,
the BL616's SPI pins on 75, 76 and 86. None should fail T3; a blue box on 75, 76 or 86 means the BL616 drives that pin.

Checked in simulation (Icarus Verilog, `sim/prims.sv` models; the PLL models run free, so clock frequencies are not
checked there): T1 frame lengths 526 x 912 (60 Hz) and 628 x 912 (50 Hz after S2), the tone, the picture; T2 0 errors
over 9 passes of a 4096-word range, S2 gives exactly 1 error in normal and byte-write passes, a model that ignores the
byte mask and a model with an address line missing both give errors, the picture; T3 with a bridged pair (found, red),
a pin held high (yellow), a pin driven from outside (blue, and no false red), identify-mode burst counts 1, 23 and 40
on J6-1, J5-3 and J5-20, the picture. Not run on hardware.
