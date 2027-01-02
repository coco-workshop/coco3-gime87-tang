# Changelog

Versions follow vMAJOR.MINOR.PATCH.

## Unreleased (merged into `main` 2026-12-23; not a release)

FPGA, plus the carrier changes listed under "Boards". Simulated and compiled; not run on a CoCo.

Enhanced modes (prototype, 2026-12-28), in both variants, off until bit 0 of $FF8A is set and off again at reset:
- 256 colours in 128, 160, 256 and 320 dots, a palette of 256 from 4096 colours ([docs/ENHANCED-MODES.md](docs/ENHANCED-MODES.md)).
- For programs made for the GIME-X (2026-12-30): $FFEF reads $21 while unlocked (which value a GIME-X has is not settled), a palette write with bit 7 set takes the extra colour bits whatever bit 6 is, and bit 1 of $FF8A (KEEP) holds the
  control byte through the reset button.
- The GIME registers and the palette read back what was written while the enhanced modes are on, as on a GIME-X (2026-12-31).
- Full border: 352 dots in 4, 16 and 256 colours and 704 in 2, 4 and 16, 240 lines, or 480 with rows of up to 176 bytes (2026-12-31).
- 704 x 240 in 256 colours, full border: $FF98 = $C0, $FF99 = $5F. Its rows are read four words at a time (2027-01-01). Right on a bare Tang; not run in a CoCo.
- 704 x 480 in 16 colours ($FF98 = $C0, $FF99 = $D6) and 352 x 480 in 256 ($D7), full border (2027-01-01). Right on a bare Tang; not run in a CoCo.
- Function registers: a second key ($47 $46) at $FF8A makes $FF89 a function number and $FF8A its data, 256 registers on the two addresses we have ([docs/REGISTERS.md](docs/REGISTERS.md)). Identification byte $A5 (2027-01-01). Simulated; not run on a board.
- Text in 16 colours: letter and background each any of 16, in all CoCo 3 text with attributes; function register $10 bit 0 (2027-01-02). Simulated, and right on a bare Tang (2027-01-02); not run in a CoCo.
- Two fonts of 256 characters loaded by the program, both on one screen if wanted; function registers $10-$13 (2027-01-02). Simulated, and right on a bare Tang (2027-01-02); not run in a CoCo.
- Sample player: eight voices of 8-bit samples from RAM, up to 32,000 a second each, with pitch, left and right volume and loops of any length, without the CPU, over HDMI; $FF89 bit 2 and function registers $40-$45. Full version only (2027-01-02). Right on a bare Tang; not run in a CoCo.
- Trial: a mouse pointer as a hardware sprite, over any screen, placed through function registers $20 and $2C-$2E ([docs/REGISTERS.md](docs/REGISTERS.md); 2027-01-01). Right on a bare Tang; not run in a CoCo.
- Scanlines on HDMI, off: every second row 25, 50 or 75 % darker, chosen when the file is built (`SCANLINES`) until the setup menu can (2027-01-01). Right on a bare Tang; not run in a CoCo.
- Setup menu, step 1: its box on HDMI with fixed pages. In the bare-Tang test only; normal builds leave it out (2026-12-31).
- Identification byte $A4: a core with the full-border modes (2026-12-31).
- Text with the full border: 88 x 60, 88 x 30 and 44 x 30 (2026-12-31).
- Memory window, $FFE1-$FFE9: any byte of the 8 MB without the MMU, as on a GIME-X and CoCo3FPGA (2026-12-31).
- Enhanced text font: 256 characters with line graphics, blocks and symbols in all CoCo 3 text, bit 2 of $FF8A (2026-12-31).
- Text with 450 lines on HDMI: 80 x 50 or 80 x 56, in all CoCo 3 text widths (2026-12-31).
- 210 lines, text and graphics (2026-12-31).
- 450 lines on HDMI, in CoCo 3 graphics with rows of up to 320 bytes (2026-12-30).
- 256 colours in 512 and 640 dots (2026-12-30).
- 16 colours in 512 and 640 dots (2026-12-29).
- Semigraphics 6, bit 3 of $FF8A (2026-12-31).
- Semigraphics 8, 12 and 24, as on a CoCo 1 or 2 (2026-12-30).

