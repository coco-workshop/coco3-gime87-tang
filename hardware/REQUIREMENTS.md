# GIME-TANG Rev A adapter: requirements and budget (draft 2026-12-08)

| # | Requirement | Source |
|---|---|---|
| 1 | Plugs into the CoCo 3 / Athena GIME socket (IC6); nothing on the motherboard changed; reversible | owner |
| 2 | HDMI only; RGB, composite not driven | owner 2026-12-07 |
| 3 | 1987 GIME behaviour; 8 MB in the FPGA; 2.86 MHz turbo | owner |
| 4 | Tang Nano 20K dev board on sockets, removable: round gold pin headers on the Tang, machined round-pin socket strips on the carrier (2026-12-19; replaces Samtec SLW-120-01-G-S) | owner |
| 5 | Motherboard RAM and Triad not used; Triad removed | design |
| 6 | Fits both the Neo case and an original CoCo 3 case | owner 2026-12-08 |
| 7 | Surface mount allowed; through-hole preferred where it fits | owner 2026-12-08 |
| 8 | Cycle-exact with a GIME87 at the socket, at 0.89 and 1.79 MHz: software must not be able to tell the difference (see below) | owner 2026-12-10 |

## Requirement 8: cycle-exact at the socket (owner 2026-12-10)
"Not noticeable" is not the standard. Optimised software must run exactly as on a GIME87, and that is shown by test,
not argued. With every added feature (virtual carts, turbo, enhanced modes) switched off:
- **Bus:** the same E/Q timing and the same number of CPU cycles for every access, at 0.89 and 1.79 MHz, for every
  address range (RAM, ROM, $FF00-$FF5F, cartridge, GIME, SAM). No added wait states; read data on the pins within the
  CPU's setup time.
- **Interrupts:** HBORD, VBORD, timer, keyboard and cartridge interrupts reach the CPU on the same cycle as a GIME87;
  the timer loads n+1 (1987 GIME).
- **Video:** a register write (palette, scroll, mode, MMU used for video) changes the picture on the same pixel and line
  as a GIME87. Internal FPGA pipelining is allowed only if every path to the screen is delayed alike.
- **GIME87 quirks** count as behaviour, including the palette-access glitch some demos rely on.
- **Virtual cartridges** (Orchestra-90, CoCo PSG, Game Master, Symphony 12): answer on the same cycle as the real card, no wait states; off, the
  cartridge port behaves as stock.
- **Our additions** (2.86 MHz turbo, enhanced modes) may change timing only while the program has switched them on.

**References, in order:** (1) a GIME87 measured on the owner's stock CoCo 3 with test programs and a logic analyser
(final; GIME data useful to other projects is kept in coco-workshop/gime-data); (2) XRoar (`-vdg-type gime1987`) and
MAME, marked as stand-ins where (1) has not been measured; (3) published GIME notes, used only as leads to test.

**Test suite, run on every FPGA change** (a change fails if any result moves with the additions off):
- Boot simulation at 0.89 and 1.79 MHz, cycle traces compared with the last accepted trace.
- Cycles per access for each address range and speed.
- Interrupt arrival cycles (HBORD, VBORD, timer at both rates).
- Raster: palette, scroll and mode written mid-line; the pixel where each change lands.
- The virtual-cartridge bus tests.

**Sub-cycle phases (2026-12-16)** (`fpga/test/gtiming/README.md`): the timer (was about 160-200 ns late), VBORD (about 100 ns early) and E at 0.89 MHz (about 35 ns early) were corrected on 2026-12-16, each on its own branch: in simulation, against the E fall: timer /IRQ 340 ns at 1.79 MHz (GIME87 about 352 ns); VBORD /IRQ 227 ns at 1.79 and 0.89 MHz (GIME87 229 / 240 ns); HBORD /IRQ in CoCo HRES 0xx 183 / 742 ns (GIME87 176 / 735 ns). Remaining: GRACEX timer switch step one cycle later than the GIME87 in three settings (1.79 MHz reload 399; 0.89 MHz reload 399 and 402): our $FF92 read takes the flags at E rise (see the $FF92 item below).

**Known gaps (2026-12-10), to resolve against the references** (items marked FIXED or corrected have been since):
- $FFD6/$FFD7 (SAM R0) are ignored by our core; what a GIME87 does with them is unconfirmed.
- Our core starts compatibility-mode software at 0.89 MHz until the first $FFD8/$FFD9 write (from CoCoTANG); confirm
  against a GIME87 at reset.
- The palette-access glitch is not modelled.
- **Horizontal phase (measured 2026-12-10, GPHASE / GRASTER2, `fpga/test/gtiming`; core FIXED 2026-12-11):** a GIME87
  moves /HS, HBORD and the picture against the CPU clock with the video mode (0 to 8 dots; same at both speeds,
  wherever in the line the mode is written); /FS and VBORD stay fixed. A program can see it: SYNC on HBORD wakes one
  CPU cycle later in 128-pixel graphics than in 256-pixel. Our core used one position for every mode; it now follows
  the measured table (simulation matches every capture). Corrected 2026-12-25: GPHASE measured 2 colours only; with more colours
  the position follows the width of a dot (Luc Dion, gime-measurements, section 3), and the core does the same.
- **Mid-line palette and border (core FIXED 2026-12-11):** a GIME87 applies a palette or $FF9A write at the dot the beam
  has reached (GRASTER: exact 8-dot steps per CPU cycle). Our HDMI renderer applied the palette once per line, ahead
  of the beam, so GRASTER showed solid white. It now records palette and border writes with their dot and replays them
  on scanout; the simulated GRASTER and GRASTER2 frames match the photos within about a dot. The write-to-pixel delay
  (about 4 dots after the E fall) is estimated from RGB2HDMI photos, +-3 dots: ASSUMPTION until measured on RGB.
  60 Hz only: at 50 Hz the core keeps the old per-line palette. 50 Hz is measured and matched since 2026-12-14 (item
  below) and its HDMI scanout is now one raster behind too; using the replay there is a separate change, not made yet.
  CoCo-mode horizontal phase measured 2026-12-13 (GCOCO): it follows $FF99 HRES bit 2, and the core does the same.
- $FF9F (horizontal offset) is taken once per line at the GIME87's take point, 18 to 10 dots before the first
  picture dot in both picture widths (GSCR6, GSCR6A-D photos, 2026-12-12: 32/40/64/80-column text); the renderer
  takes it 14 dots before the picture (hx 162 for 640-dot, hx 226 for 256-dot pictures) and refills a row whose
  value changed before then. Graphics modes ASSUMED to follow text of the same picture width (not tested); 50 Hz and
  CoCo modes keep the old per-fill behaviour.
- Still per line (not mid-line): mode ($FF98/$FF99) and screen address writes, and the outer HDMI borders beyond the
  640-dot window.
- In our 2.86 MHz turbo every cycle is the same length (349 ns), motherboard accesses (ROM, PIA, cartridge) included,
  as on a GIME-Z (measured 2026-12-12, test/gtiming GZIO on the GIME-Z: RAM, ROM, cartridge and PIA all one speed).
  Whether a given ROM or cartridge works at that speed is up to the software, as on a GIME-Z. Until 2026-12-12 our
  turbo gave these accesses a 1.79 MHz cycle (an assumption, now removed).
- **Measured on a stock CoCo 3 with a GIME87 (GTIMING, owner, 2026-12-10), CoCo-compatible mode:** 263 lines per
  frame (our core then 262; corrected 2026-12-10, HDMI 2 x 263 = 526 lines); timer
  reload n+1 (our core right; XRoar's default 1986 GIME uses n+2, its `-vdg-type gime1987` setting n+1); no interrupt lost on $FF92 reads at either speed in that mode (see the
  $FF92 read item below for the modes where a GIME87 does lose one). CPU was an HD6309 in 6809 mode; the measured items are the GIME's. Native-mode frame lengths (192 / 200 / 225 lines) still to measure.
