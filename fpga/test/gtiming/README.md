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

## Logic analyser (8 channels, 24 MHz is enough)
| Ch | Signal | Pin |
|---|---|---|
| 0 | E | 6809E pin 34 |
| 1 | Q | 6809E pin 35 |
| 2 | R/W | 6809E pin 32 |
| 3 | /IRQ | 6809E pin 3 |
| 4 | /HS | PIA0 ($FF00) CA1, 6821 pin 40 |
| 5 | /FS | PIA0 ($FF00) CB1, 6821 pin 18 |
| 6 | marker A: high during the HBORD, VBORD and 279 ns timer phases | PIA1 ($FF20) PA7, 6821 pin 9 |
| 7 | marker B: pulse after each $FF92 read that saw an interrupt | PIA1 ($FF20) PA6, 6821 pin 8 |

Ground clip on the board ground. Trigger on marker A rising; capture at least 40 ms. To measure: /HS fall to /IRQ
fall (HBORD), /FS fall to /IRQ fall (VBORD), /IRQ fall to fall in the timer phase ((99+1) x 279.4 ns = 27.9 us on a
1987 GIME), and E/Q period and duty at each speed.

## Simulation
`GTEST=1 sh sim/run_boot.sh 2400` (from `fpga/`): a loader copies the program to $3000 and runs it, as LOADM/EXEC.
