# Status (2026-12-29)

Branches: `main` is as of 2026-12-23, `dev` is ahead of it. `dev` was merged into `main` ahead of its rules as a one-time
exception (owner, 2026-12-23), so that `main` is current and not confusing: the FPGA code has not run in a CoCo, and the
full variant, last built 2026-12-19, fails one of the three timing sets ("FPGA timing margin" below). It is not a release:
no tag, VERSION stays 0.4.1. From here the rules apply again. Each new change gets its own short branch off `dev` and is
merged back once verified.

## Where things stand
- **`dev` holds everything again (owner, 2026-12-29):** the virtual sound cartridges and the enhanced modes were merged into it before the first run in a CoCo; `main` still
  waits for that run. Way back: `dev` 064ba24, the last without them, is also what the file for the first carrier test is built from.
- **Function registers (owner, 2027-01-01),** branch `sprites`, way back `dev` 7ea94e9: the second key at $FF8A, as reserved in REGISTERS.md; the identification byte is $A5. Simulated at three speeds (`sim/bfm_fnreg.v`, 38 checks each), `bfm_devsw.v` unchanged but for the identification. Not run on a board.
- **Text in 16 colours and loaded fonts (owner, 2027-01-02),** branch `text-modes`, way back `dev` acd76c7: function registers $10-$13 in place of the GIME bits first drafted, so nothing old gets a second meaning. 195 screens, every dot, 0 wrong, also
  with eight voices playing; two memory blocks. Right on a bare Tang (Tang 3, 2027-01-02: every screen of `SET=text2`); not run in a CoCo. The first Tang build had no font loader: two names used before their declaration, which Gowin takes for new, empty wires and then removes what hangs on them, with only a warning. Every simulation was right. Both build scripts now stop on it. Thirteen timing builds with the loader in pass: best 1.547 ns base, 1.131 full. All 47 checks pass with the final code.