- **Interrupt flags and timer writes (2026-12-27):** as the GIME87's gates (gime-die) and Luc Dion's measurements (gime-measurements 1 and 2).
  A flag is set by the rise of (source level and enable bit), cleared only by a read; a write to $FF92/$FF93 clears nothing. The timer
  reloads itself and never stops; with N = 0 its output stays high after one expiry. Checked by `fpga/sim/beam/regs.py`.
- **$FF92 / $FF93 reads: as a GIME87, its lost flags included (2026-12-27; until then ours never lost one).** GIME87 measured
  (coco-workshop/gime-data `gime87/README.md`, GRACE/GRACEB/GRACEX/GCOCO): the read passes the flags to the bus until the
  CPU takes the data at E fall; a flag set 36 ns after that is lost, one set 74 ns after is kept. In the gates (gime-die) a pulse
  clears them from the end of the read to the next edge of the 3.58 MHz clock. Only HBORD in some modes lands there (CoCo
  HRES 1xx and text HRES 110/111 at 1.79 MHz: about one HBORD in 526 lost when polling); VBORD and the timer never did, on
  either register. Ours (gime_registers.v): the read shows the flags as they stand until 8 clocks (70 ns) before E falls; a flag set
  at the E fall or in the 7 clocks (61 ns) after is lost. Remaining difference: one set in the last 8 clocks before E falls is returned by the
  next read, not this one (a GIME87: known to return one set 104 ns before; closer is not measured). Turbo, which a GIME87 does not have, loses none.
  A first try (2026-12-13) lost timer interrupts a GIME87 keeps (15 of 115 in the 0.89 MHz boot test) because timer, VBORD and
  the 0.89 MHz E were out of phase then; corrected 2026-12-16, and that test now loses none. A change to any interrupt's phase must be checked against this: `sim/run_boot.sh`
  plain, FAST=1, GTEST=6 to 12.
- **Reads of the other registers, $FF90-$FF9F: the byte of the cycle before (2026-12-27).** No register but $FF92 and $FF93 can be read back.
  Measured by Luc Dion on a 1987 (gime-measurements section 7, at $FF80; he reports the same for $FF90-$FF9F): `LDA >` gives $1B, the ROM's byte
  at $FFFF, which a 6809 reads just before; BASIC's PEEK gives $7E, the next opcode. Ours (gime_tang_top.v, bus_left): the last byte the FPGA put
  out or the CPU wrote, and $1B after a read of $FFFF. Known differences: U4's direction is the CPU's R/W, so bytes of the ROM, a cartridge or the PIAs are
  not seen and leave the byte before them; a ROM with another byte at $FFFF. Confirmed on CoCo3 System-1 (GREADS, 2026-12-27): $1B, $7E, and bits 7-6 of $FF92, $FF93,
  $FFA0-$FFAF and $FFB0-$FFBF are leftovers too. Ours does the same for $FF92, $FF93 and the palette.
  $FFA0-$FFAF: ours returns the 2 MB page bits as written, as CoCo3 System-2 does with its Triad 2 MB board (gime-data, GMMU); memory software may depend on it. $FF80-$FF8F and $FFC0-$FFDF: ours does not drive the bus.
- **HBORD, VBORD, sync and frame, measured on a GIME87 (logic analyser, 2026-12-10; fpga/test/gtiming/README.md and
  captures/):** HBORD /IRQ 11.17 us before /HS falls (our core 10.68: 0.49 us late); VBORD 1783.6 us before /FS falls
  (ours 1767.7: about 16 us late); frame 263 lines (ours 262); /HS low 5.04 us, /FS low 4 lines (ours to measure);
  timer ticks on /HS (line clock) and every 279.4 ns (fast), both n+1 (ours right). Corrected 2026-12-10 (below).
- **Native modes, measured on a GIME87 (2026-12-10; the core differences below corrected the same day):** 263 lines per
  frame in every $FF99 LPF setting (ours then 262).
  VBORD 1783.6 / 1465.1 / 764.4 us before /FS for 192 / 200 / 225 lines. LPF 10 (reserved): no VBORD, /HS and /FS
  continue, the screen becomes border (ours treats it as a normal mode: to correct). HDMI needs nothing special there:
  it shows the border. HBORD and VBORD act as levels: enabling one while the GIME is in that border raises the
  interrupt at once (measured 18/32 and 9/32 random trials; timer is an event, 1/32). Ours: edges only, to correct.
  Windows (sweep): HBORD level from HBORD for ~28 us (outside the ~35 us active picture); VBORD level from VBORD for
  ~71 lines (outside the 192-line picture).
- Measured OK so far: every bus cycle 128 clocks at 0.89 MHz and 64 at 1.79 MHz in every address class (one 128 at the
  switch to 1.79 MHz); timer interval (n+1) x 32 clocks (279.4 ns), the 1987 count.
