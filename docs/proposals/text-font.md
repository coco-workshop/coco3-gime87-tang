# GIME-TANG: enhanced text font with line graphics (proposal)

> **Status:** **Built, 2026-12-31,** and right on a bare Tang ([ENHANCED-MODES.md](../ENHANCED-MODES.md), section 8).
> The text below is from before the work, less a few parts ([why](README.md)); the notes at the end say what has changed. [All proposals](README.md)

2026-12-31. **Nothing here is built, simulated or approved.**

Written against `dev` at [0fc2f2d](https://github.com/coco-workshop/coco3-gime87-tang/commit/0fc2f2d0fc09a81dc2d19e527c1fff402cf4cb5f), from reading
[gime_beam_video.v](../../fpga/rtl/gime_beam_video.v),
[gime87_font.vh](../../fpga/rtl/gime87_font.vh),
[gime_tang_top.v](../../fpga/rtl/gime_tang_top.v),
[REGISTERS.md](../REGISTERS.md) and
[VIDEO-MODES.md](../VIDEO-MODES.md).

## Summary

- **Goal:** CoCo 3 text with standard ASCII and line graphics together, one byte per character.
- **How:** a second font of 256 characters, 8 dots wide, chosen by one free bit in $FF8A. The text mode itself is set with the GIME's own registers, as now.
- **Off** (power-up, and reset unless KEEP is set): text is a GIME87's, dot for dot.
- **Estimated size:** one more memory block and a little logic. No new address.

## What the core does today (read in the source)

| Fact | Consequence |
|---|---|
| CoCo 3 text uses only bits 6-0 of the character byte | Bit 7 is free to choose 128 more characters |
| The font holds 5 dots per line; the core adds 1 blank dot on the left and 2 on the right | Line graphics must reach both edges, so they need a font 8 dots wide |
| Lines 8 and up of a row are always blank | With 9, 10 or 11 lines a row, vertical lines would have gaps |
| CoCo 1/2 text uses bit 7 for semigraphics | The new font must act only in CoCo 3 text |

The font table was read from the screen of CoCo3 System-1's GIME87, and it differs from ASCII at these codes:

| Code | ASCII | GIME87 |
|---|---|---|
| $5E | `^` | up arrow |
| $5F | `_` | left arrow |
| $60 | `` ` `` | `^` |
| $7F | none | `_` |

## Proposed character set

| Codes | Contents | Count |
|---|---|---|
| $00-$1F | As the GIME87: accented letters and others | 32 |
| $20-$7F | As the GIME87, but $5E `^`, $5F `_`, $60 `` ` ``. $7F stays `_` | 96 |
| $80-$81 | The displaced up arrow and left arrow | 2 |
| $82-$AF | Reserved, shown blank | 46 |
| $B0-$DF | Line graphics, blocks and shades, at their IBM PC (CP437) codes | 48 |
| $E0-$FF | Reserved, shown blank | 32 |

- Letters keep the GIME87's shapes and position, so text looks the same with the font on or off.
- $B0-$DF at the PC codes lets PC line-drawing text and ANSI art show without translating those characters.

## Switching it on

**Bit 2 of $FF8A, named FONT here.** 0 = GIME87 font, 1 = enhanced font.

- **Separate from ENH (bit 0).** ENH also changes palette writes, $FFE0 and $FFEF; a text program need not take those on. Both can be on together.
- **KEEP (bit 1)** acts on it like the rest of the register.
- **The usual key** ($47 $54) comes first. In a core without the font the bit reads back 0, so a program can test for it. The ID can stay $A3.

| Value written after the key | Effect |
|---|---|
| $04 | Enhanced font |
| $05 | Enhanced font and enhanced video modes |
| $06 | Enhanced font, kept through the reset button |
| $00 | Plain GIME87 |

The write sets all eight bits, so a program that shares the machine should read the register first and change only bit 2.

Assembly, 80 columns with attributes (CoCo 3 mode and screen address already set):

```
        PSHS  CC
        ORCC  #$50        no IRQ/FIRQ during the key
        LDA   $FF8A       clears a half-entered key
        LDA   #$47
        STA   $FF8A
        LDA   #$54
        STA   $FF8A       open
        LDA   #$04        FONT
        STA   $FF8A       set, and locked again
        PULS  CC
        LDA   #$03        text, 8 lines a row
        STA   $FF98
        LDA   #$15        192 lines, 80 columns, attributes
        STA   $FF99
```

BASIC: `WIDTH 80:S=PEEK(&HFF8A):POKE &HFF8A,71:POKE &HFF8A,84:POKE &HFF8A,4`

Not checked: whether BASIC's PRINT passes codes from $80 up to the screen unchanged in WIDTH 40 and 80. Writing them to screen memory does not depend on it.

It applies to all CoCo 3 text: 32, 40, 64 and 80 columns, with or without attributes. Colours, blink and underline work as before.

## Rows of 9, 10 and 11 lines

For $B0-$DF only, lines 8 and up repeat lines 6 and 7 in turn: 8 shows 6, 9 shows 7, 10 shows 6. All other characters stay blank there, as on a GIME87.

- One rule serves lines, blocks and shades: lines 6 and 7 are equal in every line and block character, and alternate in the shades.
- Limits: with taller rows the lower half block is taller than the upper, and with 9 or 11 lines the shade pattern has a small step between rows.
- With 1 or 2 lines a row only the top of each character shows, as for letters now.

## Changes in the core

1. `gime_tang_top.v`: bit 2 added to `CTL_BITS`, and its signal taken to the video module. Bus logic otherwise unchanged.
2. `gime_beam_video.v`: a second font memory, 2048 x 8, addressed by all eight character bits and the line within the row (with the rule above).
3. The letter shift register goes from 7 to 8 dots. The GIME87's font loads as blank, 5 dots, blank, blank: the same picture as now.
4. The select signal goes through the same delay line as `enh`, so a change in mid-screen lands where the program made it.
5. `gime87_font.vh` stays as it is. The new font gets its own file, made by a script from the measured table and the data below.

The old renderer (`OLD_RENDERER`) would not get the font.

| Cost | Figure | Basis |
|---|---|---|
| Memory blocks | 1 more | 2048 x 8 is 16 Kbit, one block. STATUS.md gives 9 of 46 in use for the 450-line build |
| Logic | small | Estimate, not compiled |
| Timing | unknown | The choice between fonts falls just before the shift register. If tight, register it: not designed |

## Trial drawing

A picture was drawn by a script from the measured letters and the data below. It is not output of the core. The bottom panel shows the gaps without the row rule.

Checked by the script: the 48 characters are all different, and every line character meets all four cell edges at the dots its type should (0 mismatches). Vertical lines are 2 dots wide because dots are narrow in 80 columns. In 32 and 40 columns they will look heavier; not judged on a screen.

## Alternatives considered

| Option | For | Against |
|---|---|---|
| **A. New bit in $FF8A (proposed)** | No GIME register changes meaning; works in every text mode | Uses 1 of 6 free bits |
| **B. Part of ENH, no bit of its own** | No bit used | GIME-X programs using bit 7 in text, or the arrows, would show wrong characters; a text program would have to take on all of ENH |
| **C. A spare bit in $FF98/$FF99** | Looks like a GIME mode | Those bits already have enhanced meanings in graphics |
| **D. A function register** (separate proposal) | No $FF8A bit used; room for more fonts | Needs that scheme built first |
| **E. Keep the GIME87's $5E, $5F, $60** | CoCo text using the arrows is unchanged | Not standard ASCII: `^` and `_` stay at other codes, no backtick |

## Left out for now

- **Fonts loaded by the program.** The memory block could allow it, but it needs a way in. The function registers as drafted take the key for every byte, slow for 2,048 bytes.
- **Text with 450 lines** (wanted later, ENHANCED-MODES.md). It needs two font lookups per line. A block's second port might serve that; not designed.

## Risks

1. **Parity.** The shift register is in the path of every text mode, so the change must be shown to alter nothing with FONT off.
2. **Timing,** above all in the full variant, whose margin has been thin.
3. **Programs that leave bit 7 set** in character bytes will show blanks or line graphics, but only if FONT is on.

## If approved: suggested checks

- FONT off: every still and program picture the same as before the change, CoCo 1/2 text and semigraphics included.
- FONT on: all 256 codes in 32, 40, 64 and 80 columns, with and without attributes, blink and underline, at 8, 9, 10 and 11 lines a row, against pictures made from the font file.
- FONT on in CoCo 1/2 modes and in graphics: no change.
- FONT switched in mid-screen, and with vertical scroll.
- `bfm_devsw.v`: bit 2 set, read back, cleared by reset, kept with KEEP, independent of bits 0 and 1.
- Base variant passes all three timing option sets; full variant built and reported.
- Then a test screen on a bare Tang. Way back: `dev` 0fc2f2d, or the known-good commit when work starts.

## Decisions wanted

1. **A bit of its own, bit 2 of $FF8A?** Suggested: yes (A).
2. **True ASCII at $5E, $5F and $60?** Suggested: yes, arrows at $80 and $81.
3. **The other 78 codes:** blank until needed, or fill now? Suggested: blank and documented as reserved.
4. **2-dot vertical lines?** Suggested: yes; judge on the monitor.
5. **When:** now, or after the first run in a CoCo? Suggested: after, as it touches the text path.

## What this rests on

- **Read in the source:** use of bit 7, dot layout, blank lines, $FF8A behaviour and free bits.
- **Measured (already in the repo):** the GIME87's font.
- **Checked by script here:** the 48 new characters and their joins.
- **Estimated:** memory and logic. **Unknown:** timing.
- **Untested:** everything proposed, including the example code.

## Character data, $B0-$DF

Eight lines from the top, bit 7 = left dot. Drawn for this proposal, not copied from a PC font.

| Code | | Lines 0-7 |
|---|---|---|
| `$B0` | ░ | `88 22 88 22 88 22 88 22` |
| `$B1` | ▒ | `AA 55 AA 55 AA 55 AA 55` |
| `$B2` | ▓ | `77 DD 77 DD 77 DD 77 DD` |
| `$B3` | │ | `18 18 18 18 18 18 18 18` |
| `$B4` | ┤ | `18 18 18 F8 18 18 18 18` |
| `$B5` | ╡ | `18 18 F8 18 F8 18 18 18` |
| `$B6` | ╢ | `66 66 66 E6 66 66 66 66` |
| `$B7` | ╖ | `00 00 00 FE 66 66 66 66` |
| `$B8` | ╕ | `00 00 F8 18 F8 18 18 18` |
| `$B9` | ╣ | `66 66 E6 06 E6 66 66 66` |
| `$BA` | ║ | `66 66 66 66 66 66 66 66` |
| `$BB` | ╗ | `00 00 FE 06 E6 66 66 66` |
| `$BC` | ╝ | `66 66 E6 06 FE 00 00 00` |
| `$BD` | ╜ | `66 66 66 FE 00 00 00 00` |
| `$BE` | ╛ | `18 18 F8 18 F8 00 00 00` |
| `$BF` | ┐ | `00 00 00 F8 18 18 18 18` |
| `$C0` | └ | `18 18 18 1F 00 00 00 00` |
| `$C1` | ┴ | `18 18 18 FF 00 00 00 00` |
| `$C2` | ┬ | `00 00 00 FF 18 18 18 18` |
| `$C3` | ├ | `18 18 18 1F 18 18 18 18` |
| `$C4` | ─ | `00 00 00 FF 00 00 00 00` |
| `$C5` | ┼ | `18 18 18 FF 18 18 18 18` |
| `$C6` | ╞ | `18 18 1F 18 1F 18 18 18` |
| `$C7` | ╟ | `66 66 66 67 66 66 66 66` |
| `$C8` | ╚ | `66 66 67 60 7F 00 00 00` |
| `$C9` | ╔ | `00 00 7F 60 67 66 66 66` |
| `$CA` | ╩ | `66 66 E7 00 FF 00 00 00` |
| `$CB` | ╦ | `00 00 FF 00 E7 66 66 66` |
| `$CC` | ╠ | `66 66 67 60 67 66 66 66` |
| `$CD` | ═ | `00 00 FF 00 FF 00 00 00` |
| `$CE` | ╬ | `66 66 E7 00 E7 66 66 66` |
| `$CF` | ╧ | `18 18 FF 00 FF 00 00 00` |
| `$D0` | ╨ | `66 66 66 FF 00 00 00 00` |
| `$D1` | ╤ | `00 00 FF 00 FF 18 18 18` |
| `$D2` | ╥ | `00 00 00 FF 66 66 66 66` |
| `$D3` | ╙ | `66 66 66 7F 00 00 00 00` |
| `$D4` | ╘ | `18 18 1F 18 1F 00 00 00` |
| `$D5` | ╒ | `00 00 1F 18 1F 18 18 18` |
| `$D6` | ╓ | `00 00 00 7F 66 66 66 66` |
| `$D7` | ╫ | `66 66 66 FF 66 66 66 66` |
| `$D8` | ╪ | `18 18 FF 18 FF 18 18 18` |
| `$D9` | ┘ | `18 18 18 F8 00 00 00 00` |
| `$DA` | ┌ | `00 00 00 1F 18 18 18 18` |
| `$DB` | █ | `FF FF FF FF FF FF FF FF` |
| `$DC` | ▄ | `00 00 00 00 FF FF FF FF` |
| `$DD` | ▌ | `F0 F0 F0 F0 F0 F0 F0 F0` |
| `$DE` | ▐ | `0F 0F 0F 0F 0F 0F 0F 0F` |
| `$DF` | ▀ | `FF FF FF FF 00 00 00 00` |

## Notes from the review (2026-12-31)

- All 256 codes are filled, not 48 ([the characters](../img/enhanced-font.png)); the 78 left open below became symbols, blocks, bars and letters.
- It shares the font memory of 450-line text, so it took no block of its own.
- The shapes that count are in `fpga/font/glyphs.txt`, no longer the table below.
