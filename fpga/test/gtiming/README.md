# GTIMING: GIME interrupt timing test (requirement 8)

One program for a stock CoCo 3, the Athena and GIME-TANG, and the simulation, so the results compare directly.
Source `gtiming.asm` (lwasm syntax); `python3 build.py <disk name>` builds `GTIMING.BIN`, the disk image and
`gtiming.hex` (the simulation copy). Run it with `LOADM"GTIMING":EXEC`; it runs until reset.

Each round, at 0.89 MHz then 1.79 MHz: 64 HBORD, 2 VBORD and 32 timer interrupts (279 ns clock, reload 99) with
logic-analyser markers, then 60 frames counting HBORD and timer (line clock, reload 6) interrupts together.

## On screen
`HB` = HBORD interrupts seen in 60 frames, `TM` = timer interrupts, in hex. Nothing lost: HB = 60 x lines per frame
(262 gives $3D68) and TM = HB / 7 ($08C5), the same every round.

Results (CoCo-compatible mode, 60 frames; HB / TM in hex, same every round):

| Machine | 0.89 MHz | 1.79 MHz | Lines / frame | Timer, reload 6 | Lost |
|---|---|---|---|---|---|
| **Stock CoCo 3, GIME87, HD6309 in 6809 mode** (owner, 2026-12-10, 17 rounds; also with $FFD8 poked before EXEC) | 3DA4 / 08CE | 3DA4 / 08CE | **263** | **7 lines (n+1)** | **none** |
| XRoar (web build, coco3, 2026-12-10, 43 rounds) | 3DA4 / 07B5 | 3DA4 / 07B4 | 263 | 8 lines (n+2) | none |
| GIME-TANG core, simulation (virtual-carts 91a99e6) | 3D68 / 08C5 | 2941 / 05E5 | 262 | 7 lines | a third at 1.79 MHz |
| GIME-TANG core, simulation, $FF92 fix (2026-12-10) | 3D68 / 08C5 | 3D68 / 08C6 | 262 | 7 lines | none |

The stock CoCo 3 is the reference (requirement 8). The first build of GTIMING (91a99e6) cleared $FF9D and showed the
wrong memory; use a later build.

## Measured on the stock CoCo 3 (GIME87, HD6309, owner, 2026-12-10)
From the captures in `captures/` (`python3 analyse.py captures/*.sr` reproduces every number):

| | GIME87 | GIME-TANG core (sim, 2026-12-10) |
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

| Capture | What |
|---|---|
| `gtrig-089mhz.sr`, `gtrig-179mhz.sr` | 100 ms from marker A rising: HBORD, VBORD and 279 ns timer phases, both speeds |
| `count-phase-179mhz-vbord.sr` | 10 ms in the counting phase with a VBORD and /FS edge |
| `count-phase-089mhz.sr`, `count-phase-hs-irq.sr` | 10 ms in the counting phase: HBORD and line-clock timer against /HS |

## Native CoCo 3 modes (measured 2026-12-10, stock CoCo 3, GIME87, GTIMING on-screen counts over 10 frames)

| $FF99 LPF | Documented | GIME87 | GIME-TANG core (sim) |
|---|---|---|---|
| 00 | 192 lines | $0A46 = 263 lines per frame | 262 |
| 01 | 200 lines | $0A46 = 263 | 262 |
| 10 | reserved ("zero/infinite") | **no VBORD at all** (counting stopped at $0FFF) | VBORD every 262 lines |
| 11 | 225 lines | $0A46 = 263 | 262 |

The frame is 263 lines in every working mode, CoCo-compatible and native: the visible line count changes the borders,
not the frame. LPF 10: the frame never ends. A video of the screen shows the monitor losing the picture for the whole
LPF 10 pass and re-locking after, so vertical sync very likely stops too (inferred; an analyser capture of /FS in that
mode would confirm). Sock Master's GIME reference: set during the vertical border it gives zero lines (all border),
set during graphics infinite lines; "mostly useless", perhaps a vertical overscan trick with careful timing. No
software, demo or game known to use it (searched 2026-12-10: Sock Master's reference, cococommunity.net, MAME's
gime.cpp timing-test notes).

## Logic analyser (8 channels, 24 MHz is enough)
| Ch | Signal | Pin |
|---|---|---|
| 0 | E | 6809E pin 34 |
| 1 | Q | 6809E pin 35 |
| 2 | R/W | 6809E pin 32 |
| 3 | /IRQ | 6809E pin 3 |
| 4 | /HS | PIA0 ($FF00, IC5) CA1, 6821 pin 40 |
| 5 | /FS | PIA0 ($FF00, IC5) CB1, 6821 pin 18 |
| 6 | marker A: high during the HBORD, VBORD and 279 ns timer phases | PIA1 ($FF20, IC4) PA7, 6821 pin 9 |
| 7 | marker B: pulse after each $FF92 read that saw an interrupt | PIA1 ($FF20, IC4) PA6, 6821 pin 8 |

IC4/IC5 as on the 26-3334 board (qbancoffee's coco_motherboards). The analyser's header is two rows labelled CH0-CH7 (= sigrok D0-D7) and GND. Ground clip on the board ground.
Capture: `sigrok-cli -d fx2lafw --config samplerate=24m --samples 2400000 --channels D0=E,D1=Q,D2=RW,D3=IRQ,D4=HS,D5=FS,D6=MA,D7=MB --triggers MA=r --wait-trigger -o gtrig.sr`. Trigger on marker A rising; capture at least 40 ms. To measure: /HS fall to /IRQ
fall (HBORD), /FS fall to /IRQ fall (VBORD), /IRQ fall to fall in the timer phase ((99+1) x 279.4 ns = 27.9 us on a
1987 GIME), and E/Q period and duty at each speed.

## Simulation
`GTEST=1 sh sim/run_boot.sh 2400` (from `fpga/`): a loader copies the program to $3000 and runs it, as LOADM/EXEC.
