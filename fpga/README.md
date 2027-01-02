# FPGA core (Rev A, HDMI only)

HDMI carries sound, and the virtual cartridges are built in (see `docs/VIRTUAL-CARTS.md`).

Status 2026-12-15: simulated, and compiled with Gowin EDA (timing sign-off below); **not run in a CoCo, no board built**.
The base variant has been loaded on a bare Tang Nano 20K and gives a steady picture (docs/STATUS.md, A14). Do not plug anything into a CoCo yet.
Derived from CoCoTANG (lfantoniosi, commit 5ae5314), GPL-3.0-or-later since 2026-12-13; this core is GPL-3.0-or-later too (see `LICENSE` here and `../LICENSING.md`).

## Wiring (GIME socket IC6 signals to Tang Nano 20K, all 34 header GPIO)

| IC6 pins | Signal | Tang FPGA pin | Through |
|---|---|---|---|
| 25-28, 43-46 | A0-A7 | mp0-7: 77 27 28 25 26 29 30 31 | 74LVC245, /OE = 17 |
| 47-54 | A8-A15 | same mp0-7 (A8 on mp0) | 74LVC245, /OE = 20 |
| 12-19 | D0-D7 | 48 49 86 79 72 71 42 52 | 74LVC245, /OE = 18, direction = R/W (D6 on 42 since 2026-12-19: 53 is the HDMI DDC clock) |
| 8 / 9 | R/W, /RESET | 56 / 54 | 5 V-tolerant LVC buffer |
| 22 23 24 | /IL0 /IL1 /IL2 | 55 80 85 | 5 V-tolerant LVC buffer |
| 6 / 7 | E, Q | 51 / 76 | 74HCT or AHCT at 5 V |
| 31 30 29 | S0 S1 S2 | 15 41 16 | 74HCT or AHCT at 5 V |
| 56 / 55 | /HSYNC /VSYNC | 73 / 74 | 74HCT or AHCT at 5 V |
| 21 / 20 | /IRQ /FIRQ | 19 / 75 | CD74ACT05 open drain (U7); pin high = line low |
| 9 | /RESET hold | 53 | CD74ACT05 open drain, input pulled UP so it holds until configured; on the HDMI DDC clock pin, still while running |
| - | /RAS /CAS /WE0 /WE1 | none | pulled up to 5 V at CN4-CN6 |
| - | 5 V | 5V | from CN6 pin 11, diode against USB backfeed |
| 32-34, 36-38, 40, 41 | Z0-Z7 | - | carry the slow signals from the socket to CN4 (map in `hardware/alloc.json`) |
| rest | Z8, RAMD0-7, EXTAL, XTAL, TEST, R G B, CVIDEO | none | not connected |

Pull all three /OE lines up to 3.3 V, and pull S0-S2 HIGH at the buffer inputs (code 7 = nothing selected).
Pins 80 and 85 are shared with the TF card slot: do not fit a card with a build that leaves the IDE out, which is
every variant since 2026-12-28 (`ENABLE_IDE=1` still builds it: the card in SPI mode, which leaves pins 80 and 85 alone, to confirm on the bench).

## Clock
FPGA pin 10 takes 28.63636 MHz from the module's MS5351 (25 MHz x (34 + 4/11) / 30 = 315/11 MHz exactly). Console
command, NOT YET TRIED: `pll P0:34,4,11 D0@P0:30,0,1 O0@D0` then `pll_clk -s`. Core x4 = 114.545 MHz; HDMI pixels x1,
two HDMI lines per GIME line: 60 Hz 720x480 in 912x526 (59.69 Hz), 50 Hz 720x576 in 912x628 (50.00 Hz). Every mode:
57 slow E cycles a line; 263 lines a frame (14,991 E cycles), 314 at 50 Hz (17,898), as measured on a GIME87.
The HDMI picture runs one GIME line behind the raster, at 60 and 50 Hz (50 Hz from 2026-12-14).

## Changes from CoCoTANG
- One raster in all modes; the PIA field sync is 18 lines earlier, relative to the picture, in CoCo 3 modes.
- S0-S2 recoded for the CoCo 3's 74LS138; ROM codes on reads only; released to 7 after each cycle.
- BASIC ROM and vectors come from the motherboard; the internal ROM and flash loader are gone.
- 1987 timer (n+1). Frame length, sync, border-interrupt positions and the picture lines at 60 and 50 Hz as measured
  on a GIME87 (`test/gtiming/README.md`, `../hardware/REQUIREMENTS.md` requirement 8).
- /RESET also resets the GIME registers; resets to 0.89 MHz.
- Address read in two banks (CoCoTANG: three, through a 74HC139); R/W has its own pin.
- Read data is held after E falls. Analog video removed. Orchestra-90 and other sound cartridges are built in and
  switchable (`../docs/VIRTUAL-CARTS.md`); speech and IDE are not built since 2026-12-28.

