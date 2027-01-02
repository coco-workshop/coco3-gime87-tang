# Bring-up test bitstreams

For the bare Tang Nano 20K, before anything is ordered (`docs/BRINGUP.md`, part A). Each test uses the core's own clock
module and HDMI encoder, so a pass here means the real design's clocking and HDMI path work on this board.

Build: `build.sh t1|t2|t3|t5 [out dir]` (Gowin EDA; needs `$GOWIN` and `$COCOTANG`). T4 is the normal core build
(`gowin/build.sh`, base variant). Load each to SRAM with the Gowin Programmer; nothing here needs the flash.

**All need the MS5351 set to 28.63636 MHz on CLK0 first (test A5).** With it unset, the picture may not appear.

| Test | Bitstream | Buttons | Pass |
|---|---|---|---|
| T1, HDMI, clocks, sound (A5-A9) | colour bars, a white 1-pixel frame round the picture, a 16-bit frame counter (white = 1), a 50/60 Hz box (green 60, yellow 50), a tone box | S2: 60 / 50 Hz. S1: test tone on/off (left 1000 Hz, right 750 Hz) | picture stable in both modes, all four edges of the frame visible, tone in both channels. Pin 73 = clkin / 1024 (27.965 kHz), pin 74 = core clock / 4096 (27.965 kHz) |
| T2, SDRAM (A10) | all 8 MB through the core's SDRAM controller and settings (114.545 MHz, T_RCD 3, T_RP 3, T_RC 8, refresh every 8.9 us). One pass (about a second) writes every 16-bit word and reads it back; data depends on the address and the pass; every 4th-7th pass of 8 writes each word as two single-byte writes | S1: clear and restart. S2: write one word wrong on purpose | status bar green, error count (red key) 000000 after 30 minutes. S2 must raise the count by exactly 1 and show that word (yellow: address, cyan: expected, magenta: read) |
| T3, header pins (A11-A12) | **bare Tang only: it drives every header pin.** Self test: watch 10 ms with all pins released, then drive each pin low and high in turn while reading all pins. Two rows of boxes = J6 pins 1-20 and J5 pins 1-20, labelled with the FPGA pin number | S1: clear the marks. S2: identify mode (magenta bar): every pin sends bursts of 5 us pulses, the count being its pin number (J6 1-20, J5 21-40), then 500 us low | all boxes green after a few minutes. Red = joined to another pin (first pair shown at the bottom); yellow = doesn't follow its drive; blue = changes by itself. In identify mode, each pin's count on the analyser matches its place |
| T4, full core (A14) | the `dev` base core | as the core | loads, HDMI picture, nothing gets hot |
| T5, core with a CPU (A14b) | **bare Tang only: it drives the LED pins 15-20.** The whole core with the new picture path, and a CoCo round it inside the FPGA: a 6809, PIA flags, and ten of the GIME87 test programs, unchanged, and a turbo test | S2: next program. S1: a key on the CoCo's keyboard (next screen). The LEDs show the program's number in binary | the pictures below, steady |
| T6, four words a read | T2 with the controller `rtl/gime_sdram.v` (docs/ENHANCED-MODES.md, "Possible experiment"): does the built-in SDRAM take bursts of two words with single writes? All 8 MB. Every pass writes as T2 does, then for each group of four 32-bit words: a long read, a write of one 16-bit word with its own value, a short read of another, with refreshes in between | status box (green = no errors), passes, red key: words wrong in long reads, orange key: in short reads, yellow key: the first wrong address, then wanted and read; progress bar. S1 starts again, S2 writes one word wrong: the red count goes up by 1. Simulated (`sim/t6_sim.py`): right with a good memory, errors with each of four faults. Margin 1.252 ns, checksum 0xFA10. **On Tang 3 (2026-12-31): about 15 minutes, 1,524 passes over all 8 MB, no error in either kind of read; then the one word written wrong on purpose found, and only that** |

T5's programs (all but GPARITY are pictures that change within a line or a frame):

