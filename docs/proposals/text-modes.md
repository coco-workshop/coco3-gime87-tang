# GIME-TANG: more columns and more colours in text (proposal)

> **Status:** **Phase 2, 16 colours, is built (2027-01-02),** switched by function register $10 instead of a bit of $FF99; see [REGISTERS.md](../REGISTERS.md). Phases 1 and 3 are proposed; their bits: 117 columns as drafted below, 256 colours $10 bit 1. [All proposals](README.md)

2027-01-01.

## Summary

Three phases, each useful alone and each a change of its own:

| Phase | What | Needs |
|---|---|---|
| **1. 117 columns** | 117 x 60 and 117 x 30 with the full border: a letter takes 6 dots instead of 8 | a second set of letters, 6 dots wide |
| **2. 16 colours** | letter and background each any of 16, in every CoCo 3 text mode | no memory, no extra reads |
| **3. 256 colours** | letter and background each any of 256, with a third byte for each character | half as much screen memory again; longer memory reads in the largest sizes |

**Order** (owner, 2027-01-01): 117 columns first, the biggest gain to look at and the most work. 16 colours is a small change that helps every text mode and does not depend on it. 256 colours comes last: it needs the most memory,
and at 117 columns it builds on phase 1. **The register bits for all three are chosen before phase 1 is built,** so that no phase takes a bit a later one needs.

Today: 88 x 60 at most, 8 letter and 8 background colours, each any of 4,096 with the enhanced modes on.

![88 columns as built above, 117 columns below](images/text-88-and-117-columns.png)

*Above, 88 x 60 as built; below, 117 x 60. Drawn with the GIME87's letters, dot for dot, by a script: **mock-ups, not the core's output.** Whole screens: [117 x 60](images/text-117x60-mockup.png), [117 x 60 in 256 colours](images/text-117x60-256-colours-mockup.png).*

## Phase 1: 117 columns

- **Why it works:** the GIME87's letters are 5 dots wide in a space of 8. In a space of 6 one dot is left between them. 117 letters are 702 dots of the 704; one dot of border more on each side.
- **Rows:** 117 characters with attributes are 234 bytes; rows start on a multiple of 8 bytes, so 240, the last 6 not shown. 117 x 60 takes 14,400 bytes, 117 x 30 half.
- **Memory reads** (calculated): two rows a line are 120 words, of the 157 that reads of one word bring at worst. It fits without longer reads.
- **Letters:** the GIME87's own fit as they are. The enhanced font's line graphics are 8 dots wide and need versions of 6 dots that join up: one memory block more (estimate).
- **Mode code** (draft): $FF98 bit 6 in text with $FF99 bit 2 = 1, where it does nothing now: $43 with $D5 for 117 x 60, $55 for 117 x 30.
- **The work:** the letter clock. Everything in text now counts in 8 dots a letter; here it is 6.
- **To judge on a monitor:** how well it reads at 1080 lines, where 704 dots are not a whole number of the monitor's.

## Phase 2: 16 colours

As on a PC text screen, the attribute byte's blink and underline bits become colour bits. No blink or underline in this mode.

| Bits | Now | Proposed |
|---|---|---|
| 7 | blink | 1 = the background is from palette entries 8-15 |
| 6 | underline | 1 = the letter is from palette entries 0-7 |
| 5-3 | letter: entries 8-15 | letter, with bit 6 |
| 2-0 | background: entries 0-7 | background, with bit 7 |

**With bits 7 and 6 at 0 a byte looks the same as now,** so a screen without blink and underline needs no change.

**Switching it on** (draft): $FF99 bit 1 in text with attributes, CRES = 11, while the enhanced modes are on. A GIME87 looks only at bit 0 there, so no bit of $FF8A is needed. Before building: check that no GIME-X or CoCo3FPGA program sets that
bit in text. If one does, a bit of $FF8A instead.

## Phase 3: 256 colours

| Byte | Use |
|---|---|
| 0 | the character, as now |
| 1 | letter colour, 0-255 |
| 2 | background colour, 0-255 |

- No blink or underline here either. A fourth byte could carry them and would make a character four bytes, which is simpler to address, at twice the memory of now.

| Size | Bytes now, or in phase 1 | With three bytes | Words a line (calculated) |
|---|---|---|---|
| 80 x 24 | 3,840 | 5,760 | 60 |
| 88 x 60 | 10,560 | 15,840 | 132: fits reads of one word, with little left |
| 117 x 60 | 14,400 | 21,120 | 176: **needs reads of four words** |

- Needs a way in of its own: a bit still to be found.

## What it costs

| | 1 | 2 | 3 | Basis |
|---|---|---|---|---|
| Logic, LUTs | roughly 100 to 300 | a few tens | roughly 100 to 200 | estimate |
| Memory blocks | none, or 1 for the line graphics | none | none expected: the row buffer holds these rows | calculated, estimate |
| Timing | the dot's colour and the letters are among the slowest paths already | the same | the same | to be seen |

## Suggested checks

- Off: every text screen the same as before, every dot.
- On: phase 1, every letter in every column; phase 2, all 256 attribute bytes; phase 3, every letter and background colour. In every width and height, both fonts, 60 and 50 Hz, three CPU speeds, with a program writing all the time.
- Base variant passes all three timing option sets; full variant built and reported. Then a bare Tang.

## What this rests on

- **Read in the docs and the core's source:** the attribute byte, CRES and $FF98 bit 6 in text, the letters, the limits for memory reads.
- **Calculated or estimated:** sizes, words a line, costs.
- **Untested:** everything proposed.