- **Frame-timing corrections done (2026-12-10, gime_native_video.v, gime_registers.v, hdmi_encoder.v):** 263 lines,
  /HS low 72 dots, /FS falls at dot 137 and stays low 4 lines, HBORD 7 dots earlier than XRoar's 1986 formula, VBORD
  at the /FS dot and 28 / 23 / 12 lines before /FS, no VBORD in LPF 10, HBORD / VBORD levels (enable-while-active),
  line-clock timer on the /HS fall (was on HBORD), HDMI 912 x 526. GTIMING in simulation matches the GIME87 on every
  row. Widths and FIRQ measured too (2026-12-10): HBORD 64 dots later for the 640-dot widths
  (corrected from XRoar's 66), VBORD at the /FS dot in every width, FIRQ behaves as IRQ. E/Q period, duty and Q lead
  match within the analyser's resolution. Assumed, not measured: LPF 10 infinite-lines case.
- **50 Hz, measured on a GIME87 and matched (2026-12-13/14, GWIDE and GVPOS, `fpga/test/gtiming`):** 314 lines a frame
  (our core had 312); picture lines after the /FS fall 70-262 (192 lines and CoCo mode), 66-267 (200), 53-278 (225),
  the picture starting partway through its first line as at 60 Hz; VBORD 52 / 47 / 36 lines before /FS. Core changed
  2026-12-14: CPU raster 314 lines with those picture lines, HDMI 50 Hz frame 2 x 314 = 628 lines, scanout one raster
  behind. GVPOS in simulation matches the GIME87 screen on every row; 60 Hz unchanged. Not tried on a real display.
- Suite status (2026-12-10): boot at 0.89 / 1.79 / 2.86 MHz with cycle signature and read-data margins, and the
  virtual-cartridge bus tests, cycle length per address class, and HBORD / VBORD / timer interrupt timing are built
  (`fpga/sim/run_boot.sh`, `FAST=1` / `TURBO=1`; stub source `fpga/sim/timing_stub.py`). Raster tests built since:
  the GIME87 test programs in `fpga/test/gtiming` run in the boot simulation (`GTEST`), and the HDMI picture
  simulator (`fpga/sim/build_pic.sh`) checks renderer changes pixel by pixel against the previous build
  (`fpga/test/gtiming/regress`).

## Blocks and why each is there
| Block | Parts | Requirement |
|---|---|---|
| Address in, two halves | U2 U3 | 34 FPGA pins only, 5 V bus |
| Data bus | U4 R1-R8 | 5 V bus; resistors tame ringing on the cable |
| Control in | U5 | R/W, /RESET, /IL0-2 are 5 V |
| Outputs | U6 | MC6809E: E high VCC - 0.75 V (4.25 V at 5 V), E low 0.4 V; Q high 2.0 V, low 0.6 V (Motorola data sheet). HD63C09E figures not yet checked |
| Open-drain | U7 (CD74ACT05, replaces Q1-Q3, 2026-12-19) R23-R28 R31 C9 | lines shared with the PIAs; CPU held in reset until the FPGA runs; /RESET pull-up |
| Power-up defaults | R9-R18 | no chip selected, clocks low, buffers off while the FPGA loads |
| RAM off | R19-R22 | stock DRAM must not respond |
| Power | D1 C1-C8 | 5 V from CN6 pin 11; D1 stops back-feed from USB |
| Cables | J3 J4 (both boards) | address, data, E, Q, S0-S2, R/W, 10 grounds; no power on the cables |
| Memory connectors | J5 J6 J7 | support, power, grounds; eight slow signals on Z0-Z7 |

## Future features (owner 2026-12-09)
**Now (owner, 2026-12-28):** Orchestra-90, CoCo PSG, Game Master and Symphony 12, sound only; the Speech/Sound Cartridge and the IDE are dropped
(`docs/VIRTUAL-CARTS.md`). Board impact: none. The rest of this section is as written before that.

Recorded 2026-12-09 as the direction, not agreed yet. Since 2026-12-10, at the owner's request, Orchestra-90, the
Speech/Sound Cartridge, the Glenside IDE (planned for much later, low priority) and sound over HDMI are built in the
FPGA, each switchable (`docs/VIRTUAL-CARTS.md`); simulated, not run on hardware. The analog SND output
is not built (no SND pin on Rev A). Board impact is still none for all of them.
| Feature | Needs | Board impact |
|---|---|---|
| Orchestra-90 ($FF7A-$FF7B) | two DACs, write-only | none: no reads to answer |
| Speech/Sound Cartridge ($FF7D-$FF7E) | sound chip, speech chip and its ROM | none: S0-S2 code no slot decodes on reads |
| Glenside IDE on the Tang TF card | SPI-mode SD reader (IO81-IO84, not on the header) | none if the card leaves DAT1/DAT2 (IO85/IO80) alone in SPI mode: bench test |
| Sound over HDMI | the CoCo's own sound rebuilt from bus writes ($FF20, $FF22, PIA0 select bits), plus the carts | none: HDMI encoder with audio instead of DVI |
| Analog sound to the CoCo's SND line (optional) | one sigma-delta pin, an RC filter, a wire to SND | one more FPGA pin; all 34 header pins are in use now |
| Each feature switchable off | so a real cartridge at the same addresses still works | none |
| RGB video out (possible, owner 2026-12-17) | the CoCo's RGB port driven again: R, G and B at the GIME's levels (2 bits a colour, 64 colours), e.g. a resistor DAC per colour on the carrier; the frame and line timing already follow the GIME87 | new board revision: about 6 more FPGA pins (all 34 header pins are in use now), the socket board's R, G, B pins carried to the carrier (not on the cables or Z traces now) |
| Composite video and RF out (possible, owner 2026-12-17) | composite NTSC generated in the FPGA, with the CoCo's artifact colours (HDMI rebuilds them digitally today), a DAC and a driver for the CVIDEO pin | new board revision: FPGA pins and the CVIDEO pin carried to the carrier; new FPGA work |
Dropped: Game Master Cartridge (owner 2026-12-09).
RGB and composite are possible later options only (owner 2026-12-17): HDMI stays the only output of Rev A, and the GIME's R, G, B and CVIDEO pins stay unconnected.

**FPGA pins for later features (owner 2026-12-17, options only, nothing agreed):** all 34 Tang Nano 20K header pins are
in use in Rev A, so RGB, composite or any other new signal needs pins first. Recorded options:

| Option | What it frees | Cost and risk |
|---|---|---|
| Break out the unused GIME socket pins (R, G, B, CVIDEO, Z8, RAMD0-7, EXTAL, XTAL, TEST) to pads or an unfitted header on the socket board, wired to nothing else | no FPGA pins; makes those socket pins reachable later without a new socket board | traces and holes only; check the socket board still routes cleanly. Done as a separate board: "Debug socket board" below (2026-12-21) |
| Serial expander on the carrier (shift register or SPI expander) for the slowest signals | about 1-3 FPGA pins net | /RESET (input) is the safe candidate; /HSYNC and /VSYNC only if the FPGA sends them early by the expander's fixed delay and the GIME87 phases are re-checked; /IRQ, /FIRQ and /IL0-2 stay direct (their GIME87 phases cannot all be predicted); the 30 cable signals cannot be muxed (address margin about 5 ns at 2.86 MHz, cable simulation 2026-12-08) |
| A Tang board with more header I/O (e.g. Tang Primer 25K; pins, voltages and package not checked) | enough for RGB, composite and more | a new carrier; the FPGA core moves to another part |
| A helper CPLD or small FPGA on the carrier for slow and video-output jobs | as many pins as it has | more parts, a second design to keep in step with the GIME87 timing |

Rev A stays all direct, no muxing. If RGB or composite becomes a goal, the requirements and budget decide between these.

How reads are answered (qbancoffee's Athena schematic, 26-3334, checked 2026-12-09): a 74LS138 (IC9) makes /CTS and /SCS
from the GIME's S0-S2 (codes 3, 4, 5 and 7 drive nothing), and the CPU's data buffer (IC3) follows R/W, so whatever drives
the GIME's data pins on a read reaches the CPU. For a virtual cart's read, the FPGA puts out an S code that nothing decodes
and drives the data itself. With a Multi-Pak plugged in, no slot may also answer that address.

SLENB, HALT and NMI (the same Athena schematic, netlist checked 2026-12-18): none of them reaches the GIME socket.
Cartridge /SLENB (CN1 pin 40, 4.7K pull-up R11) goes only to IC9's active-high enable, so pulling it low switches off
everything IC9 decodes (/ROM, the PIAs' CS2, /CTS, /SCS) and nothing else; the GIME still drives its data pins for its
own reads (RAM, its registers), so a cartridge that pulls /SLENB in those ranges meets the GIME87 driving the bus as
well. /HALT and /NMI go only to the CPU and the cartridge port (CN1 pins 3 and 4; 4.7K pull-ups R5, R4). The CPU's data buffer IC3 is enabled by BA (JP1
bridged 1-2), so it lets go during HALT; the cartridge, the GIME's data pins, the ROM, the PIAs and the keyboard
buffers all share the bus on its other side. GIME-TANG therefore needs none of the three: its data buffer is driven
exactly when the FPGA, like a GIME87, answers a read. Still to check: that a Tandy CoCo 3 (schematic) wires them the
same way.

## Confirmed
- HLW20R-2C7LF footprint: matches FCI drawing JSA 96405 (2026-12-08): 0.7 +/- 0.05 mm holes, 1.0 mm contact pitch, rows 2.0 mm
  apart, 19.0 mm from contact 1 to contact 20, front pin row to the opening face 3.525 mm, contact 1 in the row nearest the opening.
- SN74LVC245A: inputs and outputs tolerate 5 V with a 3.3 V supply, partial-power-down safe, 6.3 ns max (TI SCAS218).
- SN74AHCT245: 3.8 V or more out at 8 mA, 8.5 ns max at 15 pF (TI SCLS233). Through-hole versions of both exist.

- Address pull-ups are on the motherboard (Athena schematic coco_motherboards 26-3334/coco3, commit 7fb3883, netlist read
  2026-12-19): MP1 (4.7 k, 9 bussed) to +5 V on A1, A3, A5, A7, A9, A11, A13, A15 and R/W; MP2 (4.7 k, 8 bussed) to +5 V
  on A0, A2, A4, A6, A8, A10, A12, A14. Tandy's own 26-3334 service manual agrees (read 2026-12-19): parts list
  "resistor blocks" MP1 RGLD9X472J and MP2 RGLD8X472J (9 and 8 x 4.7 k); schematic, CPU IC1: "MP1, MP2 4.7K" from
  pins 8-23 (A0-A15) to +5 V and "MP1 4.7K" on pin 32 (R/W). So every stock CoCo 3 has them. They cover the NMOS 6809's weak high and the bus floating during HALT/DMA, so
  GIME-TANG adds none (a second set would double the load on the CPU).
- The Tang's 5 V header pin joins its USB 5 V (STATUS A3: continuity, 4.931 V on both), which is why D1 is fitted.
- Tang Nano 20K (owner's board v3923, against Sipeed's v3921 drawing and STEP model, 2026-12-18): 54.04 x 22.55 x 1.61 mm
  board; header rows 20.32 mm apart, centred across the width; first hole centre 2.61 mm from the USB-C end, last
  3.17 mm from the HDMI end (not centred along the length); HDMI socket 5.75 mm above the board (calipers).
- Tang pin headers (owner's round gold headers, soldered to the Tang 2026-12-18, calipers): pins 0.51 mm round; plastic 3.0 mm;
  long (mating) end 4.6 mm, conical where it leaves the plastic. In a machined 40-pin DIP socket the header's plastic stopped
  just under 1 mm above the socket's (the cone holds it off), with a firm grip.
- Tang socket strips chosen (2026-12-19): 2 x Mill-Max 310-43-120-41-001000, 1 x 20 standard solder tail. Mill-Max product
  page (read 2026-12-19): sleeve 200 u" matte tin over nickel, inner contact 30 u" gold over nickel (contact #30, 4-finger
  beryllium copper; loose pin 1001), accepts 0.381-0.635 mm leads (the Tang's header pins are 0.51 mm), lifecycle Active.
  Tin tails for soldering, gold contact to mate the gold headers.
- Its drawing (same page), each dimension from the insulator's top face: to the insulator's bottom face 2.79 mm (.110"); to
  the bottom of the sleeve's body 3.71 mm (.146"); to the step where the tail starts 4.19 mm (.165"); to the contact
  fingers 2.41 mm (.095"). Tail 0.51 mm (.020") diameter, 3.18 mm (.125") from that step. The drawing does not mark the
  seating plane: taken as the 4.19 mm step (ASSUMED; if the sleeve body sits on the board instead, everything above is
  0.48 mm lower). Hole: 0.71 mm recommended by the series data sheet; the footprint uses 0.8 mm, as CoCoTANG does.
- Stack above the carrier (socket 4.19 + gap + header plastic 3.0): Tang underside 7.2-8.2 mm, HDMI socket top 14.6-15.6 mm,
  for a gap of 0 to 1 mm (0.9 mm measured in a machined DIP socket, not in these strips). Room above the memory
  connectors is 36 mm or more (owner, original CoCo 3 case, 2026-12-18), so the gap does not affect the fit. Contact: the
  header pin (4.6 mm) reaches the contact fingers (2.41 mm down) for any gap under 2.2 mm. The real gap is checked when
  the strips are fitted (it changes nothing in the design).

## /IRQ, /FIRQ and /RESET drivers (2026-12-19, independent review M3-M5)
Q1-Q3 (2N3904) are replaced by U7, a CD74ACT05 hex open-drain inverter on +5V (FPGA pin high = line low, as before;
no RTL change). Reasons, from hardware/sim/od_drivers.py (ngspice; 2N3904 classic SPICE model; ACT05 from TI's data
sheet): the transistors are driven deep into saturation (about 0.48 mA base for about 1.1 mA collector, about 0.22 mA
pulled out at turn-off) and release the line about 200 ns late (to 1.4 V: 342 ns typical, 386 ns worst, against
136 ns for an ideal switch on the same line); the ACT05 adds only its gate delay (data sheet: tPZL 2.4-8.5 ns, tPLZ
2.8-9.8 ns, CL 50 pF, 500 ohm, 5 V +/-0.5 V, -40 to 85 C). Its inputs are TTL level (VIH 2.0 V), so 3.3 V drives them.
- Inputs: 10 k pull-ups to +3V3 hold all three lines low while the FPGA loads (CPU in reset). U7 runs from the Tang's
  5 V since 2026-12-20 (see "Every power state" below), so it is powered whenever the FPGA is.
- /RESET: R31, 4.7 k to +5V on the carrier. Worst-case leakage on the line about 58 uA: CPU 2.5 uA (MC6809E data sheet),
  two PIAs 5 uA (ASSUMED), four DRAM address inputs 40 uA (10 uA each: UD61464 data sheet, a 41464-type part; the
  TMS4464's own figure not read), U5 5 uA (TI), U7 output off 5 uA (ASSUMED, not in the data sheet). With the
  motherboard's 100 k alone the 4.0 V VIHR of the MC6809E is not met at worst case; with R31 the line sits at about
  4.74 V and meets 4.0 V up to about 220 uA. After reset the line returns in about 7 ms (R31 with the motherboard's
  1 uF C3) instead of about 0.7 s; the FPGA holds reset about 94 ms after loading anyway.
- Line loads (ASSUMED, from z_slow_signals.py): about 89 pF on our lines (the Z traces add four DRAM inputs) against
  about 50 pF on a stock CoCo 3. Even with an ideal driver our /IRQ release reaches 1.4 V about 60 ns later than a
  stock board's (136 against 76 ns). Inherent in carrying these lines on the Z traces; it matters only if software needs
  the line high again within a few hundred ns of clearing it.
- Series resistors (limit the current if a GIME87 is left in its socket while the carrier is fitted): R24 and R26
  100 ohm on /IRQ and /FIRQ, R27 220 ohm on /RESET (keeps the current that discharges the motherboard's 1 uF C3 within
  U7's rating). Pull-low times to 0.8 V with 0 / 100 / 220 ohm: 8 / 25 / 47 ns typical (14 / 37 / 67 ns worst); a
  constant delay the RTL can absorb once measured on hardware.
- Package and place (owner, 2026-12-19: all through-hole; an SMD version later): CD74ACT05E (DIP-14, TI, active). No
  DIP fits where Q1/Q2 were, so U7 sits under the Tang's USB-C end, between the strips, in place of the bottom resistor
  slots. Clearance to the Tang's underside: 7.2-8.2 mm to the Tang board less its own parts there (Sipeed v3921 STEP
  model: TF slot 0.89 mm, parts to 1.0 mm below it) less a PDIP's 5.08 mm (TI) or 5.33 mm (JEDEC) maximum height: about
  0.9 mm worst case (0.4 mm if the strips seat 0.48 mm lower). The owner's board is v3923: its underside not measured.
  The input pull-ups and C9 lie beside U7 (1.6-2.6 mm tall); R24 R26 R27 R31 stand above J5.
- Socketing U7 (owner, 2026-12-20: if sockets are wanted for all the chips; **not used, chips soldered in, owner 2026-12-28**): a DIP socket lifts U7 about 2.5-3 mm
  (typical machined low-profile socket, ASSUMED until a socket is chosen), more than the 0.9 mm clearance. Then the
  Tang is raised instead by stacking a second socket strip on each row: the upper strip's tail (3.18 mm) goes into the
  lower strip's contact (fingers 2.41 mm down) and its sleeve body (3.71-4.19 mm below its top, wider than the contact
  hole) rests on the lower strip, so the Tang rises about 3.7-4.2 mm (from the strip drawing; ASSUMED until fitted):
  Tang underside 10.9-12.4 mm, U7 clearance about 2 mm with a 3 mm socket. Worst case (2026-12-28): 10.9 less 1.0 (parts under the Tang) less 5.33 (tallest PDIP) leaves 4.57 mm,
  so a socket up to 4.0 mm tall keeps 0.5 mm (to be checked with the chosen socket's drawing),
  HDMI socket top 18.3-19.8 mm (36 mm or more available). The Tang's header pins mate in the upper strip as before.
  No board change; two more strips.
- To measure at bring-up: the line capacitances, U7's delays in place, /RESET high level (C1).

## Data bus after a read (2026-12-19)
The FPGA drives D0-D7 (and keeps U4 on) until 3 clocks after its E pin falls (READ_HOLD=3). U4's direction is the CPU's
R/W line, so if the next cycle is a write, U4 can turn round while the FPGA still drives, for up to about 13 ns: a
current-limited overlap (the FPGA pins drive 8 mA), not damaging. It cannot be removed from data-sheet limits alone:
the MC6809E needs read data held 10 ns after E falls at the CPU (tDHR) and keeps R/W only 20 ns after it (tAH), and
U6's delay (up to 8.5 ns) and U4's disable time (up to 7.5 ns) leave about 1 ns of window against an 8.7 ns clock.
READ_HOLD=1 fails sim/boot_sync.sv (it models E reaching the CPU 2 clocks after the pin and reads undriven data).
Kept at 3, favouring correct reads; bring-up C3 checks it; U6's real E delay, measured once the carrier exists, can
set it later. Not yet tried: releasing the FPGA pins earlier than U4's enable.

## Tang on-board LEDs on our outputs (2026-12-19, independent review m3)
Sipeed's schematic puts an LED with 510 ohm to 3.3 V on IO15-IO20. Our signals there, each with a 10 k pull-up to
3.3 V on the carrier (netlist): IO15 S0 (R14), IO16 S2 (R16), IO17 /MP_LO_OE (R9), IO18 /DATA_OE (R11), IO19 IRQ
drive (R23), IO20 /MP_HI_OE (R10).
- Before the FPGA loads: an LED wired this way can only pull its line up. The pull-ups hold all six lines at 3.3 V,
  so the LEDs carry no current: U2-U4 stay disabled, IRQ drive stays high (/IRQ held while the CPU is in reset, as
  designed).
- Running: a line driven low lights its LED, about 3 mA (simulation; LED forward voltage ASSUMED), so up to about
  18 mA more from the Tang's 3.3 V supply with all six low. Counted in the supply-current check below.
- Timing (`sim/tang_leds.cir`, ngspice; driver 45 ohm, 10 pF line, 50 pF LED: ASSUMED): falling edge to 1.4 V
  0.03 ns later, rising 0.03 ns earlier, low level 0.16 V (inputs need 0.8 V or less). No board change needed.

## HDMI DDC and CEC pins (2026-12-19, independent review m4)
Sipeed's schematic (3921): IO53 is the DDC clock and IO52 the data, each through a 2N7002KD level shifter with 2.2 k
pull-ups to the HDMI socket; IO25 goes through 100 ohm to CEC, with a 27 k pull-up.
- DDC: D6 was on IO53, so a monitor saw clock pulses with random data: its EDID chip could be written (if not
  write-protected) or answer and pull D7 (IO52) low through the shifter during a bus cycle. reset_drive now sits on
  IO53: low the whole time the CoCo runs, so no transfer ever starts. Before the FPGA loads, R28 and Sipeed's 2.2 k
  hold it high (reset held, as designed); a monitor pulling the clock low could only release reset, its running state.
  D6 moved to IO42 (no on-board parts). Its track is about 35 mm longer (about 0.2 ns, a few pF: ASSUMED), on one bit.
- CEC: kept on MP3, as a known limitation. A TV using CEC pulls the line low at times, against MP3; every other
  signal we could put there is driven too. On a TV, turn HDMI-CEC off. Not measured: what a given TV does.

## Every power state (2026-12-20, independent review m5)
Requirement (owner, 2026-12-20): nothing on the boards is stressed in any power state, including the Tang on USB with
the CoCo off (programming in place, or the CoCo switched off with USB still plugged in); no usage rule or label instead.
Before: U6 and U7 ran from the CoCo's +5V, so with the CoCo off the FPGA drove seven U6 data pins (E, Q, S0-S2, HSYNC,
VSYNC) through their clamp diodes into the CoCo's 5 V rail (SN74AHCT245: data pins -0.5 to VCC + 0.5 V, output clamp
+/-20 mA, no Ioff; CD74ACT05: input clamp +/-20 mA for VI > VCC). Now:
- U6 (supply and DIR) and U7 run from TANG_5V, the Tang's 5 V: USB when plugged in, otherwise the CoCo's 5 V through D1.
  The FPGA only ever drives powered chips. Decoupling C7 and C9 moved with them.
- U6's /OE (pin 19, was GND) is driven by U7 gate 4 (pin 9 in, pin 8 out, open drain), input from the CoCo's +5V through
  R32 (10 k), output pulled up to TANG_5V by R33 (10 k): CoCo on, U6 enabled; CoCo off, U6's outputs open, so nothing
  drives the unpowered CoCo. U7's outputs only pull lines low (open drain, no diode to VCC listed; outputs 0 to 5.5 V).

| CoCo | USB | U6/U7 supply | U6 outputs | Notes |
|---|---|---|---|---|
| on | out | CoCo 5 V less D1 | driving | normal use |
| on | in | USB 5 V | driving | U6 may run up to about 0.5 V above or below the CoCo's 5 V at the supplies' limits; normal supplies differ far less |
| off | in | USB 5 V | open | FPGA loaded and running from USB; no current into the CoCo |
| off | out | none | - | everything off |

Supply margin: U6 and U7 need 4.5 V minimum (CD74ACT05 data sheet: 4.5-5.5 V; SN74AHCT245 assumed the same). D1
(1N5817) drops at most 0.32 V at 0.1 A and 0.45 V at 1 A (onsemi); the Tang draws about 0.25 A. Measured CoCo 5 V at
CN6 pin 11 to pin 12, running, no carrier (owner, 2026-12-20): Athena System-1 4.962 V, CoCo3 System-1 5.046 V, CoCo3 System-2 5.043 V. Worst
case (0.45 V drop): 4.51 / 4.60 / 4.59 V. Checked with the carrier fitted at bring-up (C2). E high stays within the
MC6809E's VCC - 0.75 V. A 1N5820 (0.37 V max at 1 A, DO-201AD) would add about 0.08 V but needs D1, R29 and R30
rearranged; not taken.

## Socket board key (2026-12-20/21, independent review M1)
**Measurements (owner; the figures everything below rests on)**
| Item | Athena | Stock CoCo 3 | Date |
|---|---|---|---|
| Socket rim to floor | 4.90 mm | 5.00 mm | 2026-12-20/21; 2026-12-22 |
| Socket rim above the motherboard | 5.77 mm | 7.90 mm | 2026-12-21, stock again 2026-12-22 |
| Bumps on the socket floor | four: 0.80 mm tall, 1.75 mm wide, 12.5 mm between centres | none, flat floor | 2026-12-21/22 |
| Corner slots (back-left, front-right) | 1.83 mm wide, 2.5 mm long | the same | 2026-12-20 |

| Samtec TMS-117-01-L-S strip (samples, 2026-12-23) | Measured | Data sheet |
|---|---|---|
| Long posts | 0.45 mm along the strip x 0.5 mm across it, 0.52 mm corner to corner, 5.85 mm long | 0.46 mm square, 5.84 mm |
| Tails | square, 0.45 x 0.5 mm, 0.57 mm corner to corner; 2.75 mm long from the feet, 3.25 mm from the plastic between them | 0.46 mm square, 3.05 mm |
| Plastic | 2.54 mm high, 2.4 mm wide, 21.5 mm long, pins centred; feet at each pin on the tail side, 0.5 mm proud (3.25 - 2.75), hold it off the board | 2.54 mm high |

| Test print of the block (2026-12-22/23, ASA, 0.2 mm nozzle, 0.1 mm layers) | Model | Printed |
|---|---|---|
| Lower part / upper part / whole height | 6.64 / 2.54 / 9.18 mm | 6.75 / 2.5 / 9.25 mm |
| Ledge above the rim, Athena / stock CoCo 3 | 1.74 / 1.64 mm | 1.9 / 1.8 mm |

What that print showed: fully seated in both sockets; Athena easy, almost no contact; stock CoCo 3 a little contact, easier with
the corner tabs cut off; without the tabs it dropped part way in when turned; the pins did not reach the
backs of the 0.56 mm grooves (printed inside corners are round); the bumps sit off centre in the holes but clear of the edges.

| Whole plug on the printed plate: 68 pins, block, screw (owner) | First, rows at 12.30 (2026-12-23) | Second, rows at 12.25 (2026-12-24) | Final: second with a narrower upper tier (2026-12-24) |
|---|---|---|---|
| Across the pins near the tips, screw tight | 25.56 mm front to back, 25.36 mm left to right | 25.15 mm both ways | 25.10 to 25.15 mm both ways, by caliper pressure |
| The same, screw light / no screw | 25.2 and 25.28 mm / - | - / 25.07 to 25.11 mm, by caliper pressure | - |
| Held in by fingers | 25.10 mm both ways, springs back | - | - |
| Upper tier as printed, both ways (model) | - | 22.10 mm (21.96) | 21.6 mm (21.50) |
| Athena's socket | firm | very firm, goes in without trouble, all the way down | not tried: same or narrower at the tips |
| Stock CoCo 3's socket | very firm | the same as the Athena's | not tried, to spare the socket |
| Coming out | - | a clear click in both as the pins pass the contacts; all pins still straight | - |

(The GIME-Z measures 25.0 mm across its pins.) Why the first one spread: its upper tier, 2.54 mm in the model, printed 2.5, lower than
the strips' plastic, so the screw bowed the plate and leaned the strips outwards. Changed for the second one: rows in 0.05 mm, a 2.70 mm
upper tier, a wall outside each strip on the plate. Its upper tier was too wide: 22.10 mm printed, 21.70 mm between the strips, so it
pushed them outwards (pins leaning about 0.13 to 0.17 mm, read from a photo). The final block's upper tier is 21.50 mm in the model;
its photos show
three of the four rows straight within about 0.05 mm and one leaning outwards by 0.1 to 0.15 mm at the tips (read by eye). **Not tested: electrical contact of the 68 pins.**

The plug is square and every one of the socket's 68 positions has a contact, so nothing stopped it going in turned
90 or 180 degrees (power on the wrong pins). Fix: a printed key block under the socket board, inside the four pin
strips, shaped like the GIME's own body and built like the GIME-Z's. `hardware/plugkey/gen_key.py` writes
`plug_key.stl` (the block), `plug_key_fit.stl` (a slice to try in the socket without a board) and `plug_washer.stl`;
`gen_plate.py` writes `plug_plate.stl` (a stand-in for the socket board, below).
- The socket (owner, Athena and a stock CoCo 3, 2026-12-20; the corners are the same in both, depth and floor are not, see above): the back-right corner (rear of the
  computer, right) is square and the front-left one filled; the back-left and front-right corners have a rectangular
  slot running diagonally into the corner, 1.83 mm wide and 2.5 mm long from where it starts to its back wall, down to
  the floor (owner, measured and seen). These are the extraction-tool slots PLCC sockets have at two opposite corners;
  no maker's drawing found gives their size. Pin 1 at the middle of the left side (arrow moulded in the floor). Rim to
  floor 4.90 mm (Athena, measured 2026-12-20 and again 2026-12-21). Four round bumps on the floor, 0.80 mm tall (Athena,
  measured floor to bump top, 2026-12-21): the standoffs a GIME rests on, and the GIME-Z's block rests on them too. So the
  bump tops are 4.10 mm below the rim. Assmann's drawing gives no cavity depth or bump height to compare with.
  Assmann A-CCS 068-G-T (the Athena's, BOM): body 30.80 mm square, 7.70 mm tall, 8.28 +/- 0.15 mm with standoffs;
  drawing ASS 7007 CO rev 03 sheet 2 (no cavity, slot or depth dimensions on it).
- The GIME-Z (owner's, measured 2026-12-20): printed block 24.3 mm at a corner, 25.0 mm across its pins; corner cut face
  1.83 mm (edges rounded); pins 4.15 mm below its header plastic, ending level with the block; 7.58 mm from its board to
  the block's face. Its pins sit in grooves in the block (owner's photos). Built the same way as our plug.
- How others hold straight pins in a PLCC socket (2026-12-20): the socket's contacts press the pins inwards, so the pins
  need backing; printed plugs hold the pins in the body. Hence the grooves.
- The block (**fitted in both sockets 2026-12-24**, then its upper tier made narrower; the part in the socket is unchanged): one block for both sockets (owner 2026-12-22).
  - Lower part, in the socket: 6.5 mm tall (a whole number of 0.1 mm layers; 6.64 printed 6.75). It stands on the socket floor
    in both machines, the only stop; four 4 mm holes right through clear the Athena's bumps. The pin tips end 0.66 mm above
    its bottom, about 4.1 mm below the rim in the Athena and 4.2 mm in a stock CoCo 3 if it prints about 0.1 mm tall
    (the GIME-Z's posts are 4.15 mm). Draft 5 ended level with the pins and rested on the bumps: on the stock CoCo 3's flat
    floor its pins would have gone 5.0 mm deep.
  - Each pin in its own groove, 0.66 mm wide and 0.28 mm deep (0.56 and 0.23 before), its back 0.05 mm behind the pin's
    nominal inner face: room for round inside corners and for posts 0.5 mm deep. The plastic between the pins comes out to
    the row centre line (24.5 mm across; the GIME-Z is 24.3 mm).
  - Corners: back-right square; the other three cut on the GIME-Z's line (x + y = 24.3 - 1.83/sqrt 2), one straight face each.
    The square corner is the only key. Tabs into the two corner slots were dropped (owner, 2026-12-23: they printed badly);
    without them the block goes part way in when turned. The owner accepted that risk: both socket boards carry marks of the
    three 45-degree corners and the square one, "pin1", "front of computer" and "REMOVE THE GIME FIRST".
  - 0.4 mm 45-degree chamfer round the bottom edge, the grooves cut straight through it.
  - Upper part, between the strip plastic: 21.50 mm square, corners cut 1.5 mm, 2.70 mm tall (strip plastic measured
    2.4 mm wide: 0.30 mm clearance a side, so it never pushes the strips outwards), top edge eased 0.4 mm, its top against the board.
  - Fixing: an M3 x 10 button head screw (BHCS, ISO 7380; the default; a socket head, ISO 4762, also fits) from the board's top through a printed ASA
    washer (3.4 x 7.0 x 1.0 mm, 0.2 mm chamfers, as the neo-keyboard-case washers) into a ruthex RX-M3x5x4 heat-set
    insert in the block's bottom face. Pocket as neo-keyboard-case but 4.7 mm wide (at 4.6 the insert pushed plastic out; 0.5 mm x 45-degree lead-in, insert length
    + 0.3 mm), with the insert pressed 0.5 mm below a 6 mm recess as deep as the pins are short of the bottom (0.66 mm): 3.36 mm of thread, the tip inside the insert. M3 x 12
    would reach the socket floor; M3 x 8 holds too little.
  - A dot on the underside marks the square corner.
  - Peg (owner's go-ahead 2026-12-23): 2.5 mm across, 1.3 mm tall, on the block's top at 6.55 mm left of centre, into a 2.8 mm
    hole in the board. The upper part is square and the screw central, so without it the block could be screwed on turned,
    and would then key the plug the wrong way round. Its top stays 0.3 mm below the board's. In the model it lands on
    solid board at 90, 180 and 270 degrees.
  - Checked in the model: no overlap with the pins, the strip plastic, the screw or the floor and its bumps.
  - Print: ASA, 0.2 mm nozzle, 0.1 mm layers, bottom face down, no supports or brim, 100% infill, Arachne walls.
- Fit tests (owner, 2026-12-21, ASA fit slices in the Athena): draft 3/4 seated only the right way round, would not go
  in turned to any of the other three, no tight spots. The committed shape (square back-right corner at 24.6 mm, no
  shoulders) the same: dropped in without dragging, refused the other three turns. The 9.18 mm block of
  2026-12-22 in both sockets: table above.
- Socket board: a 3.2 mm hole at the plug centre for the screw (it and the 2.8 mm peg hole are drilled, unplated, since 2026-12-28; before, cut-outs in the outline). The router keeps both copper layers out of a 4 mm square
  round it and both layers clear of a circle the size of the washer (tracks 3.8 mm or more from the centre);
  re-routed 2026-12-21 (best of 30 runs: worst net D6 2.48x, 43 vias; DRC 0, unconnected 0, parity 0; netcheck 253). Title text moved clear of the washer.
- Peg hole, both socket boards (2026-12-23): 2.8 mm at (-6.55, 0), centred between pin 1's pad and the screw hole, 3.55 mm
  from the edge of each (owner). Nearest track 1.15 mm from its edge on the socket board, 3.70 mm on the debug socket
  board. Added after routing, no track or pad moved; the router inputs now keep out of it, so the saved seeds no longer
  reproduce the saved routes exactly.
- Stand-in plate (`plug_plate.stl`; used for the fits above): the socket board's outline, 1.6 mm thickness and holes,
  printed (pin holes 0.90 mm with a 1.02 mm mouth on both faces, 3.4 mm screw hole, 3.0 mm peg hole; at 0.75 mm
  the printed holes were too small for the strips, at 0.90 mm all 68 tails go through, owner 2026-12-23), to try the whole plug, pins and all, in a socket
  before ordering a board. Four 3.6 mm pegs go into the block's four 4 mm holes, and a 2 mm wall stands outside each strip. Fit only: never power the computer with it.
- Pin holes 0.70 mm (were 0.65), both socket boards (2026-12-23): the strips' tails measure 0.45 x 0.5 mm, 0.57 mm corner to
  corner (owner), and OSH Park's hole size can be 0.0635 mm under. 0.70 left 0.135 mm of copper round the hole; the pads were widened
  for JLCPCB on 2026-12-28: 0.185 mm (socket board) and 0.155 mm (debug socket board). Checked against its track spacing too: socket board
  passes at 0.1524 mm (2 layers), the carrier and debug socket board at 0.127 mm (4 layers).
- Pin strips: TMS-117-01-L-S as in the parts list (post 5.84 mm below the insulator, tail 3.05 mm, from Samtec's
  lead-style chart, insulator 2.54 mm by difference). Shorter styles were looked at (2026-12-21): -51 (4.83 mm) showed no
  stock; no TMS style has a post between 3.8 and 4.6 mm, and generic 1.27 mm headers have about 3 mm posts, which would
  reach only about 3 mm into the socket (not proven to make contact). The owner requested free samples of the -01 from
  Samtec for the first boards.

**Later options for the plug (owner, 2026-12-23): ideas only, not designed; the straight pins passed the fit test.**
- Wrapped pins: longer pins that run down the block's sides, over a sloped ramp at the bottom edge and tuck under, like a PLCC's
  J-leads. A smaller inner plug from below holds the ends; the M3 screw goes into a heat-set insert in that plug and pulls it up,
  locking all 68. The pins are bent on a printed jig; replacing single pins is not a goal. To settle: a bend that doesn't crack
  the plating, and room for the inner plug, insert and pin ends in a 4.90 / 5.00 mm deep socket, over the Athena's 0.80 mm bumps.
- Halfway version: only the last millimetre or so of each pin bent inward, into a sloped groove. Easier entry, no inner plug.

## Debug socket board (2026-12-21, owner; draft, not yet built)
A second socket board for bench work: the production socket board plus J8, a header carrying the 21 GIME pins the
production board leaves unconnected (the "break out the unused GIME socket pins" option under Future features, extended
to all 21). The production socket board does not change.

| Item | Requirement | Source |
|---|---|---|
| Header | J8, 2 x 14, 2.54 mm, through-hole; **holes only** (no header fitted on the boards ordered) | owner 2026-12-21 |
| J8 pins | pin 1 front, inner row (odd pins inner, even outer). Rows front to rear: /WE0 /WE1; /CAS /RAS; GND GND; EXTAL XTAL; GND GND; R G; B CVIDEO; GND GND; RAMD0 RAMD1; RAMD2 RAMD3; RAMD4 RAMD5; RAMD6 RAMD7; GND TEST; Z8 +5V | owner, approved mock-up 2026-12-21 |
| Outline | the production outline with its whole left edge (the GIME's pin-1 side) moved out 5.8 mm, the same 1.2 mm corner chamfers | approved mock-up |
| Everything else | plug J1, J3, J4, the key block's screw and peg holes, the washer keep-out and the lettering as the production board (J8's own pin legend removed, owner 2026-12-23); J8 sits outside the key block, so the block does not change | design |
| Layers and routing | 4 layers: top and bottom tracks with ground fill, In1 a solid ground plane, In2 tracks. Freerouting through the shared pipeline (`hardware/fr/`), best of several runs. (On 2 layers neither our router nor Freerouting finished: 6 Freerouting runs left 3-10 nets unrouted, 2026-12-21.) The production socket board stays 2 layers | owner 2026-12-21 |
| +5V | straight from GIME pin 35 to J8, no protection (owner 2026-12-21). On the Athena that pin is VCC1, the GIME's supply, fed from the CoCo's +5V through ferrite bead FB5: a short at J8 shorts the 5 V rail through FB5. Bench use only. Track 0.6 mm with 0.3 mm clearance to everything else (independent review 2026-12-22: it had passed 0.155 mm from eight plug pads under the pin-strip plastic); between its own plug pad and the two beside it 0.26 mm since the rings were widened (2026-12-28; that pad has its own 0.25 mm rule) | owner 2026-12-21 |

Per wire (J8). With this board fitted the GIME is out of its socket and the FPGA drives none of these pins:
| J8 signal | Joined to on the Athena (its PCB netlist, traced 2026-12-21) | Current |
|---|---|---|
| R, G, B, CVIDEO | R via R40 (1 k) and so on to the video circuits; CVIDEO also R68 (10 ohm) and TP6; GIME outputs, undriven with the GIME out | probe current only |
| RAMD0-7 | the RAM data bus: e.g. RAMD0 to IC12 (74LS244) pin 3 and IC13 (74LS374) pin 2 | probe current only |
| /RAS, /CAS, /WE0, /WE1 | the DRAM strobes; the carrier's pull-ups hold them high through CN4-CN6. /RAS and /CAS are on the GIME side of R22 (120 ohm) and R23 (82 ohm) | probe current only |
| EXTAL | R63 (150 ohm), the oscillator network | probe current only |
| XTAL | X1 (28.63636 MHz), TC1 (10-50 pF trimmer), R65 (1 M) | probe current only |
| Z8 | CN4 pin 11 (not used by the carrier) | probe current only |
| TEST | R8 (4.7 k) | probe current only |
| +5V | VCC1 (the GIME's supply: also C8, C9, C50, C52, C53, R8, R27, R28, R71), from +5V through FB5 | whatever is connected; unprotected (above) |
| GND (7 pins) | ground fill | - |

Clearances (2026-12-21):
| Item | Value | Status |
|---|---|---|
| Socket rim above the motherboard | Athena 5.77 mm; stock CoCo 3 7.90 mm | measured, owner |
| Socket board underside above the motherboard | Athena about 10.1 mm; stock about 12.1 mm (rim - socket depth + 9.20 mm block) | from measured rim heights and socket depths and the block's model; not measured in place |
| C64 under J8 (Athena) | 5.0 mm tall: about 4 mm below J8's tails, which must be trimmed to 1 mm if a header is fitted (BRINGUP) | measured, owner |
| C64 on the owner's stock CoCo 3: an orange disc, standing | about 9 to 9.5 mm tall, partly under J8: tip it to the left before fitting the debug socket board | height estimated from a photo, 2026-12-23 |
| L1 beside the strip (Athena) | 5.10 mm tall; the strip does not reach it | measured, owner |
| C64 (stock CoCo 3) | 5 mm or more from the socket wall with C64 tipped; the strip reaches 4.6 mm | measured, owner |
| CN2 from the socket's left wall | stock 9.5 mm, Athena about 10 mm; the strip reaches 4.6 mm | measured, owner |
| Memory connector (CN) tops above the motherboard | stock 8.5 mm, Athena about 8.0 mm | measured, owner |
| Shell above the CN tops (stock) | 36 mm or more | measured, owner 2026-12-18 |
| Relay RY1 (stock CoCo 3) | 11 mm tall; the carrier's rear edge overlaps it by 8 mm: front face at y -72.5. On the Tandy board the relay stands about 10 mm further forward than in the Athena files (front face y -82.35 there), which is what the rear edge was drawn to clear; D5 is in its place on the Athena | measured, owner 2026-12-27, printed template 5 |
| C24 near RY1 (stock CoCo 3) | 13 mm tall, leaning; the carrier's rear edge overlaps it by 3 mm: front at y -83 | measured, owner 2026-12-27, printed template 5 |
| Relay RY1 to the carrier's underside, raised 3 mm (stock CoCo 3) | 2.5 to 2.7 mm on printed template 5 with 5.54 mm printed spacers (3.0 calculated); solder tails above it trimmed to 1 mm leave about 1.5 mm | measured, owner 2026-12-27 |
| Carrier raise | **3.5 mm** (owner 2026-12-27, first set to 4 mm; the outline and layout stay as they are): J5-J7 are double-plastic headers, 15 mm overall, A 3, B 6, C 6 mm, so 6 mm from the connector tops to the carrier's underside. Calculated on a stock CoCo 3: underside 14.5 mm above the motherboard, relay gap about 3.0 to 3.2 mm (from the measured 3 mm raise), C24 gap about 1 to 1.5 mm | sizes from the seller's drawing; still to check on the real part |
| Lid closed over printed template 5 with the Tang part, raised 3 mm (stock CoCo 3) | 7 to 8 mm between the lowest rib of the top shell and the top of the HDMI connector; so 6.5 to 7.5 mm at the 3.5 mm raise | measured, owner 2026-12-27 |
| Relay RY1 and C24 (Athena) | relay 16 mm tall, C24 12 mm tall; the carrier's outline clears both. The relay is taller than a raised carrier's underside, so the rear step in the outline must stay | measured, owner 2026-12-27 |
| Pins of J5-J7 over CN4-CN6 (stock CoCo 3) | printed template 5 laid on the connectors: its holes line up with the openings | by eye, owner 2026-12-27; with real pins the next day, below |
| Tang's HDMI end to the back shell (stock CoCo 3) | about 25 mm, over the DIN ports | measured, owner 2026-12-27 |
| DIN ports above the motherboard | stock CoCo 3 18 mm, Athena roughly the same: about 13 to 15 mm (calculated) below the centre of the Tang's HDMI socket at the 3.5 mm raise | measured, owner 2026-12-27 |
| J5-J7 positions tried with real pins | three 12-pin strips (0.65 mm square pins) in CN4, CN5 and CN6 all line up with printed template 5 together, on a stock CoCo 3 and on the Athena | owner 2026-12-28 |
| HDMI plug | the owner will use a 90 degree plug: a straight one may be too tight to the back of the case | owner 2026-12-27; turned sideways, cable to the right seen from the front (the power transformer is close on the left; passing over RF1, about 20 mm tall (owner, 2026-12-28): 11 to 13 mm (calculated) from its top to the centre of the HDMI socket); the Tang's socket lies flat, its wide side up (owner), so the plug: metal end toward you, wide side up, cable to your right (an ordinary cable has too little room to turn down over the DIN ports, or up under the lid) |
| C60 under J8 pin 2 | 5.25 mm tall on both machines (on the stock CoCo 3 it is folded over a little, so it stands lower there): on the Athena about 3.8 mm below J8's tails trimmed to 1 mm and 4.8 mm below the board; about 2 mm more on the stock CoCo 3 | heights measured, owner 2026-12-22; gaps use the 4.28 mm model figure |
| R10 under the front-left corner | 2.75 mm tall: about 7.3 mm below the board on the Athena, 9.4 mm on the stock CoCo 3 | height measured on the Athena, owner 2026-12-22; the stock CoCo 3's is about the same (owner 2026-12-23); gaps use the 4.28 mm model figure |
| Rear-left corner to the flat cables' turn toward the carrier | about 5.9 mm | ASSUMED (21 mm cable width) |

## To confirm
- Original CoCo 3: keyboard rear edge, RF modulator height (owner to measure). Space above the GIME: enough. The shell is 44.5 mm
  or more above the motherboard (CN tops 8.5 + 36, measured there; ASSUMED no lower over the GIME); the plug, board and cable
  connectors reach about 18 mm (rim 7.90 + ledge 1.8 + 2.54 + 1.6 + 3.9).
- Tang supply current in a CoCo, from CN6 pin 11: measure (0.21 A measured on USB with test designs, STATUS A13; up to about 18 mA more from the on-board LEDs on IO15-IO20 when their lines are low).
- /RESET high level in a CoCo: an MC6809E needs 4.0 V; R1 is 100 k and the Z5 trace also reaches four DRAM address
  inputs (IC16-IC19 pin 7), so their leakage drops voltage across R1. Measure.
- Tang socket strips (Mill-Max 310-43-120-41-001000, chosen 2026-12-19): the gap between the header and strip plastics measured when fitted (no effect on the design, see above).
- Plug: electrical contact of the 68 pins in the socket, on the first built board (fit confirmed 2026-12-24). (Tang header positions: measured 2026-12-18, see Confirmed.)
- Flat cables, paper strips on template 5 (stock CoCo 3, owner 2026-12-28): about 65 mm (J3, short) and 110 mm (J4, long), the 4 mm inside the
  connector at each end included; 58 and 108 had been assumed. So J3 76 to 80 mm, J4 120 to 127 mm.
- Future features: an SD card in SPI mode leaves IO80/IO85 (DAT2/DAT1) undriven while the buffer drives /IL1 and /IL2
  (bench test); a Tandy CoCo 3 decodes /CTS and /SCS the same way as the Athena (check the Tandy schematic).