| LEDs | Program | Shows |
|---|---|---|
| 1 | GPARITY | 16 still screens, a title card for a second before each; S1 for the next. All text and graphics kinds, borders, underline |
| 2 | GRASTER | blue and white staircase, one step (8 dots) every 3 lines, starting again partway down |
| 3 | GRASTER2 | two staircases, one above the other, from the picture's left edge |
| 4 | GPALGAP3 | as GRASTER in a red border; S1 for more steps |
| 5 | GPALGAP6 | white and yellow stripes with a stepped edge in a purple border |
| 6 | GPALGAP7 | green marks stepping across thin stripes in a blue border; S1 for more steps |
| 7 | GSCR1 | 40-column text, A-Z over and over, no digits |
| 8 | GSCR2 | scrambled letters: every line of the picture starts at a different letter ($FF9F written on every line). It must hold still |
| 9 | GSCR6 | the upper rows shifted 8 letters |
| 10 | GVPOS | the picture jumps about for a second, twice changing between 60 and 50 Hz (the monitor may lose it for a moment), then a table for 15 seconds, and again |
| 11 | GTURBO (`gturbo.asm` here) | turbo (2.86 MHz) under 80-column text with attributes: RAM blocks written and read back in 448K, thousands of switches out of turbo and back, picture reads that came too late, turbo RAM cycles over 40 clocks. Border green: no error so far. **The counts must keep moving: if they stop, the CPU has crashed, whatever the border.** S1: one byte written wrong on purpose (BLOCKS WRONG goes to 1, border red); S1 again: counts from 0 |

**T5 with sound** (`SET=sound`, with `build.sh` as for T5; `gsound.asm`; in simulation `snd_sim.py`, which saves the sound as .wav). **Bare Tang only, like T5.**
S2: next sound (the LEDs show its number). S1: stop / start again; on 6, the next source.

| No. | What it plays |
|---|---|
| 1 | the CoCo's DAC: four notes, square waves over its whole range |
| 2 | Orchestra-90: four notes as sine waves, left, right, both |
| 3 | CoCo PSG: four notes, a chord fading by the envelope, three bursts of noise |
| 4 | Game Master: the same four notes, a chord fading in 2 dB steps, noise and buzz, three pitches each |
| 5 | Symphony 12: four chords left, right, then all twelve voices |
| 6 | how loud is each: 440 Hz from eight sources in turn, S1 for the next |
| 7 | Symphony 12 chords with the DAC and the Game Master's noise over them |

