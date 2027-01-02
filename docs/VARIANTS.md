# The two variants (summary, 2026-12-29)

GIME-TANG is one FPGA design built two ways from the same source. Both run on the same boards (Rev A:
Tang Nano 20K, HDMI only). The owner's plan (2026-12-11) and where each part stands are below; details are in the
documents linked.

| | Basic | Full |
|---|---|---|
| What it is | a drop-in GIME87 with HDMI, 8 MB and turbo | the basic variant plus virtual sound cartridges |
| Build | `PARAMS="ENABLE_ORCHESTRA90=0 ENABLE_PSG=0 ENABLE_GMC=0 ENABLE_SYM12=0 ENABLE_SAMPLES=0" gowin/build.sh <out>` | `gowin/build.sh <out>` (defaults) |
| Timing sign-off | must pass all three option sets (0 failing paths) for every change | built and reported for every change; must pass all three before anything goes to `main` or is tagged (one exception, 2026-12-23: STATUS) |
| Timing now (2027-01-01) | passes all three; best file 1.148 ns; 27 % of the logic | passes all three; best file 1.370 ns; 40 % of the logic |

Timing rule and figures: `fpga/README.md`. Requirement 8 (cycle-exact with a GIME87, every addition switched off)
applies to both: `hardware/REQUIREMENTS.md`.

## Basic variant

| Feature | Status | Where |
|---|---|---|
| GIME87 (1987 GIME) behaviour, cycle-exact at 0.89 and 1.79 MHz | done in simulation: frame, sync, HBORD/VBORD, keyboard interrupt, timer and the picture at 60 and 50 Hz match a GIME87 in every test we have. $FF92/$FF93 reads lose an HBORD where a GIME87 does (2026-12-27) | `docs/STATUS.md`, `fpga/test/gtiming/README.md` |
| 8 MB in the FPGA's SDRAM | done in simulation: Disto 2 MB and NoCan3 8 MB banking; memtest passes all 8192K. The SDRAM itself is good on three bare Tangs (T2) | `fpga/rtl/gime_registers.v` |
| 2.86 MHz turbo | done in simulation, matched to the GIME-Z measurement (every turbo cycle the same length, ROM, PIA and cartridge included); runs on a bare Tang with the built-in 6809 | `fpga/README.md`, coco-workshop/gime-data `gimez/` |
| HDMI picture, 60 and 50 Hz | done (912 x 526 at 59.69 Hz, 912 x 628 at 50.00 Hz); steady from a bare Tang at 720 x 480, 60 Hz, on one monitor | `docs/STATUS.md` |
| HDMI sound: the CoCo's own 6-bit DAC and single-bit sound, rebuilt from bus writes | done in simulation; the DAC heard on a bare Tang | `docs/VIRTUAL-CARTS.md` (step 1) |
| GIME-TANG's own registers: virtual devices ($FF89), key, ID and control ($FF8A) | done in simulation; switches the parts on a bare Tang | `docs/REGISTERS.md` |
| GIME-X enhanced video modes (256-colour first, then possibly DMA and the missing semigraphics modes) | first part done as a prototype: 256 colours, 12-bit palette, locked until switched on ($FF8A bit 0); right on a bare Tang, not run in a CoCo | `docs/ENHANCED-MODES.md` (draft spec) |
| Debugger | not started; not defined yet | |
| Real Multi-Pak and Mini-Mega MPI cartridges work as on a GIME87 | nothing in the design should stop them (the cartridge port is the motherboard's); not tested | |

Not in the basic variant: RGB and composite output (Rev A is HDMI only), analog sound to the CoCo's SND line, and the
virtual cartridges. The CoCo's own analog sound path (motherboard DAC, source switch, audio out) is untouched, so real
cartridge and cassette sound still come out there, as with a GIME87; they do not reach HDMI.

## Full variant

Everything in the basic variant, plus virtual sound cartridges, each switched at $FF89 so a real card at the same
addresses still works (`docs/VIRTUAL-CARTS.md`, `docs/REGISTERS.md`; from BASIC with `software/carts`):

| Cartridge | At power-up | Status |
|---|---|---|
| Orchestra-90 ($FF7A-$FF7B) | on | done in simulation; heard on a bare Tang (2026-12-28) |
| CoCo PSG ($FF5D-$FF5F), sound only | off | the same |
| Game Master Cartridge ($FF41), sound only | off | the same |
| Symphony 12 ($FF60-$FF67) | off | the same |

The Speech/Sound Cartridge and the Glenside IDE were dropped (owner, 2026-12-28); the code is still in the repository, switched off.
The virtual cartridges' sound goes to HDMI only: Rev A has no pin to drive the CoCo's SND line.
Neither variant has run in a CoCo yet. On a bare Tang Nano 20K the basic one gives a steady picture (`docs/STATUS.md`, A14).
