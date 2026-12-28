# Bring-up plan (draft 2026-12-17, for review)

The Tang Nano 20K arrived 2026-12-18 and part A (the bare Tang) has passed (STATUS). The boards follow once the
tests below have passed and the design is decided and locked (owner 2026-12-17).

Two parts:
- **A. Validate the bare Tang** (USB power only; no carrier, no CoCo): does the module do what the design assumes?
- **B. Lock the board design**: close every open hardware item, then review.

Each test says what it shows, how, and the pass condition. Results go in `docs/STATUS.md` (figures only; no photos of
the room, a photo only if needed and cropped to the screen). Gear: the HDMI monitor, the HiLetgo 8-channel analyser
(24 MHz), a multimeter, the owner's USB power meter. Programming: Gowin Programmer on Windows, Sipeed's build of it (Sipeed
notes that the programmer installed with the Gowin IDE may not match the Tang's on-board USB-JTAG).
Nothing to build.

Before Jan 7 (Claude): build the test bitstreams T1-T4 from `dev` with Gowin (base variant, timing checked as usual),
and put them with this plan in `D:\ai_scratch\gime-tang-bringup\`, named with branch and commit.

## A. The bare Tang

**Never load FPGA-Companion firmware or any bitstream other than ours** (it drives pins 76 and 86; pin 76 is Q here).

| # | Test | How | Pass |
|---|---|---|---|
| A0 | Programmer installed (just before the board arrives) | from Gowin's download page, "GOWIN Programmer V1.9.11.03 Education (Windows x64)" under Programmer (the same release the bitstreams are built with); nothing else from that page. If A1 does not see the board, use Sipeed's build of the Programmer instead (linked from Sipeed's "Install IDE" page) | starts without errors |
| A1 | Arrives intact; programmer sees it | USB to the PC; Gowin Programmer (Sipeed's build) lists the GW2AR-18. Load test bitstreams to SRAM (lost at power-off); write the flash only when a test needs the design to start by itself | device found, ID read |
| A2 | Dimensions for the carrier | calipers: board outline, header row positions against the board edges (is each row centred? ASSUMED now), pitch, height of the tallest part, USB and HDMI connector positions | figures recorded; compared with the carrier footprint (`hardware/GT.pretty`); any difference goes back to the design |
| A3 | Header 5 V and USB 5 V | multimeter, unpowered: continuity between the header 5 V pin and the USB connector's 5 V | recorded either way (decides whether D1 is needed, as now assumed) |
| A4 | Pins before the FPGA loads | erase the flash (or hold the FPGA unconfigured), power up with the analyser on pin 76 (Q) and the other output pins, multimeter on the same pins: level and pull (high, low, floating) during power-up and configuration | recorded per pin. Q (76) must not drive high; if the GW2AR's weak pull-up is on during configuration, check the carrier's pull-downs (R12 on E, R13 on Q) overpower it, by calculation from the data sheet figure |
| A5 | Clock chip | our design takes 28.63636 MHz from the MS5351's CLK0 on pin 10 (`clkin`); CoCoTANG instead uses the 27 MHz crystal on pin 4. the on-board BL616 sets the MS5351 over the USB serial port (first port, 115200 baud; Ctrl+X, Ctrl+C, Enter leaves the FPGA's terminal for the BL616's). Sipeed's unboxing page names the command `pll_clk`; the firmware on our board (2026-12-18) has `clk` instead: `clk set 0 0 28.63636M`, then `clk save`. Load T1 | the BL616 accepts the frequency (it is fractional: check what it reports it set); T1's clock pins measure 28.636 MHz / 1024 and 114.545 MHz / 4096 within the analyser's resolution |
| A6 | Clock setting survives power-off | unplug, wait, power again, without re-setting the chip; load T1 to SRAM again | T1's clock pins give the same frequencies. **If the setting does not survive, or 28.63636 MHz cannot be set closely enough, this is blocking:** 27 MHz from pin 4 cannot be multiplied to 114.545 MHz exactly by one of the FPGA's PLLs (the ratio is 140/33, outside its divider range; two cascaded PLLs could, if both are free), so the clocking would need rework before the boards are locked |
| A7 | HDMI picture, 60 Hz | T1 on the monitor | stable picture, colour bars, frame counter running; monitor reports the mode it locked to (59.94 Hz class, 640x480 or 720x480) |
| A8 | HDMI picture, 50 Hz | T1 with its 50 Hz switch (button S2) | stable picture at 50 Hz (628-line frame; never seen on a real monitor yet) |
| A9 | HDMI sound | T1 plays a test tone on button | tone heard through the monitor or its audio out, both channels |
| A10 | SDRAM | T2 (in-FPGA SDRAM, full 8 MB: address, data and refresh patterns, repeated) | runs 30 minutes with 0 errors; count shown on HDMI |
| A11 | Header pin map | T3, identify mode (button S2): every header pin sends a burst of pulses, the count being its pin number (J6 1-20, J5 21-40); analyser on 8 pins at a time | every pin's count matches its place in the pin map (`fpga/test/bringup/t3.cst`) |
| A12 | Header pins: shorts, held pins, pins driven by the module | T3, self test (runs by itself): each pin driven low then high in turn while all pins are read back; before each sweep, 10 ms with every pin released to see any pin that changes by itself | after a few minutes every box green; any red (two pins joined), yellow (pin held) or blue (pin changes by itself, e.g. the BL616 on 75, 76, 86) recorded and comes back here |
| A13 | Current | USB power meter: idle, T1, T2, and the full core (T4) | recorded; the carrier's budget assumes 0.3 A from CN6 pin 11 |
| A14 | Full core alone | T4 = `dev` base build on the bare Tang (no CoCo: bus pins unconnected) | loads, HDMI picture appears and holds, no overheating; nothing more is expected without a CPU |
| A14b | Core with a CPU | T5 on the bare Tang: the core running ten GIME87 test programs with a built-in 6809; S2 = next program, S1 = key | the pictures listed in `fpga/test/bringup/README.md`, steady, for 10 minutes each on programs 1 and 2 |
| A15 | TF card in SPI mode (later, for the IDE) | optional; T-SD reads a card's CID in SPI mode while the analyser watches DAT1/DAT2 (IO85/IO80) | DAT1/DAT2 never driven by the card in SPI mode |

Any failure stops the order and comes back here: what failed, the figures, and what in the design depends on it.

## B. Lock the board design

1. **Feed A2-A6 and A13 into the design:** header positions, D1, the power-up levels, the clock-chip setting, current.
   If anything changes the boards, go through the circuit pipeline (requirements, simulation if needed, placement
   mock-up, routing, checks).
2. **Owner, fit checks:** fit template 2 in the computer with paper strips for the two cables (decides the cable
   lengths; done 2026-12-28: 65 and 110 mm); cable clearance beside RF1 (about 1 mm). Done 2026-12-27 on a stock CoCo 3 (template 5):
   pin openings line up by eye, relay and C24 found under the rear edge (carrier raised 3.5 mm for them, BOARDS), lid closes, 25 mm behind the HDMI connector.
3. **Test print of the socket board's plug: done 2026-12-24.** Samtec TMS strips with rows at 12.25 mm, key block and screw on the
   printed stand-in plate: 25.15 mm across the pins, very firm but no trouble, all the way down in the Athena's socket and a
   stock CoCo 3's, pins straight afterwards (REQUIREMENTS "Socket board key"). Electrical contact is still to be tested, on
   the first built board. **Never power the computer with the plate fitted.**
4. **Socket-board breakout of the unused GIME pins:** decided 2026-12-21. Not on the production socket board; a separate
   debug socket board carries all 21 (`hardware/plugdbg`, REQUIREMENTS "Debug socket board").
5. **The Tang's own parts on our pins** (Sipeed schematics Tang_Nano_20K_3921 and _3923, both rev 1.31: the same on
   every header pin; 3923 only connects 75, 76 and 86 to different BL616 GPIOs. Which board arrives: read its
   silkscreen): decide for each whether it needs anything.
   - 15-20 (sam_s[0], sam_s[2], mp_lo_oe_n, data_oe_n, irq_drive, mp_hi_oe_n): LED with 510 ohm to 3.3 V. Decided
     2026-12-19, nothing needed (REQUIREMENTS, "Tang on-board LEDs"): our 10 k pull-ups hold these lines high before
     the FPGA loads, so the LEDs stay dark; running, each lights when its line is low (about 3 mA), with no effect on
     timing worth counting (0.03 ns, simulated).
   - 25 (mp[3]): HDMI CEC, 100 ohm to the connector and a 27 k pull-up. A DRAM address bit reaches the TV's CEC bus.
     Decided 2026-12-19 (review m4): kept, as a known limitation. A TV that uses CEC pulls the line low at times, which
     fights MP3 and can upset memory; every other pin we could put there is also driven, so moving it does not help.
     On a TV, turn HDMI-CEC off (Anynet+, Bravia Sync, SimpLink, and so on). PC monitors mostly have no CEC.
   - 26 (mp[4]): HDMI hot-plug, 2.2 k to the connector and 5.1 k to ground. Light load.
   - 52-53 (cpu_data[7], reset_drive): HDMI DDC through the module's level shifters (2N7002KD), 2.2 k pull-ups; 53 is
     the clock (Sipeed schematic: PIN53_EDID_CLK). Changed 2026-12-19 (review m4): D6 was on 53, so the monitor's EDID
     chip saw a clock and random data, could be written or could answer and pull D7 low. reset_drive, still while the
     CoCo runs, is on 53 now and D6 on 42: with no clock the monitor never sees a transfer. D7 on 52 is then harmless.
   - 79 (cpu_data[3]): the RGB LED's data input; it will show random colours.
   - 75, 76, 86 (firq_drive, q_out, cpu_data[2]): the BL616's SPI pins (75 newly found; 76 and 86 known). Decided
     2026-12-20, nothing needed: in A12 (T3 running) the BL616 left all three alone. During programming over USB the FPGA
     is not loaded: the 10 k pull-ups hold /FIRQ and /RESET asserted (U7), so even if the BL616 drove 75 low it would
     only release /FIRQ while the CPU is held in reset.
   - 51, 54-56 (e_out, reset_pin, il_n[0], rw_pin): the audio amplifier's enable and I2S inputs (inputs only).
   - CoCoTANG uses the same pins for mp[3], mp[4] and the data bus and runs on hardware, so none of these is known to
     stop the design; T3 (A12) shows whether any of them holds or drives a pin.
6. **Second independent review** of the final boards by a reviewer that has not seen the design work.
7. **KiCad 10 checks** on the final files: 0 DRC errors, 0 unconnected, 0 ERC, schematic parity.
8. **Complete parts list:** every part for both boards plus off-board parts (cables, Tang sockets, pin strips): [BOM.md](BOM.md).
9. **Release the board version** (VERSION, CHANGELOG, docs and pictures updated), then the owner tags it.

## C. First power-up in a CoCo (after the boards are built)

The step-by-step build, meter checks and first power-up are in [BUILD.md](BUILD.md). This part holds the reasons and the reviews' findings.

Handling the carrier (independent review m8, 2026-12-20): it has no mounting holes and needs none (the motherboard
has no holes near CN4-CN6); like any memory board there, it is held by its pin strips. Its right side (U2, R1-R8,
J3, J4) overhangs about 40 mm with nothing under it: support it from below, or take the carrier out, when plugging
the flat cables into J3 and J4. The Tang's 40 socket contacts can grip harder than the memory connectors hold the
carrier: hold the carrier down by its edges when taking the Tang off, or take both out together. Feet resting on the
motherboard under the right side stay an option if the fit test shows the board flexing.

Debug socket board (`hardware/plugdbg`, BOARDS): assembled like the socket board below, same key block and screw. J8 is
left as holes: fit a header only when it is needed, and then trim its tails under the board to 1 mm (they pass over C64 and
C60 on the Athena). On a stock CoCo 3 tip C64 to the left first if it is a tall disc (the owner's is about 9 mm, partly
under J8). +5V on J8 is the GIME's supply pin (VCC1, through FB5 on the Athena) with no protection; bench use only.

Socket board assembly (independent review m6, 2026-12-20): the TMS strips' solder tails come up through the board
(tail 3.05 mm minimum, Samtec; board 1.6 mm), and the J4 cable comes in across the top of the board, over them.
After soldering, trim all 68 tails to about 0.5 mm above the joints with flush cutters, then cover the solder side
under the J4 cable's path with one layer of Kapton (polyimide) tape. Otherwise a cut end can wear through the cable's
insulation with the case closed.
The key block (REQUIREMENTS "Socket board key") goes on before soldering, because it sets the pins' position: press the M3 heat-set
insert (ruthex RX-M3x5x4) into the block's bottom face with the iron (240 to 260 C for ASA) until it sits 0.5 mm below the
face, let it cool and trim any raised ring flush. Put the four strips in the board without solder, then slide the block up the pins from their tips, its dot at
the square (back-right) corner and its peg in the small hole beside pin 1 (if the peg doesn't enter, the block is turned:
don't force the screw); printed washer on the board's top, then an M3 x 10 button head screw (BHCS; not longer)
down through the board into the insert, just snug: a bowed board spreads the pins. Hold each strip against the block and solder its
end pins first, check that the pins stand square, then solder the rest. Keep each joint short and let the
block cool between groups: ASA softens at about 100 C (soldering with the block in place is not tried yet). Solder the plug strips (J1) before J3 and J4: J4's body stands 0.4 mm from the front row's joints. Under the board, J3's inner row is
0.25 mm from the rear strip's plastic: use a fine tip.
**Meter check before the first insertion:** no continuity between any two neighbouring plug pins, and above all between pin 35 (the 9th of the 17 on the
right side, seen from above) and 34, 36 or GND. Pin 35 goes to the CoCo's +5 V in the socket even on the plain socket board, where it has
no track or label, and its neighbours are /FIRQ and /IRQ: a solder bridge would put 5 V on them.
Before the plug goes near a socket, measure across the
pins near the tips, both ways: 25.0 to 25.15 mm (25.15 was very firm but went in well; 25.2 and more was too firm).
The plug seats fully only one way round: match the square corner and the pin 1 mark to the socket. Turned, it still starts to go in, so
check before pressing. It comes out by lifting the board straight up, a little on each side in turn; expect a click as the
pins leave the contacts. The board covers the socket's extraction slots, so a PLCC extractor cannot be used.

Separate plan when the boards exist: carrier and socket board continuity and resistance checks unpowered; carrier on
the bench with USB only (no CoCo); then in the CoCo with the GIME removed, the full core, BASIC to the screen; then the
GIME87 test programs (GTIMING, GCOCO, GRACEX, GVPOS ...) with the analyser at the same points as on the GIME87,
compared with the gime-data figures.

Before any power with the carrier fitted (independent review, 2026-12-19):
- **The GIME must be out of its socket.** With the carrier on CN4-CN6 and a GIME in the socket, U7 pulls /RESET (Z5) low
  against the GIME's own Z5 output while the FPGA loads (current limited to about 23 mA by R27), and U6 drives HSYNC and
  VSYNC into its Z4 and Z7 outputs through 220 ohm.
- **U7 under the Tang:** with the Tang fitted, look along the gap between U7's top and the Tang's underside (the TF slot
  side): it must not touch. Designed clearance about 0.9 mm worst case (REQUIREMENTS, "/IRQ, /FIRQ and /RESET drivers").
  If U7 is socketed, the Tang goes on two stacked strips per row (REQUIREMENTS, "Socketing U7"): check the gap the same
  way and measure the Tang's height above the carrier.
- **No card in the Tang's TF slot** (IO80 and IO85 are shared with it) in the base build. The Glenside IDE virtual cartridge,
  off by default and planned for much later, uses a card in SPI mode only after bench test A15 shows the card leaves
  IO80 and IO85 alone.
- **Tang the right way round (independent review M2):** its socket strips are symmetric and all 40 pins are used, so
  nothing stops it going in backwards, and backwards puts the Tang's ground pins on its 5 V feed. The HDMI socket must
  hang over the carrier's rear edge, under the silkscreen line "TANG HDMI END", and the USB-C socket must
  sit at the "TANG USB-C END" line beside D1. The first time it is fitted the right way, put a paint dot on the Tang
  beside the carrier's dot (next to "1"); from then on the two dots must meet.

Checks added by the independent review (2026-12-19), in the CoCo with the full core running:

| # | Check | How | Pass |
|---|---|---|---|
| C1 | /RESET high level | multimeter, GIME socket pin 9 (or CN4 pin 8) to GND, after the FPGA has released reset | 4.0 V or more (MC6809E VIHR, Motorola data sheet). R31 (4.7 k, added 2026-12-19) sets it at about 4.7 V; below 4.5 V means unexpected leakage on the line |
| C2 | Tang 5 V, U6 and U7 supply | multimeter, Tang header pin 40 to GND (also U6 pin 20), USB unplugged, on the Athena first (lowest 5 V: 4.962 V) | 4.5 V or more (U6, U7 minimum; REQUIREMENTS, "Every power state"). Check the HDMI picture is steady at that level |
| C2b | CoCo off, Tang on USB | CoCo switched off, USB plugged in, FPGA loaded: multimeter on CN6 pin 11 to GND, and on U6 pin 19 | CoCo 5 V stays near 0 V (no feed back from the carrier); U6 pin 19 high (outputs off) |
| C3 | Read-then-write turnaround | not measurable with the 24 MHz analyser (about 20 ns; see REQUIREMENTS, "Data bus after a read"). Here: memtest and BASIC programs that read and write memory back to back, at 0.89, 1.79 MHz and turbo | no errors |
| C4 | The Tang's parts on bus pins (B5) | run C3 with a CEC-capable TV, then with a PC monitor | no errors; nothing odd on the TV |

## Test bitstreams (to build before Jan 7)

Sources and how each works: `fpga/test/bringup/` (build with `build.sh t1|t2|t3|t5`). All were simulated and compiled
with 0 failing timing paths; none has run on hardware.

| Name | What it does |
|---|---|
| T1 | HDMI colour bars and frame counter at 60 Hz, 50 Hz on button S2, test tone on button S1; clock pins: 28.636 MHz / 1024 on pin 73 and 114.545 MHz / 4096 on pin 74 |
| T2 | SDRAM test over all 8 MB with the core's SDRAM controller and settings: pass count, error count, first wrong word on HDMI; S1 clears, S2 writes one word wrong on purpose (the count must go up by 1) |
| T3 | header pins, bare Tang only: self test (shorts, held pins, pins driven by the module) on HDMI; identify mode on S2 (pulse bursts counting each pin's number) |
| T4 | the full core, `dev` base variant |
| T5 | the core with a built-in 6809, ten GIME87 test programs and a turbo test; S2 next program, S1 a key |
| T-SD (optional) | SD card CID read in SPI mode |

