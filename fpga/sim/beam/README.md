# Tests of the beam-synchronous picture path (run on the bare Tang with test T5, not in a CoCo)

`rtl/gime_beam_video.v` against the 1987 model of Stephen Dennis's [gime-die](https://github.com/brazilofmux/gime-die) (MIT), dot for
dot, on the module's own output and on HDMI, and against measurements on real GIME87s: our own (`test/gtiming`) and Luc Dion's
[gime-measurements](https://github.com/Frozenbeefpie/gime-measurements) (CC BY 4.0). Nothing of gime-die is copied here: `build.py`
reads a clone and makes its changes in a scratch folder. What it needs is at the top of the file.

- `python3 build.py` builds both sides.
- `python3 stills.py modes`, `old`, `random 80`: still screens. `stress`: memory reads that arrive late, at three CPU speeds.
- `python3 enhanced.py`: the enhanced modes (`docs/ENHANCED-MODES.md`) on HDMI, against our own specification; no chip to compare with.
- `python3 wide_rows.py`: how many bytes a line the picture could read beside the CPU, for rows of 256 to 640 bytes (`docs/ENHANCED-MODES.md`).
- `python3 wide_split.py`: scroll, start address and mode changed partway down a picture with 320-byte rows.
- `python3 regs.py`: timer, interrupts, border levels and reads of empty registers, every value the CPU reads against the die's. `(*)` marks a flag that ours
  returns one read later (hardware/REQUIREMENTS.md, 8: set in the last 70 ns of a read).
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
| Row width changed for a few cycles at stepped places, 18 screens; borders held open; late starts (counts 51, 59) | no dot different but the far left of lines whose border is open: up to 12 dots of refresh addresses, junk on the chip too |
| HDMI, 60 and 50 Hz: the 720 dots of every line, border included, both copies | as the die model in all the tests above, but for that junk |
| PMODE 4 artifact colours, 6 screens, both colour sets | as the core on `dev`, no dot different |
| `artifacts.py`: PMODE 4 with every byte, both colour sets, `ARTIFACT_MODE` 0-2, $FF98 bits 5 and 4 | every dot as worked out from the bytes in memory; seven other modes unchanged by the two bits; changed within a line, they count from the next burst |
| `scanlines.py`: 15 screens with every second HDMI row 25, 50 and 75 % darker, border included | every dot right; screens of 450 and 480 lines unchanged |
| Late memory reads, 0.89 and 1.79 MHz, 160-byte rows | none, also with a program that writes to RAM all the time |
| Late memory reads, turbo, with both programs | none (from 2026-12-26: video reads in the CPU's write cycles) |
| Turbo RAM check (`programs.py turbo`): bursts written and read back under a 160-byte picture | 582 blocks, no byte wrong; 1.5 million turbo RAM cycles, all 40 clocks |

## Size and timing (Gowin 1.9.11.03, `gowin/build.sh`; the old renderer: `OLD_RENDERER=1`, 2026-12-26)
| | Base, old renderer | Base, this | Full, this |
|---|---|---|---|
| Logic | 6529 (31%) | 3652 (18%) | 9767 (48%) |
| Registers | 4388 (28%) | 2238 (15%) | 4293 (27%) |
| Memory blocks | 22 of 46 | 4 | 11 |
| Failing paths, place/route 2/1, 2/2, 0/1 | 0, 0, 0 | 0, 0, 0 | 7, 70, 40 (nearly all in the speech cartridge) |
| Least margin | 0.415 ns | 0.725 ns | -0.257 ns |

The letter shapes were checked in the netlist.

- r27 sets $FF9C so that the "lower half" latch of the semigraphics is neither set nor cleared: it shows what the screen before left.
- Until 2026-12-26 a screen change made in turbo could be lost: leaving turbo gave the CPU a wrong byte in about one switch of ten
  (`sim/tb_turbo_exit.v`; the core on `dev` had it too).
- gime-die's own SYNC correction (from e186d36) replaces ours. `build.py` changes one thing in its copy of the chip: which way a race falls
  when `$FF94` is written while /HS is low, as measured on a real 1987 (gime-measurements, M5 V0.6).
- The module takes memory about half a microsecond later than the chip, so a byte written just before it is shown can appear one frame
  early. Not measured, not tested.