Levels on 6 (RMS, calculated from the mixer's scales, full scale 32767): DAC 10030, Orchestra-90 20300, PSG 7100 (one voice) and 12300 (three), Game
Master 5070 and 8780, Symphony 12 3550 (one voice a side) and 12300 (all twelve). Checked in simulation: pitches within 0.6 %, sides, silence after S1.

**On the Tang (2026-12-28):** all seven sounds play, no crackle or drop-out. With the first levels (DAC 3/4 of full, cartridges 6120) the cartridges were far
too quiet. `SET=match` (`gmatch.asm`) finds the balance by ear: the same notes from the DAC and a cartridge in turn, S1 makes the DAC 3 dB softer. All four
cartridges matched the DAC at step 2 (6 dB), hence the levels now; close enough, proper tuning comes with everything in a CoCo.

**Builds of T5 that crash (2026-12-28), on one Tang only.** Some builds of T5 crash on the first Tang, always at the same place, although the tool passes them; others
never do. In the one looked into, the built-in 6809's stack pointer lost bit 2 twice; the program in block RAM was intact. Too little margin on the CPU's
clock enable, the first suspect, does not explain it: a build with 0.92 ns or more there crashes, one with 0.64 ns runs clean. The enable comes from a
register now all the same.

**Three Tangs compared (2026-12-29),** same clock settings, same cable. T5 with the enhanced modes; least margin of the whole build at the real clock, as the tool gives it:

| User code | Least margin | Tang 1 | Tang 2 | Tang 3 |
|---|---|---|---|---|
| 0x0000B6CE | 0.000 ns, at the test CPU's stack register | crashes | ran | **fails**: screen 10 red after seconds, twice |
| 0x00007F1B | 0.364 ns | crashes | ran | ran, screen 10 for 2 minutes |
| 0x00008C75 (with a watcher) | 0.921 ns | crashes, also with the clock below | - | ran, screen 10 for 1 minute |
| 0x0000A686 (`dev` 4676c8e) | 0.812 ns | ran, screen 10 for 12 minutes and three more loads | - | ran, 10 minutes |

- **A build the tool passes with nothing to spare can fail on a good module** (Tang 3): the limits for files that go into a CoCo (`../../README.md`) are needed.
- **Tang 1 is weaker than the others, probably faulty:** it fails with 0.921 ns where Tang 3 runs. Not explained why it runs the newest build. It passed everything else
  (T1-T4, sound, all 46 block RAMs, the SDRAM with three steps of 0.55 ns to the nearest failing phase). It goes in no CoCo.
- **Clock jitter is not Tang 1's fault:** at 28.571428 MHz, where the divider is a whole number (28), 0x00008C75 crashes just the same.
- Tang 2: T3 (all 34 pins; half-blue on 18, the on-board LED), sound, T2 with 1,586 passes and no error, then the one word written wrong on purpose found.
- Tang 3: green screen of the base core, sound (0x0000B922, sources of 1555543), T2 with 1,595 passes and no error, then the one wrong word found, T3 without headers (all 34
  pins green).

The sound test had two faults of its own, both at S1 on the Orchestra-90 (low notes while the button was down); found on the Tang, the same in simulation, corrected.
The `clk` command makes 28.63636 MHz with a whole-number PLL (800 MHz) and a fractional divider (27.9365), read from `clk regs`. A fractional PLL and a whole divider
usually give less jitter: a possible later improvement, not measured.

**T5 with the enhanced modes** (`SET=enhanced`, with `build.sh` as for T5; screens in simulation: `SET=enhanced python3 enh_sim.py <folder> [from to]`). **Bare Tang only, like T5.**
S2: next screen (the LEDs show its number). Screens 1-7, 9 and 11-13 start with a card that says what to expect, then the picture; S1 goes between them.

| No. | What it shows |
|---|---|
| 1, 2, 3 | all 256 colours as 16 x 16 cells, black at the top left, white at the bottom right, blue border: 160, 256 (wider side borders) and 320 dots |
| 4 | 320 dots: eight bands of fine patterns in a white frame one dot wide. It must stand still |
| 5 | red, green, blue and grey in 16 steps (12-bit palette), each above the 4 steps of a 6-bit one |
| 6 | rainbow diamonds, moved by the 256 palette entries alone |
| 7 | the chart of 256 dots scrolling sideways, 2 dots a frame |
| 8 | 80-column text above, one red line, the 320-dot chart below. No flicker. No card, S1 does nothing |
| 9 | the lock: 2 seconds of chart, 2 seconds of flat blue (locked), in turn, green border |
| 10 | GTURBO under a 320-dot picture. Border green: no error so far. S1: the counts; S1: one byte written wrong on purpose (red, 1 wrong); S1: from zero |
| 11, 12 | 16 colours in 640 and 512 dots: 16 bars, then six bands of fine patterns, in a white frame one dot wide |
| 13 | semigraphics: S1 goes from the card to SG8, SG12, SG24. Its name in whole letters, stripes in eight colours, sloping lines of blocks, 3, 2 and 1 lines high |

Simulation: all ten screens as described, no late picture read, no wrong block. Gowin: 0 failing paths in all three option sets, least margins
0.000, 0.364, 0.017 ns (place/route 2/1, 2/2, 0/1; the first bitstream was 2/2, user code 0x00007F1B).
Since the changes of 2026-12-29 (/FS a clock ahead, whole sound samples, `CLK_NS=8.23`): 2/2, least margin 1.204 ns at the real clock, user code 0x00008304;
screens 1 and 2 in simulation the same dot for dot. Not yet run on a Tang.

**On the Tang (2026-12-28, 2026-12-29):** all ten screens as in simulation, steady, on the second Tang with every build loaded. Some builds fail on others, see
"Three Tangs compared" above.

**With screens 11-13, and the core of `wide-modes` 8655760 (2026-12-30).** **On Tang 3 (2026-12-30): all 13 screens pass,** and the seven sounds seem right by ear. Simulation: all 13 screens as described and all seven sounds at the right pitch and
side, no late picture read, no bus error. Least margin at the real clock: screens 1.010 ns (2/2, `CLK_NS=8.23`, user code 0x0000EBD0), sound 0.719 ns (2/2, `CLK_NS=7.93`,
0x0000B872). Two changes to the test itself: the ROM's loader switches all 32K of it in (the programs now pass 16K), and the built-in 6809's clock enable is kept
out of its flags' logic, which had been the slowest path of the sound build.

**T5 with the newer modes** (`SET=modes`, five screens, the same keys; `SET=modes python3 enh_sim.py <folder>`). **Bare Tang only.**

| No. | What it shows |
|---|---|
| 1, 2 | 256 colours in 512 and 640 dots: eight bands of fine patterns in a white frame one dot wide |
| 3, 4 | 450 lines, 640 dots in 16 colours and 320 dots in 256: seven bands of single lines, checks, slanted lines and colours, in a white frame one line high |
| 5 | GTURBO under a 640-dot picture in 256 colours, the most the picture ever reads. Keys and border as screen 10 above |

Core of `wide-modes` 5df2b75 (2026-12-30). Simulation: as described, no late picture read, no bus error, no wrong block. Least margin 0.810 ns at the real clock (0/1, `CLK_NS=7.93`, user code
0x0000AD34); three other builds had 0.02 to 0.34 ns. **On Tang 3 (2026-12-30): all five screens pass,** by eye against the simulated pictures; screen 5 ran for about 10 minutes and its
border stayed green: no wrong block, no picture read too late, no turbo RAM cycle over 40 clocks.
Built again on 2027-01-01 with the new memory controller (branch `sdram-long`): least margin 0.819 ns (2/2, `CLK_NS=7.8`, checksum 0x7EBF). In simulation screen 5 gives the same counts as before, number for number. The counters at $FFE0-$FFE7 now go before the memory window, which
had hidden them since 2026-12-31. **On Tang 3 (2027-01-01): all five screens pass** (owner, by eye). Screen 5: border green with about 415,800 blocks of 250 bytes written and read back, 0 wrong, about
1,663,000 times out of turbo and back, no picture read too late, no turbo RAM cycle over 40 clocks; then one byte written wrong on purpose (S1): border red, 1 wrong, found and counted once.

**T5 with the modes of 2026-12-31** (`SET=text`, five screens; S1 goes to the next step of a screen; `SET=text python3 enh_sim.py <folder>`). **Bare Tang only.**

| No. | What it shows |
|---|---|
| 1 | 210 lines, 320 dots in 256 colours: nine bands of fine patterns in a white frame one dot wide |
| 2 | 80 x 50, then 80 x 56 letters: every row numbered at both ends, in a colour of its own |
| 3 | the enhanced font: all 256 characters, boxes, shades and bars; the same bytes with the font off; the font in 80 x 50 |
| 4 | semigraphics 6 in both colour sets: letters, all 64 patterns, a frame with a zigzag line; then the same bytes without it |
| 5 | registers read back and the memory window, tested without end at the three speeds: 256 bytes each way against the MMU, 32 bytes 4 MB further up, palette, timer and picture registers. Border green: no error. S1: one byte written wrong on purpose (red, 1 wrong); S1: from zero |

Simulation: as described, no late picture read, no bus error. Least margin 0.805 ns at the real clock (0/1, `CLK_NS=7.93`, checksum 0x653E). **On Tang 3 (2026-12-31): all five screens
pass,** by eye against the simulated pictures; screen 5 tested 46,371 blocks ($B523), 0 wrong in the window, 0 wrong registers.

**T5 with the full border** (`SET=border`, three screens; `SET=border python3 enh_sim.py <folder>`). **Bare Tang only.** Red strips 4 dots wide left and right, no border above and below.

| No. | What it shows |
|---|---|
| 1 | 352 x 240, 16 colours: a white frame one dot wide, a grid of 16 x 16 squares, bars, fine patterns, slanted lines |
| 2 | 176 x 240: all 256 colours in 16 x 16 cells |
| 3 | tiles scrolling to the left, 4 dots a frame |

Simulation: as described, no late picture read, no bus error. Least margin 0.784 ns at the real clock (0/1, `CLK_NS=7.93`, checksum 0xE631). **On Tang 3 (2026-12-31): all three screens
pass:** all four sides of the frame visible and still, the 256 cells right, the scrolling smooth. The tiles' left and right edges smear a little while they move, the same on every tile and not on the still screens:
taken for the monitor's motion blur (4 dots a frame is about 21 of its pixels).

**T5 with the other full-border modes** (`SET=border2`, seven screens; `SET=border2 python3 enh_sim.py <folder>`). **Bare Tang only.** Screens 1 and 3 to 7: a grid, bars, every other dot, every other
line, a fine check and slanted lines in a white frame. 1: 704 x 240, 16 colours. 2: 352 x 240, all 256 colours in cells. 3: 704 x 240, 4 colours. 4: 352 x 240, 4 colours. 5: 704 x 240, 2 colours.
6: 352 x 480, 16 colours. 7: 704 x 480, 4 colours.
Simulation: as described, no late picture read, no bus error. Least margin 1.135 ns at the real clock (2/2, `CLK_NS=7.6`, checksum 0xA790). **On Tang 3 (2026-12-31): all seven screens pass,** by eye against the simulated
pictures.

**T5 with full-border text** (`SET=btext`, two screens; S1 goes to the next step of a screen; `SET=btext python3 enh_sim.py <folder>`). **Bare Tang only.** Red strips left and right, no border above and below.

| No. | What it shows |
|---|---|
| 1 | 88 x 60, 88 x 30 and 44 x 30 letters with attributes: every row numbered at both ends, in a colour of its own; the last row, 60 or 30, is whole |
| 2 | the enhanced font in 88 x 30, 88 x 60 (the page twice) and 44 x 30, in a double line along the very edge |

Simulation: as described, no late picture read, no bus error. Least margin 1.138 ns at the real clock (2/2, `CLK_NS=7.6`, checksum 0x346F). **On Tang 3 (2026-12-31): both screens pass, every step.**

**T5 with the setup menu's box** (`SET=menu`, three screens; `SET=menu python3 enh_sim.py <folder>`, docs/proposals/setup-menu.md). **Bare Tang only.** S1 goes through: the message `RELEASE RESET FOR SETUP`, the pages
Sound, Video and System, no box again. Nothing in the menu works yet. Each card goes away by itself. The picture round the box must not move, flicker or change.

| No. | Behind the box |
|---|---|
| 1 | 352 x 240 dots in 256 colours |
| 2 | tiles scrolling to the left, full border |
| 3 | 704 x 480 dots in 4 colours |

Simulation: the box as `menu/mkmenu.py` draws it, every dot, and the picture round it unchanged; no late picture read, no bus error. Least margin 0.877 ns at the real clock (2/2, `CLK_NS=7.6`, checksum 0x7171). **On Tang 3 (2026-12-31): all three screens pass,** by eye; the line `Card clock` was called `S-12 clock` then.

**T5 with the TV effects** (`SET=tv`, five screens; `SET=tv python3 enh_sim.py <folder>`). **Bare Tang only.** On screens 2-5 S1 goes through the scanlines' strengths, 25, 50, 75 % and off; LEDs 5 and 6 count along.

| No. | What it shows |
|---|---|
| 1 | PMODE 4 with artifact colours. S1: $FF98 = 0; bit 5, blue and orange change places; bit 4, black and white; the card |
| 2 | scanlines over 80-column text, on the card itself |
| 3 | scanlines over 320 dots in 256 colours |
| 4 | the picture of screen 1 with scanlines |
| 5 | 450 lines, 640 dots in 16 colours: the picture must not change with S1 (its card does) |

Simulation: as described, screen 5's picture the same at all strengths, no late picture read, no bus error. Least margin 0.588 ns at the real clock (2/2, `CLK_NS=7.8`, checksum 0xCDD4); three other settings gave 0.14 to 0.52 ns. **On Tang 3 (2027-01-01): the owner finds all of it very good, by eye.**

**T5 with rows of 704 bytes** (`SET=long`, three screens; `SET=long python3 enh_sim.py <folder>`). **Bare Tang only.** The first use of four-word reads with a CPU running.

| No. | What it shows |
|---|---|
| 1 | 704 x 240 in 256 colours: ten bands of fine patterns in a white frame one dot wide |
| 2 | the same mode: all 256 colours in 16 x 16 cells |
| 3 | GTURBO under such a picture. Keys and border as screen 10 of `SET=enhanced` |

Simulation: as described, the black and white bands and the cells right in every dot; 3,744 blocks, 1 wrong, the one on purpose; no late picture read, no turbo RAM cycle over 40 clocks. Least margin 0.934 ns at the real clock (2/2, `CLK_NS=7.8`, checksum 0xA2E4); 0/1 gave 0.458. **On Tang 3 (2027-01-01): all three screens
pass** (owner, by eye). Screen 3: border green with about 253,000 blocks of 250 bytes written and read back, 0 wrong, about 1,012,000 times out of turbo and back, no picture read too late, no turbo RAM cycle over 40 clocks; then the one written wrong on purpose found.

**T5 with two rows of 352 bytes a line** (`SET=double`, three screens; `SET=double python3 enh_sim.py <folder>`). **Bare Tang only.**

| No. | What it shows |
|---|---|
| 1 | 704 x 480 in 16 colours: a grid, bars, fine patterns and slanted lines in a white frame one dot wide, most of it twice |
| 2 | 352 x 480 in 256 colours: eight bands, every other line, a fine check, slanted lines, a colour for each line, all 256 colours, single dots |
| 3 | GTURBO under a 352 x 480 picture in 256 colours. Keys and border as screen 10 of `SET=enhanced` |

Simulation: every line and colour as described; screen 3 with 3,600 blocks, 0 wrong, then the one written wrong on purpose found; no late picture read, no turbo RAM cycle over 40 clocks. Least margin 0.875 ns at the real clock (2/2, `CLK_NS=7.6`, checksum 0xD71A); 2/1 with 7.93 gave 0.499. **On Tang 3 (2027-01-01): all three screens
pass** (owner; screens 1 and 2 by eye). Screen 3: border green with 397,248 blocks written and read back, 0 wrong, 1,588,992 times out of turbo and back, no picture read too late, no turbo RAM cycle over 40 clocks; then the one written wrong on purpose found, and no other, after 402,112.

**T5 with the sprite pointer** (`SET=pointer`, four screens; `SET=pointer python3 enh_sim.py <folder>`). **Bare Tang only.** A white arrow with a black edge runs over every card and picture, 2 dots of a 640-dot screen across and one
line down a frame, and a little beyond the edges. It has to run smoothly, without tearing, and leave nothing behind.

| No. | Picture under it |
|---|---|
| 1 | 704 x 480 in 16 colours, screen 1 of `SET=double` |
| 2 | 320 dots in 256 colours, screen 3 of `SET=enhanced` |
| 3 | 640 x 450 in 16 colours, screen 3 of `SET=modes` |
| 4 | the scrolling tiles of `SET=border` |

Simulation: the arrow whole and in its colours on all four, at six places each, the picture under it as in those tests, no late picture read, no turbo RAM cycle over 40 clocks. Least margin 1.065 ns at the real clock (0/2, `CLK_NS=7.6`, checksum 0xA89C);
2/2 gave 0.824, 2/1 0.297. **On Tang 3 (2027-01-01): very smooth on all four screens** (owner, by eye). That file turned at line 242 on every screen, up to 50 lines below the picture; the source now turns at each picture's own bottom.

**T5 as a MOD song player** (`SET=mod SONG=<file.mod>`, `modplay.asm`; `mod_sim.py <folder> [frames]` for the whole machine in Verilator). **Bare Tang only.** Songs of 4, 6 or 8 channels; none is part of this project. A song of up to about
54,000 bytes goes into the FPGA's own memory; with `FLASH=1` the program reads it from the Tang's flash chip at $200000 and says so if it is missing or damaged. S1: next position. S2: from the start. LATE must stay 000.
All effects of ProTracker but 8, E0, E3, E4, E7, E8 and EF. Simulated: all 3,265 ticks of a 4-channel song as in libxmp (pitch, volume, start); in the whole machine 620 frames, nothing late. Least margin 1.078 ns (0/2, `CLK_NS=7.6`, checksum 0x2D79,
song in the FPGA: 46 of 46 memory blocks). **On Tang 3 (2027-01-02): sounds right, LATE 000** (owner).
From the flash chip: an 8-channel song of 512,098 bytes, **on Tang 3 (2027-01-02) read complete, sounds right (owner, by ear), LATE 000** (0/2, least margin 0.737 ns, checksum 0xE4FF).
To put a song there: Gowin Programmer, External Flash Mode, "exFlash C Bin Erase,Program,Verify thru GAO-Bridge", Generic Flash, start address 0x200000. **The file's name must end in `.bin`, in small letters:** with `.BIN`
it reported "Flsh format error", erased 0 sectors and still said "Program and Verify flash successfully". Erase the flash before the Tang goes onto the carrier.

**T5 with the sample player under three screens** (`SET=samples`, three screens; `SET=samples python3 enh_sim.py <folder>`, which also writes the sound of each as `sN.raw`, 16 bits, 48,000 a second). **Bare Tang only.** Over HDMI; the tone is fairly loud.

| No. | Sound | Picture |
|---|---|---|
| 1 | eight notes, each dying away, about one second a round | 320 dots in 256 colours |
| 2 | a steady tone of 500 Hz | GTURBO under 640 dots in 256 colours, screen 5 of `SET=modes`, with SAMPLES TOO LATE among its results |
| 3 | the eight notes | 704 x 480 in 16 colours |

Simulation: every value of the sound right on all three, no sample and no picture read late, no turbo RAM cycle over 40 clocks. Least margin 1.115 ns at the real clock (2/2, `CLK_NS=7.6`, checksum 0x38B7, which does not count the program's memory);
0/2 gave 0.602. **On Tang 3 (2027-01-01): all three sound right** (owner, by ear). Screen 2: border green, 12,352 blocks written and read back, 0 wrong, 49,408 times out of turbo and back, no sample and no picture read too late, longest turbo RAM cycle 40 clocks; then the one written wrong on purpose found, still no sample late.

T5's 6809 is Greg Miller's [mc6809](https://github.com/cavnex/mc6809) (BSD licence, `MC6809_LICENSE.txt`), changed by `t5_prep.py` to run
from the core's clock. The files T5 needs from elsewhere are made by that script; none is copied into the repo.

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
on J6-1, J5-3 and J5-20, the picture. T5 (Verilator, `t5_sim.py`, the whole design with its 6809, ROM and
buttons): programs 2-10 show the same picture on HDMI, dot for dot, as gime-die's 1987 GIME87; of GPARITY the first five screens were
looked at. Read data reaches its CPU 22 clocks or more before it is taken (`t5.sdc` counts on 8). Gowin: 0 failing paths, least margin
0.482 ns. GTURBO in simulation: no error in 608 blocks and 2432 switches, S1 counted as 1 wrong; with
`gime_timing.v` from before b37f7d0 it crashes within the first second and the counts stop. In turbo the read data reaches the CPU 6 clocks
or more before it is taken (`t5.sdc` counts on 5); Gowin with GTURBO: 0 failing paths in all three option sets, least margins 0.005, 0.073,
0.098 ns (place/route 2/1, 2/2, 0/1; the bitstream used is 0/1). T1-T5 passed on the Tang Nano 20K (`docs/STATUS.md`, "Tang bring-up"): T5 on 2026-12-26, all eleven programs.