GIME87 parity:
- PMODE 4's artifact colours follow $FF98: bit 5 makes the two colours change places, bit 4 takes them away (2027-01-01). HDMI imitates a composite screen here; no other mode or colour changes. Right on a bare Tang; not run in a CoCo.
- CPU writes to $FFE0-$FFFF no longer reach the RAM under the ROM (2026-12-29), as measured at $FFE0 on a GIME87.

Sound cartridges (2026-12-28):
- **New virtual cartridges:** CoCo PSG, Game Master (sound only) and Symphony 12, beside Orchestra-90, over HDMI; all but Orchestra-90 off at power-up.
  **Dropped:** the Speech/Sound Cartridge and the Glenside IDE (owner); their code stays, not built.
- **Two registers, version 3 (`$A3`, 2026-12-30):** $FF89 virtual devices, all sound in bits 7-3 and three bits free; $FF8A key, identification and control, bit 0 the enhanced
  modes, bit 1 KEEP, bit 2 the text font, bit 3 semigraphics 6. Setting one leaves the other alone. Bit 7 of $FF89 is a sound clock for every card that runs from the CPU's clock
  ([docs/REGISTERS.md](docs/REGISTERS.md)).
- **The device switch is at $FF8A (2026-12-29), was $FFF0:** out of the vector area; the reset button also clears a half-entered key ([docs/REGISTERS.md](docs/REGISTERS.md)).
- Device switch version 2 (`$A2`): bits 4-7 for the new cartridges; the bit of a part that is not built in reads 0.
- One mixer for all sound, levels set by ear on the bare Tang.
- `software/carts`: CARTS, a menu for Disk BASIC that turns the cartridges on and off.
- Bare-Tang sound tests (`fpga/test/bringup`, `SET=sound`, `SET=match`).
- Sound samples cross to the HDMI clock whole: one read while it changed could have crackled (never heard).
- More timing margin: the interrupt enables and the timer's clock select taken one clock ahead (2026-12-30), /FS decided one clock ahead (same clocks out); `CLK_NS` in `gowin/build.sh`, `gowin/margin.py`; a file for a CoCo needs 1.0 ns (base) or 0.75 ns (full).

Boards:
- **All boards: lettered Rev A (2026-12-28),** no longer DRAFT; copper, holes and parts unchanged. New `hardware/fab.sh` writes the Gerber and drill files, one zip per
  board; read back from those files: every net as in the schematic, no shorts, rings, gaps and hole spacing as designed, no lettering on a pad.
- **Carrier: J5-J7 moved over the openings of CN4-CN6 (2026-12-27).** They stood over those connectors' solder holes, 2.1 mm off, so the
  carrier could not have been plugged in. J6 and J7 2.37 mm right, J5 2.08 mm to the front, the front edge with it (74.1 x 67.5 mm), the Tang and most parts
  under it 3.46 mm left, R28 beside U6. Routed again; `netcheck.py` now checks against the openings.
- **All boards: larger lettering; socket boards: the key block's screw and peg holes are drilled (2026-12-28),** not cut-outs in the outline. From an independent
  review of the socket boards, which found no wiring, orientation or pin-number error. Dates on the boards updated.
- **Socket boards: wider copper rings round the plug's holes (2026-12-28),** to meet JLCPCB's limits. Holes and pin positions unchanged.
- **Carrier: 3.5 mm higher, on double-plastic J5-J7 headers (2026-12-27).** A printed template showed a stock CoCo 3's relay and C24 under the rear edge; outline and
  layout unchanged. C2 moved 0.5 mm: its body touched R31's (found by an independent review).