- **Sample player, finished (owner's picks, 2027-01-01/02),** branch `sample-voices`, way back `dev` e47faad: eight voices with pitch, left and right volume, loops of any length, soft starts and stops. Over a million ticks with random
  sounds against a separate model, 0 wrong; 132 screens with eight voices, nothing late, nothing wrong; thirteen timing builds pass, best 1.387 ns base and 1.038 full. A MOD song player for the bare Tang (`SET=mod`) plays a 4-channel
  song of 1:05 exactly as libxmp does; **on Tang 3: sounds right, no sample late** (owner, by ear, 2027-01-02). An 8-channel song of half a megabyte, read from the Tang's flash chip, plays there too: sounds right (owner, by ear), no sample late. Not run in a CoCo.
- **Sample player trial (owner, 2027-01-01),** branch `sample-player`, way back `dev` 2ea6344: one voice of 8-bit samples from RAM, 32,000 a second, without the CPU (`rtl/gime_samples.v`; $FF89 bit 2, functions $40-$44; full version only). With eight such readers 132 screens simulated, nothing late, nothing wrong; thirteen builds pass, best 1.180 ns base and 1.158 full. **Sounds right on a bare Tang (Tang 3, 2027-01-01,** test `SET=samples`, by ear). Figures in [proposals/sample-player.md](proposals/sample-player.md). Not run in a CoCo.
- **Sprite pointer trial (owner, 2027-01-01),** same branch: one sprite over any screen, placed through function registers $20 and $2C-$2E (`rtl/gime_sprites.v`). 792 screens and 3,000 frames of movement simulated, 0 wrong; ten builds pass, best 1.502 ns base and 1.131 full. Figures in [proposals/sprites.md](proposals/sprites.md). **Smooth on a bare Tang (Tang 3, 2027-01-01,** test `SET=pointer`, by eye). Not run in a CoCo.
- **704 x 240 in 256 colours (owner, 2027-01-01),** branch `long-704`, way back `dev` b932d79: $FF99 = $5F, rows of 704 bytes, the first mode whose rows are read four words at a time (`gime_sdram.v`'s long reads). Simulated (`sim/beam/border.py long`): 76 runs,
  every dot, at the three speeds, every start and offset within 16 bytes, to and from other modes, with a program writing all the time: 0 wrong, no late read. GTURBO under it in the bare-Tang test's simulation: 3,744 blocks, only the one wrong on purpose, no turbo RAM
  cycle over 40 clocks. The identification byte stays $A4. **Right on a bare Tang (Tang 3, 2027-01-01):** all three screens of `SET=long`, about 253,000 blocks in turbo with 0 wrong. Not run in a CoCo.
- **704 x 480 in 16 colours and 352 x 480 in 256 (owner, 2027-01-01),** same branch: $FF99 = $D6 and $D7, two rows of 352 bytes a line, read four words at a time. Simulated (`sim/beam/border.py double`): 82 pictures, every dot, at the three speeds, 1 to 6 lines a row, both
  scrolls, 192 to 240 lines doubled, to and from other modes, 18 of them again with a program writing all the time: 0 wrong, no late read. **Right on a bare Tang (Tang 3, 2027-01-01,** test `SET=double`): both pictures by eye, 397,248 blocks in turbo with 0 wrong. Not run in a CoCo.
- **Timing margin won back (2027-01-01),** same branch. Ten builds with the two 480-line modes in: none fails; least of the six sign-off builds 0.316 ns, best files 1.465 ns base (1.0 wanted) and 1.273 full (0.75 wanted). Long chains cut, nothing to see on the screen or the bus:
  the SDRAM controller counts an operation with one moving bit instead of a state and a counter (**proved the same at every clock**, `sim/sdram_same.sh`); words of a long read go straight to the row buffer; what a dot's colour needs of the mode is put together before the
  delay memory; "E and Q low" and E's age come from registers (checked at every clock in `sim/boot_sync.sv`). Two things do come a clock (8.7 ns) later: a write to $FF89 and $FF8A acts after E falls, and a row's length follows a mode change.
- **Artifact colours follow $FF98 (owner, 2027-01-01),** branch `tv-effects`, merged into `dev` 2027-01-01, way back `dev` 1fe078f: bit 5 makes PMODE 4's two colours change places, bit 4 takes them away, as on a GIME87's composite output (Luc Dion's measurements on a
  1986 and a 1987, in gime-die's NOTES.md). XRoar and VCC do the same. The CoCo 3 ROM sets bit 5 when F1 is held at reset (from its code; not tried). `ARTIFACT_MODE` (0 none, 1 blue/orange, 2 the other way round) still gives the order with bit 5
  clear. Only PMODE 4: HDMI is an RGB picture and the palette stays. ASSUMED: a write counts from the next line's colour burst. Simulated (`sim/beam/artifacts.py`, 0 wrong); right on a bare Tang (Tang 3, 2027-01-01, test `SET=tv`, by eye); not run in a CoCo.
- **Scanlines (owner, 2027-01-01),** same branch: HDMI shows each GIME line in two rows, and the second can be 25, 50 or 75 % darker, border included, the setup menu's box not. `SCANLINES` in `gime_tang_top.v`, 0 (off) in all normal builds. Not in
  the 450- and 480-line modes, where each row is a line of its own. No memory block more, nothing on the CPU's or the GIME's side. HDMI has 480 rows (576 at 50 Hz): a monitor of 1080 cannot make them all the same height, so how even the lines look is
  for the eye. Simulated (`sim/beam/scanlines.py`, 0 wrong); looks very good to the owner on his 1080-line monitor (Tang 3, 2027-01-01); not run in a CoCo.
  **Checks of both on the core (2027-01-01):** start-up, turbo, gtiming and gwides the same line for line as `dev`; 124 still screens the same as the 1987 chip model, 79 of 80 random ones (r27 differs, as before); 57 raster programs as before; register
  timing 0 different; full border, all enhanced screens and semigraphics 0 wrong, no late memory read; the `bfm_` tests 0 failed. Ten builds, 0 failing at the real clock; best files 1.177 ns (base) and 1.415 (full).
- **The core on the new memory controller (owner, 2026-12-31),** branch `sdram-long`, merged into `dev` 2027-01-01, way back `dev` eb6279c: `rtl/gime_sdram.v` in place of CoCoTANG's `sdram.v`, its reads of four words not used yet, and no new mode. The SDRAM now runs in
  bursts of two words; the commands and their clocks are as before. **Checks on the final core (2027-01-01):** start-up, turbo, gtiming and gwides the same line for line as `dev`; 124 still screens the same as the 1987 chip model, 79 of 80
  random ones (r27 differs, as before); 57 raster programs as before; register timing 0 different; `border.py`, `enhanced.py` (493 screens), semigraphics 0 wrong, no late memory read; the `bfm_` tests 0 failed. The memory model now follows
  the mode register and reports broken rules: none. One timing change beside it: the picture's dot-rate terms come from registers. Ten builds, 0 failing at the real clock; best files 1.148 ns (base) and 1.370 (full). Bare-Tang test
  `SET=modes` built again with it (0.819 ns, checksum 0x7EBF): **all five screens pass on Tang 3 (owner, 2027-01-01);** about 415,800 blocks in turbo, 0 wrong, and the one written wrong on purpose found. Not run in a CoCo.
- **Longer memory reads (owner, 2026-12-31),** merged into `dev` 2026-12-31, way back `dev` 8ed0237: simulation only, the core unchanged. Four words a read fit at all three speeds without touching the CPU's cycles (ENHANCED-MODES, "Possible
  experiment"). The SDRAM takes that mode: test T6 on Tang 3 (2026-12-31), 1,524 passes, no error.
- **Setup menu, step 1 (owner, 2026-12-31),** merged into `dev` 2026-12-31, way back `dev` 8ed0237: the box over the finished HDMI picture, fixed pages (`rtl/gime_menu_overlay.v`, `menu/mkmenu.py`). `ENABLE_MENU=0` in normal builds: left out,
  the core as in `dev`. Simulated (`sim/menu_overlay.py`): every dot of every page at 60 and 50 Hz, off, and switched in mid-picture. Three memory blocks. Bare-Tang test `SET=menu`: all three screens right on Tang 3 (2026-12-31), by eye; the line `Card clock` was called `S-12 clock` then.
- **Full border (owner, 2026-12-31),** merged into `dev` 2026-12-31, way back: `dev` dc130fe: 352 and 704 dots by 240 and 480 lines, text in 88 and 44 columns (ENHANCED-MODES, section 10). The identification byte is $A4.
  On Tang 3 (2026-12-31) the tests `SET=border`, `border2` and `btext` are right, all twelve screens. Not run in a CoCo.
  **Checks on the final core (2026-12-31):** `border.py` and `enhanced.py` 0 wrong, no late memory read; `bfm_` window, readback, border, ffpage, psg and devsw 0 failed; 124 still screens the same as the 1987 chip
  model, 79 of 80 random ones (r27 differs, as before); 57 raster programs the same as on dc130fe; register timing 0 different; semigraphics 0 wrong; start-up, turbo, gtiming and gwides the same line for line as dc130fe.
  Ten builds, and four more of the full variant: 0 failing paths at the real clock; best files 1.131 ns (base) and 0.945 (full).
- **`wide-modes` merged into `dev` (owner, 2026-12-31),** way back: `dev` 0fc2f2d. With it: 210 lines, 450-line text, the enhanced text font, semigraphics 6, registers read back, the memory window and the notices.
  Before the merge, on the final core: start-up, turbo and the two timing programs as before; 124 still screens the same as the 1987 chip model, 79 of 80 random ones (r27 as before), 57 program screens as before,
  `regs.py` cases and empty registers 0 different. `main` still waits for the first run in a CoCo.
- **Two registers, version 3 (owner, 2026-12-30):** $FF89 for virtual devices, $FF8A for the key, identification and control; four control and three device bits free (the text font took bit 2 and semigraphics 6 bit 3, 2026-12-31)
  ([REGISTERS.md](REGISTERS.md)). Merged into `dev` 2026-12-30 (way back: `dev` fe0774f), with 16 colours in 512 and 640 dots and semigraphics 8, 12 and 24. Right on a bare Tang (Tang 3, 2026-12-30: all 13 test screens, and the seven sounds, switched on
  through $FF89, by ear); not run in a CoCo.
- **Registers read back (owner, 2026-12-31),** on `wide-modes`: while the enhanced modes are on, as on a GIME-X (ENHANCED-MODES, section 9). Simulated (`bfm_readback.v`, 12 checks at three speeds; off:
  `regs.py empty`, all reads a GIME87's). Right on Tang 3 (2026-12-31).
- **Memory window (owner, 2026-12-31),** on `wide-modes`: $FFE1-$FFE9, any byte of the 8 MB without the MMU, while the enhanced modes are on, as on a GIME-X and CoCo3FPGA (ENHANCED-MODES, section 6).
  Simulated (`bfm_window.v`, 22 checks at three speeds), right on Tang 3 (2026-12-31). Compiled for both variants with the read-back, 0 failing paths, 1.038 ns (base) and 1.131 ns (full) at the real clock
  (`PLACE=2 ROUTE=2 CLK_NS=7.6`).
- **Semigraphics 6 (owner, 2026-12-31),** on `wide-modes`: bit 3 of $FF8A, on the CoCo 1/2 text screen with $FF22 bit 4 (ENHANCED-MODES, section 5). Simulated (`semi6.py`, 30 checks), right on Tang 3 (2026-12-31).
  Ten builds with it, the memory window and the read-back: 0 failing paths in all of them. The window's address is chosen a clock earlier since (it was the slowest path of the bare-Tang test, 0.5 ns):
  best files then 1.453 ns (base) and 0.778 ns (full), ten builds, 0 failing paths.
- **Bare-Tang test for all of these (2026-12-31):** `SET=text`, five screens (`fpga/test/bringup/README.md`). **On Tang 3 (2026-12-31): all five
  screens pass;** the memory test ran 46,371 blocks (about 12 MB each way through the window) at the three speeds with 0 wrong bytes and 0 wrong registers.
- **Notices (owner, 2026-12-31):** every file of ours names its copyright and licence; `tools/check_notices.py` looks for ones that don't and runs before each commit.
- **Enhanced text font (owner, 2026-12-31),** on `wide-modes`: bit 2 of $FF8A, 256 characters with line graphics in all CoCo 3 text ([ENHANCED-MODES.md](ENHANCED-MODES.md), section 8). No more memory: it is in the block 450-line text has.
  Simulated, right on Tang 3 (2026-12-31). 0 failing paths in the six sign-off builds; best files 1.163 ns (base) and 1.095 (full). Of four more with a faster clock asked for (`CLK_NS=7.6`), two of the
  full variant (0/1 and 0/2) miss the real clock by up to 0.99 ns: not to be used.
- **Text with 450 lines (2026-12-31),** on `wide-modes`: 80 x 50, 80 x 56 and the narrower widths, attributes, blink, underline. One more memory block (10 of 46). Simulated, right on Tang 3 (2026-12-31). Ten builds, 0
  failing paths; the best base file had 0.979 ns.
- **210 lines (2026-12-31),** on `wide-modes`: $FF99 bits 6-5 = 10 while unlocked, CoCo 3 modes, text too; 420 with bit 7. Locked it stays a GIME87's setting that starts and ends no picture. Simulated,
  right on Tang 3 (2026-12-31). Ten builds, 0 failing paths in all of them.
- **450 lines (2026-12-30),** merged into `dev` 2026-12-30 (way back: `dev` b4125d1): $FF99 bit 7 in CoCo 3 graphics with rows of up to 320 bytes, HDMI only. Two more memory blocks (9 of 46). Right on a bare Tang (Tang 3, 2026-12-30: two screens, 640 dots in 16 colours, 320 in 256); not run in a CoCo. One
  full build has only 0.005 ns to spare, on a path that was there before; the best has 1.095.
- **256 colours in 640 dots (2026-12-30),** merged into `dev` 2026-12-30 (way back: `dev` b4125d1): right on a bare Tang (Tang 3, 2026-12-30), also under the turbo memory test for about 10 minutes, border green; not run in a CoCo. At 0.89 MHz the picture reads memory in the CPU cycle's idle half too, in this mode only.
- **GIME-X programs, first part (owner, 2026-12-30),** merged into `dev` 2026-12-30 (way back: `dev` b4125d1): while unlocked, $FFEF reads $21 (which value a GIME-X has is not settled: ENHANCED-MODES, section 7), with the ROM off the bus in that cycle; bit 7 alone marks a write of the
  extra colour bits; bit 1 of $FF8A keeps the control byte through the reset button. Simulated only (`bfm_devsw.v`, 45 checks at three speeds; `enhanced.py`). The memory window and
  reading registers back came 2026-12-31 (above).
- **256 colours in 512 dots (2026-12-30),** merged into `dev` 2026-12-30 (way back: `dev` b4125d1): right on a bare Tang (Tang 3, 2026-12-30); not run in a CoCo. No more memory blocks: the buffer for the 320-byte rows holds them. Still 0 failing paths in
  all six sign-off builds; it took 8 builds to find a base file over 1.0 ns.
- **The slowest path shortened (owner, 2026-12-30),** the CPU's write data into the interrupt flags: the timer's clock select ($FF91 bit 5) and the interrupt enables ($FF92,
  $FF93) are taken from the write data one clock (8.7 ns) earlier and held. Full variant: least margin of the three option sets 0.011 -> 0.653 ns, best file 0.802 -> 1.743 ns;
  base: 0.017 -> 0.309 and 1.155 -> 1.140. Simulated: no difference from the live form at any clock (`sim/boot_sync.sv` checks it), and the same output as the core before
  in boot, turbo and six timing programs; the 1987 die model's interrupt, timer, height and border checks and 124 screens all the same. It takes the write data to be steady by then, 5 clocks after E rises (it was 6) for the timer and 8 (it was 9) for the enables.
  The bare-Tang screens and sounds of 2026-12-30 ran with it; they use no GIME interrupts. Not run in a CoCo. The same flags' way from the E clock is now the slowest in some builds.
- **Device switch moved from $FFF0 to $FF8A (owner, 2026-12-29),** out of the vector area; the reset button also clears a half-entered key. Simulated: the switch (25 checks at
  two CPU speeds; a copy without the new reset fails 3 of them), all four cartridges, the 86 enhanced screens, BASIC's start at 0.89 MHz and turbo, the bare-Tang sound program.
  Not loaded in a Tang yet. Test files made before this knock at $FFF0 and still work: core and program are in one file. Why $FF8A: [REGISTERS.md](REGISTERS.md).
- **Writes to $FFE0-$FFFF no longer reach the RAM under the ROM (2026-12-29).** Our core let them through; a GIME87 does not. Measured on CoCo3 System-1 (GIME87, Boomerang
  board in 512K mode) with `fpga/test/gtiming/ffe0test.bas`: $FFE0 reads 0 (ROM) in all-RAM mode, and 85 and 170 written there leave the RAM byte at 51. Only $FFE0 was
  measured; the rest of $FFE0-$FFFF is by the gates (gime-die: no RAM cycle anywhere in $FFxx). New `sim/bfm_ffpage.v`: all 256 addresses of $FFxx written, no RAM write (the old
  core made 32, all from $FFE0 up, so $FF00-$FFDF was right). Also run: BASIC's start and interrupts at 0.89 MHz and turbo, 60 screen modes against the 1987 chip model, the 86 enhanced screens,
  the device switch and Orchestra-90. Not run in a Tang yet; no file handed out so far has it.
- **Timing margin (2026-12-29):** a file for a CoCo now needs 1.0 ns (base) or 0.75 ns (full) at the real clock; best files now 1.184 and 0.819 ns
  (`fpga/README.md`). /FS is decided one clock ahead, the same on every one of 24 million dots compared in simulation (BASIC's start, and GVPOS at 60 and 50 Hz).
  Clock crossings listed from the netlist: resets, single signals through two or more registers, the two-line picture memory, and the sound samples, which had no
  protection against being read while they change; they do now (`gime_sound_cross`, `sim/tb_sound_cross.v`). The sound test with these changes runs on the
  second Tang with no issues; the best files above have not been loaded.
- **Enhanced modes (2026-12-28):** 256 colours in five widths and a 12-bit palette, in both variants, locked until bit 0 of $FF8A is set; locked, the picture is a GIME87's.
  Ten test screens right on the bare Tang. [ENHANCED-MODES.md](ENHANCED-MODES.md).
- **Virtual sound cartridges (2026-12-28):** Orchestra-90, CoCo PSG, Game Master and Symphony 12, one mixer for all sound, and a program
  to switch them (`software/carts`). The Speech/Sound Cartridge and the IDE are dropped (owner). Whole-core tests pass; heard on the bare Tang, levels set by ear.
  Gowin, 0 failing paths in the option sets 2/1, 2/2 and 0/1 for both variants. [VIRTUAL-CARTS.md](VIRTUAL-CARTS.md).
- **Three Tangs tested bare (2026-12-29;** `fpga/test/bringup/README.md`**):** the first is weaker than the others and probably faulty; it goes in no CoCo. A test build with 0.000 ns of
  margin fails on the third as well, so margin counts. The combined `dev` (4676c8e, 0.812 ns) runs on the first and the third. The third is for the carrier: it passes the enhanced modes, the
  green screen of the base core (`dev` 064ba24, built for 1.373 ns), the sound test, T2 (1,595 passes, 0 errors) and T3; its headers go on with the carrier. The second passes everything but has square-pin headers, which do not fit the
  carrier's round-pin strips (round pins up to 0.635 mm).
- **Picture path (`dev`, 2026-12-26):** `gime_beam_video.v`, drawn in step with the raster as the GIME does it, is now the standard one.
  It equals gime-die's 1987 GIME87 dot for dot in nearly every test (`fpga/sim/beam/README.md` lists the two exceptions), needs half the
  logic, and has run on the bare Tang (A14b, A14c below). It has not run in a CoCo. The way back until it has: `OLD_RENDERER=1
  gowin/build.sh` builds the line-cache renderer as before.
- **Timer, interrupts and borders after the gates (2026-12-27, simulation):** every value read by `sim/beam/regs.py` is that of gime-die's
  1987 model: 51 single cases, timer writes at every place in the line at both speeds, VBORD in Luc Dion's 8 height cases, HBORD in 12
  modes and with the borders open. GTIMW shows the screen measured on a GIME87; VBORD 227 ns and HBORD 742 ns after E falls, as before
  (GIME87 229 and 735). $FF92/$FF93 reads return and lose the same flags as a GIME87 (GRACE, GRACEB, GRACEX, GWIDE, GCOCO). Base variant: 0 failing paths in the three option sets, least margin 0.326 ns, 3563 logic; the full variant was not built again. The Long Dusk
  0.22.1 and Dungeon Escape 0.29.0 run again from their disks with the same keys: 92 pictures, the CPU at the same cycle at every step, 91 the same dot
  for dot as before. The other (Dungeon Escape) shows a row of blinking text whose blink, clocked by the timer, now turns at another line: the new timer
  counts an expiry the old one missed. The game's timer restart, tried at 24 places with blinking text, gives the 1987 model's picture dot for dot. A 1987 does start a picture line late: measured on CoCo3 System-1 (GLATE).
- **Full variant (2026-12-27):** passes 2/1 (least margin 0.112 ns), 2/2 (0.034) and 0/1 (0.011) with the Speech/Sound Cartridge's byte handling in two clocks; at 67e5699 it
  failed 96, 110 and 44 paths. Thin: the next change can break it again. Real margin needs the text-to-speech and sound mixer paths split too, or a slower clock for the cartridges.
- **Reads of $FF90-$FF9F (2026-12-27, simulation):** as a GIME87, the byte of the cycle before (requirement 8). Register checks: 117, all as the model. Base variant: 0 failing
  paths in the three option sets, least margin 0.187 ns, 3523 logic; the full variant was not built. In BASIC (simulation) PEEK gives 126 and `LDA >$FF98` 27, at both speeds; the two
  games' loading and first scenes are unchanged (34 pictures). Confirmed on CoCo3 System-1 (GREADS), which also shows bits 7-6 of the six-bit registers as leftovers.
- **Bits 7-6 of $FF92, $FF93 and the palette registers (2026-12-27, simulation):** the byte of the cycle before, as measured. $FFA0-$FFAF keep the 2 MB page bits (requirement 8).
  Register checks: 135, all as the model. Games' loading and first scenes unchanged (34 pictures). Base variant: least margin 0.120 ns, 3505 logic; full variant 0.020 ns, 9620 logic;
  0 failing paths in all three option sets for both.
- **Games on the new picture path (simulation, 2026-12-26), loaded from their own disks with Disk BASIC, the same keys on the old renderer:**
  The Long Dusk 0.22.1 (title, hero, map scrolling, a battle): 68 pictures, all the same dot for dot. Dungeon Escape 0.29.0 (title, walking,
  turning, map, legend, menu, help): 24 pictures; view and panel the same; below the split the letters have the shapes read from CoCo3
  System-1 and stand one dot further left. The CPU runs through the same cycles, no picture read is late. The letters' place in 80 columns is
  gime-die's; in 40 columns GPARITY measured it on CoCo3 System-1, and the photo of GSCR6C (80 columns) is nearer to it than to the old one
  (0.8 against 1.8 dots), but its edges are too soft to settle one dot. PMODE 4 and HSCREEN 2 drawn from BASIC: the same dot for dot. These runs
  found the swapped blink; after the fix, Dungeon Escape's loading and 3D scenes (8 pictures) and the two BASIC screens were run again. The
  Long Dusk and Dungeon Escape's other scenes were not: they are from the build before the fix. Base variant with the fix: 0 failing paths in
  the three option sets, least margin 0.034 ns; the full variant was not rebuilt.
- **Core (v0.4.0):** boots BASIC in simulation; memtest passes all 8192K and reads GIME87-XYZ; DUNGEON matches its
  screenshots pixel for pixel. Untested then: real hardware, sound, disks, HEXMAP.
- **Core (current, 2026-12-15):** frame, sync, HBORD/VBORD, the keyboard interrupt, timer counts and timer writes, and
  the picture lines at 60 and 50 Hz match a GIME87 in every test we have (`fpga/test/gtiming/README.md`; requirement 8 in
  `hardware/REQUIREMENTS.md`). Text blink follows the timer as measured on a GIME87 (2026-12-23, GBLINK). PMODE 0 and 2 row heights corrected 2026-12-24 (simulation only; the full variant fails one of its three timing sets with it, CHANGELOG). Timer, VBORD and 0.89 MHz E phases corrected 2026-12-16: in simulation, against the E fall: timer /IRQ 340 ns at 1.79 MHz (GIME87 about 352 ns); VBORD /IRQ 227 ns at 1.79 and 0.89 MHz (GIME87 229 / 240 ns); HBORD /IRQ in CoCo HRES 0xx 183 / 742 ns (GIME87 176 / 735 ns). $FF92/$FF93 reads as a GIME87 since 2026-12-27, its lost HBORDs included: GRACE, GRACEB and all nine GRACEX settings switch and lose on the same cycles (requirement 8).
  Compiled with Gowin EDA, 0 failing paths in the three sign-off option sets. Untested: everything
  on real hardware, and whether monitors accept the HDMI frames (912x526 at 59.69 Hz; 912x628 at 50.00 Hz).
- **Two boards, all through-hole, routed drafts** (`hardware/main`, `hardware/plug`; `hardware/build.sh` rebuilds and checks):
  main board 74.1 x 67.5 mm, 4 layers; plug board 2 layers. 0 unconnected, 0 DRC errors, 0 ERC, 254 connection and position
  checks pass, 0 silkscreen findings (2026-12-19, after U7 replaced Q1-Q3, the carrier was re-routed and the full Tang outline was added; re-routed after U3 and U4 moved up one pin and C8 moved beside U2, after D6 and reset drive swapped Tang pins, and after U6 and U7 moved to the Tang's 5 V; plug re-routed 2026-12-21 round the key block's screw hole). Warnings: courtyards
  touching by design (main 50: resistors at 2.54 mm, decoupling caps beside their chips, U7 beside R17; plug 1);
  short track pieces under 0.15 mm (main 14, plug 56, review tool). Main board 49 vias, worst detour 1.64x (DX1), routed again 2026-12-27 after J5-J7 moved onto the openings of CN4-CN6 (they had stood over the solder holes, 2.1 mm off: BOARDS). Independent review 2026-12-27: no wiring or orientation error; C2 touched R31 (moved 0.5 mm). Printed template on CoCo3 System-2 the same day: the relay and C24 stand under the rear edge, so the carrier goes 3.5 mm higher on double-plastic headers (BOARDS). Pin positions confirmed with real header strips on a stock CoCo 3 and the Athena (2026-12-28). To do: measure the double-plastic header and try its height, paper strips for the cables. Plug: 43 vias, worst detour 2.47x (D6), within the 2.5x target. **Not for ordering yet: see Review.**
- **Layout and routing (2026-12-09):** "flow" placement: Tang at the left, address buffers U2 U3 and data buffer U4 in a row, input
  and output buffers U5 U6 below, data resistors R1-R8 at the right. Compared on the same placement: own router 2966 mm of track
  and 113 vias; Freerouting 3220 mm and 35 vias; Quilter (web service) 3273 mm and 67 vias, with thinner power tracks and no outer
  ground fill. **Main board routed with Freerouting** (`hardware/fr/`, the shared pipeline; result kept in `hardware/main.routes`);
  plug board with our own router (Freerouting left 2 nets unrouted on it).
- **Debug socket board (2026-12-21/22):** `hardware/plugdbg`, the plug board plus J8, a 2 x 14
  header (holes only) with the 21 GIME pins the plug board leaves unconnected (REQUIREMENTS "Debug socket board"; BOARDS).
  4 layers (In1 ground plane): on 2 layers neither our router nor Freerouting finished it. Routed with Freerouting, best of
  4 runs; 0 unconnected, 0 DRC errors, 165 more connection checks pass. Independent review 2026-12-22: correct; +5V
  re-routed with 0.3 mm clearance (it had passed 0.155 mm from eight plug pads), doc fixes. J8's pin legend taken off the
  board 2026-12-23 (the table is in BOARDS). The shared clean-up tool (neo-private pcbkit.py)
  shorted In2 tracks across pads until fixed there (neo-private f12420e: KiCad 9+ layer numbering).
- **Socket board plug: fit test passed (2026-12-24).** All 68 pins, key block and screw on a printed stand-in plate: 25.15 mm across
  the pins, all the way down in the Athena's socket and a stock CoCo 3's, very firm, pins straight afterwards. Pin rows now
  12.25 mm (were 12.30) on both socket boards; corner marks on the silkscreen; the block's corner tabs dropped, its peg keeps
  it from being screwed on turned. DRC 0 errors, 418 connection checks pass. Not tested: electrical contact.
- **Two-layer main board, tried:** the signals route, but the ground breaks into about 35 pieces with 19 missing connections.
- The earlier one-board design is in `hardware/old-one-board`.
- **Tang Nano 20K:** arrived 2026-12-18 (early); bring-up started, see below.

## Tang bring-up (docs/BRINGUP.md part A; started 2026-12-18, headers not yet fitted)
Bitstreams from `dev` d1c4282 plus the HDMI encoder fix (T1-T4 "encfix"), loaded to SRAM with Gowin Programmer
V1.9.11.03 Education (Windows).
| Test | Result |
|---|---|
| A1 | pass: USB Debugger A channel 0 (A/0) finds one device; chosen as GW2AR-18C (the Programmer offers GW2A-18C too: same ID); ID code 0x0000081B; T1 user code 0x000074E6 |
| A2 | pass (outline, holes, heights): the owner's board is v3923; Sipeed publishes the drawing and STEP model for v3921 only (dl.sipeed.com TANG/Nano_20K 4_Dimensional_drawing and 5_3D_file). From them: 54.04 x 22.55 mm, 2.54 mm corner radius; 2 rows of 20 holes, 1.0 mm, 2.54 mm pitch, rows 20.32 mm apart, centred across the width (1.13 / 1.11 mm from the long edges); along the length not centred: first hole centre 2.61 mm from the USB-C end (where S1 and S2 are), last 3.17 mm from the HDMI end. Measured on the v3923 board (calipers): board end to the nearest hole edge 2.11 mm (USB-C end) and 2.67 mm (HDMI end), as v3921; board 1.61 mm thick; tallest part the HDMI socket, 5.75 mm above the board. Carrier footprint outline: corrected to the measured positions (3c44e94); holes unaffected |
| A3 | pass: the header's 5 V (position 40) is the USB 5 V with no diode between: powered from USB (USB tester reading 4.87 V earlier the same day), header position 40 to GND (39) read 4.931 V on a multimeter, no diode drop (a diode would show 0.2-0.4 V less). So D1 on the carrier is needed, as designed; unpowered, header position 40 beeps (continuity) to the VBUS contact of a USB-C to USB-A cable plugged into the Tang (the A plug's other outer contact beeps to GND, position 39) |
| A11 | pass: T3 identify mode, logic analyser (24 MHz, five captures of 8 pins) on all 34 header I/O pins: every burst on every pin had its expected count, so every pin is where the pin map (`hardware/gen_sch.py`, `fpga/test/bringup/t3.cst`) puts it. T3 counts the left row by Sipeed's J5 numbering (J5 pin 1 at the USB-C end), the reverse of our header positions 21-40: count = 61 - position. One-sample (42 ns) spikes on some channels, only at other pins' edges and following the clips next to busy pins: crosstalk between the analyser leads, set aside |
| A12 | pass: T3 self test with the round headers soldered: no red (no pins joined) and no yellow (no pin held). Half-blue (changes by itself while released) on pin 26 (HDMI hot-plug, driven by the connected monitor) and pin 18 (on-board LED with 510 ohm to 3.3 V); the BL616 pins 75, 76, 86 stayed green |
| A4 | pass for E and Q: flash erased (exFlash Bulk Erase thru GAO-Bridge), nothing loaded (monitor in standby, no litex> prompt); multimeter (DC volts, about 10 Mohm input, typical: ASSUMED) to GND, no other load: E (IO51, pos 32) 1.93 V, Q (IO76, pos 38) 2.62 V. A pin driven high would read 3.3 V; these are a very weak pull or leakage (equivalent to roughly 7 Mohm and 2.6 Mohm to 3.3 V against the meter), so the carrier's 4.7 k pull-downs (R12, R13) hold E and Q low (a few mV). The BL616 does not drive IO76 in this state. With the logic analyser's clips on, every pin read 2.9-3.3 V: the analyser's inputs pull up (it also reads unconnected inputs as high), so its readings are not the Tang's. Not measured without the analyser: S0-S2 and the buffer enables (the carrier's 10 k pull-ups set those high; IO15-IO20 also carry the Tang's own LEDs to 3.3 V) |
| A5 | pass (setting): this board's BL616 firmware has no `pll_clk`; its command is `clk` (`clk set <chip> <clk> <freq>[k\|M]`, `clk save`, `clk forget`, `clk ssc`, `clk regs`; reached from the FPGA's terminal on the first USB serial port, 115200 baud, with Ctrl+X, Ctrl+C, Enter). `clk set 0 0 28.63636M` set CLK0 to 28636360 Hz on PLL A (target 28636363.6 Hz: -0.13 ppm); saved with `clk save`. Clock pins (T1, logic analyser at 24 MHz, 0.1 s): pin 73 (clkin / 1024) and pin 74 (core clock / 4096) both 27962.06 Hz, square (50.0 % high), period 35.763 us, identical to the last digit, so the PLL is locked at 4x; 112 ppm below 28636360 / 1024 = 27965.2 Hz, within the analyser clone's own timebase error (not calibrated) |
| A6 | pass: after a power cycle `clk` still shows CLK0 28636360 Hz, PLL A; T1 loads and shows its picture |
| A7 | pass: monitor reports 720x480 at 60 Hz; colour bars and frame counter stable |
| A8 | pass: monitor reports 720x576 at 50 Hz (S2); stable |
| A9 | pass: test tone heard (S1) |
| HDMI first column | found on T1: the left edge of the white frame was missing. Our HDMI encoder sent column cx+1 in column cx (the colour one clock ahead of the encoder's active-picture timing; as the original encoder), so column 0 never went out. Fixed in `rtl/hdmi_encoder.v` (simulation: columns 0-719 sent, 720 per line); with the fix all four edges show at 60 and 50 Hz on the monitor |
| A10 | pass: T2 (SDRAM, all 8 MB, the core's controller and settings) ran over 30 minutes with the status bar green and 0 errors; S2 (one word written wrong on purpose) turned the bar red and the error count to exactly 1 |
| A14 | pass: T4 (the full core, `dev` base, no CoCo connected) loads; the monitor reports 720x480 at 60 Hz, steady with no flicker or loss of sync; the whole screen CoCo-mode green (the core's reset state with no CPU to set up the video); the FPGA between cool and slightly warm to the touch after a few minutes |
| A14b | pass (branch `beam-video`, 2026-12-26): T5, built from 000408e plus the timing changes committed with this note, bare Tang, monitor at 720x480. All ten programs show the simulated picture; steady by eye, no flicker or stray dots, board warm (over 20 minutes). Read from photos, straightened and compared with the simulation: GPARITY, all 16 screens (shapes, positions, row heights, colours; single dots at edges cannot be judged in a photo). GRASTER, 63 step edges: 0.2 dots from the simulation on average, 1.6 at most, drifting smoothly as lens distortion does; step 7.96 dots (8); last step of the upper staircase 448.5 dots (simulation 450, photo of a GIME87 449). GRASTER2: the 4-dot tick past the right edge on the mode-change line, as in the photo of a GIME87. GVPOS: all 14 rows of its table (60 and 50 Hz) the same as on the GIME87. GPALGAP6 and 7: every mark in its place, the stripes too fine to check by dot. Of the programs with several steps, only the first was seen (GPARITY: all). Not covered: the CoCo's own CPU and bus; turbo: A14c |
| A14c | pass (branch `beam-video`, 2026-12-26): T5 program 11, GTURBO, bare Tang (place/route 0/1 build): turbo under 80-column text with attributes, about half an hour: 1,143,152 blocks of 250 bytes written and read back with 1 wrong, the one written wrong on purpose with S1; 4,572,608 times out of turbo and back; no picture read too late; no turbo RAM cycle over 40 clocks; about 41,000 CPU cycles a frame (29,982 at 1.79 MHz). Read from photos of its screen. Not covered: the CoCo's own CPU and bus |
| A13 | with T2: 0.21 A at 4.87 V, 1.02 W at the Tang's USB input (USB tester, 0.01 A steps); with T4 (the full core, `dev` base, no CoCo connected): also 0.21 A at 4.87 V, 1.02 W. The carrier's budget assumes 0.3 A. Not measured: the core with a running CPU (bus pins switching; needs the carrier) |

## Decisions (owner)
- HDMI only first.
- Gowin EDA 1.9.11.03 Education (Linux), run in the cloud workspace, is the only FPGA build and timing sign-off
  (2026-12-11; the open-source flow is retired).
- Must suit both the Neo case and an original CoCo 3 case: 36 mm or more from the top of the memory connectors to the
  underside of the original case's top shell (owner, measured 2026-12-18; an earlier rough figure was about 40 mm).
- **Two boards (approved 2026-12-08):** a main board on the memory connectors CN4-CN6 with the Tang and all chips, and a thin
  board in the GIME socket, joined by two 20-way 1.0 mm flat cables
  (contacts on opposite sides, one 45-degree fold each).
- **Cables run near-to-near and far-to-far (2026-12-09):** J3 (address) from the main board's right connector to the plug's rear one,
  J4 (data) from the main board's left connector, over J3, to the plug's front one. Each cable folds on its own, J4's over J3's,
  so the stack never flips. J3 3 in (Molex 0151670360), J4 5 in (0151670364). Runs measured 65 and 110 mm, 2026-12-28 (first estimated 58 and 108;
  the paper-strip test on the fit template decides).
- **Tang on machined round-pin sockets (2026-12-19, replaces the Samtec SLW low-profile sockets of 2026-12-09):** the owner's
  round gold headers are soldered to the Tang; the carrier has two 1 x 20 machined socket strips (Mill-Max 310-43-120-41-001000,
  chosen 2026-12-19: gold contacts, tin tails; 0.8 mm holes). Tang underside 7.2-8.2 mm above the board, HDMI top
  14.6-15.6 mm, depending on the header-to-strip gap, with 36 mm or more available (`hardware/REQUIREMENTS.md`). All through-hole. Connector: Amphenol HLW20R-2C7LF,
  as on the keyboard boards; rated 10 (series data sheet) or 30 (product page) cycles, so leave the cables plugged into the main
  board and unplug only at the plug board. Early mock-up, since superseded: `img/mockup-memory-area.png`.

## Cable simulation (2026-12-08)
- Turbo boot with 2 ns added each way: no bad reads, no address errors. 5 ns passes, 6 ns fails (address reaches the FPGA too late).
  The ribbon should add about 0.5 ns (`hardware/sim/ribbon_e_clock.cir`).
- E noise with 8 data lines switching: 0.1-0.3 V, 0.5 V at 15 nH of ground (`hardware/sim/ribbon_ssn.py`, cable values ASSUMED).

## Signal list (v0.4.0 boards)
GIME pin = socket pin. 30 fast signals go on the two cables; 8 slow ones on the motherboard's Z traces; none use both.

**Cable J3 (address; main board right connector to plug rear):** contact 1, 7, 14, 20 = GND

| Signal | A0 | A1 | A2 | A3 | A4 | A5 | A6 | A7 | A8 | A9 | A10 | A11 | A12 | A13 | A14 | A15 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| GIME pin | 25 | 26 | 27 | 28 | 43 | 44 | 45 | 46 | 47 | 48 | 49 | 50 | 51 | 52 | 53 | 54 |
| Contact | 3 | 18 | 2 | 8 | 17 | 6 | 11 | 5 | 16 | 19 | 4 | 13 | 9 | 10 | 12 | 15 |

**Cable J4 (data and timing; main board left connector to plug front):** contact 1, 3, 5, 10, 15, 20 = GND

| Signal | D0 | D1 | D2 | D3 | D4 | D5 | D6 | D7 | E | Q | R/W | S0 | S1 | S2 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| GIME pin | 12 | 13 | 14 | 15 | 16 | 17 | 18 | 19 | 6 | 7 | 8 | 31 | 30 | 29 |
| Contact | 17 | 19 | 13 | 12 | 16 | 11 | 14 | 18 | 2 | 4 | 9 | 6 | 8 | 7 |

**Z traces:** the plug board joins each GIME signal pin to an unused Z pin; the motherboard trace carries it to CN4.

| Signal | Direction | GIME pin | Z (GIME pin) | CN4 pin |
|---|---|---|---|---|
| /IL0 | to GIME, from the cartridge port (/CART, CN1 pin 8) | 22 | Z0 (32) | 3 |
| /IL1 | to GIME, from IC15 (74LS04) | 23 | Z1 (33) | 4 |
| /FIRQ | to CPU, open collector | 20 | Z2 (34) | 5 |
| /IRQ | to CPU, open collector | 21 | Z3 (36) | 6 |
| /HSYNC | to PIA (R29, 220 ohm series) | 56 | Z4 (37) | 9 |
| /RESET | from motherboard; held low until the FPGA is loaded | 9 | Z5 (38) | 8 |
| /IL2 | to GIME, from IC15 (74LS04) | 24 | Z6 (40) | 7 |
| /VSYNC | to PIA (R30, 220 ohm series) | 55 | Z7 (41) | 10 |

**Memory connectors only:** +5 V CN6-11 (through D1); GND pins 1 and 12 of each; /RAS CN4-2, /CAS CN5-6, /WE0 CN5-8, /WE1 CN6-2 pulled high, so the stock RAM stays idle.

**Not used:** Z8, RAMD0-7, EXTAL, XTAL, TEST, R, G, B, CVIDEO, and the GIME's power pin.

## Slow-signal simulation (2026-12-08)
- HSYNC and VSYNC ring badly on the Z traces: in the worst case the PIA sees false edges. **220 ohms in series with each fixes it.**
- With those, IRQ, FIRQ and RESET stay well above 2 V. 2 V is the right limit for IRQ and FIRQ, but an MC6809E needs
  4.0 V on /RESET (VIHR, Motorola MC6809E data sheet), which this simulation did not check: measured at bring-up instead. IRQ takes 0.25 us to rise after release, quick enough for turbo.
  (`hardware/sim/z_slow_signals.py`; trace and coupling values ASSUMED.)

## Review (2026-12-08, independent)
No wiring errors; GIME pin-out, memory connectors, cable order and cable type confirmed. Done in v0.4.0:
- R29 and R30, 220 ohms in series with HSYNC and VSYNC (from the simulation).
- Plug pins: Samtec TMS-117-01-L-S strips (0.45 x 0.5 mm, measured), four per plug, holes 0.70 mm, rows at 12.25 mm (fitted 2026-12-24). Their 2.5 mm plastic
  holds the board clear of the socket rim. Every position is drilled, because the strips carry all 17 pins a side.
- "REMOVE THE GIME FIRST" on both boards; chamfered corner marked on the plug.
- C1, C2, C8 moved clear of the Tang's USB plug (C8 was still 1.5 mm into the path of a 12.35 mm-wide plug head; moved beside U2 2026-12-19, second review m2); Q2 and Q3 moved beside Q1; J3 and J4 spread apart so the left cable can climb over.
Still to check: the flat cables beside RF1 (about 1 mm).
On the real Tang: Q_3V must stay low before the FPGA loads. Never load FPGA-Companion firmware (it drives pins 76 and 86).

## FPGA timing margin (survey 2026-12-13)
Sign-off rule (revised 2026-12-16): 0 failing paths in place 2/route 1, place 2/route 2 and place 0/route 1 in the base
variant, for every change. The full variant with the virtual cartridges is built and reported for every change but does
not block it; nothing goes to `main` or is tagged until the full variant also passes all three (one exception: the 2026-12-23 merge). (2026-12-15 to
2026-12-16 the full variant was part of the rule; the work below showed it cannot be held there change by change.) At 05a12df all
seven option sets that build (place 0/1/2 x route 0/1/2 as available; place 3 and 4 do not build) pass with 0 failing
paths; lowest clk108 Fmax 114.57 MHz against 114.55 MHz, worst slack 0.001 ns.
- Near-critical paths (within 5 % of the period) are all in the HDMI scanline renderer (gime_scanline_buffer.v: the
  fetch-address cone into byte_address, colour index to hdmi_pixel_latched), the compatibility capture and the memory
  arbiter's refresh counter. None are in the CPU bus logic. A change elsewhere can still fail timing there through
  placement (seen with an RTL change on 2026-12-13: 6 and 55 failing paths in two option sets).
- Registering the $FF9F refill compare (fill_y == take_y): tried 2026-12-13 and not kept (worst slack 0.001 -> 0.011 ns
  only); kept 2026-12-16 (ft_eq), when the VBORD change failed place 0 / route 1 by 0.284 ns on fill_y -> byte_address.
- The known structural fix: compute the fetch address one state earlier (registered calculated_byte_address). Done
  2026-12-18 (PIXEL_PREP state, one clock per pixel; a line fill has about 1236 clocks spare).
- 2026-12-14: the 50 Hz change (no logic in the renderer) failed place 0 / route 1 by 0.726 ns, through placement:
  `vertical_scroll` -> top-border setup-change compare -> renderer DMA registers, and fill_attributes -> byte_address
  (-0.223 ns). Fixed by giving the renderer its own copy of $FF9C one clock after the register (a $FF9C write reaches
  the renderer 8.7 ns later); the 18 picture regressions are identical. After it: 0 failing paths in all three sign-off
  sets, worst slack +0.320 / +0.038 / +0.064 ns (118.90 / 115.05 / 115.39 MHz). The calculated_byte_address fix was not
  needed.
- 2026-12-15: the 279 ns timer change (gime_registers.v only) failed place 0 / route 1 by 0.026 ns, again in the
  renderer (h_tag0 -> h_pending_y, effective_screen_base -> dma_advance_pending, colour index -> pixel). The renderer's
  5-bit binary state, decoded into many registers, was the closest group across builds; it is now one-hot
  (parallel_case), and the 10-bit last-pixel compare in front of the 261-bit artifact shifter is a registered flag.
- 2026-12-15/16, looking for margin for the timer change (it failed 5 of 6 builds, worst -1.149 ns). Tried, measured,
  not kept: removing compatibility mode from fast_mode in the socket build (provably the same value; base then failed all
  three sets); Gowin options replicate_resources, frequency and maxfan (bitstreams unchanged); region constraints
  (GROUP/GRP_LOC) from the best build's cell positions (396 and 505 unrouted nets); fill_y == take_y as a register
  (exact, pictures identical; full variant down to -0.76 ns on dev, -2.4 ns on clock-split). Each removed path only
  moved the placement. Branch clock-split moves the virtual cartridges to clk57 (half the core clock, a CLKDIV, bridged
  at E fall, reads answered from the live bus): base unchanged, full -0.045 / +0.016 / -0.005 ns with all three carts
  on clk57; its worst paths are core paths. Conclusion: the core sits at the limit and placement decides; hence the
  revised sign-off rule above.
  18 picture regressions identical. The renderer is no longer the closest group, but the overall margin is the same:
  the closest paths are now spread over the memory start-up test, arbiter, E/Q timing and registers. The design sits
  near the 8.73 ns limit everywhere at 114.5 MHz (4 x 28.636 MHz, needed for the GIME87's edges); real margin would
  need parts of the design (virtual cartridges, possibly the renderer) on a slower clock. The full variant, compiled
  for the first time since the Gowin timing work, also passes all three sets.
- 2026-12-19, full variant at b33fee6 (before a release to `main`): place 2/route 1 passes (+0.003 ns, 114.59 MHz),
  place 2/route 2 passes (+0.010 ns, 114.67 MHz), place 0/route 1 fails (25 endpoints, total -6.678 ns, worst -0.615 ns,
  107.0 MHz). Failing paths: the IDE LBA register (-0.615 ns), the sound mixer's held samples (to -0.388 ns), the speech
  chip's effect logic, and, in this placement only, two core paths (R/W to the SAM-select state -0.536 ns, one renderer
  path -0.141 ns). Decision (owner, 2026-12-19): `dev` stays unmerged until the code has also run in a CoCo on the
  carrier (merged anyway 2026-12-23, owner: see the top); real margin (virtual cartridges on a slower clock, branch `clock-split`, or the renderer fetch-address change)
  is a later, separate change.
- 2026-12-19/20: moving reset_drive onto the HDMI DDC clock pin (review m4) failed base place 0/route 1 (2 endpoints,
  -0.085 ns) in the renderer: byte_address and source_x through the byte and dot select into color_index_latched.
  Fixed by registering the graphics dot index one clock before DECODE_PIXEL (graphics_index_r, wide16_index_r): 19
  picture regressions identical (old and new build, sim/run_pic.sh). With the pin move: base 0 failing paths in all
  three sets, 120.16 / 120.69 / 123.90 MHz (place 0/route 1, 2/1, 2/2), the first real margin (about 5 %); full
  variant passes 2/1 (115.56 MHz) and 2/2 (115.19), fails 0/1 (17 endpoints, worst -0.168 ns, IDE LBA and the speech
  mixer only).

## Open
- Flat cables: confirm the Molex end thickness is 0.3 +/- 0.05 mm (FCI JSA 93383).
- Cable parts: J3 Molex 0151670360 (3 in), J4 0151670364 (5 in), both opposite-side (Type D). **Not 0151670361 or 0151670363: same-side.**
- 68-pin plug: Samtec TMS pin strips with a printed block first; Winslow W9305 (through-board) as the fallback.

## Next (FPGA, `dev`)
1. ~~Second stock CoCo 3 (GIME87): GVPOS, GCOCO, GRACEB, GRACEX~~ Done 2026-12-15: the same as the first chip within
   the analyser's 41.7 ns step (`fpga/test/gtiming/README.md`).
2. Each on its own branch: timer phase, VBORD /IRQ phase, E phase at 0.89 MHz.
3. ~~When the Tang arrives: first bitstream on hardware, HDMI at 60 and 50 Hz on a real display.~~ Done 2026-12-18
   (T1; Tang bring-up above).
4. Later, to discuss first: line-timed $FF9F, palette and border effects at 50 Hz (60 Hz only now).
5. Later, to research first (owner, 2027-01-02): several FPGA images in the Tang's flash chip and what that allows for starting, loading and dividing up
   the flash. Read so far, in Gowin's UG290-2.7.6E, section 7.5.4 (MULTI BOOT) and the pin table: power-on always loads the image at address 0; each image
   holds the address of the next; a low pulse of at least 25 ns on RECONFIG_N loads that one; the FPGA's own logic may give the pulse. An image is about
   0.9 MB, the chip 8 MB. Ideas: a known-good image to fall back to, parts that do not fit into one image, and the rest of the flash for data. Not known
   yet: whether the Tang Nano 20K brings RECONFIG_N out in a usable way, how long a load takes, and how the CoCo must be held while there is no GIME.
6. Later, once the code runs in a CoCo (owner, 2027-01-02): a small 6809 sound library for the sample player, out of `fpga/test/bringup/modplay.asm`: play a song, play an effect, fade out. To settle then: its tick from the GIME's timer or
   called by the program (split screens use the timer), other interrupts let in during a tick (up to about 5 ms with 8 channels at 1.79 MHz), one voice a channel so that a 4-channel song leaves four for effects, and a check
   that the sample player is there at all.
7. Possible enhancements, ideas only (owner, 2027-01-02), after the sprites, which may cover most of it. Each would work like the sample player: the program writes a list of jobs in RAM and says go. Sizes are guesses.
   - **Block copier ("blitter"):** copies, fills and draws images in RAM, with a see-through colour; 3 to 5 % of the chip. For what sprites don't do: backgrounds, tiles, windows, clearing, filled shapes. It would be the first part that
     writes to RAM beside the CPU and the picture; so far only reads are lent out.
   - **3D math:** rotates and projects a list of points in RAM; 2 to 4 %. One of the chip's 48 multipliers is in use.
   - **Floating point:** add, subtract, multiply, divide, square root; 5 to 10 %. In Color BASIC's own number format a small patch could make BASIC programs calculate faster unchanged (guess: 1.5 to 2 times overall). Here one
     calculation at a time through the function registers does pay: the 6809 needs a thousand cycles and more for one.
   - **Decompressor:** 1 to 2 %. Not worth it: single multiplications through the function registers, where getting the numbers in and out would eat most of the gain.

## Next (boards)
1. ~~Fit template in the computer, paper strips for the cables, test print of the plug, the Tang alone.~~ Done by 2026-12-28.
2. ~~Independent review of the two socket boards.~~ Done 2026-12-28: no wiring, orientation or pin-number error; its findings are fixed (CHANGELOG).
3. Owner: the double-plastic J5-J7 headers: measure one, try the height over the relay and C24.
4. Final review of both boards. Parts: [BOM.md](BOM.md).
5. Done: lfantoniosi applied GPL-3.0-or-later to CoCoTANG (2026-12-13); the repository is public from 2026-12-17.
