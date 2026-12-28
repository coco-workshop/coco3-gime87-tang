# Virtual cartridges and HDMI sound

Started 2026-12-09 at the owner's request. The requirements are in `hardware/REQUIREMENTS.md` ("Future features").
All of it is FPGA work: the boards stay as they are (no analog SND pin in Rev A, owner 2026-12-09).

## Where the logic comes from
CoCoTANG (lfantoniosi) already has each feature, behind its own switch in `top_coco3.v`:

| Feature | CoCoTANG files | Third-party code inside | Licence of that code |
|---|---|---|---|
| HDMI with sound | `video/coco3_hdmi.sv`, `video/hdmi/*` | Sameer Puri's HDMI core | MIT OR Apache-2.0 (upstream hdl-util/hdmi), used under MIT: see LICENSING.md |
| The CoCo's own sound | `audio/coco_pia1_dac.v` (rebuilds the 6-bit DAC and single-bit sound from bus writes) | none | CoCoTANG's (GPL-3.0-or-later) |
| Orchestra-90 | `audio/coco_orchestra90.v` (write-only, $FF7A-$FF7B) | none | CoCoTANG's |
| Speech/Sound Cartridge | `audio/coco_ssc_psg.v`, `coco_ssc_speech.v` | JT49 (sound chip), Speech256 (speech chip) | GPL-3.0-or-later |
| SSC text-to-speech (the real cartridge's TMS7040 firmware did this; rebuilt from the NRL rules, close but not identical) | `audio/coco_ssc_tts.v`, `coco_ssc_tts_rom.v` | nrl_tts pronunciation data | Unlicense |
| Glenside IDE on the TF card | `storage/glenside_*.v`, `sd_*` | none | CoCoTANG's |

CoCoTANG is GPL-3.0-or-later (2026-12-13); see LICENSING.md.

## Order (each step built, simulated and checked before the next)
1. **HDMI sound:** our DVI output becomes HDMI with audio, carrying the CoCo's own sound rebuilt from bus writes.
   Needs nothing else, and every later step uses it.
2. **Orchestra-90:** two write-only DACs, stereo over HDMI. Smallest step; proves the bus-write path.
3. **Speech/Sound Cartridge:** sound chip and speech chip, with the one status read answered by the FPGA (S code that nothing
   decodes, see REQUIREMENTS), and text-to-speech: SSC software sends plain text, so without it most programs stay silent.
4. **Glenside IDE on the TF card:** reads and writes answered by the FPGA; needs the SD bench test on real hardware.

Each feature gets an on/off setting so a real cartridge at the same addresses still works.

## Device switch ($FFF0), 2026-12-10
Programmer's reference: `docs/REGISTERS.md`. One register for all virtual devices. Write $47 $54 ("GT") to $FFF0, then the setting byte; or after the key, read
$FFF0: the first read gives the setting, a second read the identification byte $A1 (high nibble A = GIME-TANG, low
nibble = version 1 of this register). The FPGA answers those reads with S0-S2 at 7, so the ROM is not selected. On a
stock GIME, GIME-X or GIME-Z the same reads return ROM bytes, so software can detect GIME-TANG safely. A write after
the setting read starts a new key (or locks), as on the first knock. Only accesses to $FFF0
move the key along, so a BASIC POKE sequence works: `POKE &HFFF0,71:POKE &HFFF0,84:POKE &HFFF0,3`.

| Bit | Device | At power-up |
|---|---|---|
| 0 | Speech/Sound Cartridge | off (a real SSC in the slot would clash on $FF7E reads) |
| 1 | Orchestra-90 | on (write-only, cannot clash) |
| 2 | Glenside IDE on the TF card | off (a real card at $FF50-$FF5F would clash) |
| 3-7 | reserved, write 0 | 0 |

Kept through CoCo resets; back to the defaults at power-up (`DEVICES_ON` in `gime_tang_top.v`).
$FFF0 is the 6809's reserved vector: nothing writes it, and only the 6309 reads it (its trap vector); while the key is
entered and before the read-back, a 6309 trap would read the setting instead of the vector.
**To settle later:** $FFF0 against GIME-X/GIME-Z documentation ($FF96/$FF97 were the first choice, dropped: Tim Lindner's
hardware-cursor proposal uses them, and GIME-X may use $FF96 bit 0 for 2.86 MHz turbo, which NitrOS-9 EOU is said to set:
worth copying with the GIME-X work, after the 2.86 MHz bus-timing check; not verified); a physical toggle (e.g. holding reset about
2 s) with feedback (a beep over HDMI).
Test (`fpga/sim/bfm_devsw.v`, whole core, steps separated by ROM reads as in BASIC): locked $FFF0 reads stay ROM reads
(S=0, FPGA quiet); SSC off leaves $FF7E unanswered; knock and set switches SSC and Orchestra-90 as asked; read-back
returns the setting, then the ID $A1, with S=7 and the FPGA driving, then locks; a write after the setting read changes
nothing and a following knock still works; a wrong key changes nothing. 13 of 13 pass. It found
one real fault on the first run (S0-S2 still selected the ROM during the read-back), now fixed.
Compiled with it: LUT4 10,545, DFF 5,897, block RAM 31 of 46, core clock 126 MHz (needs 114.6).

## Later (owner 2026-12-10): GIME-X enhanced modes
The enhanced video modes are the GIME-X's; the GIME-Z adds turbo and 2 MB but no video modes that we could find (2026-12-17).
Not started. 256-colour mode first (CRES = 11 in $FF99, palette index at $FFE0), then possibly the memory window
($FFE1-$FFE9), the missing semigraphics modes and 2.86 MHz. Rough estimate: all of it plus the cartridges fits
(about 65-78 % of the logic, 27-30 of 46 block RAMs; ESTIMATE). Before starting: settle the exact registers. The fullest
description found is Gary Becker's CoCo3FPGA 5.0 User's Guide (2024, CoCo3FPGA group files), which treats the
GIME-X and CoCo3FPGA as one register set; it is documentation, not verified on hardware (Tim Lindner's CoCo Hardware
Reference lists the $FFE0-$FFEF registers but not the palette write procedure). Simulate 2.86 MHz against the
motherboard ROM and PIAs; find out how the memory window shares the bus with the CPU.

## To check before step 1
- FPGA room: CoCoTANG fills all 46 block RAMs with everything on; ours uses 21. Each step is compiled and its use recorded here.
- The HDMI core's licence: settled, MIT OR Apache-2.0, used under MIT (LICENSING.md). Still to check on hardware:
  that the audio clock packets suit our video timing.

## Progress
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
  **A real SSC in the slot needs this one off**, or both drive the read: see the device switch below. Off at power-up.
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
- While on, $FF50-$FF5F put out S0-S2 = 7 instead of 6 (/SCS). Device switch bit 2; off at power-up.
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
  16 -> 15 (GIME registers and $FFF0 run at turbo speed; RAM in turbo works to 7). The cycle signature (every bus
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
