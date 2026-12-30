# GTIMING: GIME interrupt timing test (requirement 8)

One program for a stock CoCo 3, the Athena and GIME-TANG, and the simulation, so the results compare directly.
Source `gtiming.asm` (lwasm syntax); `python3 build.py <disk name>` assembles every test program with lwasm (lwtools
4.26), makes the disk image with ToolShed's `decb` (2.7.0), and writes `gtiming.hex` etc. (the simulation copies). Both
tools come from the CoCo dev environment (coco-workshop/neo-private `tools/devenv`). Run it with `LOADM"GTIMING":EXEC`; it runs until reset.

Each round, at 0.89 MHz then 1.79 MHz: 64 HBORD, 2 VBORD and 32 timer interrupts (279 ns clock, reload 99) with
logic-analyser markers, then 60 frames counting HBORD and timer (line clock, reload 6) interrupts together.

## On screen
`HB` = HBORD interrupts seen in 60 frames, `TM` = timer interrupts, in hex. Nothing lost: HB = 60 x lines per frame
(262 gives $3D68) and TM = HB / 7 ($08C5), the same every round.

Results (CoCo-compatible mode, 60 frames; HB / TM in hex, same every round):

| Machine | 0.89 MHz | 1.79 MHz | Lines / frame | Timer, reload 6 | Lost |
|---|---|---|---|---|---|
| **Stock CoCo 3, GIME87, HD6309 in 6809 mode** (owner, 2026-12-10, 17 rounds; also with $FFD8 poked before EXEC; Bysontech DAT board, FujiNet cartridge and serial cable attached) | 3DA4 / 08CE | 3DA4 / 08CE | **263** | **7 lines (n+1)** | **none** |
| XRoar (web build, coco3, 2026-12-10, 43 rounds) | 3DA4 / 07B5 | 3DA4 / 07B4 | 263 | 8 lines (n+2) | none |
| GIME-TANG core, simulation (virtual-carts 91a99e6) | 3D68 / 08C5 | 2941 / 05E5 | 262 | 7 lines | a third at 1.79 MHz |
| GIME-TANG core, simulation, $FF92 fix (2026-12-10) | 3D68 / 08C5 | 3D68 / 08C6 | 262 | 7 lines | none |
| GIME-TANG core, simulation, GIME87 frame timing (2026-12-10) | 3DA4 / 08CF | 3DA4 / 08CE | 263 | 7 lines | none |

XRoar's built-in CoCo 3 profiles emulate the 1986 GIME (`vdg-type gime1986`, XRoar source); the row above is that
setting. `-vdg-type gime1987` selects the 1987 GIME (timer n+1, 72-dot /HS); XRoar comparisons from now on use it.

The stock CoCo 3 is the reference (requirement 8). The first build of GTIMING (91a99e6) cleared $FF9D and showed the
wrong memory; use a later build.

## Measured on the stock CoCo 3 (GIME87, HD6309, owner, 2026-12-10)
From the captures in `captures/` (`python3 analyse.py captures/*.sr` reproduces every number):

| | GIME87 | GIME-TANG core (sim, before the 2026-12-10 corrections) |
|---|---|---|
| Line (/HS period) | 63.71 us | |
| /HS low | 5.04 us | to measure |
| Frame (/FS period) | 16 753.3 us = 263 lines | 262 lines |
| /FS low | 254.8 us = 4 lines | to measure |
| HBORD: /IRQ fall before the /HS fall | 11.17 us | 10.68 us |
| VBORD: /IRQ fall before the /FS fall | 1783.6 us (28 lines, 9.6 us after an /HS fall) | 1767.7 us |
| Timer, line clock: tick | on the /HS fall | on /HS |
| Timer, 279 ns clock, reload 99 | 27.94 us = 100 x 279.4 ns (n+1) | same |

The same at 0.89 and 1.79 MHz. Sample step 41.7 ns. A few 0.89 MHz timer intervals of two periods are GTIMING's
marker loop being slower than 27.94 us, not the GIME (the on-screen count shows nothing lost).
The core column is from before the frame-timing corrections of 2026-12-10; since then the core has 263 lines, /HS low
72 dots, /FS low 4 lines and the measured HBORD and VBORD positions, and GTIMING in simulation matches the GIME87 rows
(requirement 8 in `hardware/REQUIREMENTS.md`). The timer, VBORD and 0.89 MHz E phases
were corrected on 2026-12-16 ("0.89 MHz and the other interrupt sources", below).

| Capture | What |
|---|---|
| `gtrig-089mhz.sr`, `gtrig-179mhz.sr` | 100 ms from marker A rising: HBORD, VBORD and 279 ns timer phases, both speeds |
| `count-phase-179mhz-vbord.sr` | 10 ms in the counting phase with a VBORD and /FS edge |
| `count-phase-089mhz.sr`, `count-phase-hs-irq.sr` | 10 ms in the counting phase: HBORD and line-clock timer against /HS |
| `native-modes-a.sr`, `native-modes-b.sr` | 3.5 s at 16 MHz over the native pass: all four $FF99 LPF settings |
| `widths.sr` | 3.5 s at 16 MHz over the width pass: all 8 width settings, then the native pass |

## Native CoCo 3 modes (measured 2026-12-10, stock CoCo 3, GIME87; screen counts over 10 frames and analyser)

| $FF99 LPF | Documented | Frame | VBORD: /IRQ falls before /FS falls | GIME-TANG core (sim, before 2026-12-10 corrections) |
|---|---|---|---|---|
| 00 | 192 lines | 263 lines | 1783.6 us (28 lines), as CoCo-compatible mode | 262 lines |
| 01 | 200 lines | 263 | 1465.1 us (5 lines later) | 262 |
| 10 | reserved ("zero/infinite") | 263: **/HS and /FS keep running** | **none: VBORD never comes** | VBORD every 262 lines |
| 11 | 225 lines | 263 | 764.4 us (16 lines later) | 262 |

HBORD is 11.2 us before the /HS fall in every mode. The visible line count moves VBORD, not the frame.
LPF 10: sync continues and the whole screen becomes border (the monitor went black because GTIMING's border is black;
an earlier note here said vertical sync stops; the analyser shows it does not). Sock Master's GIME reference: set during
the vertical border it gives zero lines (all border), during graphics infinite lines; "mostly useless". No software,
demo or game known to use it (searched 2026-12-10: Sock Master's reference, cococommunity.net, MAME gime.cpp notes).

**Interrupt enable while the source is active (measured 2026-12-10, GTIMING latch test, 32 trials each, 1.79 MHz):**
a source disabled while its event passes never shows in $FF92 (OFF = 0 for HBORD, VBORD, timer). Enabling it
afterwards and reading $FF92 at once: HBORD set in 18 of 32, VBORD 9 of 32, timer 1 of 32 (chance). So the timer is an
event, but HBORD and VBORD act as **levels** ("in the horizontal / vertical border"): enabling one while the level is
active raises the interrupt at once. This also explains the extra /IRQ seen when GTIMING enabled VBORD about 40 lines
after /FS in LPF 192/200/zero but not 225. Our core latched only edges while enabled (0-1 of 32); corrected
2026-12-10 (levels).
**HBORD / VBORD windows (measured 2026-12-10, GTIMING sweep, CoCo-compatible mode, 1.79 MHz):** SYNC on the event,
disable, wait, enable, read $FF92. `H:444400000000000044444444` (24 steps of 5 cycles = 2.8 us, 4 trials each) and
`V:22222220000000000000000000002` (29 steps of 9.1 lines, 2 trials each). Step 17 of H is one line after the sync
point (calibrated on our edge-only core, whose only hit is there). HBORD level: active from HBORD to about 28 us
after it (ends 27-30 us), inactive for the remaining ~35 us = the active picture (512 dots at 14.3 MHz = 35.8 us).
VBORD level: active from VBORD for about 64-73 lines = the 71 non-picture lines of a 263-line frame with 192 lines.
So both are "outside the active picture" levels. Precision: +-1.4 us on the line, +-4.5 lines on the frame. Native
modes not swept yet (expected to follow their visible line counts).

Captures `native-modes-a.sr` / `native-modes-b.sr` (16 MHz, 3.5 s, triggered on marker B with marker A low) hold all
four modes; `analyse.py` splits them by mode.

## GIME-TANG core after the frame-timing corrections (simulation, 2026-12-10)
Every GTIMING row now matches the stock CoCo 3 exactly: 3DA4 / 08CF and 3DA4 / 08CE; native 0A46, 0A46, 0FFF, 0A46;
`H:444400000000000044444444`; `V:22222220000000000000000000002`; latch 00/12, 00/09, 00/01. Boot-simulation monitors:
HBORD 11.17 us before /HS, VBORD 1783.5 us before /FS, frame 16 752 us, timer 27.94 us.

## Video widths and FIRQ (measured 2026-12-10, stock CoCo 3, GIME87)
Width pass (192 lines; analyser, `captures/widths.sr`, five captures alike):

| $FF99 HRES / $FF98 | HBORD before /HS fall | VBORD before /FS fall |
|---|---|---|
| hr0 = 0: 256 or 512 px graphics, 32 or 64 column text | 11.17 us (160 dots) | 1783.6 us |
| hr0 = 1: 320 or 640 px graphics, 40 or 80 column text | 6.70 us (96 dots) | 1783.6 us |

HBORD depends only on hr0 (64 dots later for the 640-dot widths); hr2 and text / graphics change nothing. VBORD is at
the /FS dot in every width. XRoar's 1986 formula (our core's starting point) moved HBORD 66 dots and VBORD by width;
corrected 2026-12-10, simulation now 11.17 / 6.70 / 1783.5 us.

