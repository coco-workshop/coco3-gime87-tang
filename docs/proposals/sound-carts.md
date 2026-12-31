# GIME-TANG virtual sound carts (proposal)

> **Status:** **Built, 2026-12-28 to 2026-12-30** ([VIRTUAL-CARTS.md](../VIRTUAL-CARTS.md)). Seven sounds right by ear on a bare Tang.
> The text below is from before the work, less a few parts ([why](README.md)); the notes at the end say what has changed. [All proposals](README.md)

2026-12-28.
**State:** the owner has agreed the plan and the six decisions in section 2. Written before any of it was started.
Code references are to [`dev` at 064ba24](https://github.com/coco-workshop/coco3-gime87-tang/commit/064ba24).

Words used for evidence: **simulated** (run here in Icarus on trial code), **read** (from source code, a manual or a schematic), **estimate**, **assumed**,
**not checked**. Nothing here has run on hardware or through Gowin.

## 1. What to build

Four virtual sound carts in the full variant, heard over HDMI, added one at a time:

| Order | Cart | For | Addresses | State |
|---|---|---|---|---|
| 1 | Orchestra-90 | Samples, voices, stereo | $FF7A-$FF7B, write only | In the design, simulated |
| 2 | CoCo PSG, sound only | 3 voices and noise | $FF5D-$FF5F, $FF5F readable | To build |
| 3 | Game Master Cartridge, sound only | Newer games that support it | $FF41, write only | To build |
| 4 | Symphony 12 / Philharmonic 12 | 12 voices, stereo | $FF60-$FF63, plus $FF64-$FF67 reads | To build |

None of the addresses overlap. The virtual Speech/Sound Cartridge (SSC) and Glenside IDE leave the full variant. No board changes.

**Before any cart:** fix the HDMI mixer, which clips badly when the CoCo's DAC is left parked (section 4).

## 2. Decisions (all agreed, owner, 2026-12-28)

| # | Question | Decision |
|---|---|---|
| 1 | Which variant? | The full variant: basic and the four carts. If it passes timing as reliably as basic, the two could become one later |
| 2 | On or off at power-up? | Orchestra-90 on, as now. The other three off |
| 3 | Answer reads of the PSG's $FF5F? | Yes, while it is on. Existing software needs it to find the cart |
| 4 | $FFF0 bits | 4 PSG, 5 Game Master, 6 Symphony 12, 7 Symphony 12 clock (0 fixed, 1 E). Bit 3 is the enhanced modes' lock. Bits 0 (SSC) and 2 (IDE) stay reserved. This fills the register |
| 5 | PSG and Game Master | Sound only: no flash, RAM or joystick ports |
| 6 | Virtual IDE | Dropped. The CoCo SDC and SDC-2 do the job better |

The SSC is left out because of its cost in the FPGA; Orchestra-90 samples can carry voices. Lost with it: speech and effects in period games written for
it. A real one should still work in the slot, but not over HDMI.

**How the SSC and IDE go:** first by changing the full build's defaults to `ENABLE_SSC=0` and `ENABLE_IDE=0`. Removing their code is a later, separate change.
Keep the JT49 files: the PSG uses them.

## 3. Rules that apply

- Requirement 8: with every addition switched off, the core stays cycle-exact with a GIME87. A cart that is off never touches the bus or S0-S2.
- One change per short branch off `dev`, merged after it is verified. The basic variant must pass all three Gowin option sets for every change; the full variant is
  built in the same three and reported.
- If a step does not pass timing after a contained attempt, stop and report. The carts already in still make a working design.
- State what is measured, assumed and untested.

## 4. Step 1: the mixer

### The fault (simulated)
`coco_pia1_dac` gives the 6-bit DAC as full-scale signed PCM (DAC 0 = -32768, 63 = +31744) with no DC removal. If a program leaves sound enabled and the DAC at 0,
the sum sits at the lower limit and the bottom half of everything added is lost.

| PSG, 3 voices at full volume, through today's mixer | Range | Samples at the limit |
|---|---|---|
| CoCo sound off | -18732 to 18760 | 0 of 960 |
| Sound on, DAC resting at mid-scale | -18689 to 18591 | 0 of 960 |
| **Sound on, DAC resting at 0** | **-32768 to -14183** | **476 of 960** |

An Orchestra-90 DAC left at 0 adds -16384 in the same way. A real CoCo's analog sound path is expected to block a steady level (assumed, not measured).

### Proposed change
One new mixer in our own `fpga/rtl/`, replacing the chain of saturating adders. The CoCoTANG modules stay unchanged:

- Feed `coco_orchestra90` with `mono_pcm = 0`. Its left and right outputs are then Orchestra-90 alone, at half gain.
- Remove DC from the CoCo DAC and from each Orchestra-90 side with the filter the SSC already uses: at each 48 kHz tick,
  `err = (x << 8) - acc; acc += err >>> 10; y = err >>> 8`. Its corner is about 7.5 Hz.
- After DC removal a step can reach almost twice the input range for a moment, so carry at least 18 bits and saturate **once**, at the end.
- Update at the 48 kHz tick (`tick48`), which gives thousands of clocks: add the sources one per clock through one adder. This keeps the
  mixer off the critical paths, where today's mixer has been.
- Leave inputs for all four carts, zero when a cart is not built.

**Starting levels (a proposal, to be settled by ear):**

| Source | Steady peak |
|---|---|
| CoCo DAC at 1/2 | 16384 |
| Orchestra-90 at half today's level | 8192 |
| Each chip cart, per side | about 6120 |

DAC, Orchestra-90 and any one chip cart then sum to 30696, inside 32767. More at once can still saturate. **The cost:** the plain CoCo sound over HDMI is 6 dB quieter than now.
The alternative is full-level DAC sound that can clip when mixed. The owner should choose after listening.

### Tests
- `fpga/sim/bfm_orch90.v` checks exact static levels (for example 10240 for DAC 42). **Its expected values change** with the new gains, and a held level now decays
  (time constant about 21 ms), so allow for that or compare against a model of the filter.
- Repeat the table above; the parked-DAC case must show no clipping.
- DAC, both Orchestra-90 channels and a cart at their extremes: saturates, never wraps.
- The joystick case stays silent: DAC writes while sound is disabled.
- `fpga/sim/hdmi/` (packets) must still pass.

This changes the basic variant's sound path too.

## 5. Step 2: the new full build

Change the defaults to SSC off, IDE off, Orchestra-90 on. No new logic. Build the three option sets and record them as the starting point.

**Pins:** without the IDE, a card must not be fitted in the Tang's slot, because IO80 and IO85 are /IL1 and /IL2 (already said in `fpga/README.md` for builds without the IDE).

## 6. Step 3: the CoCo PSG

### Registers
| Address | Real cart (manual) | Virtual cart |
|---|---|---|
| $FF5A, $FF5B | Flash/RAM banks | Ignored |
| $FF5D | Control; bit 0 = sound clock, 0 is 2 MHz, 1 is 1 MHz | Bit 0 only, write only |
| $FF5E | YM2149 register select (low 4 bits) | Same, write only |
| $FF5F | YM2149 data, read and write | Same |

At reset: 2 MHz, register 0, chip cleared. MAME's source looks like 1 MHz at reset; the manual and
[VCC pull request 633](https://github.com/VCCE/VCC/pull/633), which its author checked against a real cart, both say 2 MHz.

A program can set a register with one instruction: number in A, value in B, `STD $FF5E`.

### Why reads are needed (read)
The Sierra games' driver ([nitros9-games pull request 6](https://github.com/nitros9project/nitros9-games/pull/6), `sierra-ssc/objs/sierra.asm`, `DetectPSG`)
writes 15 to register 8, 0 to register 9, selects register 8 and expects to read 15. It does this for each Multi-Pak slot.

### Building it
- **Core:** JT49, already in `sim/files.sh`. Connect `addr` to the selected register, not to a copy taken at the write, so `dout` follows the selection.
- **Clock:** 2 MHz is exactly clk x 11/630 (clk = 114.5454 MHz): add 11 each clock, wrap at 630. For 1 MHz, drive JT49's `sel` low.
- **Writes:** take them at `e_fall` with `!rw_n`, like Orchestra-90. A one-clock write pulse is enough; JT49's register write does not wait for `clk_en`.
- **Reads of $FF5F:** register `rdata` and `oe` once, as `ide_rdata_r` does, then into the `periph_rdata_r` / `periph_oe_r` choice.
- **S0-S2:** $FF5F is in the /SCS range (code 6). While the PSG is on, a read of $FF5F must put out 7. Add a registered low-byte term beside `s_lo_5x` and a
  `psg_s_pad` beside `ide_s_pad`, in the `sam_s` choice. Writes keep code 6, so a real cart in the slot sees them as today.
- **Joystick ports:** tie JT49's port inputs to $FF.
- **Make it a reusable block** (core, clock enable, chip type) with a thin front end. The Symphony 12 uses four.

### Differences from a real YM2149
- JT49's envelope has 32 steps, as a YM2149. An AY has 16: the Symphony 12 needs a chip-type setting. JT49 is used unchanged today, so this means a copy in `fpga/rtl/`.
- JT49 maps volume N to table step 2N, or 2N+1 from N = 8; a YM2149 plays N at step 2N+1. Small level differences at low volumes.
- JT49 returns 0 for unused register bits. VCC's model returns what was written. Which a real YM2149 does was not checked.

### Tests
A `bfm_psg.v` in the style of `bfm_ssc.v`, whole core: every register written and read back; the Sierra detection sequence; pitch at both clocks; 0.89, 1.79 and 2.86 MHz;
`STD` (two writes in consecutive cycles); neighbours $FF5C and $FF60 ignored; S0-S2 on every $FF5x cycle, on and off; no drive on writes or when off; reset.

## 7. Step 4: the Game Master sound chip

An SN76489AN, one write-only address, $FF41. The cart's flash bank register at $FF40 is ignored.

**Why it is back** (dropped 2026-12-09): newer software supports it from disk. The Sierra games (2026-11), Balloon Fighter (2026-10), Christmas Card 2026 and
ugBASIC programs. The Sierra driver assumes a Game Master when it finds no other cart. Games that run from the cart's flash (Fahrfall: Master Edition) will not run.

### Building it
- **Core:** [JT89](https://github.com/jotego/jt89) by Jose Tejada, commit b688c57, GPL-3.0-or-later. New to the design: add it to LICENSING.md. Leave out `jt89_sms.v`; it does not
  compile with the rest.
- **Clock:** 4 MHz, from MAME's source; not checked against a real cart. Exactly clk x 11/315.
- **Writes:** one-clock `wr_n` low pulse, `cs_n` low. No reads, no S0-S2 change, never drives the bus.
- **Silent at reset:** JT89 starts at volume off. MAME starts this chip at full volume and says that needs testing; silent is the safer choice.

### Fix needed in JT89 (simulated)
JT89 copies Sega's version of the chip. The periodic noise repeats every **16** steps; MAME's notes give **15** for the TI part. Music that uses it for bass notes
would be about a semitone flat. The white noise pattern differs too. Use a changed copy of `jt89_noise.v` following MAME's `sn76489a_device`
(17-bit register seeded at bit 16, taps on bits 2 and 3, output bit 0; periodic noise feeds back bit 2).

Also different: a tone period of 0 is 1024 on the TI chip (MAME); JT89 holds the output high for periods 0 to 5.

### Tests
Pitch; all 16 volumes on each channel; latch and data bytes; both noise types at all four rates; $FF40 and $FF42 ignored; on/off; reset silence; never drives the bus.

## 8. Step 5: Symphony 12 / Philharmonic 12

Four AY-3-8912 sound chips behind a 6821 PIA. The [Philharmonic 12](https://github.com/go4retro/Philharmonic12) is a modern remake; software sees the same
cart except for the sound clock. Its repo holds the original owner's manual.

### Wiring (read: manual page 27 and the remake's schematic)
| Address | 6821 register |
|---|---|
| $FF60 | Port A data or direction: data to all four chips |
| $FF61 | Control A |
| $FF62 | Port B data or direction: BC1 and BDIR for each chip |
| $FF63 | Control B |

| Chip | BC1, BDIR | Side |
|---|---|---|
| 1 (IC2) | PB0, PB1 | A |
| 2 (IC3) | PB2, PB3 | A |
| 3 (IC4) | PB4, PB5 | B |
| 4 (IC5) | PB6, PB7 | B |

BC2 is tied high: BDIR,BC1 = 11 latches the register number, 10 writes, 01 reads, 00 idle. Side A is taken as left from
[pico-coco3 pull request 41](https://github.com/BlairLeduc/pico-coco3/pull/41); the schematics do not label it. CA1, CA2, CB1, CB2 and the interrupts are not connected.

A register write in the remake's own code is six port writes: $C0 to B, number to A, 0 to B, value to A, $80 to B, 0 to B.

### Building it
- **PIA:** data, direction and control registers, with control bit 2 choosing data or direction. Reads must follow a 6821: port A returns its pins (outputs, or the chip being
  read), port B returns its latch for output bits, control bits 6-7 read 0. Cleared by the CoCo's reset.
- **Clock, bit 7 = 0 (default):** fixed 0.895 MHz, exactly clk / 128. Music stays in tune at every CPU speed, as on a Philharmonic 12 with its oscillator selected.
  **Bit 7 = 1:** the CPU's E, as the original: an octave up at 1.79 MHz, higher again in turbo. The two are the same at 0.89 MHz.
- **$FF64-$FF67 read $FF** while the cart is on. Speech Systems' optional piano keyboard lives there; the pull request reports that the Symphony XII program takes other values
  for held keys and plays a chord. A real piano keyboard would need the virtual cart off.
- **S0-S2:** nothing to add. $FF60-$FF7F already put out 7, as for the SSC.
- **Reads** go through the same registered path as the PSG's.
- **AY envelope:** 16 steps (section 6).
- **If too big or slow:** one core shared in time instead of four.

### Tests
The Sierra detection (`DetectSym12`: after set-up, $FF60-$FF63 must read $00 $04 $00 $04); each chip alone, with the other three unchanged; sides; both clocks at three
speeds; register read-back through port A; $FF64-$FF67; on/off; reset.

**CPU cost (estimate):** about 50 cycles a register, against about 14 for the PSG. Rewriting all 12 voices every frame would take about 9 % of the CPU at 1.79 MHz.

## 9. The $FFF0 register

- Today a write keeps only bits 2-0 (`devices<={5'd0,cpu_write_data[2:0]}`). Keep bits 7-4 and 1 as well, and ignore bits for carts that are not built.
- **Watch for a clash:** branch [`enhanced-modes`](https://github.com/coco-workshop/coco3-gime87-tang/tree/enhanced-modes) changes the same register (bit 3, which also clears on the CoCo's reset)
  and `bfm_devsw.v`. Agree which goes in first.
- Raise the version in `DEV_ID` ($A1 to $A2) and update REGISTERS.md. If the enhanced modes also raise it, raise it once per release, not per branch.
- `DEVICES_ON` stays $02.

## 10. Size

| Part | LUTs + adders | Flip-flops | Share of logic |
|---|---|---|---|
| Orchestra-90 | 177 | 16 | 1 % |
| CoCo PSG (write side only) | 425 | 312 | 2 % |
| Game Master, with its front end | 429 | 219 | 2 % |
| Symphony 12, with PIA and reads | 1,957 | 1,281 | 9 % |
| **All four** | **about 3,000** | **about 1,830** | **14 %** |
| Basic variant today (Gowin) | 3,505 | | 17 % |
| **Basic and all four** | **about 6,500** | | **31 %** |
| Full variant today (Gowin) | 9,620 | | 46 % |

The cart rows are Yosys counts of the trial code; Gowin will differ, so the totals are estimates. PSG reads, the new mixer and the noise fix are not included. No block RAM was used.

**Timing is the open risk.** Today's basic variant has a least margin of 0.120 ns and the full 0.020 ns (2026-12-27). These carts are simple and slow, and removing the SSC and IDE removes
known critical paths, so it should improve, but only Gowin can show it.

Sign-off builds, with `GOWIN` and `COCOTANG` set:

```
PLACE=2 ROUTE=1 fpga/gowin/build.sh <out1>
PLACE=2 ROUTE=2 fpga/gowin/build.sh <out2>
PLACE=0 ROUTE=1 fpga/gowin/build.sh <out3>
```

Basic variant: the same, with `PARAMS` setting every `ENABLE_` cart parameter to 0.

## 11. What the trial code showed (simulated)

| Check | Result |
|---|---|
| PSG pitch at 2 and 1 MHz, 11 periods | Exact to the FPGA clock |
| PSG register writes 40 clocks apart (turbo rate) | Taken |
| PSG detection sequence, on the JT49 core alone | Reads 15, as wanted |
| Game Master pitch at 4 MHz, 11 periods | Exact |
| Game Master periodic noise | 16 steps, wrong (section 7) |
| Symphony 12 detection sequence | Reads 00 04 00 04, as wanted |
| Symphony 12, four chips given different pitches | Each kept its own |
| Symphony 12 pitch, fixed clock, 10 periods | Exact |
| $FF64-$FF67 | $FF |

**Not checked:** Gowin; the whole core with any of these; S0-S2 and bus timing; how anything sounds; stereo sides; envelopes and white noise; real software; hardware.

## 12. Files to change

| File | Change |
|---|---|
| `fpga/rtl/gime_tang_top.v` | Parameters `ENABLE_PSG`, `ENABLE_GMC`, `ENABLE_SYM12`; $FFF0; S0-S2; read path; mixer |
| New in `fpga/rtl/` | Mixer; PSG block and front end; Game Master front end and changed noise; PIA and Symphony 12; JT49 copy with the envelope setting |
| `fpga/sim/files.sh` | New files and JT89 (a third source tree: decide between a copy in the repo and a separate download) |
| `fpga/sim/` | `bfm_psg.v`, `bfm_gmc.v`, `bfm_sym12.v`; changes to `bfm_orch90.v`, `bfm_devsw.v` |
| Docs | VIRTUAL-CARTS.md, VARIANTS.md, REGISTERS.md, STATUS.md, `fpga/README.md`, `hardware/REQUIREMENTS.md` (Future features), LICENSING.md, CHANGELOG.md |

## 13. Test software

| Program | Carts | Note |
|---|---|---|
| Our own test disk (to write) | All | Each cart in turn, then music with Orchestra-90 samples on top |
| Sierra games, sound cart versions | PSG, Symphony 12, Game Master | Detects in the order SSC, PSG, Symphony 12, then assumes Game Master |
| Christmas Card 2026 (Luc Dion) | PSG, Game Master, Orchestra-90 | Disk |
| Balloon Fighter (Camco) | Game Master, Orchestra-90 | Disk |
| CoCo-FM All Bach Radio 2.0 | PSG, Game Master, Symphony 12 | Its author says it is untested on real sound hardware |

The three published disk programs are in the [Color Computer Archive](https://colorcomputerarchive.com/).

## 14. Open questions

1. Mixer levels: quieter CoCo sound with headroom, or today's level with clipping when mixed? (owner, by ear)
2. Game Master clock: 4 MHz on a real cart?
3. Which clock does current Symphony 12 software expect on a CoCo 3 in fast mode?
4. Does a real YM2149 return unused register bits as written?
5. JT89: copy into the repo or download separately?

## 15. Sources

- [CoCo PSG user's manual](https://thezippsterzone.com/wp-content/uploads/2018/05/coco-psg-users-manual.pdf); [VCC pull request 633](https://github.com/VCCE/VCC/pull/633)
- [Philharmonic 12](https://github.com/go4retro/Philharmonic12): schematic, `src/psg_ay8910.asm`, and the Symphony 12 owner's manual in `ref/`
- [pico-coco3 pull request 41](https://github.com/BlairLeduc/pico-coco3/pull/41) (Symphony 12) and [42](https://github.com/BlairLeduc/pico-coco3/pull/42) (Game Master)
- [nitros9-games pull request 6](https://github.com/nitros9project/nitros9-games/pull/6): detection code
- MAME: [coco_gmc.cpp](https://github.com/mamedev/mame/blob/master/src/devices/bus/coco/coco_gmc.cpp), [coco_psg.cpp](https://github.com/mamedev/mame/blob/master/src/devices/bus/coco/coco_psg.cpp),
  [sn76496.cpp](https://github.com/mamedev/mame/blob/master/src/devices/sound/sn76496.cpp)
- [CoCoTANG](https://github.com/lfantoniosi/CoCoTANG): JT49, DAC, Orchestra-90 and mixer modules. The audio files at 2b01dce are the same as at the pinned 5ae5314

## Notes from the review (2026-12-31)

- The register is not $FFF0 any more: $FF89 for the cards, $FF8A for the control bits ([REGISTERS.md](../REGISTERS.md)). The bit numbers in section 2 are out of date.
- What was built, its levels and its sources are in VIRTUAL-CARTS.md; where the two differ, that page counts.
