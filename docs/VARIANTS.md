# The two variants (summary, 2026-12-17)

GIME-TANG is one FPGA design built two ways from the same source. Both run on the same boards (Rev A:
Tang Nano 20K, HDMI only). The owner's plan (2026-12-11) and where each part stands are below; details are in the
documents linked.

| | Basic | Full |
|---|---|---|
| What it is | a drop-in GIME87 with HDMI, 8 MB and turbo | the basic variant plus virtual cartridges |
| Build | `PARAMS="ENABLE_ORCHESTRA90=0 ENABLE_PSG=0 ENABLE_GMC=0 ENABLE_SYM12=0" gowin/build.sh <out>` | `gowin/build.sh <out>` (defaults) |
| Timing sign-off | must pass all three option sets (0 failing paths) for every change | built and reported for every change; must pass all three before anything goes to `main` or is tagged (one exception, 2026-12-23: STATUS) |
| Timing now | passes all three | last built 2026-12-19: passes two of the three, fails place 0 / route 1 by 0.615 ns (STATUS) |

Timing rule and figures: `fpga/README.md`. Requirement 8 (cycle-exact with a GIME87, every addition switched off)
applies to both: `hardware/REQUIREMENTS.md`.

## Basic variant

| Feature | Status | Where |
|---|---|---|
| GIME87 (1987 GIME) behaviour, cycle-exact at 0.89 and 1.79 MHz | done in simulation: frame, sync, HBORD/VBORD, keyboard interrupt, timer and the picture at 60 and 50 Hz match a GIME87 in every test we have. $FF92/$FF93 reads lose an HBORD where a GIME87 does (2026-12-27) | `docs/STATUS.md`, `fpga/test/gtiming/README.md` |
| 8 MB in the FPGA's SDRAM | done in simulation: Disto 2 MB and NoCan3 8 MB banking; memtest passes all 8192K | `fpga/rtl/gime_registers.v` |
| 2.86 MHz turbo | done in simulation, matched to the GIME-Z measurement (every turbo cycle the same length, ROM, PIA and cartridge included) | `fpga/README.md`, coco-workshop/gime-data `gimez/` |
| HDMI picture, 60 and 50 Hz | done in simulation (912 x 526 at 59.69 Hz, 912 x 628 at 50.00 Hz); whether monitors accept it is untested | `docs/STATUS.md` |
| HDMI sound: the CoCo's own 6-bit DAC and single-bit sound, rebuilt from bus writes | done in simulation | `docs/VIRTUAL-CARTS.md` (step 1) |
| GIME-TANG ID and setting register ($FFF0) | done in simulation | `docs/REGISTERS.md` |
| GIME-X enhanced video modes (256-colour first, then possibly DMA and the missing semigraphics modes) | not started; draft specification, main decisions made 2026-12-28 (locked until switched on; 256 colours and the 12-bit palette first) | `docs/ENHANCED-MODES.md` (draft spec) |
| Debugger | not started; not defined yet | |
| Real Multi-Pak and Mini-Mega MPI cartridges work as on a GIME87 | nothing in the design should stop them (the cartridge port is the motherboard's); not tested | |

Not in the basic variant: RGB and composite output (Rev A is HDMI only), analog sound to the CoCo's SND line, and the
virtual cartridges. The CoCo's own analog sound path (motherboard DAC, source switch, audio out) is untouched, so real
cartridge and cassette sound still come out there, as with a GIME87; they do not reach HDMI.

## Full variant

Everything in the basic variant, plus virtual cartridges, each switchable at $FFF0 so a real card at the same
addresses still works (`docs/VIRTUAL-CARTS.md`, `docs/REGISTERS.md`):

| Cartridge | At power-up | Status |
|---|---|---|
| Orchestra-90 ($FF7A-$FF7B, stereo DACs, over HDMI) | on | done in simulation |
| Speech/Sound Cartridge ($FF7D-$FF7E: sound chip, speech chip, text-to-speech; over HDMI) | off | done in simulation |
| Glenside IDE on the Tang's TF card | off | done in simulation; planned for much later, low priority |

The virtual cartridges' sound goes to HDMI only: Rev A has no pin to drive the CoCo's SND line.
The Game Master Cartridge was dropped (owner 2026-12-09).

None of either variant has run on hardware yet; bring-up starts when the Tang Nano 20K arrives (`docs/BRINGUP.md`).
