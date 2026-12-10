# Virtual cartridges and HDMI sound (branch `virtual-carts`)

Started 2026-12-09 at the owner's request. The requirements are in `hardware/REQUIREMENTS.md` ("Future features").
All of it is FPGA work: the boards stay as they are (no analog SND pin in Rev A, owner 2026-12-09).

## Where the logic comes from
CoCoTANG (lfantoniosi) already has each feature, behind its own switch in `top_coco3.v`:

| Feature | CoCoTANG files | Third-party code inside | Licence of that code |
|---|---|---|---|
| HDMI with sound | `video/coco3_hdmi.sv`, `video/hdmi/*` | Sameer Puri's HDMI core | to check (upstream hdl-util/hdmi) |
| The CoCo's own sound | `audio/coco_pia1_dac.v` (rebuilds the 6-bit DAC and single-bit sound from bus writes) | none | CoCoTANG's (licence asked) |
| Orchestra-90 | `audio/coco_orchestra90.v` (write-only, $FF7A-$FF7B) | none | CoCoTANG's |
| Speech/Sound Cartridge | `audio/coco_ssc_psg.v`, `coco_ssc_speech.v` | JT49 (sound chip), Speech256 (speech chip) | GPL-3.0-or-later |
| SSC text-to-speech (the real cartridge's TMS7040 firmware did this; rebuilt from the NRL rules, close but not identical) | `audio/coco_ssc_tts.v`, `coco_ssc_tts_rom.v` | nrl_tts pronunciation data | Unlicense |
| Glenside IDE on the TF card | `storage/glenside_*.v`, `sd_*` | none | CoCoTANG's |

CoCoTANG's own licence is still to be confirmed by lfantoniosi; this branch stays private until then.

## Order (each step built, simulated and checked before the next)
1. **HDMI sound:** our DVI output becomes HDMI with audio, carrying the CoCo's own sound rebuilt from bus writes.
   Needs nothing else, and every later step uses it.
2. **Orchestra-90:** two write-only DACs, stereo over HDMI. Smallest step; proves the bus-write path.
3. **Speech/Sound Cartridge:** sound chip and speech chip, with the one status read answered by the FPGA (S code that nothing
   decodes, see REQUIREMENTS), and text-to-speech: SSC software sends plain text, so without it most programs stay silent.
4. **Glenside IDE on the TF card:** reads and writes answered by the FPGA; needs the SD bench test on real hardware.

Each feature gets an on/off setting so a real cartridge at the same addresses still works.

## To check before step 1
- FPGA room: CoCoTANG fills all 46 block RAMs with everything on; ours uses 21. Each step is compiled and its use recorded here.
- The HDMI core's licence (upstream), and that the audio clock packets suit our 59.92 Hz video timing.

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
