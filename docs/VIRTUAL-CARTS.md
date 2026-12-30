# Virtual cartridges and HDMI sound

Started 2026-12-09 at the owner's request. All of it is FPGA work: the boards stay as they are (no analog SND pin in Rev A, owner 2026-12-09), so the
cartridges are heard over HDMI only. Only the cartridges' sound (and Orchestra-90's DACs) is built in: no ROM, flash, RAM or joystick port of theirs.

| Cartridge | Addresses | What is built | At power-up |
|---|---|---|---|
| Orchestra-90 | $FF7A (left), $FF7B (right), write only | two 8-bit DACs, stereo | on |
| CoCo PSG | $FF5D (bit 0: chip clock, 0 = 2 MHz, 1 = 1 MHz), $FF5E (register number), $FF5F (data, read and write) | YM2149 | off |
| Game Master Cartridge | $FF41, write only | SN76489A at 4 MHz | off |
| Symphony 12 / Philharmonic 12 | $FF60-$FF63 (6821), $FF64-$FF67 read $FF (no piano key held) | four AY-3-8912, two a side, stereo | off |

**Dropped (owner, 2026-12-28):** the Speech/Sound Cartridge and the Glenside IDE. Their code is still here (`ENABLE_SSC=1`, `ENABLE_IDE=1`), but no variant
builds it. Tried again 2026-12-30: the IDE passes; the speech cartridge's sound chip works but its speech stays silent in our test, before and after
the registers changed; not looked into. What was done on them is under "Progress".

**Tested:** in simulation, and by ear on a bare Tang (2026-12-28, `fpga/test/bringup/README.md`, "T5 with sound"). Not in a CoCo, not with any real program,
and not compared with real cartridges.

## Switching them
`software/carts` is a small program for Disk BASIC: `LOADM"CARTS":EXEC` lists the cartridges this build has and turns each on or off. For programmers:
the register is $FF89, opened at $FF8A, described in [REGISTERS.md](REGISTERS.md). The setting survives the CoCo's reset button and is lost at power-off.

**A real cartridge at the same addresses:**
- CoCo PSG and Game Master: while the built-in one is on, its cycles are kept from the cartridge port (S0-S2 = 7), so a card there that relies on the
  port's select does not see them. That also keeps the Game Master's writes from a Tandy disk controller, whose motor latch answers at $FF41 too.
- Symphony 12: a real one decodes the address bus itself, and so does a CoCoFLASH ($FF64-$FF67). Both would answer the same reads as the built-in one:
  **keep it off while either is plugged in.**
- Orchestra-90: written only, so the built-in one can stay on beside a real one.

## Where the logic comes from
| Part | Our file | From | Licence |
|---|---|---|---|
| HDMI with sound | `hdmi_encoder.v`, `hdmi_packets.v` | Sameer Puri's HDMI core | MIT OR Apache-2.0, used under MIT |
| The CoCo's own sound (6-bit DAC, single-bit sound, rebuilt from bus writes), Orchestra-90 | CoCoTANG's `coco_pia1_dac.v`, `coco_orchestra90.v` | CoCoTANG | GPL-3.0-or-later |
| YM2149, AY-3-8912 | `gime_jt49.v` (changed copy), the rest of JT49 from CoCoTANG's tree | JT49, Jose Tejada | GPL-3.0-or-later |
| SN76489A | `jt89/` (changed copy) | JT89, Jose Tejada | GPL-3.0-or-later |
| The cartridges round the chips, the mixer | `gime_cart_psg.v`, `gime_cart_gmc.v`, `gime_cart_sym12.v`, `gime_sound_mix.v` | ours; registers from the CoCo PSG user's manual, the Symphony 12 owner's manual and the [Philharmonic 12](https://github.com/go4retro/Philharmonic12) schematic | GPL-3.0-or-later |

See [LICENSING.md](../LICENSING.md).

**Taken from documents, not checked against a real cartridge:** the Game Master's 4 MHz clock (from MAME's source); which two of the Symphony 12's chips are
the left side (1 and 2 here). The Symphony 12's chips run at a fixed 0.895 MHz as on the Philharmonic 12, so their pitch does not change with the CPU speed;
the sound clock, bit 7 of $FF89, gives them the CPU's E instead, as on the original.

