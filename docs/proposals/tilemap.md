# GIME-TANG: tilemap backgrounds (proposal)

> **Status:** **Proposed, not agreed.** Order (owner, 2026-12-31): one layer as a trial, after the sprite pointer and the longer memory reads. The reads were simulated with `fpga/sim/beam/tile_rows.py`.
> The text below is from before the work, less a few parts ([why](README.md)); the notes at the end say what has changed. [All proposals](README.md)

2026-12-31. Goes with [sprites.md](sprites.md).

**State:** an idea to evaluate. **Nothing here is built or approved.** The memory reads were simulated on 2026-12-31 (below); everything else is from reading or calculated.

Written against `dev` at [dc130fe](https://github.com/coco-workshop/coco3-gime87-tang/commit/dc130fe). It takes up the "true tilemap" on file in [ENHANCED-MODES.md](../ENHANCED-MODES.md), "Potential later modes".

## Summary

- **Question (owner):** what would a tilemap look like, as the companion to the sprites?
- **What:** one or two layers of tiles, 8 x 8 or 16 x 16 dots, 15 colours each plus transparent, scrolling smoothly by the dot in both directions.
- **How:** the map **and the tile pictures stay in ordinary RAM**. The core reads both, a line ahead, as it already does for wide rows. No picture memory in the FPGA is needed.
- **Does it fit?** Simulated: yes. Two layers on a 320-dot screen need 124 words a line. The last one is in after 78 % of the line at worst, and the CPU loses nothing.
- **The catch, also simulated:** the next address must be ready the moment a read ends. Two clocks late, and two layers no longer fit. This is the point to design around.
- **Registers:** no new address. The settings sit in RAM beside the sprite table.
- **Only while enhanced modes are on.** Otherwise GIME-TANG stays a GIME87.
- **First step suggested:** one layer of 8 x 8 tiles, after the sprite pointer trial.

## What a program gains

| 320 x 200 in 16 colours | Bitmap, as now | One tile layer |
|---|---|---|
| Bytes for one screen | 32,000 | 2,000 for its part of the map, plus 32 for each different 8 x 8 tile |
| New bytes when the picture moves 8 dots sideways | 800 (a column of 4 x 200) | 52 (a column of 26 entries) |
| Changing one 16 x 16 square | 128 | 8, or 2 with 16 x 16 tiles |
| Animating every water tile on the screen | each one redrawn | one picture rewritten, or the map entry changed |
| Colours on the screen | 16 | up to 8 palettes of 16 for each layer |

Scrolling itself is two numbers. The CPU's time goes to the game instead of the background.

## The layers

| Property | Proposed |
|---|---|
| Layers | 2 on 320-dot screens (and 256, 352); 1 on 640-dot screens |
| Tile size | 8 x 8 or 16 x 16, for each layer |
| Tiles | 1,024 pictures for each layer to choose from |
| Colours | 15 plus transparent, from one of 8 palettes; the two layers can have different sets of 8 |
| Map | 64 x 32, 64 x 64, 128 x 64 or 128 x 128 tiles; it wraps around at its edges |
| Scrolling | by the dot, across and down, each layer on its own |
| Flip | left-right and up-down, for each map entry |
| Lines | each layer has a first and a last line; outside them the GIME's own picture shows |

The largest map with 16 x 16 tiles is 2,048 x 2,048 dots.

### A map entry: 2 bytes

| Bits | Use |
|---|---|
| 15 | flip up-down |
| 14 | flip left-right |
| 13 | in front of sprites marked "behind" |
| 12-10 | palette |
| 9-0 | tile number |

### Tile pictures

- **8 x 8:** 32 bytes, 4 a row. **16 x 16:** 128 bytes, 8 a row. Two dots a byte, left dot in the high half, as on a 16-colour screen.
- The 16 x 16 layout is **the same as a 16 x 16 sprite image**, so one drawing serves both.
- A row of an 8 x 8 tile is 4 bytes, exactly one read of the memory. That is what makes this cheap.
- 1,024 tiles take 32K at 8 x 8 and 128K at 16 x 16. A program uses only what it needs.

### Palettes

The 256-entry palette that is already built, as 16 groups of 16. Layer A uses groups 0-7 and layer B 8-15, or both the same. No new palette memory, and no new way to load it ($FFE0). Colour 0 is transparent; behind both layers lies entry 0.

### Status bars and text

The first and last line of each layer make a split screen without timing by the CPU: tiles above, the GIME's own 80-column text below, for example. **The GIME's part goes on counting its rows behind the tiles**, so interrupts and registers stay as they are, and a text area lower down starts at the row it would have had anyway. The rows hidden behind the tiles are never shown and can hold anything.

## The settings block: 16 bytes for each layer, in RAM

It follows the sprite table and is copied with it once a frame, a few lines before the picture opens. The two layers add 16 words to that copy.

| Byte | Use |
|---|---|
| 0-1 | X scroll |
| 2-3 | Y scroll |
| 4-5 | map: number of its 8K page in the 8 MB |
| 6-7 | tile pictures: number of their first 8K page |
| 8 | bit 7 on, bit 6 16 x 16 tiles, bits 5-4 map size, bit 3 upper 8 palettes, bit 2 line table on, bits 1-0 reserved |
| 9 | first line |
| 10 | last line |
| 11 | reserved, write 0 |
| 12-15 | line table: page, then place in the page |

Pages are the MMU's own 8K blocks, so a program uses the same numbers it puts in $FFA0-$FFAF. A 128 x 128 map takes four pages in a row.

**The line table (optional):** 2 bytes for each line, added to X scroll. One more read a line for each layer. It gives parallax bands, water and heat effects, or a second split, with no interrupts.

**If tiles are built without sprites,** the block needs its address in the function registers, as the sprite table does ($21, $22 there). Either way the function registers come first.

## What is in front

From front to back:

1. sprites not marked "behind"
2. dots of tiles with bit 13 set
3. sprites marked "behind"
4. layer A
5. layer B
6. palette entry 0

So a character walks in front of the ground and behind treetops, by one bit in the map. On bitmap screens "behind" stays as in the sprite proposal.

## Do the memory reads fit?

Simulated on 2026-12-31 with the repo's own bench (`fpga/sim/beam/wide_rows.py`): the real memory logic, arbiter and SDRAM controller, and a scripted CPU in the same worst-case patterns. The reader was changed to read as a tilemap does: for each layer 21 map words in a row, then 41 tile words from scattered addresses. The first check was that the unchanged bench gives the published figures again; it does, to the clock, for 40, 128 and 160 words. The changed bench is `fpga/sim/beam/tile_rows.py`.

| Clock at which the last word is in, of 7,296 | 0.89 MHz | 1.79 MHz | 2.86 MHz |
|---|---|---|---|
| One layer, 62 words | 2,874 | 2,477 | 2,797 |
| **Two layers, 124 words** | **5,690** | **4,525** | **5,469** |
| Two layers, each tile address 1 clock late | 6,573 | **does not fit** | 5,469 |
| Two layers, each tile address 2 clocks late | **does not fit** | **does not fit** | 5,469 |
| Most words a line, scattered, address in time | 315-324 with the extra slot of the 640-byte rows | 196-222 | 164-177 |

In every run: no byte wrong for the CPU, no longer CPU cycle, its data as early as with the GIME's own 160-byte rows, 6.0 or more refreshes a line.

- **Scattered reads cost nothing extra.** The controller opens the memory's row again for each word anyway.
- **Late addresses cost a lot,** because two reads only just fit in each of the CPU's cycles. At 1.79 MHz one clock too many loses the second one: from 196 words a line down to 102. So the map words must be read first, and each tile's address worked out while the read before it is still running. That looks possible, since the whole map row is in before the first tile is read.
- **As with the earlier bench,** a CPU that writes in every cycle without end is left out; no program can do it.

| Screen | Words a line | Against 157, the lowest limit without the extra slot |
|---|---|---|
| 320 dots, one layer of 8 x 8 | 62 | fits, simulated |
| 320 dots, two layers of 8 x 8 | 124 | fits, simulated |
| 320 dots, two layers of 16 x 16 | 104 | fits, calculated |
| 320 dots, two layers with line tables | 126 | fits, calculated |
| 352 dots (full border), two layers | 136 | fits, calculated |
| 640 dots, one layer | 122 | fits, calculated |
| 640 dots, two layers | 244 | does not fit |
| 450 lines, 320 dots, one layer | 124 | fits, calculated; not proposed for now |

Sprites add nothing here, as their images sit in the FPGA.

## Changes in the core

1. **Reader:** the wide rows' reader gets a second pattern: map words, then tile words. It already reads a line ahead, lets refresh go first and gives way to nothing else.
2. **Row buffer:** the one that is there. Two layers need 124 words a line, 248 for the line shown and the line being filled, of its 512. A line is either tiles or wide rows, never both.
3. **Map row store:** a small copy of 21 map words that the address step can read while the buffer is in use.
4. **Dots:** for each layer a shift register of one tile row, with the start inside the first tile from X scroll, and the flip.
5. **Colour:** the front layer's dot unless it is colour 0, then the other's. The result is an 8-bit number that goes the way of the 256-colour modes.
6. **Lines:** the first and last line of a layer choose between this path and the GIME's own.

| Cost | Figure | Basis |
|---|---|---|
| Memory blocks | 0 to 2 | the row buffer and palette exist; the map row store may need one |
| With the sprites as proposed | about 21 to 23 of 46 | their estimate |
| Logic | roughly 700 to 1,500 LUTs, 3 to 7 % | estimate; today 23% basic, 35% full |
| Timing | **unknown** | the address step and the layer choice are the places to watch |

## Alternatives considered

| Option | For | Against |
|---|---|---|
| **A. Map and tiles in RAM (proposed)** | any number of tiles, changed by plain writes; almost no memory blocks | needs the address step to be on time |
| **B. Tiles in the FPGA** | 21 words a line for each layer; the address step is easy | 8 blocks for only 512 tiles; they have to be loaded. **The way back if A's address step can't be made in time** |
| **C. Colour cells (on file)** | more colours on existing bitmap screens | the CPU still draws and scrolls the background |
| **D. The GIME's text mode with own characters** | small | 8 colours at most, no scrolling across by the dot, two colours in a cell |

A covers what the palette bank was meant for as well. Colour cells remain of use for bitmap programs.

## Tiles and the GIME's picture on the same line

Text or a bitmap in front of a tile layer would be useful, but it is **not in this proposal**. The GIME's own rows are read just in time, not a line ahead. A tile read in the way delays them, and a late one is a wrong dot. Calculated, the number of words would fit (40 and 62); the timing would have to be simulated. A later step, if wanted.

## Risks

1. **The address step.** It has to be ready with no clock lost. If not, B or one layer only.
2. **Timing margin,** as with everything new in the picture path.
3. **Existing games don't gain.** They have to be written for it, and XRoar can't run them.
4. **Not every tile height fits.** Tiles of 16 x 14 dots look square on a 4:3 monitor. Only 8 and 16 are proposed: other heights need a division for every line.
5. **Two large projects.** Sprites and tiles together are more than any enhanced mode so far. Each must be useful alone.

## If approved: suggested checks

- Tiles off: everything the same as before, and no bus change (requirement 8).
- Every dot against a picture worked out separately: both tile sizes, all map sizes, every X and Y scroll within a tile, wrapping at each edge, flips, palettes, transparent dots, one and two layers.
- 256, 320, 352 and 640 dots, 192 to 225 lines, 50 and 60 Hz, three speeds, with a program using memory all the time.
- First and last line: text, bitmap and wide rows below and above, and no line of border at the change.
- With sprites: each order of front and behind.
- Base variant passes all three timing option sets; full variant built and reported. Then a bare Tang.

## Steps, each its own change

1. ~~Do the reads fit?~~ Simulated 2026-12-31: yes, with the condition above. To be repeated with the real reader.
2. Function registers, and the copy of the settings from RAM (shared with the sprites).
3. **Trial: one layer, 8 x 8, 320 dots,** whole picture, scrolling. Simulation, timing build, bare Tang. **Stop here if the address step or the margin fails.**
4. First and last line; the other widths; 16 x 16 tiles; map sizes; flips.
5. Second layer.
6. Order with sprites. Line table.

## Decisions wanted

1. **Worth having?** My view: yes. For scrolling games it does more than any further sprite feature.
2. ~~Tiles or sprites first?~~ **Decided (owner, 2026-12-31):** full-border modes and setup menu as planned, then the sprite pointer trial, then the one-layer tile trial (step 3).
3. **Two layers, or one?** Suggested: design for two, build one first.
4. **8 palettes for each layer, with a "front" bit?** Or 16 palettes and no bit. Suggested: 8 and the bit.
5. **The line table?** Suggested: yes, last.
6. **Basic variant too?** Suggested: yes, if step 3 shows no loss of margin.

## Links to the other proposals

- **Sprites:** the settings block and its copy are shared. The sprites' scroll offset could follow layer A, so that one write moves both.
- **Function registers:** needed first.
- **Full border:** 352 dots take 45 tiles across at 8 x 8; the reads fit.
- **Setup menu:** both layers hidden while it is open.

## What this rests on

- **Simulated, 2026-12-31:** the reads for one and two layers, and the cost of late addresses. A reader that only asks for the words, not a tilemap: the pictures were not drawn.
- **Read in the source and docs of `dev`:** the wide rows' reader, row buffer, 256-entry palette, size and timing figures.
- **Calculated or estimated:** all other sizes and costs, and every row marked so.
- **Difference from the repo's bench setup:** CoCoTANG at 2b01dce, Verilator 5.020, and a dummy ROM, which the scripted CPU does not look at.
- **Untested:** everything proposed.

## Notes from the review (2026-12-31)

- **The simulation was run again here (2026-12-31):** the same figures to the clock, for one word at a time with 0, 1 and 2 clocks' delay.
- **Two layers at 352 dots,** only calculated below, simulated: 136 words, the last one in at 6317, 5357 and 5972 of 7296 clocks (0.89, 1.79 and 2.86 MHz). A full-border row needs it by about 6,980.
- **Longer memory reads first (decided):** they change the same reader, and a row of a 16 x 16 tile in 256 colours is then one read of four words. Simulated 2026-12-31: at least 102 such reads a line, scattered or not ([ENHANCED-MODES.md](../ENHANCED-MODES.md), "Possible experiment").
- The settings sit in the block of [sprites-load-list.md](sprites-load-list.md).
- Sprites, tiles and menu together could pass half of the full variant's logic (estimate). It fits; the margin gets harder to keep.