FIRQ (screen row 4, through $FF93): HBORD over 10 frames 0A46 (as IRQ); enable-while-active HB 10 / VB 0C of 20 (IRQ
gave 12 / 09: same behaviour within the spread of 32 random trials). FIRQ behaves as IRQ.

## Raster and horizontal phase: GRASTER, GPHASE, GRASTER2 (measured 2026-12-10, stock CoCo 3, GIME87)
Three more programs on the same disk (`build.py` builds all four), each with its own header:
- `GRASTER`: native 256-pixel 2-colour graphics; every line SYNCs on HBORD, sets palette 0 blue in the border, waits
  t cycles, sets it white. t steps one cycle every 3 lines, so the boundary is a staircase of 8-dot steps.
- `GPHASE`: holds every video mode 4 frames (markers name the mode) so the analyser can measure /HS against E; then
  writes the mode at 16 stepped points in the line; then three modes at 0.89 MHz.
- `GRASTER2`: GRASTER with the top half of the picture in HRES 2 (256 px) and the bottom half in HRES 0 (128 px).

Results (photos through an RGB2HDMI, which re-locks to every /HS; captures `captures/graster-*.sr`,
`gphase-*.sr`, `graster2-*.sr`, five of each alike; `phase.py` measures them):
- GRASTER: clean, equal 8-dot steps, no glitch at the boundary; palette writes 237-694 dots after /HS falls in
  exact 8-dot steps; E falls 5.6 dots after /HS in this mode.
- **/HS, HBORD and the picture move against the CPU clock (E) with the mode; /FS and VBORD do not.** E falls this
  long after /HS (mod one E cycle, the same at 0.89 and 1.79 MHz), and the /HS shift against 128-pixel graphics:

| Mode ($FF98 / $FF99 HRES) | E after /HS | /HS shift | /FS after /HS |
|---|---|---|---|
| graphics HRES 0-1 (16 / 20 bytes a row) | 1.6 dots | 0 | 133 dots |
| graphics HRES 2-3 (32 / 40) | 5.6 | 4 earlier | 137 |
| graphics HRES 4-5 (64 / 80) | 7.6 | 6 earlier | 139 |
| graphics HRES 6-7 (128 / 160) | 1.6 | 8 later | 125 |
| text HRES 0-3, attributes or not; CoCo mode with $FF99 HRES 000-011 (BASIC: 000) | 5.6 | 4 earlier | 137 |
| text HRES 4-7; CoCo mode with $FF99 HRES 100-111 (measured 2026-12-13, GCOCO) | 7.6 | 6 earlier | 139 |

- The shift depends only on the mode: 80 mode writes at stepped points in the line all gave the same phase.
- A mode change makes one line longer or shorter by the difference (908, 910, 916, 926 dots, ...).
- HBORD stays 160 dots before /HS in both halves of GRASTER2; on the switch line the rest of the picture is drawn 4
  dots later (a 4-dot notch past the right edge in the photo); the left edge stays continuous (the RGB2HDMI re-locks).
- Software sees it: in GRASTER2's HRES 0 half SYNC wakes, and every palette write after it lands, one CPU cycle later
  than in the HRES 2 half (first write 9.7 vs 5.6 dots after /HS).
- VBORD falls 2 dots before the /FS dot, 28 lines earlier (192 lines).