## Mixer
`gime_sound_mix.v` averages each source over most of a 48 kHz sample (the chips switch far faster than that), takes out its steady level, adds them all and
limits the sum once. Levels were set by ear on the bare Tang (2026-12-28): largest swing, of 32767, DAC 10080, Orchestra-90 20480 a side, PSG 21420, Game Master
20400, Symphony 12 21420 a side. Close enough for now (owner); proper tuning comes with everything running in a CoCo.

## Tests
Whole core in simulation, a bus model in place of the CPU: `bfm_orch90.v` 9 checks, `bfm_psg.v` 22, `bfm_gmc.v` 13, `bfm_sym12.v` 21, `bfm_devsw.v` 30, all
pass (2026-12-28). `tb_sound_mix.v`: the mixer alone. `fpga/test/bringup/snd_sim.py`: a 6809 program plays each cartridge; pitches within 0.6 %.

The switch was at $FFF0 from 2026-12-10 moved to $FF8A on 2026-12-29 (owner: nothing of ours in the vector area), and became $FF89 and $FF8A on 2026-12-30; reasons and what else was looked at in
[REGISTERS.md](REGISTERS.md). **To settle later:** a physical toggle (for example holding reset about 2 s) with feedback over HDMI.

## Later (owner 2026-12-10): GIME-X enhanced modes
The enhanced video modes are the GIME-X's; the GIME-Z adds turbo and 2 MB but no video modes that we could find (2026-12-17).
In `dev` since 2026-12-29, a prototype: [ENHANCED-MODES.md](ENHANCED-MODES.md), bit 0 of $FF8A. First notes: 256-colour mode first (CRES = 11 in $FF99, palette index at $FFE0), then possibly the memory window
($FFE1-$FFE9), the missing semigraphics modes and 2.86 MHz. Rough estimate: all of it plus the cartridges fits
(about 65-78 % of the logic, 27-30 of 46 block RAMs; ESTIMATE). Before starting: settle the exact registers. The fullest
description found is Gary Becker's CoCo3FPGA 5.0 User's Guide (2024, CoCo3FPGA group files), which treats the
GIME-X and CoCo3FPGA as one register set; it is documentation, not verified on hardware (Tim Lindner's CoCo Hardware
Reference lists the $FFE0-$FFEF registers but not the palette write procedure). Simulate 2.86 MHz against the
motherboard ROM and PIAs; find out how the memory window shares the bus with the CPU.

## Progress (history, 2026-12-10 to 2026-12-27)
The steps as they were done; the state now is above. Figures are those of the day. The device switch was version 1 (`$A1`) then.

**Step 1, HDMI sound (2026-12-10): simulated and compiled; not run on hardware.**
- `fpga/rtl/hdmi_encoder.v` replaces `dvi_encoder.v`: same frame (912 x 524, 28.63636 MHz, locked to the GIME raster),
  sync and picture; the blanking now carries HDMI data islands, four packets per line.
- `fpga/rtl/hdmi_packets.v`: Sameer Puri's packet modules (hdl-util/hdmi, MIT / Apache-2.0) ported to plain Verilog
  so yosys reads them. One change: samples come with a 48 kHz strobe in the pixel clock (one every 13125/22 pixels,
  exact for 315/11 MHz) instead of on a separate audio clock. N = 6144; CTS counted (28636-28637).
- Sound: the CoCo's own 6-bit DAC and sound enable, rebuilt from bus writes (`coco_pia1_dac`), on both channels.
- Test (`fpga/sim/hdmi/`): the encoder alone for two frames with a test tone, decoded like a TV would
  (`check_hdmi.py`): picture symbols identical to the video-only encoder (691,297 compared), every packet's ECC
  correct, N and CTS right, all 1600 samples sent match the tone in order, InfoFrame checksums correct. PASS.
  It found one bug on the first run (the clock-regeneration packet had three subpackets, not four), now fixed.