## Assumptions to confirm by measurement
E/Q buffer delay 18 ns; LS138 30 ns; ROM 200 ns access, 50 ns turn-off; cartridge ROM select on reads only;
a real GIME clearing its registers on /RESET.

## Simulate / build
Not in this repo, get separately: [CoCoTANG](https://github.com/lfantoniosi/CoCoTANG/tree/5ae5314) at commit 5ae5314 (files the
core uses unchanged), the cavnex mc6809 core (`mc6809i.v`, with NMILatched, NMISample and NMISample2 initialised to 1), and the
CoCo 3 BASIC ROM (as hex, one byte a line, at `/tmp/coco3.hex`).

- `sim/run_boot.sh 600` boots BASIC in Verilator (set `COCOTANG` to CoCoTANG/fpga/src and `MC6809I` to the CPU core).
- `sim/build_pic.sh` builds the simulator that renders HDMI frames; run it with `sim/run_pic.sh <script>` (finds the font). `sim/tb_boot.sv` is the nanosecond-timing version (Icarus).
- Compile (sign-off): `gowin/build.sh <out dir>` with Gowin EDA 1.9.11.03 for Linux (`GOWIN` = its IDE folder,
  `COCOTANG` = CoCoTANG/fpga). `PARAMS="ENABLE_ORCHESTRA90=0 ENABLE_PSG=0 ENABLE_GMC=0 ENABLE_SYM12=0 ENABLE_SAMPLES=0"` builds the base variant. Timing
  report: `<out>/gime_tang/impl/pnr/gime_tang.tr` (200 paths). Gowin's placement differs run to run by a few percent.
- The open-source flow (`syn.sh`, `pnr.sh`, `gowin_pack`) is no longer used for sign-off: its timing was optimistic.
- Our released bitstreams are built with the free Gowin EDA Education edition, which Gowin allows for education,
  research and other non-commercial use; GIME-TANG is a free, open project. Anyone building bitstreams for
  commercial use needs a licence for the Standard edition from Gowin.
- Some scripts still default to paths from the workspace they were written in; the variables above override them.

Timing sign-off (2026-12-12; revised 2026-12-16): Gowin, 0 failing paths in each of three placement/routing option
sets (place 2 / route 1 = default, place 2 / route 2, place 0 / route 1) for the base variant
(`PARAMS="ENABLE_ORCHESTRA90=0 ENABLE_PSG=0 ENABLE_GMC=0 ENABLE_SYM12=0 ENABLE_SAMPLES=0"`), which must pass for every change. The full variant (default
parameters: Orchestra-90, CoCo PSG, Game Master and Symphony 12) is built in the same three sets for every change and its result reported; it
does not block a change, but nothing goes to `main` or is tagged until it also passes all three (one exception, 2026-12-23: `docs/STATUS.md`). The earlier 5 % margin target is set aside: the
design sits near the 8.73 ns limit almost everywhere, and placement decides which paths end up closest (the same
source has given 115 to 122 MHz across option sets; fixing the closest paths one group at a time only moved the
closest paths elsewhere). Real margin would need a structural change (for example the renderer on a slower clock),
not yet planned.

**Files that go into a CoCo (2026-12-29)** need more: at least 1.0 ns of setup margin for base and 0.75 ns for full, at the real clock. Asking the tool for a
faster clock than we use (`CLK_NS=7.93` instead of 8.730 ns) often makes it leave that; `gowin/margin.py <out dir>` gives the margin at the real clock. Try the
settings and use the best file. Last compile (the new memory controller, 2027-01-01), 0 failing paths in all of them, least margin at the real clock:

| Variant | 2 / 1 | 2 / 2 | 0 / 1 | Best file | Logic | Registers |
|---|---|---|---|---|---|---|
| base | 0.191 ns | 0.129 ns | 0.105 ns | 1.148 ns (`PLACE=2 ROUTE=2 CLK_NS=7.6`) | 27 % | 24 % |
| full (Orchestra-90, CoCo PSG, Game Master, Symphony 12) | 0.203 ns | 0.912 ns | 0.124 ns | 1.370 ns (`PLACE=2 ROUTE=2 CLK_NS=7.6`) | 40 % | 37 % |

`dev` 064ba24 base, the file for the first carrier test: 1.373 ns (`PLACE=2 ROUTE=2 CLK_NS=7.93`, user code 0x00001BA2).

Earlier figures and what was tried for margin: `../docs/STATUS.md`, FPGA timing margin.

Turbo (2.86 MHz, GIME-Z only; reference: coco-workshop/gime-data gimez/): every turbo cycle that reads or writes
FPGA RAM is 40 clocks (10 master clocks, 349 ns), measured in simulation with video running (80 columns, 16 colours,
stack/copy stress). A CPU write waiting at E fall takes the early SDRAM slot; read data is used on the SDRAM's
delivery clock. Motherboard cycles (ROM, PIA, cartridge) are 40 clocks as well: a GIME-Z does not slow them in turbo
(measured 2026-12-12 with test/gtiming GZIO: RAM, ROM, cartridge and PIA loops all ran at one turbo speed).