- Socket board plug, fit-tested 2026-12-24 in the Athena's socket and a stock CoCo 3's with all 68 pins (REQUIREMENTS "Socket board
  key"): pin rows at 12.25 mm (were 12.30) on both socket boards, with ten track runs beside the pads moved in to keep their
  spacing. One key block for both sockets: it stands on the floor, holes clear the Athena's bumps, pin tips stay about
  4.1-4.2 mm below the rim; wider pin grooves; upper tier 2.70 mm tall and clear of the strips; insert hole 4.7 mm; corner tabs dropped.
- Corner marks on both socket boards: 45 degrees at three corners, square at the back right.
- Key block peg: an off-centre peg on the block goes through a new 2.8 mm hole on both socket boards, midway between pin 1's
  pad and the screw hole, so the block can't be screwed on turned.
- `hardware/plugkey/plug_plate.stl` (new, gen_plate.py): a printed stand-in for the socket board, to try the whole plug in
  a socket before ordering a board.
- Lettering: "pin1" level with its pad and "front of computer" at the front (was "rear of computer" at the rear) on both
  socket boards; the debug socket board's J8 pin legend removed (the table
  is in BOARDS), its name now at the header's pin 1 end, and its text centred like the socket board's.
- Socket board and debug socket board: pin-strip holes 0.70 mm (were 0.65), from the measured strips.
- Debug socket board (new, `hardware/plugdbg`): the socket board plus J8, a 2 x 14 header
  (holes only) carrying the 21 GIME pins the socket board leaves unconnected, ground rows between the groups; left edge
  moved out 5.8 mm; 4 layers (In1 ground plane, tracks on top, In2 and underside). Requirements, measured clearances and
  per-wire table in REQUIREMENTS "Debug socket board". +5V track 0.6 mm with its own 0.3 mm clearance rule (independent
  review). The socket board and carrier are unchanged.
- Routing pipeline (`hardware/fr/`): reads only the outline's lines (the socket boards' screw hole is a circle); the
  washer keep-out reaches Freerouting as a rule area; inner layers are planes for Freerouting only where they carry a
  zone; In2 tracks carried through ses_import, to_routes and gen_pcb. Needs neo-private f12420e (pcbkit smooth() and
  pcb_review layer images: KiCad 9+ layer numbering).
- Carrier: the Tang sits on machined round-pin socket strips (Mill-Max 310 series or equal) instead of Samtec SLW
  low-profile sockets, with round gold headers on the Tang; holes 0.8 mm (were 1.0); Tang underside about 8.1 mm above
  the board (was about 7).
- Carrier: Q1-Q3 (2N3904) replaced by U7, a CD74ACT05E open-drain inverter (independent review M3-M5). The
  transistors released /IRQ about 200 ns late (simulation, hardware/sim/od_drivers.py). New: 10 k input pull-ups
  (R23 R25 R28, CPU held in reset while the FPGA loads), series resistors R24 R26 (100 ohm) and R27 (220 ohm), R31
  (4.7 k /RESET pull-up: the MC6809E's 4.0 V reset level was not met at worst case with the motherboard's 100 k alone),
  C9. U7 sits under the Tang's USB-C end (about 0.9 mm clearance, worst case, from Sipeed's STEP model); the carrier
  is re-routed (29 vias, was 35). Same FPGA pins and polarity: no RTL change.
- Key block (M1 follow-up): floor bumps measured 0.80 mm (were assumed 1.0), so the pins reach 4.10 mm into the socket
  and the strip plastic stands about 1.74 mm above the rim; the block itself is unchanged, the fit slice 0.2 mm lower.
  The committed shape fits the Athena one way only, without dragging.
- Socket board key (independent review M1): printed key block under the socket board (`hardware/plugkey/`), so the plug
  sits in the socket one way only. Shaped and built like the GIME-Z's: pins in grooves, cut corners on the GIME-Z's
  line, square back-right corner, tabs into the socket's two extraction slots, resting on the floor bumps with the pin
  tips flush (5.84 mm tall for the TMS-117-01 posts), 0.2 mm lead-in chamfer. Fixed with an M3 x 10 button head screw, printed ASA washer
  and heat-set insert. Fit slice tried in
  the Athena: one way only, no tight spots. Socket board: 3.2 mm hole at the centre, copper kept clear of the washer,
  re-routed (D6 2.48x worst, 43 vias, all checks clean), title moved, pictures regenerated. Pin strips unchanged
  (TMS-117-01).
