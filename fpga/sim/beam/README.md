# Tests of the beam-synchronous picture path (prototype, not run on hardware)

`rtl/gime_beam_video.v` against the 1987 model of Stephen Dennis's [gime-die](https://github.com/brazilofmux/gime-die) (MIT), dot for
dot, on the module's own output and on HDMI, and against measurements on real GIME87s: our own (`test/gtiming`) and Luc Dion's
[gime-measurements](https://github.com/Frozenbeefpie/gime-measurements) (CC BY 4.0). Nothing of gime-die is copied here: `build.py`
reads a clone and makes its changes in a scratch folder. What it needs is at the top of the file.

- `python3 build.py` builds both sides.
- `python3 stills.py modes`, `old`, `random 80`: still screens. `stress`: memory reads that arrive late, at three CPU speeds.
- `python3 programs.py`: the programs of `test/gtiming`, and generated ones, frame against frame. Only the first step of programs
  that wait for a key. Names or `luc`, `pulses`, `border` run a part.

## Results, 2026-12-25
| Test | Result |
|---|---|
| Still screens: 60 modes, 64 SAM V / GM combinations, 80 random | same picture and border, except one random screen (r27) |
| GRASTER, GRASTER2, GPALGAP, 3, 5, 6, 7, GSCR1-4, GSCR6, GVPOS (50 Hz) | no dot different |
| Height changed within the frame, 8 cases | as Luc Dion measured on a 1987, all 8 |
| Last write taken: $FF9D, $FF9C | 452 and 2961 cycles after the wake-up on field sync, as Luc Dion measured |
| Palette change at 0.89 MHz (GPALGAP6) | 94, 126, 142 dots; photos of CoCo3 System-1: 94.1, 126.1, 141.7 |
| Border colour changed along the line, 3 modes | no dot different |
| Row width changed for 4 cycles at stepped places, 12 screens | 11: no dot different; 128 to 160 bytes late in the line: 72 dots, in lines where the picture runs on into the border |
| HDMI, 60 and 50 Hz: the 720 dots of every line, border included, both copies | as the die model in all the tests above but the 128 to 160 one |
| PMODE 4 artifact colours, 6 screens, both colour sets | as the core on `dev`, no dot different |
| Late memory reads, 0.89 and 1.79 MHz, 160-byte rows | none, also with a program that writes to RAM all the time |
| Late memory reads, turbo | none with a quiet program; many with the writing one: not solved |

## Size and timing (Gowin 1.9.11.03, `BEAM=1 gowin/build.sh`, 2026-12-25)
| | Base, `dev` | Base, this | Full, this |
|---|---|---|---|
| Logic | 6509 (32%) | 3615 (18%) | 9751 (48%) |
| Registers | 4387 (28%) | 2213 (14%) | 4268 (27%) |
| Memory blocks | 22 of 46 | 4 | 11 |
| Failing paths, place/route 2/1, 2/2, 0/1 | 0, 0, 0 | 0, 0, 0 | 0, 0, 16 (3 of them into this module's write queue) |
| Least margin | 0.118 ns | 0.312 ns | -0.460 ns |

The letter shapes were checked in the netlist.

- r27 sets $FF9C so that the "lower half" latch of the semigraphics is neither set nor cleared: it shows what the screen before left.
- Changing the screen while in turbo can leave the screen before (the last two of `stress` with the writing program; the core on
  `dev` has shown it too). The cause is not known.
- The die model's CoCo board has its own 6809, which left SYNC two cycles early; `build.py` corrects its copy.
- The module takes memory about half a microsecond later than the chip, so a byte written just before it is shown can appear one frame
  early. Not measured, not tested.
