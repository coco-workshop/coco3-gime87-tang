# GIME-TANG: more colours in text (proposal)

> **Status:** **Proposed, low priority (owner, 2027-01-01).** Nothing is built or simulated. [All proposals](README.md)

2027-01-01.

## Summary

- **Now:** CoCo 3 text with attributes has 8 colours for letters and 8 for backgrounds, 16 palette entries in all, as on a GIME87. With the enhanced modes on, each can be any of 4,096 colours.
- **Proposed, A: 16 colours.** Letter and background can each be any of the 16. The attribute byte's blink and underline bits become colour bits, as on a PC text screen. No extra memory, no extra memory reads; no blink or underline in this mode.
- **Proposed, B: 256 colours.** Letter and background can each be any of the 256 of the enhanced palette, from a third byte for each character. Half as much screen memory again.
- Each can be built alone. A is the smaller step.

## A: the attribute byte

| Bits | Now | Proposed |
|---|---|---|
| 7 | blink | 1 = the background is from palette entries 8-15 |
| 6 | underline | 1 = the letter is from palette entries 0-7 |
| 5-3 | letter: entries 8-15 | letter, with bit 6 |
| 2-0 | background: entries 0-7 | background, with bit 7 |

**With bits 7 and 6 at 0 a byte looks the same as now,** so a screen without blink and underline needs no change.

## B: three bytes for each character

| Byte | Use |
|---|---|
| 0 | the character, as now |
| 1 | letter colour, 0-255 |
| 2 | background colour, 0-255 |

- Draft only: blink and underline are left out here too; a fourth byte could carry them and would make a character four bytes, which is simpler to address, at twice the memory of now.
- **Screen memory,** rows starting on a multiple of 8 bytes: 80 x 24, 5,760 bytes (now 3,840); 88 x 60, 15,840 (now 10,560).
- **Memory reads** (calculated): 88 x 60 takes two rows of 264 bytes a line, 132 words. Today's reads of one word reach 157 at worst, so it fits, with little left; reads of four words would leave more.
- Needs a way in of its own: a bit still to be found.

## Switching A on

Draft: $FF99 bit 1 in text with attributes, CRES = 11, while the enhanced modes are on. A GIME87 looks only at bit 0 there, so no bit of $FF8A is needed. Before building: check that no GIME-X or CoCo3FPGA program sets that
bit in text. If one does, a bit of $FF8A instead.

Off at power-up and after a reset, like every enhanced mode. It would work in every CoCo 3 text mode, 24 to 60 rows, with either font.

## What it costs

| | A | B | Basis |
|---|---|---|---|
| Logic | a few tens of LUTs | roughly 100 to 200 | estimate |
| Memory blocks | none | none expected: the row buffer holds these rows | calculated |
| Memory reads | none | half again | calculated |
| Timing | small risk: it sits in the dot colour path, one of the slowest | the same | to be seen |

## Suggested checks

- Off: every text screen the same as before, every dot.
- On: A, all 256 attribute bytes; B, every letter and background colour; in every width and height, both fonts, 60 and 50 Hz, three CPU speeds.
- Base variant passes all three timing option sets; full variant built and reported. Then a bare Tang.

## What this rests on

The attribute byte and CRES in text as in [VIDEO-MODES.md](../VIDEO-MODES.md) and the core's source. Costs are estimates. Everything proposed is untested.