## GIME-TANG core after the horizontal-phase change (simulation, 2026-12-11)
`gime_native_video.v`: a frame dot fixed to E for /FS and VBORD, and a horizontal dot (/HS, HBORD, picture capture)
shifted per mode by the table above. Simulation: E after /HS 1.5 / 5.5 / 7.5 / 1.5 dots for graphics HRES 0-1 / 2-3 /
4-5 / 6-7 at 1.79 MHz (5.0 at 0.89 MHz in BASIC's mode, measured 5.6); mode-change lines 916, 908, 910, 926 dots as
measured; GRASTER2 first writes 5 / 9 dots after /HS and white writes from 237 / 241 dots in the two halves (measured
5.6 / 9.7 and 237.4 / 241.7); `H:` and `V:` sweep rows and the FIRQ row (0A46, 10 / 0C) still equal to the GIME87; latch ON counts 11 / 08 / 01
(GIME87 12 / 09 / 01: random-position trials, within their spread). BASIC boots; HBORD 159.9 dots before /HS, VBORD
25 537.8 dots before /FS (measured 25 537.8-25 538.3). Mid-line palette writes: see below.

## GIME-TANG core: mid-line palette and border on HDMI (simulation, 2026-12-11)
`gime_scanline_buffer.v` renders palette pixels as indices; while the beam draws each picture line the palette and
$FF9A are recorded (state at the HDMI window start, hx 176, or 240 in CoCo mode, plus each change with its dot, the
change taking effect 4 dots after its E fall), and scanout replays them one raster later on both HDMI copies.
`sim/build_pic.sh` frames (`vpic`, BASIC then EXEC&H3000): GRASTER shows the staircase, boundary 2 dots + 8 per step
from the picture edge (GIME87 estimate 1.4, from the photos); GRASTER2 shows both halves, the 128-pixel half's
boundary 4 dots further right (the captured write positions give 4.3). Checked pixel-identical to the previous core: BASIC's start-up screen, semigraphics, PMODE 4
artifacts, 80-column text with attributes, 4-colour 320-pixel and 16-colour 160-pixel graphics (loaded programs,
not typed), and GRASTER at 50 Hz. CoCo mode (VDG CG6) GRASTER: staircase 2 dots + 8 per step from the picture edge,
as native 256-pixel (GRASTER is not run on the GIME87 in CoCo mode; the CoCo-mode horizontal phase is measured by
GCOCO, below).
- 60 Hz only. 50 Hz keeps the previous fill-time palette: its HDMI scanout is one raster behind the beam only from
  2026-12-14 (before, 0 or half a line), and using the replay there is a separate change, not made yet.
- Scroll and mode writes still take effect per line; the outer HDMI borders and composite output stay per line.
- Full GTIMING in simulation after all of this: every row equal to the GIME87 photo (3DA4 / 08CF, 3DA4 / 08CE; FQ
  0A46 10 / 0C; native 0A46 0A46 0FFF 0A46; `H:` and `V:` rows; latch 00/12, 00/09, 00/01). The 11 / 08 latch counts
  reported earlier came from a shortened program that starts the trials at a different point in the frame.

## Photographing the screen

For a reference photo that is clean enough to keep:
- Shoot head-on: phone square to the screen and level with its centre, not from above or to one side.
- Step back and zoom about 2x instead of standing close: it cuts the moire from the monitor's pixel grid.
- Turn the room lights down, so there are no reflections on the screen.
- Fill most of the frame with the screen (picture and border); keep the room out of it.
- One photo per step, with the whole border in view (the border colour names the step); close-ups in addition, not
  instead.

## Logic analyser (8 channels, 24 MHz is enough)
| Ch | Owner's lead | Signal | Pin |
|---|---|---|---|
| GND | black | ground | 6809E pin 1 |
| 0 | yellow | E | 6809E pin 34 |
| 1 | green | Q | 6809E pin 35 |
| 2 | blue | R/W | 6809E pin 32 |
| 3 | red | /IRQ | 6809E pin 3 (not pin 2, /NMI, which stays high) |
| 4 | grey | /HS | PIA0 ($FF00, IC5) CA1, 6821 pin 40 |
| 5 | yellow | /FS | PIA0 ($FF00, IC5) CB1, 6821 pin 18 |
| 6 | green | marker A: high during the HBORD, VBORD and 279 ns timer phases | PIA1 ($FF20, IC4) PA7, 6821 pin 9 |
| 7 | blue | marker B: pulse after each $FF92 read that saw an interrupt | PIA1 ($FF20, IC4) PA6, 6821 pin 8 |

IC4/IC5 as on the 26-3334 board (qbancoffee's coco_motherboards): with the rear jacks away from you, IC4 (PIA1, the
DAC resistors near pins 4-9) is on the left and IC5 (PIA0, wired to the keyboard connector) on the right; pin 1 at
the notch end, towards the joystick and RS-232 jacks. Check the clips first with a short capture while GTIMING runs
(/IRQ falls every line, both markers move; a program sitting on its results screen moves neither). The analyser's header is two rows labelled CH0-CH7 (= sigrok D0-D7) and GND. Ground clip on the board ground.
Capture: `sigrok-cli -d fx2lafw --config samplerate=24m --samples 2400000 --channels D0=E,D1=Q,D2=RW,D3=IRQ,D4=HS,D5=FS,D6=MA,D7=MB --triggers MA=r --wait-trigger -o gtrig.sr`. Trigger on marker A rising; capture at least 40 ms. To measure: /HS fall to /IRQ
fall (HBORD), /FS fall to /IRQ fall (VBORD), /IRQ fall to fall in the timer phase ((99+1) x 279.4 ns = 27.9 us on a
1987 GIME), and E/Q period and duty at each speed.

## Scrolling: GSCR1-GSCR6 (GSCR1-5 generated by `gscroll_gen.py`; results in coco-workshop/gime-data gime87/)
Native 40-column text, screen A at $74000 (letters), screen B at $76000 (digits).
- `GSCR1`: switches the vertical offset ($FF9D/$FF9E) mid-frame, at the 171st HBORD.
- `GSCR2`: writes $FF9F (horizontal offset) at every HBORD.
- `GSCR3`: writes $FF9F mid-line (0 then 4) after a fixed delay.
- `GSCR4`: writes $FF9C (vertical fine scroll) mid-frame.
- `GSCR5`: horizontal virtual screen on ($FF9F=$FC): does the picture wrap within the 256-byte row?
- `GSCR6`: each text row writes $FF9F=4 one CPU cycle (8 dots) later than the row above; the first unshifted row
  marks where the GIME takes $FF9F in a line (GIME87, 2026-12-12: rows 0-11 shifted, so 18 to 10 dots before the
  first picture dot).

## Other modes and 50 Hz: GWIDE (analyser + photo; same clips as GTIMING)
`LOADM"GWIDE":EXEC`, runs in rounds; Reset to leave. Each round at 1.79 MHz, for settings 1-17: marker B pulses N
times (N = setting), then 64 HBORD + 2 VBORD with marker A high, then HBORD counted over 10 frames. After the round
the CoCo text screen shows the counts (P01-P17, hex) for about 10 s at 0.89 MHz.

| N | Setting | GIME-TANG simulation (2026-12-13): HBORD before /HS, VBORD before /FS, count |
|---|---|---|
| 1 | native graphics HRES 000 (reference, measured: 160 dots) | 159 dots, 28 lines, 0A46 |
| 2-5 | native graphics HRES 010, 011, 110, 111 | 159 / 95 / 159 / 95 dots, 28 lines, 0A46 |
| 6-9 | native text HRES 010, 011, 110, 111 | 159 / 95 / 159 / 95 dots, 28 lines, 0A46 |
| 10-12 | CoCo mode, $FF99 HRES 000, 001, 101 | 159 dots, 28 lines, 0A46 |
| 13-16 | native graphics, 50 Hz bit, LPF 0 / 1 / 2 / 3 | 159 dots; 54 / 51 / no VBORD / 38 lines; 0C30 / 0C30 / 0FFF / 0C30 |
| 17 | CoCo mode with the 50 Hz bit | 159 dots, 54 lines, 0C30 |

The table is the simulation before 2026-12-14: 0A46 = 263 lines a frame, 0C30 = 312. Since the 50 Hz change
(2026-12-14) the simulation gives settings 13 and 14 as the GIME87: 0C44 (314 lines), VBORD 52 and 47 lines before /FS
(settings 15-17 not reached in that run; GVPOS covers LPF 3 and CoCo mode at 50 Hz).
`sim/boot_sync.sv` (GTEST=6) prints the same figures and the screen the program writes.

**Measured on the stock CoCo 3 (GIME87), 2026-12-13** (`captures/gwide.sr`, settings 2-17, and a photo of round 18;
`gwide_analyse.py` measures the capture):
- 60 Hz, settings 1-12: HBORD 11.2 us (160 dots) before /HS for hr0 = 0, 6.7 us (96 dots) for hr0 = 1, with the
  middle HRES bit set too (HBORD moves with /HS); **CoCo mode: 160 dots whatever the HRES bits** (hr0 = 1 included).
  /FS after /HS as the phase table above. VBORD 28 lines before /FS. 263 lines. All as the simulation.
- **50 Hz: 314 lines a frame** (0C44 on screen; the simulation gave 312 until the 50 Hz change of 2026-12-14, now 314).
  VBORD before /FS: LPF 0 52 lines, LPF 1 47, LPF 3 36 (simulation then 54 / 51 / 38; now 52 / 47, LPF 3 by GVPOS). LPF 2: no regular VBORD (0FFF; two VBORDs seen at 293.3 and 292.9 lines before
  /FS, off the line grid). The 50 Hz bit works in CoCo mode (setting 17: 314 lines, VBORD 52). Line length, /HS and
  /FS width and HBORD unchanged at 50 Hz.
- **Lost HBORDs:** settings 8 (text HRES 110), 9 (text 111) and 12 (CoCo, HRES 101) counted 0A41 / 0A42 / 0A41: on
  every other frame one HBORD never pulled /IRQ, always the same line, one or two lines after VBORD's. Most likely a
  $FF92 read (the program polls every 8 cycles, in step with the video after each interrupt) landing on the cycle the
  flag is set; confirmed since by GRACE and GRACEB (below). The simulation counts the same three short since 2026-12-27
  (0A42 / 0A42 / 0A41).

## Does a $FF92 read lose an HBORD set on the same cycle? GRACE (photo only)
`LOADM"GRACE":EXEC` (generated by `gracegen.py`). CoCo text mode, 1.79 MHz, HBORD only. Each trial: SYNC on an
HBORD, read $FF92 (clears it), wait D cycles, read $FF92 (READ 1), 40 cycles later read it again (READ 2). 15 trials
for each D = $56..$75 (one CPU cycle apart). Each entry: D, then counts out of 15 (hex): READ 1 saw the HBORD /
only READ 2 saw it / neither (lost). Runs forever; Reset to leave.

GIME87 (stock CoCo 3, photographed 2026-12-13): $56-$64 0F0, $65-$75 F00, nothing lost; GIME-TANG simulation
(`GTEST=7`): the same, switching between the same two cycles. So in CoCo mode HRES 000 a $FF92 read never loses an
HBORD, and our HBORD-to-CPU timing is right to the cycle.

GRACEB (`LOADM"GRACEB":EXEC`, also from `gracegen.py`): the same, measured in CoCo mode with $FF99 = $14 (HRES 101,
GWIDE setting 12). GIME87 (video, 2026-12-13, every round): $56-$63 0F0, **$64 00F (all 15 lost)**, $65-$75 F00.
So a $FF92 read on the cycle HBORD is set clears it unseen; whether a read can land there depends on the mode's dot
phase against the CPU clock (HRES 000: never; HRES 101: at one cycle, every time). This explains GWIDE's lost HBORDs.
Our design (simulation, `GTEST=8`): the same at every step since 2026-12-27, $64 included; it lost none before.

## CoCo-mode phase for all eight HRES values: GCOCO (analyser + photo; same clips as GWIDE)
`LOADM"GCOCO":EXEC`: GWIDE's method in CoCo mode ($FF98 = 0), settings 1-8 = $FF99 HRES 000-111, 1.79 MHz; the
results screen shows HBORDs counted over 10 frames (P01-P08, hex). `gwide_analyse.py` measures the capture
(it also prints each setting's HBORD /IRQ fall against the nearest E fall). GIME87 results (2026-12-13) are in
coco-workshop/gime-data `gime87/README.md` ("CoCo mode, all eight HRES values"): HRES 0xx and 1xx differ by
2 dots in /HS and HBORD phase against E; /FS does not move.

GIME-TANG simulation (`GTEST=9`; `GWPH` = HBORD /IRQ fall in clocks after the CPU E fall, `GWFS` = /FS fall after
/HS fall):

| | HRES 000-011 | HRES 100-111 |
|---|---|---|
| GIME87 (HBORD /IRQ after E fall; /FS after /HS) | +176 ns; 9.54-9.58 us (000 not captured) | +36 ns; 9.67-9.71 us |
| Before 2026-12-13 | 21 clocks (183 ns); 1096 clocks (9.57 us) | the same: CoCo mode ignored $FF99 HRES for the phase |
| Now (fix A) | 21 clocks; 1096 | 5 clocks (44 ns); 1112 clocks (9.71 us) |

Counts: GIME87 0A46 for HRES 0xx, 0A41 / 0A42 / 0A41 / 0A41 for 100-111 (lost HBORDs, see GRACEB); the simulation
counted 0A46 in all eight until the $FF92 read was changed (2026-12-27); now 0A46 for HRES 0xx and 0A41 / 0A42 / 0A41 / 0A42.
The last digit is where the 10 frames start.

## 0.89 MHz and the other interrupt sources: GCOCOS, GWIDES, GRACEX
- `GCOCOS`, `GWIDES` (`slowgen.py`): GCOCO and GWIDE with the rounds at 0.89 MHz. Simulation `GTEST=10` / `11`.
- `GRACEX` (`gracexgen.py`; `gracexgen.py quick` writes the 2-trial copy `gracexs.asm` the simulation loads,
  `GTEST=12`): GRACE's stepped read for FIRQ ($FF93), VBORD and the timer at both speeds, with an analyser calibration
  pass at the start of each round.

GIME87 results (2026-12-13) are in coco-workshop/gime-data `gime87/README.md` (0.89 MHz section, GRACEX, "Where the
read-loss window lies"). Our design against them (simulation, fix A, c2fb5b1): same counts at 0.89 MHz (nothing lost);
our design never loses a flag on a read (the GIME87 does in a ~100 ns window; kept as a deliberate difference, see
hardware/REQUIREMENTS.md); and three sub-cycle phase differences, for a later change: the timer interrupt about
160-200 ns later against E than the GIME87's (its GRACEX switch step one cycle later in 3 of 8 settings), VBORD /IRQ
about 100 ns earlier, and E at 0.89 MHz about 40 ns early against the video. Since 2026-12-16 (timer countdown 20 clocks earlier; VBORD event and level 13 clocks later; 0.89 MHz Q and E one master step later), in simulation, against the E fall: timer /IRQ 340 ns at 1.79 MHz (GIME87 about 352 ns); VBORD /IRQ 227 ns at 1.79 and 0.89 MHz (GIME87 229 / 240 ns); HBORD /IRQ in CoCo HRES 0xx 183 / 742 ns (GIME87 176 / 735 ns). GRACEX VBORD switches at step 07 at both speeds, as the GIME87; the timer at 0D / 0D / 0D / 0E in settings 6-9 (GIME87 0C / 0D / 0D / 0D) and at 12 in setting 4 (GIME87 11), unchanged by the E change. **Since 2026-12-27 all nine settings are as the GIME87's:** switch steps 07 / 07 / 07 / 11 / 12 / 0C / 0D / 0D / 0D, HBORDs lost via $FF93 at steps 03 and 06 only, no VBORD or timer interrupt lost (simulation, 2 trials a step; the GIME87's 15: 1 lost at 03, 7 at 06).

## Keyboard interrupt and timer writes: GKEY, GTIMW
- `GKEY` (`gkeygen.py`; simulation `GTEST=13`, /IL1 held low 300-600 ms): is $FF92 bit 1 (EI1) a latched edge or a
  level? GIME87: latched edge (2026-12-13). Our design: the same (one pass of 0001 as /IL1 falls, then 0000).
- `GTIMW` (`gtimwgen.py`; simulation `GTEST=14`): timer response to $FF94 / $FF95 writes, 16-bit stores and zero.
  GIME87 (2026-12-13) and our design show the same screen: T1 002D 002C, T2 0014, T3 002D, T4 000B 0005,
  T5 00 0004, T6 20 1000.

GIME87 details are in coco-workshop/gime-data `gime87/README.md` ("Keyboard interrupt and timer writes").

- `GLPR` (hand-written `glpr.asm`): $FF98 LPR 111 in native graphics. GIME87 (2026-12-13): row 0 repeats over the whole
  picture. Our design (picture simulation, LPR 111 makes the row address never advance): the same.

## A second GIME87 (2026-12-15)
GTIMING, GRACEB, GVPOS, GCOCO and GRACEX on a second stock CoCo 3 give the same results as the first chip, within the
analyser's 41.7 ns sample step (coco-workshop/gime-data `gime87/README.md`, "A second GIME87"). So the first chip's
figures, including the timer, VBORD and E phases this core still differs from, stand as targets.

## Picture position at 60 and 50 Hz: GVPOS
- `GVPOS` (`gvposgen.py`; simulation `GTEST=15`): after a /FS fall, wakes on each HBORD with SYNC and samples the VBORD
  level ($FF93) at a fixed point in the line, at two points (E, and L 45 CPU cycles later). Counts the first picture
  line (START), the first border line after it (END) and the lines to the next /FS fall (LINES), in native graphics
  LPF 0/1/3 at 60 and 50 Hz and in CoCo mode at 50 Hz. The results screen holds for 900 /FS so an RGB2HDMI can re-lock.
- GIME87 (2026-12-14) against our design (simulation), START E / L, END, LINES:

| Setting | GIME87 | Our design |
|---|---|---|
| 60 Hz LPF 0 / 1 / 3 | 44/43-235, 42/41-240, 27/26-251, 263 | the same |
| 50 Hz LPF 0 | 71/70-262, 314 | the same |
| 50 Hz LPF 1 | 67/66-267, 314 | the same |
| 50 Hz LPF 3 | 54/53-278, 314 | the same |
| 50 Hz CoCo mode | 71/70-262, 314 | the same |

  Both start the picture between the two sample points in the line. Before the 50 Hz change (2026-12-14) our design
  gave a 312-line frame at 50 Hz with the picture 4 lines early (67/66-258, 63/62-261, 50/49-274, CoCo 67/66-258).
  Since then the HDMI 50 Hz frame is 628 lines (2 x 314), not yet tried on a real display. GIME87 details:
  coco-workshop/gime-data `gime87/README.md` ("Picture position between /FS falls").

## Turbo I/O cycles: GZIO (for the GIME-Z; not a GIME87 test)
Counts loop passes over 4 frames, each pass 16 reads of one target (RAM $3800, internal ROM $8000, cartridge $C000,
PIA0 $FF00), at 1.79 MHz and in turbo; hex counts on the 32-column text screen. Equal counts in a column mean that
target's cycles are as long as RAM's. Reads only (nothing at $FF40-$FF5F).
Measured 2026-12-12: GIME87 (stock CoCo 3, no turbo: the $5A write just selects 1.79 MHz) $05EE on every row in both
columns; GIME-Z (Athena) 1.79 MHz $05EE on every row, turbo **$097D on every row** (no target slowed in turbo).
GIME-TANG simulation (`GTEST=5 sh sim/run_boot.sh 900`): before 2026-12-12 (motherboard turbo cycles 64 clocks) turbo
RAM $097D, ROM/cartridge/PIA $0880; now $097D on every row, as the GIME-Z; 1.79 MHz $05EE on every row (as both GIMEs).
Cycles slowed to 0.89 MHz speed would give about $0690 (calculated).

## Undefined mode values: GUNDEF (for docs/ENHANCED-MODES.md, step 1)

What a GIME87 shows for the mode values it leaves undefined and the GIME-X uses: CRES = 11 in $FF99, $FF98 bit 6,
$FF99 bit 7. Native graphics from physical $60000; every 256-byte page of picture memory starts with a 4-byte coloured
mark, the rest black, so the marks' pattern shows the row length and their look the colour depth. A key press moves to
the next step; the border colour names it:

| Step | Border | $FF98 | $FF99 | What it is | Compare with |
|---|---|---|---|---|---|
| 1 | red | $80 | $16 | 16 colours, 80 bytes a row, 192 lines | reference |
| 2 | green | $80 | $17 | CRES = 11 | 1, 3, 4 |
| 3 | blue | $80 | $15 | 4 colours | reference |
| 4 | yellow | $80 | $14 | 2 colours | reference |
| 5 | cyan | $C0 | $16 | step 1 with $FF98 bit 6 | 1 |
| 6 | magenta | $80 | $02 | 16 colours, 16 bytes a row | reference |
| 7 | white | $C0 | $02 | step 6 with $FF98 bit 6 | 6 |
| 8 | orange | $80 | $96 | step 1 with $FF99 bit 7 | 1 |

Checked 2026-12-17 in XRoar 1.13.1 through neo-private's `tools/devenv/xr` (coco3, 1987 GIME, RGB, 512K, real ROMs,
the disk in drive 0 and `LOADM"GUNDEF":EXEC` typed by XRoar): all eight steps show and advance; XRoar draws steps 2, 5
and 8 exactly as step 1 apart from the border (it ignores those values; XRoar is not the reference).

GIME87, measured 2026-12-17 on the stock CoCo 3 (disk gtiming-tests-dev-cb05f40, one photo of the screen per step):

| Step | GIME87 |
|---|---|
| 1, 3, 4, 6 | the reference modes, as expected |
| 2 (CRES = 11) | picture area all black, no marks; border normal. GUNDEF's palette 0 is black, so forced black and palette 0 cannot be told apart here: see GUNDEF2 |
| 5 ($FF98 bit 6) | the same as step 1: bit 6 has no effect |
| 7 ($FF98 bit 6) | the same as step 6: bit 6 has no effect |
| 8 ($FF99 bit 7) | the same as step 1: bit 7 has no effect |

So on a GIME87 $FF98 bit 6 and $FF99 bit 7 change nothing, and CRES = 11 blanks the picture area. The core at cb05f40
differs on steps 2 (it draws CRES = 11 as 16 colours), 5 and 7 (it takes $FF98 bit 6 as a fourth row-width bit).

## CRES = 11 colour: GUNDEF2

Follow-up to GUNDEF step 2: which colour the GIME87 shows for CRES = 11. Same picture memory as GUNDEF, $FF98 $80.

| Step | Border | $FF99 | Palette | Compare with |
|---|---|---|---|---|
| 1 | red | $16 | 0 orange, 1-15 as GUNDEF | reference: orange picture area with the marks |
| 2 | green | $17 | the same | 1 |
| 3 | blue | $17 | 0 black, 1-15 white | 2 |

Step 2 orange: CRES = 11 shows palette 0. Step 2 black and step 3 white: it shows another palette entry. Black in both:
forced black. Checked 2026-12-17 in XRoar through `xr` (as GUNDEF): all three steps show and advance; XRoar draws CRES = 11
as 16 colours (marks on orange in step 2).

GIME87, measured 2026-12-17 on the stock CoCo 3 (disk gtiming-tests-dev-1485046, one photo per step): step 1 orange
with the marks; step 2 orange all over, no marks; step 3 black all over. So CRES = 11 in native graphics shows palette 0
over the whole picture area, whatever the data.

The core now matches: $FF98 bit 6 is ignored and CRES = 11 native graphics shows palette 0 (rtl/coco3.v,
rtl/gime_scanline_buffer.v). Checked 2026-12-17 in the picture simulator (sim/run_pic.sh, program poked to $3000 and
run with EXEC&H3000): GUNDEF steps 1, 2, 3, 4, 6 and 8 pixel-identical to the core before the change; step 5's picture
area identical to step 1's and step 7's to step 6's; GUNDEF2 orange with marks, orange, black, as on the GIME87. Not
covered: what the GIME87 fetches from memory in CRES = 11 (the core fetches as 16 colours), and CRES = 11 in text modes
(unchanged: there bit 0 selects attributes).

## Narrowest graphics rows: GNARROW

Follow-up to GUNDEF step 6 (HRES 000, 16 colours), where a GIME87 drew each one-colour 4-byte mark as 4 short dashes
with gaps and the core drew one solid bar. Lit bytes white, the rest black; $FF98 $83 (8 lines a row, 24 bands).
Bands 0-15: band r has only byte r lit (a staircase); 16: byte 0 = $F0; 17: byte 0 = $0F; 18: every byte lit;
19: bytes lit and black in turn.

| Step | Border | $FF99 | Mode | Row |
|---|---|---|---|---|
| 1 | red | $02 | HRES 000, 16 colours | 16 bytes |
| 2 | green | $01 | HRES 000, 4 colours | 16 bytes |
| 3 | blue | $00 | HRES 000, 2 colours | 16 bytes |
| 4 | yellow | $06 | HRES 001, 16 colours (reference) | 20 bytes |
| 5 | cyan | $0A | HRES 010, 16 colours (reference) | 32 bytes |

Checked 2026-12-17 in XRoar through `xr` (1987 GIME): all five steps show and advance. XRoar's step 1 shows only the
even bytes, each twice as wide, with the odd bytes black (8 staircase steps, band 18 broken into 8 dashes); steps 2-5
show all bytes. The core (picture simulator, dev ffa82c9) shows all 16 bytes in every step, band 18 solid.

GIME87, measured 2026-12-17 on the stock CoCo 3 (disk gtiming-tests-dev-165f3d5, one photo per step):

| Step | GIME87 |
|---|---|
| 1, HRES 000 16 colours | 16 staircase steps, but each byte lit only in the left half of its space, the right half black: the steps do not touch, band 18 is 16 dashes. Band 16 ($F0) lights the first quarter of byte 0's space, band 17 ($0F) the second quarter |
| 2, 3, HRES 000 4 and 2 colours | as expected: 16 steps touching corner to corner, band 18 solid, band 19 even stripes |
| 4, HRES 001 16 colours | 20 bytes shown a row, each in the left half of its space as in step 1, but each row starts 16 bytes after the previous one, not 20. Read from the photo: the lit bytes checked sit where that rule puts them, and bands 4, 8 and 12, which the rule leaves empty, are empty |
| 5, HRES 010 16 colours | as expected |

XRoar matches neither step 1 nor step 4; the core matches steps 2, 3 and 5 only. HRES 001 in 4 and 2 colours and the
widths HRES 011 and 111: GNARROW2.

## Rows of 20, 40 and 160 bytes: GNARROW2

Follow-up to GNARROW: the same picture (staircase with the row stride the mode should have, bands 16-19 as GNARROW)
in the widths that are not powers of two. A staircase of 16 steps touching corner to corner means the row length is
right.

| Step | Border | $FF99 | Mode | Row |
|---|---|---|---|---|
| 1 | red | $05 | HRES 001, 4 colours | 20 bytes |
| 2 | green | $04 | HRES 001, 2 colours | 20 bytes |
| 3 | blue | $0E | HRES 011, 16 colours | 40 bytes |
| 4 | yellow | $0D | HRES 011, 4 colours | 40 bytes |
| 5 | cyan | $0C | HRES 011, 2 colours | 40 bytes |
| 6 | magenta | $1E | HRES 111, 16 colours | 160 bytes |
| 7 | white | $1D | HRES 111, 4 colours | 160 bytes |
| 8 | orange | $1C | HRES 111, 2 colours (1280 dots, beyond the documented 2-colour widths) | 160 bytes |

Checked 2026-12-17 in XRoar through `xr` (1987 GIME): all eight steps show and advance; XRoar draws every step as a
plain staircase.

GIME87, measured 2026-12-17 on the stock CoCo 3 (disk gtiming-tests-dev-165f3d5-gnarrow2-uncommitted, one photo per
step):

| Step | GIME87 |
|---|---|
| 1, 2, HRES 001 4 and 2 colours | the same scattered picture as GNARROW step 4: 20 bytes shown a row, each row starting 16 bytes after the previous one; here each byte fills its whole space |
| 3-7, HRES 011 in 16, 4 and 2 colours, HRES 111 in 16 and 4 colours | as expected: 16 steps touching corner to corner, band 18 solid, band 19 even stripes |
| 8, HRES 111 2 colours | 8 staircase steps (bands 0, 2 ... 14), each about two bytes wide; band 16 ($F0) shows, band 17 ($0F) does not; bands 18 and 19 both solid. As if only the left half of each even byte is shown, spread over two byte spaces (640 dots), and odd bytes not at all: an outside-the-documents mode, read from one photo |

So the 16-bytes-a-row advance belongs to HRES 001 in every colour depth; the half-lit bytes only to 16 colours in
HRES 000 and 001.

Core: graphics HRES 001 now advances 16 bytes a row while showing 20 (rtl/gime_scanline_buffer.v). Checked 2026-12-17
in the picture simulator: GNARROW2 steps 1 and 2 and GNARROW step 4 show the same layout as the GIME87 photos (in
GNARROW step 4 still with whole bytes lit, see below); GNARROW steps 1, 2, 3 and 5 pixel-identical to the core before
the change. The half-lit 16-colour bytes are in the core too (see GNARROW3); not yet: HRES 111 in 2 colours.

## Gap colour in 16-colour HRES 000 and 001: GNARROW3

Follow-up to GNARROW: the dark right half of each byte in 16-colour HRES 000 and 001 could be palette 0 or forced
black, as GNARROW's palette 0 was black. Same picture as GNARROW with palette 0 orange and 1-15 white.

| Step | Border | $FF99 | Mode |
|---|---|---|---|
| 1 | red | $02 | HRES 000, 16 colours |
| 2 | green | $06 | HRES 001, 16 colours |

Orange gaps beside the white bytes: palette 0. Black gaps on the orange picture: forced black. Checked 2026-12-17 in
XRoar through `xr` (1987 GIME): both steps show and advance (XRoar has no gaps of this kind).

GIME87, measured 2026-12-17 on the stock CoCo 3 (disk gtiming-tests-dev-853705a, photos of both steps): the gaps are
orange, so the second half of each byte's space shows palette 0.

Core: in native graphics with 16 colours and HRES 000 or 001, each byte now draws its two pixels followed by two
pixels of palette 0, at the pixel width of HRES 010/011 (rtl/gime_scanline_buffer.v). Checked 2026-12-18 in the
picture simulator: GNARROW steps 1 and 4 and both GNARROW3 steps show the half-lit bytes and orange gaps of the GIME87
photos; GNARROW steps 2, 3 and 5 pixel-identical to the core before the change.

## Palette writes and the screen fetch: GPALGAP

Photos of every step photographed, GPALGAP to GPALGAP7, and the combined results: coco-workshop/gime-data,
[Palette register accesses show on the picture](https://github.com/coco-workshop/gime-data/blob/main/gime87/README.md#palette-register-accesses-show-on-the-picture-measured-2026-12-18).

Does a palette write disturb the picture in the modes that fetch the most screen data? GRASTER (2-colour, 256 pixels)
showed no glitch where its writes landed. GPALGAP fills the picture with colour 1 (white), palette 0 blue, border black,
and on every line writes palette 15 - a colour no pixel uses - with the same value, at a time that grows by one CPU cycle
every 3 lines (GRASTER's delay table, 1.79 MHz). The writes change nothing on screen, so any dot that is not white
(blue: palette 0; black: no colour) is a disturbance, and a staircase of them would show where each write landed.

| Step | Border | $FF99 | Mode |
|---|---|---|---|
| 1 | red | $1E | 16 colours, 320 pixels (160 bytes) |
| 2 | green | $1D | 4 colours, 640 pixels (160 bytes) |
| 3 | blue | $14 | 2 colours, 640 pixels (80 bytes) |
| 4 | yellow | $1A | 16 colours, 256 pixels (128 bytes) |
| 5 | cyan | $08 | 2 colours, 256 pixels (32 bytes), GRASTER's mode |

The delay table is GRASTER's, indexed by HBORDs counted from VBORD: the bottom and top border lines take its first
entries, so the picture starts part-way up the staircase, and the table's restart (t back to 4 after 174 lines)
falls inside the picture, drawing a second staircase lower down. A key press moves to the next step, read in VBORD.
The access is CLR, which on the 6809 reads the register and then writes it.

Checked 2026-12-18 in XRoar through `xr` (1987 GIME): all five steps show and advance, every picture plain white.
The core does not model any disturbance either.

GIME87, measured 2026-12-18 on the stock CoCo 3 (disk gtiming-tests-dev-3f016d7, one photo per step): in all five
steps the white picture carries black marks (not blue: no colour, not palette 0) along two staircases, the second
lower down as the table restart predicts. Each mark is a pair of dots side by side. So a CLR of a palette register
disturbs the picture in every mode tested, including GRASTER's, where a plain STA showed no glitch. Which of CLR's two
accesses does it: GPALGAP2.

## Which palette access disturbs the picture: GPALGAP2

Follow-up to GPALGAP: the same white picture, palette 0 blue, border black; each line SYNCs on HBORD, waits t cycles and
accesses palette 15 ($FFBF) one way only. t = 4 + n/9 cycles for the n-th HBORD after VBORD (280 entries cover the
whole frame), so there is one staircase, each step 9 lines tall.

| Step | Border | $FF99 | Mode | Access |
|---|---|---|---|---|
| 1 | red | $08 | 2 colours, 256 pixels | STA $FFBF (write only, the value already there) |
| 2 | green | $08 | 2 colours, 256 pixels | LDA $FFBF (read only) |
| 3 | blue | $08 | 2 colours, 256 pixels | CLR $FFBF (read, then write) |
| 4 | yellow | $1E | 16 colours, 320 pixels | STA $FFBF |
| 5 | cyan | $1E | 16 colours, 320 pixels | LDA $FFBF |
| 6 | magenta | $1E | 16 colours, 320 pixels | CLR $FFBF |

Checked 2026-12-18 in XRoar through `xr` (1987 GIME): all six steps show and advance, every picture plain white.

GIME87, measured 2026-12-18 on the stock CoCo 3 (disk gtiming-tests-dev-51a3752, one photo per step): every step shows
one staircase of black marks (no colour, not palette 0). STA and LDA leave a single mark per line, CLR a pair side by
side, in both modes. So each read and each write of a palette register disturbs the picture, one mark per access.
Read from the photos, a mark is about 4 pixels wide in both modes (256 pixels across in step 1, 320 in step 4), about
8 dots, which is one CPU cycle at 1.79 MHz; not measured more exactly. GRASTER's photos, where palette 0 itself was
written mid-line with STA, were read as showing no glitch at the blue/white boundary; they have not been re-checked
for a black mark there. The core does not model this yet.

## Where the palette-access mark falls: GPALGAP3

Follow-up to GPALGAP2: GRASTER's picture and timing (256-pixel 2-colour graphics, every pixel palette 0, 1.79 MHz,
GRASTER's delay table), accessing palette 0 itself. Step 1 (red border): palette 0 is set blue in the border and written
white with STA, so the blue/white boundary marks the dot where the write took effect, and a black mark from the write
would show there. Step 2 (green border): palette 0 is set white in the border and read with LDA, so the read's mark
shows on white at the same times. Compare the mark's width and where the read's mark sits against step 1's boundary.

0.89 MHz is left out: this per-line loop needs more than the 57 cycles of a 0.89 MHz line, and the versions tried drifted
across lines in the picture simulator. Whether the mark is fixed in dots or one CPU cycle wide needs another test.

Checked 2026-12-18 in XRoar through `xr` (1987 GIME): both steps show and advance; step 1 shows GRASTER's staircase,
step 2 plain white. In the picture simulator step 1 also shows GRASTER's staircase (the core has no marks yet).

GIME87, measured 2026-12-18 on the stock CoCo 3 (disk gtiming-tests-dev-6512b7e, one photo per step): step 1 shows
GRASTER's clean staircase with no mark at the blue/white boundary; step 2 is plain white, no marks. So accessing palette 0,
the colour every pixel uses, leaves nothing visible, where accessing palette 15 (black) in GPALGAP and GPALGAP2 left black
marks. One explanation fits all three: during the access the picture shows the accessed entry's colour. Not yet
established: GPALGAP4 tests it.

## Is the mark the accessed entry's colour: GPALGAP4

2-colour 256-pixel picture, every pixel colour 1 (white), palette 0 black, 1.79 MHz. Each line sets the accessed entry
in the border, waits t cycles (one step per 9 lines, as GPALGAP2) and accesses it once.

| Step | Border | Access | Entry holds |
|---|---|---|---|
| 1 | blue | read palette 15 ($FFBF) | green |
| 2 | magenta | write palette 15 with green | green |
| 3 | grey | write palette 15 with yellow | red (set each line in the border) |
| 4 | orange | read palette 8 ($FFB8) | cyan |

Look for the colour of the marks: green in steps 1 and 2 and cyan in step 4 would show the accessed entry's colour;
step 3 tells whether a write shows the old value (red), the new one (yellow) or something else.

Checked 2026-12-18 in XRoar through `xr` (1987 GIME): all four steps show and advance, every picture plain white.

GIME87, measured 2026-12-18 on the stock CoCo 3 (disk gtiming-tests-dev-26d551d, one photo per step): step 1 green
marks, step 2 green, step 4 cyan; in step 3 each mark is red on its left part and yellow on its right part. So during
a palette register access the picture shows the accessed entry's colour; during a write it shows the old value first,
then the new one. This explains GPALGAP (palette 15 black: black marks), GPALGAP2 (one mark per access) and GPALGAP3
(palette 0: invisible). Read from the photos only: the mark is about one CPU cycle wide at 1.79 MHz, and in step 3 the
red part is the narrower one. The exact width, where the mark starts against the write's GRASTER boundary, and the
width at 0.89 MHz are not measured.

## Width and position of the palette-access mark: GPALGAP5

Follow-up to GPALGAP4, with a ruler: 256-pixel 2-colour graphics, every byte $AA, so the picture is stripes of palette 1
(white) and palette 0 (black), one stripe pair = 4 dots. A mark paints both kinds of pixel in one colour, so its width
can be counted in stripe pairs.

| Step | Border | Speed | Access |
|---|---|---|---|
| 1 | red | 1.79 MHz | palette 1 set white in the border, then written yellow |
| 2 | blue | 1.79 MHz | palette 15 (green) read |
| 3 | magenta | 0.89 MHz | as step 1 |
| 4 | grey | 0.89 MHz | as step 2 |

In the write steps the stripes are white/black left of the mark and yellow/black right of it, so each mark shows its
start, its old-colour (solid white) and new-colour (solid yellow) parts, and where the write took effect. The 1.79 MHz
steps SYNC on every HBORD with GRASTER's delay table (one cycle = 8 dots every 3 lines). The 0.89 MHz steps SYNC on
VBORD only, then run 252 lines of a loop of exactly 57 cycles (one 0.89 MHz line), the access moving one cycle (16
dots) every 9 lines over 16 positions; a 37-cycle delay after VBORD puts the accesses in the picture.

Checked 2026-12-18 in the picture simulator (the core shows the write's colour change but no marks yet): steps 1 and 3
show staircases with vertical edges within each 3- and 9-line group, so the 0.89 MHz loop holds its position line to
line. In XRoar through `xr` (1987 GIME) all four steps show and advance.

GIME87 results (2026-12-18, original CoCo 3, wide and close-up photos of all four steps; widths measured by a script
from colour runs across each mark, using one staircase step = one CPU cycle as the ruler. Ruler check: steps measured
16.0 dots ±0.3 at 0.89 MHz and 8 dots at 1.79 MHz, from the stripe pitch):

| Step | Measured |
|---|---|
| 2: read, 1.79 MHz | solid green, 6.1-6.6 dots (7 marks) |
| 4: read, 0.89 MHz | solid green, 11-12 dots (8 marks) |
| 3: write, 0.89 MHz | solid white 5.8-6.7 dots (6 marks), then solid yellow; whole mark 12-13 dots (end ±2 dots, it runs into the yellow stripes) |
| 1: write, 1.79 MHz | only the black stripe inside the mark changes, so the mark is seen partly; the black stripes either side stay fully black, which bounds the mark to about 6 dots; white to yellow about 2.4 dots in (±1) |

- Measured: every palette access shows the accessed entry's colour for about three quarters of a CPU cycle (6 of 8
  dots at 1.79 MHz, 12 of 16 at 0.89 MHz), for reads and writes alike.
- Measured: a write shows the old colour first, then the new; the change comes about a third of the way into the mark
  at 1.79 MHz (±1 dot) and about halfway at 0.89 MHz. Whether that is the same point in the bus cycle at both speeds
  is not settled by these figures.
- Not measured: where the mark starts relative to the bus cycle. This test gives widths only.
- Test layout, not the GIME: delays of 1 and 16 cycles can't be made on a 6809 (no 1-cycle instruction), so the 0.89
  MHz staircases have a two-cycle jump at each of those gaps; the full-width yellow band in step 1 is where the delay
  table starts over, and the yellow lines at the bottom of step 3 follow the end of the 252-line loop.

## Palette-write position at 0.89 MHz, SYNC on every HBORD: GPALGAP6

GPALGAP5 put the GIME87's 0.89 MHz palette-write colour change about 14 dots before the core's (the change measured
from the picture's left edge: GIME87 about 12.7 dots + 16 per step, simulation 26-28 + 16 per step). That test SYNCs
on VBORD only, so the gap could be the palette write or the wake-up after the VBORD SYNC. GPALGAP6 separates them: the
same ruler at 0.89 MHz, magenta border, but SYNC on every HBORD (as GRASTER at 1.79 MHz, where the core matched the
GIME87 to under a dot). Each line palette 1 is set white in the border, then written yellow after p cycles; p steps
one cycle (16 dots) every 9 lines over p = 0, 2, 3 ... 13 (no 1-cycle delay exists on a 6809: one two-cycle jump).
The last 4 picture lines are all yellow, where the 258-entry line table ends. Generated by a script from GPALGAP5's
set-up code.

Colour change, dots from the picture's left edge (GIME87: original CoCo 3, 2026-12-18, one close-up photo measured by
a script, stripe pitch steady across the picture; simulation: dev a207456, the change falls in a black pixel, so a
2-dot range):

| p | GIME87 | GIME-TANG core (simulation) |
|---|---|---|
| 0 | 94.1 | 102-104 |
| 2 | 126.1 | 134-136 |
| 3 | 141.7 | 150-152 |

- Measured: at 0.89 MHz the GIME87 changes the colour about 9 dots (±2) before the core. The core applies a palette
  write 4 dots after the write cycle's E fall at both speeds, which matched at 1.79 MHz (GRASTER).
- Measured, repeating GPALGAP5: the mark at p = 0 is white from 88 dots, yellow from 94, ending by about 100: about
  12 dots, the old colour for 6.
- Fits both speeds (not yet measured directly): the GIME87 applies a palette write a fixed 11-12 dots after the start
  of the write's bus cycle (1.79 MHz: E fall + 4; 0.89 MHz: E fall - 4 or - 5).
- Not explained yet: the remaining 5 dots or so of GPALGAP5's 14 (its VBORD-SYNC path).

Core change (2026-12-18, `gime_scanline_buffer.v`): at 0.89 MHz a palette write is replayed 8 dots before the dot it
was recorded at instead of 4 after (GIME-TANG CPU at 0.89 MHz only; 1.79 MHz, turbo and $FF9A unchanged). Simulation
after it: GPALGAP6 94 / 126 / 142 dots (GIME87 94.1 / 126.1 / 141.7); GPALGAP5 step 3 now within 13-16 dots + 16 per
step (GIME87 about 12.7), so the VBORD-SYNC path's remaining gap is 3 dots or less. Unchanged, pixel for pixel: BASIC's
start-up screen and GPALGAP5 steps 1, 2 and 4.

## Palette-access mark: border, text and CoCo modes: GPALGAP7

GPALGAP4-6 measured the palette-access mark in 256-pixel graphics inside the picture. GPALGAP7 reads palette 15
(green) once a line at 0.89 MHz in GPALGAP5's 57-cycle loop after a VBORD SYNC, one cycle later every 9 lines; every
other palette entry is black (even) or white (odd), so the only green is the mark. Border blue. Steps: 1 stripes with
the restart's first mark placed wholly in the left border and the next across the picture edge; 2 the same 2 cycles
later; 3 native 32-column text, no attributes; 4 CoCo mode (VDG text, as BASIC). Placement checked in simulation with
a copy that writes a visible palette entry instead of reading palette 15 (dev 1382c01). Generated by a script from
GPALGAP5's set-up code.

GIME87 results (2026-12-18, original CoCo 3, photos measured by a script, one staircase step = 16 dots as the ruler):

| Step | Measured |
|---|---|
| 1, restart at the left edge | the mark due wholly in the border: no green, the border stays blue; the next, due across the edge: green from exactly the picture edge, about 6 dots wide (70 photo pixels against 183-185 per step), in line one cycle before the following full marks; full marks 11.8-12.2 dots |
| 3, 32-column text | marks show, about 11-12 dots |
| 4, CoCo mode | marks show, about 11.4 dots |

- Measured: the mark is drawn only inside the picture: none over the border, and a mark across the picture edge is
  cut at the edge.
- Measured: the mark is the same in native graphics, native text and CoCo (VDG) text: about 3/4 of a CPU cycle.
- Measured, position: the cut mark started 6 dots before the edge, and in simulation that step's palette change point
  (as the core now models it) is at the edge: the mark is centred on the write's change point, 6 dots each side at
  0.89 MHz.
- Step 2 was not photographed at its restart; step 1 showed both cases.

Core change (2026-12-18, `gime_scanline_buffer.v`, `gime_registers.v`, `coco3.v`): the palette-access mark. Every CPU
read or write of $FFB0-$FFBF is recorded with the line replay; the scanout shows that entry on every picture pixel
(never the border) for 12 dots at 0.89 MHz and 6 at 1.79 MHz, centred on the access's change point, the old colour
before it and the new after it on a write. Turbo (2.86 MHz): 4 dots, a choice (no GIME87 equivalent). Not at 50 Hz
(no line replay there). Per-line event table 127 entries (was 63). Simulation (dev 7ba3dae + change), dots from the
picture's left edge: GPALGAP5 0.89 MHz write white 8-14 then yellow to 20 (GIME87 7.1 / 12.7 / about 20), read 8-20
(GIME87 about 10-22); 1.79 MHz marks 6 dots, a write 3 + 3; GPALGAP7 step 1 no mark in the border, the edge-crossing
mark cut to 4 dots (GIME87 about 6); text and CoCo mode 12 dots. All within 1-2 dots of the photos. BASIC's start-up
screen unchanged, pixel for pixel. `sim/pic.sv` checks that the access pulse lines up with each palette change it
records (one expected mismatch at power-on reset, the palette's reset values).

## Correction: where a mid-line write lands (2026-12-25)

The sections above place the core's changes 4 dots after E fall at 1.79 MHz and call that a match with GRASTER. It matched only
within a step: the staircase was one whole CPU cycle, 8 dots, too far right. The photo of GRASTER (CoCo3 System-1, 2026-12-19) has
the last step before the table restarts at 449 dots from the picture's left edge, and no blue at all in the first three lines
after the restart. The gime-die 1987 model gives 450 and none; the core gave 458 and 8 dots. In the chip a register is open
while E is high, so the change comes when E rises: 4 dots before E fall at 1.79 MHz, 8 at 0.89.
The access mark lasts while E or Q is high: a third before the change, two thirds after, not centred on it. The mark cut by the
picture's edge in GPALGAP7 step 1 (about 6 dots measured) is 6 dots in the model and in the core now, 4 before.

## Text blink: GBLINK

What sets the blink rate of text with the blink attribute (bit 7)? `gblink.asm`, 0.89 MHz, 40-column native text: the
top line has the blink attribute; under it software switches line A every timer expiry, B every 2 and C every 4. A key
press moves to the next of five steps.

GIME87 (original CoCo 3, 2026-12-23), switch times read frame by frame from 30 frames/s videos, and our core in
simulation after the change below (picture simulator, times from the core's own clock):

| Step | Timer | One expiry | GIME87: top line changes every | Core, simulation |
|---|---|---|---|---|
| 1 | 4095, line clock | 0.261 s | 0.523 s | every 2 expiries, 0.522 s |
| 2 | 2047, line clock | 0.130 s | 0.261 s | every 2 expiries, 0.261 s |
| 3 | 4095, line clock, timer interrupts off | 0.261 s | 0.522 s | every 2 expiries, 0.522 s |
| 4 | 0 (stopped) | - | still, lit or dark | still |
| 5 | 4095, 279 ns clock | 1.14 ms | beats with the camera at 9.70 Hz; every 2 expiries predicts 9.72 | every 2 expiries, 2.29 ms |

- Measured: the timer drives the blink, one change every second expiry, with its interrupts on or off.
- Measured: stopping the timer ($FF95 = 0, then $FF94 = 0) counts as one more expiry: this gives the state seen after all
  four recorded stops, two of which cut the lit half short. A non-zero write to $FF94 adds none (four step changes).
- Measured at 1.79 MHz (`POKE &H3008,&HD9` between LOADM and EXEC): the same. 0.522 / 0.260 / 0.520 s in steps 1 to 3,
  still in step 4, 9.70 and 9.72 Hz in step 5. Of four stops, one shows the extra expiry by itself (off at the stop, at least
  44 ms before the next expiry was due) and three agree with it; seven non-zero writes added none. The core at 1.79 MHz
  in simulation (steps 3 to 5): every 2 expiries, still when stopped, one extra at the stop.
- Not measured: a zero write with the timer already stopped (the core adds no expiry), the blink's state after power-on
  (the core starts with the text shown), a second GIME87.

Core change (2026-12-23, `gime_registers.v`, `coco3.v`): the blink was a fixed rate of its own (a divider, 0.29 s each
way); it now comes from the timer as measured. `sim/tb_blink.v` tests the rate, the stop, the extra expiry and
non-zero writes. BASIC's start-up screen unchanged, pixel for pixel.

## Still screens, GIME87 against the core: GPARITY

`gparity.asm`, 0.89 MHz (set by the program): 16 screens, one photo each. A title card with the number shows for about a
second before each; any key moves on. Run on the GIME87 of CoCo3 System-1, 2026-12-25; the core is dev 96ccd81 in simulation.

| Screen | GIME87 | Core |
|---|---|---|
| 1 40-column text, 2 CoCo text | a letter's five dots are dots 1-5 of its eight-dot cell | dots 2-6: one dot too far right |
| 3 the 128 characters | all read from the photo | 105 have the same shape, 23 differ |
| 4-7 underline, 8 / 9 / 10 / 11 lines per row | on line 7 / 8 / 8 / 9 (first line = 0), all eight dots | on the last line, six dots |
| 8 semigraphics | lit quarters palette 0-7, unlit palette 8 | fixed colours on black |
| 9 32-byte rows, start +0 | equal bands | same |
| 10 the same, start +24 | 256 bytes too far once every 8 rows | equal bands |
| 11 SAM V = 6, GM = 6 | 32-byte rows, 1 line | same |
| 12 SAM V = 5, GM = 6 | 16-byte rows, 1 line, 8 dots a byte, neighbouring bits paired into colours | 32-byte rows, 2 lines |
| 13 SAM V = 3, GM = 4 | 16-byte rows, 2 lines, the same pairing | 32-byte rows, 3 lines |
| 14 PMODE 0, 15 PMODE 2 | whole boxes: rows of 2 lines and 1 line | same (corrected 2026-12-24) |
| 16 160-byte rows, 2 colours | bands 1, 2 and 8 show, 3-7 are blank: only bit 7 of every second byte, 8 dots wide | every second bit of every byte |

## Simulation
`GTEST=1 sh sim/run_boot.sh 2400` (from `fpga/`): a loader copies the program to $3000 and runs it, as LOADM/EXEC. GTEST=2 GRASTER, 3 GPHASE, 4 GRASTER2, 5 GZIO.

## Late picture start on a 1987: GLATE
- `GLATE` (`glategen.py`): 320 x 192, 16 colours. In four bands of 16 lines the row width goes to 256 dots and back for 5 CPU cycles, at cycle
  108, 110, 111 and 112 after field sync's wake-up (modulo 114). gime-die reads in the gates of both chips that a line whose usual start
  is missed can start 128 dots later; Luc Dion measured it on a 1986.
- Expected (gime-die's model and our core, the same dot for dot): the first band reaches the left edge, the other three start 128 dots
  further right with border in front. If all bands reach the left edge or stay border, a 1987 differs from its model.
- **Measured on CoCo3 System-1 (GIME87), 2026-12-27: as expected.** The first band (cycle 108) reaches the left edge; the other three (110, 111, 112)
  start 128 dots further right with border in front. Compared by eye with our core's picture. The late start stays in the core.

## What the registers read as: GREADS
- `GREADS` reads $FF80-$FFBF twice: `LDA >` (the 6809 reads $FFFF, $1B in the ROM, in the cycle before) and `LDB ,X` (it reads the next opcode, $E7).
- **Measured on CoCo3 System-1 (GIME87, 63C09E in 6809 mode, Boomerang board), 2026-12-27, from a photo; 16 addresses a row:**
```
LDA >   $FF80  1B x 16
        $FF90  1B 1B 00 00 1B x 12
        $FFA0  38 39 3A 3B 3C 3D 3E 3F 38 30 31 32 33 3D 35 3F
        $FFB0  12 24 0B 07 3F 1F 09 26 00 12 00 3F 00 12 00 26
LDB ,X  $FF80  E7 x 16
        $FF90  E7 E7 C0 C0 E7 x 12
        $FFA0  F8 F9 FA FB FC FD FE FF F8 F0 F1 F2 F3 FD F5 FF
        $FFB0  D2 E4 CB C7 FF DF C9 E6 C0 D2 C0 FF C0 D2 C0 E6
$FF98 as BASIC's PEEK reads it (next opcode $7E): 7E
```
- So: an address without a readable register gives the byte of the cycle before, and $FF92, $FF93, $FFA0-$FFAF and $FFB0-$FFBF give their six bits with bits
  7-6 of that byte. All 128 values are those XRoar 1.13.1 gives. The test cannot tell whether the chip drives $FF80-$FF8F or the bus just holds the byte.

## Writes to $FFE0: ffe0test.bas
Do writes to $FFE0 reach the RAM under the ROM? BASIC (all-RAM mode), type it in or copy it to a disk with `decb copy -0 -b -t`. It shows the RAM under $FFE0 at $5FE0 through the MMU
(block $3F), writes 51 there, then 85 and 170 to $FFE0, and reads both places.

| Machine | $FFE0 reads | The RAM holds | So |
|---|---|---|---|
| CoCo3 System-1, GIME87, 2026-12-29 | 0, 0 | 51, 51 | ROM; writes do not reach the RAM |
| XRoar 1.13.1 | 0, 0 | 51, 51 | the same |
