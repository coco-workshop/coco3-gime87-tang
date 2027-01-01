# GIME-TANG: a font loaded by the program (proposal)

> **Status:** **Proposed; the owner's idea and decisions (2027-01-01).** Comes after the 117 columns of the [text modes](text-modes.md). Nothing is built or simulated. [All proposals](README.md)

2027-01-01.

## Summary

- **What:** a program brings 256 characters of its own, 8 x 8 dots, for CoCo 3 text: other alphabets, rounded or bold letters, game tiles, a logo.
- **How:** the font, 2,048 bytes, lies in RAM. The program gives its address once; the core copies it into a memory block of its own. After that the RAM is free again and text costs no more memory reads than now.
- **Off** (power-up, and a reset unless KEEP is set): the built-in fonts, as now. The GIME87's own letters and the CoCo 1/2 text screen are never touched.

## What is there now

| Font | Characters | Chosen by |
|---|---|---|
| GIME87's | 128, 5 dots wide | power-up |
| enhanced, [built](text-font.md) | 256, 8 dots wide, line graphics | $FF8A bit 2 |

The enhanced font is in a memory block that text already reads; a loaded font goes the same way to the screen. Only the way in is missing.

## The font in RAM

- 8 bytes for each character, top line first, bit 7 the left dot; character 0 first. That is the order most 8 x 8 font files have.
- Starts on a multiple of 2,048 bytes anywhere in RAM (draft), in real addresses, so it need not be in the CPU's 64K.
- **Rows of 9 to 11 lines:** the lines below the eighth are blank, but characters $B0-$DF go on in them, as in the enhanced font, so boxes join up.
- **With 117 columns ([text modes](text-modes.md)):** the left 6 dots of each character are shown. Line graphics 6 dots wide can then be loaded, and need no memory block of their own in the core.

## Loading it

Through the [function registers](function-registers.md), which the sprites need first anyway. Draft:

| Function | Write | Read |
|---|---|---|
| font address, 2 bytes | where the font is | the same |
| font control | bit 0 = copy it now; bit 1 = show the loaded font instead of the enhanced one; bit 4 = copy into font 2, bit 5 = show font 2: **set aside** | bit 0 = still copying; the others as written, 4 and 5 read 0 for now |

- **The copy is made below and above the picture,** so no half-changed letters are seen. 512 words of four bytes: about 4 lines' worth of memory reads of the 22 lines or more outside the picture (calculated). So a new font every frame is possible, for moving characters.
- $FF8A bit 2 has to be on as well, so bit 2 off always gives the GIME87's letters.

**Other way, not suggested:** the program writes each byte to the core. That is 2,048 bytes through the key, slow, and the font could not change between frames.

## What it costs

| | Amount | Basis |
|---|---|---|
| Memory blocks | 1: the built-in font stays, so a reset can bring it back | calculated |
| Logic, LUTs | roughly 50 to 150, and the function registers once | estimate |
| CPU time | writing the address and one bit | calculated |
| Timing | one more choice in the letters' path, which has a clock to spare | to be seen |

## Decided (owner, 2027-01-01)

1. **One loaded font first, room for two.** The bits that choose and load the second are set aside from the start and read 0 until it is built, so programs can test for it. It takes one memory block more.
2. **Eight lines a character.**
3. **After 117 columns.**

## Suggested checks

- Off: every text screen the same as before, every dot, both built-in fonts.
- On: random fonts against pictures worked out from RAM, every width and height, 60 and 50 Hz, three CPU speeds, a program writing all the time; a new font every frame; the picture with no late reads.
- Reset with and without KEEP. Base variant passes all three timing option sets; full variant built and reported. Then a bare Tang.
