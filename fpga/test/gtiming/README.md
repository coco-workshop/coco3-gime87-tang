# GTIMING: GIME interrupt timing test (requirement 8)

One program for a stock CoCo 3, the Athena and GIME-TANG, and the simulation, so the results compare directly.
Source `gtiming.asm` (lwasm syntax); `python3 build.py <disk name>` builds `GTIMING.BIN`, the disk image and
`gtiming.hex` (the simulation copy). Run it with `LOADM"GTIMING":EXEC`; it runs until reset.

Each round, at 0.89 MHz then 1.79 MHz: 64 HBORD, 2 VBORD and 32 timer interrupts (279 ns clock, reload 99) with
logic-analyser markers, then 60 frames counting HBORD and timer (line clock, reload 6) interrupts together.

## On screen
`HB` = HBORD interrupts seen in 60 frames, `TM` = timer interrupts, in hex. Nothing lost: HB = 60 x lines per frame
(262 gives $3D68) and TM = HB / 7 ($08C5), the same every round.

Simulation, GIME-TANG core at virtual-carts bd65f6a (2026-12-10): 0.89 MHz HB=3D68 TM=08C5; 1.79 MHz HB=2941
TM=05E5 (a third lost: the $FF92 read race, hardware/REQUIREMENTS.md).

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