- Compiled (yosys + nextpnr): LUT4 7182 -> 8694, DFF 3532 -> 4289, block RAM 21 (unchanged); core clock 121 MHz
  (needs 114.6; was 145 before, so the margin is smaller), pixel clock 82 MHz (needs 28.6).
- To test on real TVs (January): whether they take sound with this frame. The AVI InfoFrame says video code 2
  (720x480p, 858 x 525 at 27 MHz) as CoCoTANG does, but our frame is 912 wide at 28.6 MHz (ASSUMED acceptable).
  If a TV refuses, try code 0 (no code). Channel 0 bit 3 in data islands follows the original core (always 1 here).

**Step 2, Orchestra-90 (2026-12-10): simulated and compiled; not run on hardware.**
- CoCoTANG's `audio/coco_orchestra90.v`, unchanged: two DACs written at $FF7A (left) and $FF7B (right), each at half
  gain on top of the CoCo's own sound, clipped at the PCM limits. Writes only, so it never answers the bus and a real
  Orchestra-90 in the slot still works alongside it. `ENABLE_ORCHESTRA90` in `gime_tang_top.v` (on).
- Test (`fpga/sim/bfm_orch90.v` in place of the CPU in `tb_boot.sv`, the whole core): the writes a program makes
  (PIA DAC direction, DAC value, sound enable, both Orchestra-90 DACs, neighbouring addresses, a read of $FF7A), each
  checked at the HDMI encoder's input after the clock crossing against values worked out by hand: 7 of 7 pass.
- Compiled: LUT4 8449, DFF 4333, block RAM 21; core clock 145 MHz (needs 114.6), pixel clock 84 MHz.
  (Step 1's build gave 8694 LUT4 and 121 MHz: the tools vary from build to build.)

**Step 3, Speech/Sound Cartridge (2026-12-10): simulated and compiled; not run on hardware.**
- CoCoTANG's SSC: command interface and sound chip (JT49), speech chip (Speech256), text-to-speech (NRL rules), and its
  mixer. Third-party cores and ROMs used unchanged from CoCoTANG's tree. Copied into `fpga/rtl/` with small changes:
  `coco_ssc_psg.v` (AY clock: our clk / 64 = 1,789,772.7 Hz exactly), `coco_ssc_speech.v` (2.56 MHz = clk x 176/7875
  exactly), and in both plus `coco_ssc_tts.v` the buffer writes moved out of the asynchronous-reset blocks, same
  conditions, so yosys keeps them as block RAM (written inside, it built them from 16,000 flip-flops and the design did
  not fit). The 48 kHz tick for sound-event timing: clk x 11/26250, exact.
- Reads of $FF7E (status) are answered by the FPGA: S0-S2 stay at 7, so nothing on the motherboard is selected.
  **A real SSC in the slot needs this one off**, or both drive the read: see the device switch. Off at power-up.
- `syn.sh` builds from copies with the Gowin memory hints translated (`syn_romstyle "block_rom"` to yosys's
  `rom_style "block"`, `syn_ramstyle` dropped as before); sources unchanged.
- Test (`fpga/sim/bfm_ssc.v`, whole core): software-style polling of $FF7E; status $FF idle, $1F with a tone playing and
  speech busy, read through the data bus; S0-S2 = 7 on every $FF7D/$FF7E cycle; direct sound-chip writes give tone A
  at exactly 260,096 clocks (440.40 Hz); bank loads ($B8, $98) land in the buffers byte for byte; speech enable
  2,559,978 Hz; text "HI" makes speech busy and its output move. 11 of 11 pass; Orchestra-90 test still 7 of 7.
  Not checked: that the speech sounds right (needs listening), Sierra's SSC loader and other real software.
- Timing (2026-12-27): what a byte from the CPU is for, and where it is stored, is decided one clock (8.7 ns) before it is used; the busy bit covers
  that clock. `fpga/sim/ssc/run.sh <commit>` runs another commit's cartridge beside this one on the same random command streams (direct and stored
  sounds, text, allophones, stop, reset, bytes sent while busy): 110 streams, 88,834 bytes, the same sound-chip writes, speech sounds, buffers and
  state; it catches five of six deliberate faults (the sixth removes a check that cannot matter). The whole-core test above: 11 of 11.