- Docs (independent review notes): TF-slot rule reconciled with the IDE plan (no card in the base build; the IDE
  cartridge only after bench test A15); IO75 (BL616 SPI pin) closed from A12 and the power-up state; case headroom
  given as the measured 36 mm or more everywhere (STATUS said about 40 mm).
- Socketing U7 (owner): a socket does not fit under the Tang as it sits (0.9 mm clearance); if all the chips are to be
  socketed, the Tang goes on two stacked socket strips per row, about 4 mm higher (REQUIREMENTS, BRINGUP). No board change.
- Carrier handling (independent review m8): no mounting holes (none to screw into near CN4-CN6); BRINGUP note to support
  the right side when plugging the cables in and to hold the carrier down when taking the Tang off. No board change.
- Socket board assembly (independent review m6): the plug strips' solder tails stand about 1.5-1.9 mm above the board,
  under the J4 cable; trim to about 0.5 mm and cover with Kapton tape (BRINGUP, BOARDS). No board change.
- Carrier: safe in every power state (independent review m5). With the Tang on USB and the CoCo off, the FPGA drove U6's
  data pins (and U7's inputs) into unpowered chips, through their clamp diodes into the CoCo's 5 V rail. U6 and U7 now
  run from the Tang's 5 V (after D1), and U7's spare gate 4 (R32, R33) turns U6's outputs off while the CoCo is off.
  Measured CoCo 5 V (CN6 pin 11): Athena System-1 4.962 V, CoCo3 System-1 5.046 V, CoCo3 System-2 5.043 V; U6/U7 at 4.51 V or more worst case.
  REQUIREMENTS "Every power state"; BRINGUP C2, C2b. Re-routed (best of 12 runs: 45 vias, worst detour 1.60x);
  the Tang's label and the back title moved to make room for R32 and R33 under the Tang; netcheck covers the U6 enable.
- HDMI DDC clock pin (independent review m4): reset_drive moved to IO53 (the DDC clock) and D6 to IO42 (pin files and
  carrier; schematic follows the pin file). With D6 there, a monitor's EDID chip saw a clock and random data and
  could be written, or answer and pull D7 low. Carrier re-routed (best of 12 runs: 41 vias, worst detour 1.89x); FPGA
  timing re-run with the renderer change below. CEC (IO25, MP3) kept, as a
  known limitation: turn HDMI-CEC off on a TV (README, BRINGUP item 5, REQUIREMENTS).
- Tang on-board LEDs on IO15-IO20 (independent review m3): checked, no change. Our 10 k pull-ups keep them dark
  before the FPGA loads; running, about 3 mA each while their line is low and 0.03 ns on the edges (new
  `hardware/sim/tang_leds.cir`). Recorded in REQUIREMENTS; BRINGUP item 5 updated.
- Carrier: C8 (10 uF, 3.3 V reservoir) moved from beside the Tang's USB-C end to the right of U2, below R1 (independent
  review m2): it stood 1.5 mm into the path of a USB-C plug head (12.35 x 6.5 mm ASSUMED, underside about 6.7 mm above
  the board), where an ordinary 11-12 mm electrolytic would hit it. Only D1, R29 and R30 (lying flat, 2.7 mm or less)
  remain under the plug. Re-routed (Freerouting, best of 6 runs: 34 vias, worst detour 1.70x).
