# GIME-TANG: hardware sprites, addendum 1 (load list for animation)

> **Status:** **Proposed, not agreed.** Belongs to [sprites.md](sprites.md) and fixes where the tile settings of [tilemap.md](tilemap.md) sit.
> The text below is from before the work, less a few parts ([why](README.md)); the notes at the end say what has changed. [All proposals](README.md)

2026-12-31. An addition to [sprites.md](sprites.md), written after it. It also fixes where the tile layers' settings from [tilemap.md](tilemap.md) sit.

**State:** an idea to evaluate, as the proposal is. **Nothing here is built or simulated.** All figures are calculated from the read limit that was simulated for the 640-byte rows and the tile layers.

## Summary

- **Question (owner):** is there enough for sprite animation?
- **Answer:** yes. 16K holds 32 large or 128 small pictures at once, and changing a sprite's picture is one byte in the table.
- **The gap:** the proposal loads one group of pictures at a time, through the function registers. That suits loading a level, not five characters that each need a new picture in the same frame.
- **The change:** a **load list of 8 entries in RAM**, beside the sprite table. It replaces functions $23-$25 and gives $26 a new meaning.
- **Kept as it was:** 16K of image memory. 32K stays possible later without changing programs.

## Is 16K enough? One scene as an example

| What | Pictures | Memory |
|---|---|---|
| Hero, 32 x 32 | 8 walking, 4 attacking | 6K |
| Two large enemies, 32 x 32 | 4 each | 4K |
| Six small enemies, 16 x 16 | 4 each | 3K |
| Coins, bullets, explosions, pointer, 16 x 16 | 24 | 3K |
| **Total** | | **16K** |

Flips cover the other direction, and copies of one enemy share its pictures. A program that needs more keeps only the current pictures loaded and swaps them, which is what the list is for.

## The block in RAM

One block, one address (functions $21, $22), copied once a frame as before.

| Offset | Bytes | Use |
|---|---|---|
| $000-$0FF | 256 | 32 sprites, as in the proposal |
| $100-$107 | 8 | sprite settings (the proposal's optional 33rd entry): 0-1 scroll X, 2-3 scroll Y, 4 first line, 5 last line, **6 list number**, 7 reserved |
| $108-$127 | 32 | tile layers A and B, 16 bytes each; zero without tiles |
| **$128-$167** | **64** | **load list, 8 entries of 8 bytes** |

360 bytes in all, 90 words, of the 157 a line can read at worst. It still fits in one line, and in the memory block already counted for the table.

If the scroll offset and window are not taken, their bytes are reserved and the list number stays where it is.

### A load entry

| Byte | Use |
|---|---|
| 0-1 | where the pictures are: number of the 8K page |
| 2-3 | place in that page, a multiple of 128 |
| 4 | first image slot to fill |
| 5 | how many 16 x 16 images; 0 = entry not used. A 32 x 32 picture is 4 |
| 6 | 0 = images, 1 = all palettes (bytes 4 and 5 then only have to be other than "not used") |
| 7 | reserved, write 0 |

Pages are the MMU's own, as for the tile layers. A load may run on into the next page.

### Starting a list: the list number

The core can't write to RAM, so it can't mark an entry as done. Left alone, it would load the same pictures again every frame. So:

1. The program fills in the entries, and sets byte 5 to 0 in the ones it doesn't need.
2. **Last, it adds 1 to the list number** at $106.
3. The core compares that number with the one it saw before, and runs the list only if it has changed.
4. **Function $26, read:** the number of the last list finished. The program looks there before it changes the entries again.

If the core copies the block while the entries are half written, the number is still the old one and nothing is loaded.

## When the pictures are loaded

In the same frame, between the copy of the block and the opening of the picture. The new image number and the new picture then show together.

| 60 Hz | Lines free before the picture | Words | 32 x 32 pictures | or 16 x 16 |
|---|---|---|---|---|
| 192 lines | 31 | 4,867 | 38 | 152 |
| 225 lines | 14 | 2,198 | 17 | 68 |
| 240 lines (full border) | 5 | 785 | 6 | 24 |

Calculated with 157 words a line, the copy on the core's line 8, and the last line before the picture left alone, since wide rows and tiles are read there.

- **What doesn't fit goes on after the picture ends.** Until then its slots hold part old and part new pictures. A program that loads more than the table above allows should fill slots no sprite is showing, and switch to them when $26 says the list is finished.
- **A whole set of 128** (loading a level) takes one or two entries and is finished within two frames at 192 and 225 lines.
- **Palettes** are 128 words, the same as one 32 x 32 picture.
- Refresh keeps its turn. Sprites are not drawn on these lines, so the image memory is free to be written.

**A correction to the reading of the proposal:** its "all 128 images in one frame at 225 lines" counts all 38 lines outside the picture. Pictures that must show in the same frame have only the 14 lines above.

## What it costs

| | Figure | Basis |
|---|---|---|
| Memory blocks | none further | the table's block has room |
| Logic | roughly 100 to 200 LUTs | estimate; the copying itself is needed anyway |
| CPU | about 50 cycles for each entry | estimate from instruction timings, not run |
| Function registers | three fewer ($23-$25 free again) | |

## 32K of images, later

Table byte 4 has bit 7 reserved, and the load entry's slot is a whole byte, so 256 images need no change in the layout. It takes 8 more memory blocks: about 35 of 46 with sprites, tiles and setup menu all in (estimate). Suggested: not now. The blocks may cost timing margin, and swapping covers most needs.

## Suggested checks, besides the proposal's

- The list runs once for each change of its number, never twice; also from 255 to 0, and after reset.
- A list changed while the block is being copied; entries with 0; two entries for the same slot (the later one stays).
- Loads that cross an 8K page.
- Lists just inside and just past the table above, at 192, 225 and 240 lines, three speeds, with a program using memory all the time: no late picture read, no longer CPU cycle, refresh kept up.
- New picture and new image number in the same frame.

## Where it goes in the steps

In the proposal's **step 4** (images and palettes from RAM), in place of the load through functions $23-$26. The pointer trial and steps 1 to 3 don't change, except that step 3 should copy the block in the layout above from the start.

## Decisions wanted

1. **The load list instead of functions $23-$25?** Suggested: yes.
2. **8 entries?** Suggested: yes. 16 would also fit in the one-line copy (424 bytes, 106 words).
3. **One block layout shared with the tile layers, as above?** Suggested: yes, settled before step 3.

## Notes from the review (2026-12-31)

- The three suggestions under "Decisions wanted" look right.
- **First frame:** when sprites are switched on, or after a reset, the core takes the list number it finds as already done and loads nothing until it changes.
- **A busy flag** beside the finished number in $26, for a program that waits.
- **Longer memory reads** would help here most of all, as loads are long runs: simulated 2026-12-31, four words a read at least double the words a line at every speed ([ENHANCED-MODES.md](../ENHANCED-MODES.md), "Possible experiment").
- **50 Hz** has 27 more free lines before the picture, so 240 lines are no longer tight there.
- The free lines (31, 14, 5) agree with where the core opens the picture; the block is read number first, entries after, so a half-written list cannot run.
