# GIME-TANG: full-border video modes (proposal)

> **Status:** **Graphics built, 2026-12-31** ([ENHANCED-MODES.md](../ENHANCED-MODES.md), section 10); all ten test screens are right on a bare Tang. Text in 88 and 44 columns is built and simulated, not run on a Tang.
> The text below is from before the work, less a few parts ([why](README.md)); the notes at the end say what has changed. [All proposals](README.md)

2026-12-31.

**State:** the owner has agreed what is listed under "Decided"; the points under "Decisions wanted" are open. **Nothing is built or simulated.**

Written against `dev` at [0fc2f2d](https://github.com/coco-workshop/coco3-gime87-tang/commit/0fc2f2d0fc09a81dc2d19e527c1fff402cf4cb5f), from reading
[gime_beam_video.v](../../fpga/rtl/gime_beam_video.v),
[gime_beam_output.v](../../fpga/rtl/gime_beam_output.v),
[ENHANCED-MODES.md](../ENHANCED-MODES.md),
[VIDEO-MODES.md](../VIDEO-MODES.md) and gime-die's
[overscan test](https://github.com/brazilofmux/gime-die/tree/HEAD/hwtest/overscan).

## Summary

- **Goal:** pictures that use the border area, 352 or 704 dots wide and 240 lines high (480 with double lines), as simple modes.
- **Phase 1, graphics:** 4, 16 or 256 colours at 352 dots; 2, 4 or 16 at 704.
- **Pending:** 704 dots in 256 colours, waiting for the memory read benchmarks in a separate session.
- **Phase 2, text:** 44 and 88 columns by 30 rows, later 60. It waits because text is read from memory in a different way (see "Phase 2").
- **How:** three row lengths, 88, 176 and 352 bytes, and a 240-line setting, on register codes that do nothing useful today. No new address.
- **Only while enhanced modes are on** ($FF8A bit 0). Otherwise GIME-TANG stays a GIME87.
- **First step suggested:** 352 x 240 in 16 colours.

## The trick on a real GIME87

- **Found by** John Kowalski (Sock Master). **Explained** from the die by Stephen Dennis's gime-die, and confirmed on a real CoCo 3 by Luc Dion.
- The program changes $FF99 from 320 to 256 dots wide and back at one exact place on every line. Neither end-of-picture test then matches, so the picture runs on through both borders.
- **What it costs:** the CPU is tied to every line; each row must be stored 28 bytes further round than the last; about 10 dots at the far left are junk; it does not work on a 1986 GIME.

**This should already work on GIME-TANG.** With borders held open our simulation matches gime-die's 1987 model, apart from the junk dots at the far left. Their OVERSCAN.DSK itself has not been run on ours. It would make a good test once GIME-TANG runs in a CoCo, whatever is decided here.

## Phase 1: graphics modes

| Mode | Colours | Bytes per row | Screen bytes | $FF98 | $FF99 |
|---|---|---|---|---|---|
| **352 x 240** | 16 | 176 | 42,240 | $C0 | $52 |
| 704 x 240 | 4 | 176 | 42,240 | $C0 | $51 |
| 352 x 240 | 4 | 88 | 21,120 | $C0 | $59 |
| 704 x 240 | 2 | 88 | 21,120 | $C0 | $58 |
| 176 x 240 | 256 | 176 | 42,240 | $C0 | $53 |
| 704 x 240 | 16 | 352 | 84,480 | $C0 | $56 |
| 352 x 240 | 256 | 352 | 84,480 | $C0 | $57 |
| 352 x 480 | 16 | 176 | 84,480 | $C0 | $D2 |
| 704 x 480 | 4 | 176 | 84,480 | $C0 | $D1 |

By width and colours, at 240 lines:

| Colours | 352 dots | 704 dots |
|---|---|---|
| 2 | left out | yes |
| 4 | yes | yes |
| 16 | yes | yes |
| 256 | yes | **pending**, needs faster reads |

The 88-byte rows suit programs that want a small, quickly drawn screen.

The two 480-line modes use the existing double-lines bit, $FF99 bit 7. For comparison, 320 x 225 in 16 colours takes 36,000 bytes.

**Why 352 x 240:**
- It is exactly 22 x 15 tiles of 16 x 16, or 44 x 30 of 8 x 8.
- HDMI shows 720 fine dots by 240 lines of the CoCo's picture. 704 leaves 8 fine dots of border on each side.
- Rows start on multiples of 8 bytes, the step of the GIME's screen address. A full 360 dots would need 180 bytes, which is not one.

**Left out:** 352 dots in 2 colours. Its rows of 44 bytes are not a multiple of 8.

### Pending: modes that need 704 bytes a line

| Mode | Colours | Bytes per row | Screen bytes |
|---|---|---|---|
| **704 x 240** | 256 | 704 | 168,960 |
| 704 x 480 | 16 | 352 | 168,960 |
| 352 x 480 | 256 | 352 | 168,960 |

All three read the same amount for each CoCo line: 176 words of 4 bytes, or 177 with horizontal scroll.

**The limit is how the core reads memory today, not the SDRAM's speed.**

| | Per line |
|---|---|
| Clocks in a line | 7,296 |
| Words needed | 176 to 177 |
| Words the present read path delivers, worst case (simulated) | 157 to 165 at 0.89 MHz, 196 to 222 at 1.79 MHz, 164 to 177 at 2.86 MHz |
| Clocks per word at 164 words (calculated) | about 44 |

- Each picture read today fetches one 4-byte word and takes its turn with the CPU and refresh.
- An SDRAM can deliver several words in a row once a row is open, far faster than one word in 44 clocks. ENHANCED-MODES.md already names 8 bytes a read as the way forward for the 450-line modes left out there.
- At 0.89 MHz the extra read slot added for 640-byte rows already helps: 161 words were in by clock 3757. Turbo is the tight case: 7085 of 7296.
- **What decides it:** whether longer reads fit between CPU cycles at 2.86 MHz with CPU timing unchanged. The benchmark session is to answer that. No result from it is used here.

**Target for the benchmarks: all 177 words in by about clock 6,900,** worst case, at all three speeds, with refresh kept up and CPU timing unchanged. Not 7,296: the full-border picture starts earlier on the line, so a row must be complete about 5 counts (320 clocks) sooner than in today's modes (change 4 below). That leaves about 6,980, calculated from the source. If that is just missed, the last words could arrive while the start of the row is already being shown. Not designed.

**If it works out:** row code 111 is kept for 704 bytes, so 704 x 240 in 256 colours would be $FF98 = $C0, $FF99 = $5F. The two 480-line modes need no new code: $D6 and $D7.

## Register use

| Bits | Now | Proposed, with enhanced modes on, graphics and $FF98 bit 6 set |
|---|---|---|
| $FF99 bits 4-2 = 100 | $FF98 bit 6 does nothing | 176 bytes a row |
| $FF99 bits 4-2 = 101 | $FF98 bit 6 does nothing | 352 bytes a row |
| $FF99 bits 4-2 = 110 | $FF98 bit 6 does nothing | 88 bytes a row |
| $FF99 bits 6-5 = 10 | GIME87's unused setting: the picture never starts or ends | 240 lines, with these three row lengths only |

- Rows of 88 bytes work with 2 and 4 colours; 176 bytes with 4, 16 and 256; 352 bytes with 16 and 256. Other combinations stay as now.
- With other row lengths, bits 6-5 = 10 keep their present meaning. CoCo3FPGA's 210 lines could still be added there.
- 192, 200 and 225 lines work with the new rows too.
- Code 111 is reserved for 704 bytes a row (pending).
- **Double lines** ($FF99 bit 7) act only in the two 480-line modes listed. With the other new rows the bit does nothing for now. With it, the lines per row in $FF98 count half lines, as in the 450-line modes.
- **No GIME-X or CoCo3FPGA is known to have these modes.** Programs using them need a GIME-TANG and should test for one.

## What programs would notice

| | 225 lines | 240 lines |
|---|---|---|
| Lines outside the picture, 60 Hz | 38 | 23 |
| Time | 2.4 ms | 1.5 ms |
| CPU cycles at 1.79 MHz | 4,332 | 2,622 |

- **Less time to redraw between frames,** and more to redraw. Hardware scrolling matters more here.
- **HBORD** would come about 2.2 us later than in 320-dot modes, at the new right edge (calculated).
- **Horizontal offset** ($FF9F) as in the present wide modes: a write shows from the next line. With bit 7 set, rows are 256 bytes apart: useful with 88 and 176, not with 352.
- **Split screens:** as with the other wide rows, the first line after switching in shows the border. In a split with a standard mode below, that part must set 225 lines or fewer in $FF99, or the picture won't end.
- **50 Hz:** 240 lines, placed round the 225-line picture as at 60 Hz. HDMI has room for 288; left for later.
- **TVs:** 704 of 720 dots leaves little margin if a set crops the edges.

Example, 352 x 240 in 16 colours, CoCo 3 mode set and enhanced modes already on:

```
        LDA   #$C0        graphics, wide rows, 1 line a row
        STA   $FF98
        LDA   #$52        240 lines, 176 bytes, 16 colours
        STA   $FF99
```

## Changes in the core, phase 1

1. **Mode decode** in `gime_beam_video.v`: the three row lengths, their address step (11, 22 and 44 units of 8 bytes) and word counts (22, 44 and 88).
2. **Picture window:** 88 counts instead of 80, four more on each side: from count 17 to 105.
3. **Height:** first and last line for the 240 setting. From reading, lines 15 to 254 are the 240 HDMI shows at 60 Hz, so `first` = 15 and `last` = 255 in the core's terms. The same place at 50 Hz is 42 and 282. To be confirmed in simulation.
4. **Row buffer handover, the main change.** Wide rows are read one line ahead, and the buffers change places at count 20, after the address step at 17 and before the first dot at 21. The new picture starts at 17, so showing the finished row must be separated from starting the next read. **Today's modes must keep count 20:** 640-byte rows in turbo finish at clock 7085 of 7,296 and would fail with an earlier deadline.
5. **2 and 4 colours from the row buffer.** At normal height the buffer now serves only 16 and 256 colours. The 450-line path already draws 2 and 4 from it, so that path would be reused.
6. HDMI output, memory controller and CPU side unchanged.

| Cost | Figure | Basis |
|---|---|---|
| Memory blocks | none | The row buffer already holds 640-byte rows |
| Logic | small | Estimate, not compiled |
| Timing | unknown | More terms in the mode decode |

**Do the reads fit?** Worst clock at which the last word is in, of 7,296 a line:

| Row | Words | 0.89 MHz | 1.79 MHz | 2.86 MHz | Basis |
|---|---|---|---|---|---|
| 320 bytes | 80 | 3757 | 3066 | 3581 | simulated earlier |
| **352 bytes** | **88** | **about 4170** | **about 3360** | **about 3960** | **interpolated** |
| 512 bytes | 128 | 5946 | 4653 | 5621 | simulated earlier |

The earlier handover leaves about 6,980 clocks. So 352 bytes should fit with about 40% to spare.

## Alternatives considered

| Option | For | Against |
|---|---|---|
| **A. New row lengths (proposed)** | No CPU work, straight rows, clean edges, no new address | Only GIME-TANG has it |
| **B. Only the original trick** | Works on real 1987 chips; nothing to build | CPU tied up, turned rows, junk dots |
| **C. A "wide border" bit in $FF8A** | Could widen every mode | Row lengths no longer match the mode; uses a free bit |
| **D. 360 dots, no border left** | Fills HDMI exactly | Rows of 180 bytes don't fit the 8-byte address step; edges cropped on some sets |

## Phase 2: text

| Screen | Lines | Bytes with attributes | Bytes without |
|---|---|---|---|
| 44 x 30 | 240 | 2,640 | 1,320 |
| 88 x 30 | 240 | 5,280 | 2,640 |
| 88 x 60 | 480 | 10,560 | 5,280 |

With 8 lines a character row. The rows of 9, 10 and 11 lines would give 26, 24 and 21 full rows in 240 lines.

**Why text is a separate, later phase:**

1. **It is read differently.** Wide graphics rows are read one line ahead into a buffer. Text is read while its own line is being drawn. The full-border picture starts four counts earlier, where those memory cycles are refresh, so the first characters would be junk.
2. **It needs a new path.** The likely answer is to read text a line ahead through the same buffer, then look up the font from there. That is not designed.
3. **It touches ordinary text.** The font and shift register serve every text mode, so parity with the GIME87 has to be proved again. Phase 1 stays clear of that.
4. **Two other wishes need the same area:** text with 450 lines (80 x 50, listed for later in ENHANCED-MODES.md), which also needs two font lookups per line, and the enhanced font with line graphics ([text-font.md](text-font.md)). Designing the three together avoids changing the text path three times. Each would still be built as its own change.
5. **Phase 1 proves the shared parts first:** the wider window, 240 lines and the earlier buffer handover.

**Register idea, a draft only:** $FF98 bit 6 does nothing in text today. With enhanced modes on, it could turn 40 columns into 44 and 80 into 88, and $FF99 bits 6-5 = 10 would again mean 240 lines. 32 and 64 columns stay as they are.

**Not known yet:** logic, memory blocks and timing. The reads themselves are small: 88 columns with attributes is 176 bytes a line.

## Left out for now

- **RGB:** Rev A is HDMI only. On a CRT the picture edges may be hidden, depending on the monitor.

## Risks

1. **The handover** (change 4) is shared with all wide and 450-line modes, which must stay exactly as they are.
2. **Changing modes partway down,** above all into or out of 240 lines.
3. **Small audience:** software would have to be written for it.

## If approved: suggested checks

- Enhanced modes off: every still and program picture the same as before.
- All present enhanced screens (`enhanced.py`, `wide_split.py`) unchanged.
- New modes: every dot against this specification at the three speeds, with scrolling, lines per row, 12-bit colours, 192 to 240 lines, 50 and 60 Hz, a program writing all the time, and no late reads.
- 2 and 4 colours in 88- and 176-byte rows, which take a different path from 16 and 256.
- Edges: first and last dot and line all visible on HDMI, border right around them.
- HBORD and VBORD at the new edges.
- Base variant passes all three timing option sets; full variant built and reported.
- Then test screens on a bare Tang. Way back: `dev` 0fc2f2d, or the known-good commit when work starts.

## Steps, each its own change

**Phase 1, graphics**
1. Row handover separated, with no new mode: all pictures must stay the same.
2. 176-byte rows and 240 lines, 16 and 256 colours.
3. 352-byte rows.
4. 2 and 4 colours, with the 88-byte rows.
5. 480 lines.

**Pending,** no fixed place in the order: the modes with 704 bytes a line, once the benchmarks show the reads fit. The change to the memory reads would be its own step, before the modes.

**Phase 2, text,** after phase 1 is proven

6. A design for reading text ahead, covering 450-line text and the enhanced font too. For the owner's review before any code.
7. 44 and 88 columns by 30 rows.
8. 88 x 60.

## Decided (owner, 2026-12-31)

- The colour depths in the phase 1 tables.
- Text stays in the plan, as phase 2.
- 704 dots in 256 colours stays in the plan as pending, until the memory benchmarks are in.

## Decisions wanted

1. **352 dots, or 360 to the very edge?** Suggested: 352.
2. **The register codes above?** Suggested: yes.
3. **How does a program test for them?** The GIME registers can't be read back. Suggested: raise the ID at $FF8A from $A3 to $A4 when this is built. The function-register proposal also suggests $A4: whichever is built first takes it, the other the next number.
4. **A pause after step 2** to judge 352 x 240 on the monitor? Suggested: yes, before the other modes.
5. **When?** Suggested: after the first run in a CoCo and after the setup menu.

## What this rests on

- **Read in the source:** mode decode, window counts, buffer handover, HDMI window, unused codes.
- **Read in gime-die:** how the trick works and what was confirmed on real machines.
- **Simulated earlier (ENHANCED-MODES.md):** memory limits for 320, 512 and 640 bytes.
- **Calculated:** screen sizes, border times, 352-byte read times, the read deadline, HBORD shift, 50 Hz lines.
- **Untested:** everything proposed, including the example code. **Not designed:** phase 2, and the faster memory reads.

## Notes from the review (2026-12-31)

- **Decided:** 352 dots, not 360; the register codes below; the ID becomes $A4 when the set is done; built before the setup menu.
- $FF99 bits 6-5 = 10 is 210 lines with all other rows (built the same day) and 240 with these.
- 480 lines work with every row of 88 and 176 bytes, not only the two modes below.
- Text (built after this review): $FF98 = $43 with the $FF99 values of 64 and 32 columns. 44 columns without attributes take 48 bytes a row, not 44.
- 450-line text already reads a line ahead and has the second font memory, which phase 2 below still counted as open.
- The registers read back since, but that does not tell whether a mode exists; the ID does.
- 704 bytes a line wait for longer memory reads (ENHANCED-MODES, "Possible experiment").