- Carrier: U3 and U4 (with C4 and C5) moved up one pin, 2.54 mm (independent review m1): the chips standing end to end
  (U4 over U6, U3 over U5) had their end pins 2.64 mm apart, so DIP-20 bodies longer than about 25.5 mm would touch
  (Analog Devices' N-20 outline allows 26.92 mm). Now 5.18 mm: room for any maker's DIP-20 and for IC sockets. Re-routed
  (Freerouting, best of 10 runs: 33 vias, worst detour 1.68x); full outlines on U3 and U4 again.
- Carrier: full Tang outline on the silkscreen (both long edges and the USB-C end, was the inner edge and the USB-C end
  only), "TANG HDMI END OVERHANGS HERE" at the rear edge, "TANG USB-C END", and a pin-1 dot (independent review M2:
  the Tang can be fitted backwards). No key is possible: all 40 Tang pins are used. Checked at bring-up instead
  (docs/BRINGUP.md). D1's K marks moved off the new outline line. No copper change.
- Tang socket strips chosen: Mill-Max 310-43-120-41-001000 (gold contacts, tin tails); heights recorded from its drawing,
  Tang underside 7.2-8.2 mm above the board depending on the header-to-strip gap.

FPGA:

- New picture path (2026-12-26): `gime_beam_video.v` draws in step with the raster, as the GIME does, instead of filling a line cache once a
  line. Changes within a line or frame (palette, border, mode, row width, height, screen start) now show where a GIME87 shows them: dot for
  dot as gime-die's 1987 model in 13 test programs, as Luc Dion measured for height changes, $FF9C and $FF9D, and GPALGAP6 and GRASTER as on
  the photos of CoCo3 System-1. The letters are those read from CoCo3 System-1. Ran on the bare Tang with the new test T5: ten GIME87 test
  programs, and half an hour of turbo under the heaviest picture without an error. Not run in a CoCo. Base variant: 3652 logic (was
  6529), 4 memory blocks (was 22), 0 failing paths in all three option sets, least margin 0.725 ns (was 0.415); full variant fails 7, 70 and
  40 paths, nearly all in the speech cartridge. `OLD_RENDERER=1` builds the renderer it replaces, unchanged.
- Timer, interrupt flags, HBORD and VBORD as the GIME87's gates have them, after gime-die (e186d36) and Luc Dion's gime-measurements 1.7:
  - The timer never stops, it reloads itself: `$FF95` written last now starts it, `STD $FF94` with a value under 256 included (it gave one
    interrupt, then none). A write of 0 to a running timer raises its flag at once or at the next /HS, as a real 1987 does.
  - A flag is set when (source and enable bit) rises and cleared only by a read. Turning a source off in `$FF92`/`$FF93` no longer drops
    its flag; serial, keyboard and cartridge raise at once if already active when enabled.
  - HBORD and VBORD follow the picture's own latches: no HBORD while software holds the side borders open, VBORD right when the picture
    height changes within the frame (3 of Luc Dion's 8 cases were wrong). Their places in the line and frame are unchanged.
  - A picture line can start late, at counts 51 and 59 (128 dots further right). `test/gtiming` GLATE shows it; not yet run on a real 1987.
  - `sim/beam/regs.py`: compares every value a program reads with gime-die's 1987 model.
- `$FF92`/`$FF93` reads as a GIME87: a flag that comes during the read is returned by it (before: by the next read), and one that comes
  in the 61 ns after the read is lost, which happens to about one HBORD in 526 when polling in the modes where a GIME87 loses it. GRACE, GRACEB,
  all nine GRACEX settings and the counts of GWIDE and GCOCO now match the GIME87 (simulation). No timer or VBORD interrupt lost at 0.89,
  1.79 MHz or turbo; turbo loses no HBORD either. This replaces "never lose an interrupt flag" and the known GRACEX difference below.
- `$FF92`, `$FF93`, `$FFB0`-`$FFBF`: bits 7-6 read as those of the byte of the cycle before, as measured on CoCo3 System-1 (GREADS); ours gave 0.
  `$FFA0`-`$FFAF` still return the 2 MB page bits there.
- Full variant: 0 failing paths in all three option sets (before: 96, 110 and 44), least margin 0.011 ns, 9718 logic. Nearly all were in the
  Speech/Sound Cartridge, which judged and stored a byte in one clock; now two. Same behaviour, 8.7 ns later (docs/VIRTUAL-CARTS.md).
- `$FF90`-`$FF9F` can no longer be read back, `$FF92` and `$FF93` apart: as on a GIME87 (Luc Dion's gime-measurements, section 7) a read
  returns the byte of the cycle before: `$1B` for `LDA >$FF98`, 126 for BASIC's `PEEK`. Ours returned the settings, so a program could
  rely on that here and fail on a CoCo 3. `sim/beam/regs.py empty`: 14 addresses, 12 kinds of read, both speeds, as gime-die's 1987 model.
- Blinking text (attribute bit 7) in the new picture path had its two states swapped: hidden when it should show, and out of sight for good
  where software keeps the timer stopped. Now as before the new path: shown after reset, then changing with the timer (GBLINK). Found with
  Dungeon Escape against the old renderer; `sim/beam/stills.py` had accepted either state and now fails the wrong one (12 of 60 screens).
  Which state a real chip starts in is not measured. Bring-up test T5's results stand: none of its programs uses the blink.
- Simulation of whole games: `sim/fdc_sim.sv`, a disk controller with one disk for the picture bench (`DISK=1 sim/build_pic.sh`), and save
  points (`save`, `restore`).
- Bring-up test T5: the core on the bare Tang with a built-in 6809 and the test programs, turbo included (`fpga/test/bringup`).
- Leaving turbo could crash the CPU (2026-12-26): depending on where the $FFD8/$FFD9 write fell, Q rose 4 to 12 clocks after E instead of
  at least 15, the core answered the old address and the CPU got a wrong byte (about 1 switch in 10). Q now waits for the next phase:
  one longer cycle. 0.89 and 1.79 MHz are not affected. New test `sim/tb_turbo_exit.v`. Found with the beam-video tests; simulation
  only. Timing: 0 failing paths in the base variant (least margin 0.415 ns); the full variant fails two of three (4 and 13 paths).
- Mid-line palette and border changes (2026-12-25): at 1.79 MHz they were drawn one CPU cycle (8 dots) late, and $FF9A at 0.89 MHz 12
  dots late. They now act when E rises, as in the GIME (gime-die); the photo of GRASTER on CoCo3 System-1 agrees (last step at 449
  dots; now 450, was 458). Palette-access marks moved 2 dots at 0.89 MHz and 1 at 1.79, a third before the change and two thirds
  after. The border's place rests on the die alone. Simulation: GRASTER and GPALGAP, 3, 5, 6, 7 equal the gime-die 1987 model,
  dot for dot. Turbo and 50 Hz unchanged. Timing: 0 failing paths in
  the base variant (all three option sets, least margin 0.118 ns); the full variant passes two and fails one (57 paths).
- /HS and HBORD position in CoCo 3 graphics (2026-12-25): it follows the width of a dot, colours included, not the bytes per row alone.
  Wrong in 24 of the 32 $FF99 settings; HBORD came 12 dots late with 160 bytes in 16 colours. GPHASE had tried 2 colours only. Rule
  as Luc Dion measured on a 1987 GIME (gime-measurements, section 3). Simulation only. CoCo 1/2 graphics are not changed.
  Timing: 0 failing paths in the base variant (all three option sets); the full variant fails in all three.
- PMODE 0 and PMODE 2 (2026-12-24): rows were drawn 3 and 2 lines tall instead of 2 and 1, so the bottom third of a PMODE 0
  picture and the bottom half of a PMODE 2 picture were missing. Extended BASIC sets the SAM's V bits to PMODE + 3 (its ROM,
  $95F2), and their 1536 and 3072 bytes fill the 192 lines only at 2 and 1. Changed only for V = 3 and 5 with 16-byte
  rows; the other 56 of the 64 V and GM combinations are pixel-identical to before in simulation. V = 3 and 5 with 32-byte
  rows stay as they were: not measured on a GIME87. Not checked on a real CoCo 3. Timing: base variant 0 failing paths in
  all three sets, worst slack +0.450 / +0.036 / +0.196 ns; full variant +0.042 / +0.225 ns and 23 failing paths
  (-1.298 ns) in place 0 / route 1, none of them in the changed logic.
- Text blink (2026-12-23): follows the timer as on a GIME87 (GBLINK), changing on every second expiry and still when the
  timer is stopped; it was a fixed rate. New test program GBLINK and unit test `sim/tb_blink.v`. Timing: 0 failing paths
  in all three sign-off sets, base and full variants; worst slack +0.013 / +0.001 / +0.117 ns (base), +0.018 / +0.003 /
  +0.010 ns (full).
- Renderer timing margin (2026-12-20): the graphics dot's colour index is taken from the cached byte one clock before
  DECODE_PIXEL (registered copy; every way into DECODE_PIXEL for graphics comes from a state that already holds the
  pixel's byte and position). 19 picture regressions identical, old and new build. Base variant 120.16 / 120.69 /
  123.90 MHz in the three sign-off sets (needs 114.55; was about 114.6); full variant passes place 2/route 1 and
  2/route 2, place 0/route 1 still fails in the IDE and speech cartridge logic (17 endpoints, worst -0.168 ns).
- Virtual cartridges and HDMI sound: HDMI carries the CoCo's own sound; Orchestra-90; Speech/Sound Cartridge with
  text-to-speech; Glenside IDE on the TF card (planned for much later, not in the base build). Switched and identified
  through $FFF0 (`docs/REGISTERS.md`).
- GIME87 timing match (requirement 8), from measurements on a stock CoCo 3: 263-line frame, sync widths, HBORD and VBORD
  positions and levels, widths, FIRQ, horizontal phase per video mode (CoCo mode following $FF99 HRES bit 2), keyboard
  interrupt edge, timer writes, LPR 111; mid-line palette and border writes on HDMI at the GIME87's dot; $FF9F taken at
  the GIME87's take point; 50 Hz frame of 314 lines with the GIME87's picture lines (HDMI 50 Hz frame 628 lines).
- $FF92/$FF93 reads never lose an interrupt flag (CoCoTANG lost timer interrupts; a GIME87 can lose an HBORD in a
  narrow window: kept as a deliberate difference).
- Turbo (2.86 MHz): every cycle 40 clocks, motherboard accesses included, as on a GIME-Z.
- Gowin EDA is the only build and timing sign-off (0 failing paths in three placement/routing option sets for the base
  variant; the full variant with the virtual cartridges is reported per change and must pass before a release); the
  open-source flow is retired. Timing fixes include the renderer's local copy of $FF9C.
- Test programs (`fpga/test/gtiming`): GTIMING, GWIDE, GRACE, GRACEB, GRACEX, GCOCO, GCOCOS, GWIDES, GKEY, GTIMW, GLPR,
  GVPOS, GSCR6 and GSCR6A-D, GZIO, with the GIME87 results and our core's; HDMI picture regressions.
- 0.89 MHz E: Q and E change one master step (4 clocks) later, so E falls where it does at 1.79 MHz; it was 35 ns early
  against the video. HBORD /IRQ (CoCo HRES 0xx) now 742 ns after the E fall at 0.89 MHz (GIME87 735 ns).
- Known difference: GRACEX timer switch step one cycle later than the GIME87 in three settings (1.79 MHz reload 399; 0.89 MHz reload 399 and 402): our $FF92 read takes the flags at E rise.
- VBORD phase: the VBORD event and level are 13 clocks (113.5 ns) later, so the /IRQ comes 227 ns after the E fall at
  1.79 MHz in simulation (GIME87 229 ns; before, 113 ns). At 0.89 MHz 227 ns (GIME87 240 ns).
- Renderer: the $FF9F refill compare (fill_y == take_y) is a register (ft_eq), exact at every clock (checked in the
  picture simulation); timing only.
- 279 ns timer: the countdown steps 20 clocks earlier in its 32-clock period, so the timer /IRQ comes 340 ns after the
  E fall at 1.79 MHz in simulation (GIME87 about 352 ns; before, about 160 ns later than the GIME87). The step is formed
  a clock ahead as a register, checked against the live form at every clock in the boot simulation.
- Licensing: CoCoTANG is GPL-3.0-or-later; headers on derived files. GIME87 reference data now in coco-workshop/gime-data.

## v0.4.1 (2026-12-17)

- docs/BOARDS.md: the carrier (main board) and socket board (plug board) described in one place, with KiCad 10 renders
  of both sides of each and the copper plots; README shows both boards. No connections or positions changed.
- Socket board: J1's part text now names the Samtec strips with all 68 positions (it still described the earlier printed
  body with 47 pins); schematic, board and parts list.
- Licensing: CoCoTANG is GPL-3.0-or-later (2026-12-13), so the derived files are too. The repository is public from
  2026-12-17: GPL-3.0-or-later (FPGA core, scripts), CERN-OHL-S-2.0 (boards) and CC BY-SA 4.0 (documentation) now apply,
  texts in `LICENSES/`, and the GPL-3.0 text as the top-level `LICENSE`. README, LICENSING, fpga/README and STATUS updated.

## v0.4.0 (2026-12-09)

- Main board: R29 and R30 (220 ohms) in series with HSYNC and VSYNC; Q2 and Q3 moved beside Q1; C1, C2, C8 moved clear of the
  Tang's USB plug; Tang on low-profile sockets; cables now run near-to-near (J3) and far-to-far (J4), each folding on its own.
- Plug board: Samtec TMS pin strips, every position drilled 0.65 mm, rows at 12.30 mm; chamfer mark.
- "REMOVE THE GIME FIRST" on both boards. Both boards re-placed and re-routed; all checks pass.
- Main board: "flow" placement (Tang at the left, buffers in two rows, data resistors at the right) and routed with Freerouting
  through the shared pipeline (`hardware/fr/`): 35 vias instead of 113. Cable signal order changed to suit; plug board re-routed.
- Silkscreen moved to the new layout: 0 findings on both boards.
- Requirements: future virtual cartridges (Orchestra-90, Speech/Sound Cartridge, Glenside IDE on the TF card) and HDMI sound
  recorded as the direction, not agreed yet; how the CoCo answers their reads checked on the Athena schematic.

## v0.3.3 (2026-12-09)

- Current signal list added to `docs/STATUS.md`.

## v0.3.2 (2026-12-08)

- Slow-signal simulation added: HSYNC and VSYNC need 220 ohms in series (not on the board yet).
- Independent review's findings recorded in `docs/STATUS.md`; notes corrected; FPGA core recompiled.
- CoCo3FPGA licence text (Gary Becker) added.

## v0.3.1 (2026-12-08)

- Board labels cleaned up; no routing changes.
- HLW20R-2C7LF footprint confirmed against the manufacturer's drawing.

## v0.3.0 (2026-12-08)

- Plug board made compact (about 30 x 40 mm, no tail) and centred on the socket.
- Cables changed to two 20-way 1.0 mm flat cables (Amphenol HLW20R-2C7LF at both ends). Both boards rerouted.
- Signal order on the cables and the memory-address traces changed.

## v0.2.1 (2026-12-08)

- 45-degree chamfers on both board outlines; Tang moved 0.6 mm to clear the cut; main board rerouted.

## v0.2.0 (2026-12-08)

- Redesigned as two through-hole boards: a main board on the memory connectors and a plug board in the GIME socket.
- Ribbon simulations; the turbo clock can no longer stall on a late signal.

## v0.1.0 (2026-12-08)

First import. Design stage, nothing tested on hardware.

- FPGA core for the GIME socket, adapted from CoCoTANG, with 2.86 MHz turbo.
- Adapter schematic and first routed board draft.
- Simulation, generator and checking scripts.