- Compiled: LUT4 10,483 (50 %), DFF 5,892 (37 %), block RAM 31 of 46 (+10: speech and pronunciation ROMs, buffers,
  filter tables); core clock 129 MHz (needs 114.6).

**Step 4, Glenside IDE on the TF card (2026-12-10): simulated and compiled; not run on hardware.**
**Priority (owner, 2026-12-13): planned for much later, low priority.** Not in the base build (`ENABLE_IDE=0`); the
BASIC ROM comes from the motherboard, so nothing else depends on it. Kept compiling as an option; no further work until
the GIME87 replacement itself is done.
- CoCoTANG's `glenside_ata` (task file $FF50-$FF57, high-byte latch $FF58) and `sd_spi_block`, unchanged, in our wrapper
  `fpga/rtl/gime_tang_ide.v`: plain one-way SD signals, and dividers for our clock (start-up 397.7 kHz, under the SD
  limit of 400 kHz that CoCoTANG's 135 would exceed here at 424 kHz; data 1.005 MHz; 10 s start-up timeout).
- Card pins IO81 (CS), IO82 (CMD), IO83 (CLK), IO84 (DAT0), added to both constraint files. DAT1/DAT2 (IO85/IO80) stay
  /IL1 and /IL2: in SPI mode the card does not drive them (ASSUMED until the bench test with a card in).
- While on, $FF50-$FF5F put out S0-S2 = 7 instead of 6 (/SCS). $FF89 bit 1 (bit 2 of the one register until 2026-12-29); off at power-up.
- Test (`fpga/sim/bfm_ide.v` with an SPI-mode SDHC card model, `fpga/sim/sd_card_model.v`, whole core): off: $FF57 left
  to the cartridge port (S=6, FPGA quiet); on: card start-up, READ SECTORS of sector 5 (512 bytes match), WRITE SECTORS of
  sector 7 (the card holds all 512 bytes), read back; S0-S2 = 7 and the FPGA driving on every $FF5x cycle; SD clock
  measured in FPGA clocks: 288 per bit at start-up (397.7 kHz), 114 for data (1.005 MHz). 8 of 8 pass. (The card model's
  first version sent a dummy CRC, which the reader rightly rejected.) SSC, Orchestra-90 and device-switch tests still pass.
- Compiled: LUT4 12,388 (59 %), DFF 6,352 (40 %), block RAM 32 of 46; core clock 119 MHz (needs 114.6: 4 % margin, the
  smallest so far) and routing took about 25 minutes against about 7 before. **Watch timing** in any further addition;
  if it gets tighter, look at the read-data path and the IDE's address decode first.
- Still to do on hardware (when its turn comes, see priority above): a card in the slot with the bus running (DAT1/DAT2
  left alone), then HDB-DOS from the card.

### Timing headroom (2026-12-10)
History: these figures come from the open-source flow (yosys + nextpnr), retired 2026-12-11; seeds no longer apply.
Current timing (Gowin EDA, three option sets): `fpga/README.md` and `docs/STATUS.md`. The full variant with SSC,
Orchestra-90 and IDE passed in all three sets on 2026-12-15 (worst slack +0.022 ns). From 2026-12-16 it is built and
reported for every change but does not block it; it must pass all three sets before anything goes to `main`.
- The slowest path in the IDE build (8.39 ns) ended at the data-pin register: the choice between the virtual devices'
  read data (switch, IDE, SSC, core registers) was made in the same clock as the register. That choice is now made one
  core clock earlier, into its own register (`periph_rdata_r`, `periph_oe_r` in `gime_tang_top.v`). The RAM read path
  is unchanged.
- Cost, measured (requirement 8): register read data settles one FPGA clock later. Smallest margin from data settled
  to the CPU sampling it, $FFxx reads, before -> after: 0.89 MHz 63 -> 62 clocks, 1.79 MHz 31 -> 30, 2.86 MHz turbo
  16 -> 15 (GIME registers and the device switch run at turbo speed; RAM in turbo works to 7). The cycle signature (every bus
  cycle's address, R/W, data and length) is identical before and after at all three speeds: the CPU runs the same
  cycles, at the same times, and reads the same data.
- Compiled: core clock **123.17 MHz** (was 119.18; needs 114.6, margin 4 % -> 7.5 %); LUT4 12,141 (58 %), DFF 6,361.
- New slowest path (8.1 ns): reset and the SSC text-to-speech translator into the Speech256 control ROM address
  (third-party code). It only needs to settle at the 2.56 MHz speech rate, so it is the next place to look if margin
  is needed (a register on the ROM address, or a multicycle note), not changed yet.
- The 28.6 MHz video clock (clk27) is checked by nextpnr against the core-clock target, so it reports a false FAIL
  (94.6 MHz achieved, 28.6 needed).
- Checks with the change: boot simulation at 0.89, 1.79 and 2.86 MHz reaches the BASIC OK prompt with 0 bus contention
  and 0 capture errors, signatures identical to before (400 ms each); device switch, Orchestra-90, SSC and IDE tests
  all pass.
- The boot simulation (`fpga/sim/run_boot.sh`) had not built since the HDMI change; it now uses `sim/hdmi_stub.v` for
  video and `sim/ide_stub.v` for the IDE (whose sector buffer has no Verilator model; the IDE has its own test).
  New (requirement 8): `FAST=1` (1.79 MHz) and `TURBO=1` (2.86 MHz); a stub cartridge ROM at $C410 sets the speed and
  reads the FPGA-driven registers before BASIC starts; every 100,000 cycles it prints the cycle signature and the
  smallest read-data margins.
- $FF92/$FF93 lost-interrupt fix (2026-12-10) moved placement: core clock 112.2 MHz (FAIL; the IDE register-read path,
  8.91 ns). The IDE read data now gets its own register (`ide_rdata_r`): 115.74 MHz (pass, 1 % margin). Builds have
  varied 112-123 MHz for small changes; seed runs and the next slow path (bus state -> read enable -> hold counter)
  are next.
- GIME87 frame-timing corrections (2026-12-10; measured values in hardware/REQUIREMENTS.md requirement 8): compiled
  121.11 MHz with seed 1 (116.32 with seed 3), LUT4 12,295 (59 %), DFF 6,386. Builds for hardware: try a few seeds and
  keep the fastest; below about 5 % margin at the best seed, add a register stage instead.
- Width fix (HBORD per hr0, VBORD at the /FS dot), 2026-12-10: compiled 124.56 MHz (seed 1), 123.53 MHz (seed 3).
- Horizontal phase per video mode (/HS, HBORD and picture capture shifted; /FS and VBORD fixed), 2026-12-11: compiled
  123.08 MHz (seed 1), 124.98 MHz (seed 3).
- Mid-line palette replay on HDMI, 2026-12-11: first build 102-129 MHz over four seeds (two failing, on the existing
  GIME register read and speech-ROM reset paths). The GIME register read mux and the SSC reset got one register each;
  then 123.32 (seed 1), 111.92 (seed 2, fails), 128.73 (seed 3), 120.93 MHz (seed 4). With the 50 Hz fallback:
  122.73 (seed 1), 104.95 (seed 2, fails), 125.68 (seed 3), 123.41 MHz (seed 4). Use seed 3. Seed 2 failing every
  time says the design is near the routing limit: re-check seeds after every change.
