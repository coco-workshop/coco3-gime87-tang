# GIME-TANG: 16 colours for letters and backgrounds (proposal)

> **Status:** **Proposed, low priority (owner, 2027-01-01).** Nothing is built or simulated. [All proposals](README.md)

2027-01-01.

## Summary

- **Now:** CoCo 3 text with attributes has 8 colours for letters and 8 for backgrounds, 16 palette entries in all, as on a GIME87. With the enhanced modes on, each can be any of 4,096 colours.
- **Proposed:** letter and background can each be any of the 16.
- **How:** the attribute byte's blink and underline bits become colour bits, as on a PC text screen. No extra memory, no extra memory reads.
- **Given up, in this mode only:** blinking and underlined letters.

## The attribute byte

| Bits | Now | Proposed |
|---|---|---|
| 7 | blink | 1 = the background is from palette entries 8-15 |
| 6 | underline | 1 = the letter is from palette entries 0-7 |
| 5-3 | letter: entries 8-15 | letter, with bit 6 |
| 2-0 | background: entries 0-7 | background, with bit 7 |

**With bits 7 and 6 at 0 a byte looks the same as now,** so a screen without blink and underline needs no change.

## Switching it on

Draft: $FF99 bit 1 in text with attributes, CRES = 11, while the enhanced modes are on. A GIME87 looks only at bit 0 there, so no bit of $FF8A is needed. Before building: check that no GIME-X or CoCo3FPGA program sets that
bit in text. If one does, a bit of $FF8A instead.

Off at power-up and after a reset, like every enhanced mode. It would work in every CoCo 3 text mode, 24 to 60 rows, with either font.

## What it costs

| | Figure | Basis |
|---|---|---|
| Logic | a few tens of LUTs | estimate |
| Memory blocks, memory reads | none | the attribute byte is read already |
| Timing | small risk: it sits in the dot colour path, one of the slowest | to be seen |

## Alternatives

| Option | For | Against |
|---|---|---|
| **A. Blink and underline bits for colour (proposed)** | small, no extra memory | no blink or underline in this mode |
| **B. A third byte for each character** | any of 256 colours for both, blink and underline stay | half as much screen memory again (88 x 60: 15,840 bytes in place of 10,560), another row layout to read and to program |

## Suggested checks

- Off: every text screen the same as before, every dot.
- On: all 256 attribute bytes in every width and height, both fonts, 60 and 50 Hz.
- Base variant passes all three timing option sets; full variant built and reported. Then a bare Tang.

## What this rests on

The attribute byte and CRES in text as in [VIDEO-MODES.md](../VIDEO-MODES.md) and the core's source. Costs are estimates. Everything proposed is untested.
