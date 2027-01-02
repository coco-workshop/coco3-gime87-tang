# GIME-TANG: hardware sprites (proposal)

> **Status:** **Proposed, not agreed; steps 1 and 2 are built** (2027-01-01, see "The trial" at the end). Order (owner, 2026-12-31): after the full-border modes and the setup menu, first a trial with one sprite as a pointer. The load list is in [sprites-load-list.md](sprites-load-list.md).
> The text below is from before the work, less a few parts ([why](README.md)); the notes at the end say what has changed. [All proposals](README.md)

2026-12-31.

**State when written:** an idea to evaluate, nothing built.

Written against `dev` at [dc130fe](https://github.com/coco-workshop/coco3-gime87-tang/commit/dc130fe), from reading
[gime_beam_video.v](../../fpga/rtl/gime_beam_video.v),
[gime_beam_output.v](../../fpga/rtl/gime_beam_output.v),
[coco3_memory.v](../../fpga/rtl/coco3_memory.v),
[REGISTERS.md](../REGISTERS.md),
[ENHANCED-MODES.md](../ENHANCED-MODES.md) and
[VARIANTS.md](../VARIANTS.md).

## Summary

- **Question (owner):** can GIME-TANG have hardware sprites?
- **Answer:** from reading the core, yes, with no CPU cycles taken and no memory reads added while the picture is drawn.
- **Also a mouse pointer:** sprite 0, in 640-dot steps where the screen has them.
- **What:** 32 sprites of 16 x 16 or 32 x 32 dots, 15 colours each plus transparent, over any screen mode, text included.
- **How:** the program keeps a table of 256 bytes in ordinary RAM. Once a frame, outside the picture, the core copies it. The images sit in the FPGA's own memory.
- **Registers:** no new address. The few settings go in the function registers already reserved behind $FF89 and $FF8A.
- **Only while enhanced modes are on** ($FF8A bit 0). Otherwise GIME-TANG stays a GIME87.
- **Main risk:** timing margin. **Main limit:** only software written for GIME-TANG would use it.
- **First step suggested:** one sprite with a fixed image, a mouse pointer, after the first run in a CoCo.

## What a program gains

| Moving one 16 x 16 object in 16 colours | Screen bytes read or written by the CPU |
|---|---|
| In software | 128 to restore the background and 128 to draw, plus reads for the mask and to save the background |
| As a sprite | 4: its new X and Y in the table |

The background is never touched, so nothing has to be saved or restored, and one screen buffer can be enough where two are needed today.

## The sprites

| Property | Proposed |
|---|---|
| Number | 32, all of them on the same line if wanted |
| Size | 16 x 16 or 32 x 32, chosen for each sprite; each can be doubled in width, height or both, so up to 64 x 64 |
| Dot size | that of a 320-dot screen, in every mode; **fine** sprites have 640-dot dots and steps |
| Colours | 15 plus transparent, from one of 16 sprite palettes of 12-bit colours |
| Images | 128 of 16 x 16 loaded at a time, or 32 of 32 x 32, or a mixture |
| Flip | left-right and up-down |
| Order | sprite 0 in front, 31 at the back |
| Background | each sprite in front of it, or behind everything but colour 0 |
| Edges | cut off at the picture's edge; X and Y may be negative |

### The table: 32 entries of 8 bytes

| Byte | Use |
|---|---|
| 0-1 | X, signed 16 bits; 0 = left edge of the picture. In 320-dot steps, or 640-dot steps if fine |
| 2-3 | Y, signed 16 bits; 0 = first line of the picture |
| 4 | image, 0 to 127; bit 7 reserved, write 0 |
| 5 | bit 7 on, bit 6 behind the background, bit 5 flip up-down, bit 4 flip left-right, bits 3-0 palette |
| 6 | bit 7 fine, bit 6 32 x 32, bit 5 double width, bit 4 double height; bits 3-0 reserved, write 0 |
| 7 | reserved, write 0 |

X and Y are whole words so that `LDD`, `ADDD` and `STD` work on them directly. Eight bytes make the step from one sprite to the next simple.

### Fine sprites

- Byte 6 bit 7 set: dots half as wide, and X counts in 640-dot steps. A 16 x 16 image then covers the same place as 16 x 16 dots of a 640-dot screen.
- Set for each sprite, so fine and normal ones can be mixed, on any screen.
- **Down the picture nothing changes:** Y counts CoCo lines. In the 450-line modes a sprite moves two half lines at a time.

### Sizes

- **32 x 32:** four 16 x 16 images in a row, in the order top left, top right, bottom left, bottom right. The image number's two low bits are ignored, so a large image starts at a multiple of 4.
- **Double width and height:** every dot drawn twice across, or every row shown on two lines. No more image memory, but coarser dots.
- X and Y always give the top left corner. Flips turn the whole sprite, not each quarter.
- **Fine, 32 x 32 and doubling can be combined.** A fine sprite with double width is as wide as a normal one.

| Seen size | Image bytes | Clocks for 32 on one line | The same with collisions |
|---|---|---|---|
| 16 x 16 | 128 | about 1,200 | about 2,200 |
| 32 x 32, full detail | 512 | about 2,200 | about 4,300 |
| 32 x 32, doubled 16 x 16 | 128 | about 2,200 | about 4,300 |
| 64 x 64, doubled 32 x 32 | 512 | about 4,300 | **about 8,400: does not fit** |

A line has 7,296 clocks. All calculated, for sprites that are not fine. **With collisions, 32 of the largest on one line need a rule,** and it can't be simply running out of time: drawing goes back to front, so the front sprites would be the ones lost.

**Image memory is the real limit.** Eight 32 x 32 pictures of one character take 4K, a quarter of the 16K.

### Images and palettes in RAM

- **Image:** 128 bytes, 8 a row, two dots a byte with the left dot in the high half. That is the layout of a 16-colour screen, so existing graphics can be cut out of one. Colour 0 is transparent.
- **Palettes:** 16 x 16 colours of 2 bytes, `$0RGB`, 512 bytes in all. This is not the palette registers' bit order.

## A mouse pointer

Sprite 0 is always in front, so it can be the pointer over text and graphics alike.

- **Gain:** the program no longer saves, draws and restores what is under the pointer, nor hides it while drawing.
- **On 640-dot and 80-column screens** it should be a fine sprite: normal ones land only on every second dot.
- **Edges:** the picture cuts it off, so the tip can reach the last dot.
- **Not covered: reading the mouse.** It comes in through the joystick port, which the GIME socket does not see. The program reads it as now, and the pointer moves only as finely as that reading: 64 steps with the usual joystick routine, more with a high-resolution interface.
- **Existing programs** keep their own pointer. NitrOS-9 would need a change in its CoCo 3 windows.

## When the core reads the table

It copies the table **late, a few lines before the picture can open**, not when the picture ends. The program waits for the vertical border interrupt, updates the table, and sees the result in that same frame.

| 60 Hz, 1.79 MHz | From the picture's end to the copy | CPU cycles |
|---|---|---|
| 192 lines | about 36 lines | about 4,100 |
| 225 lines | about 20 lines | about 2,300 |
| 240 lines (full-border proposal) | about 14 lines | about 1,600 |

Calculated with the copy on the core's line 8. New X and Y for all 32 sprites would take roughly 1,000 cycles (estimated from instruction timings, not run). At 0.89 MHz there are half as many cycles, so 225 lines would be tight.

A program that needs longer keeps two tables and switches the table address when the new one is complete.

## Register use

None of this needs a new address. It would be the **first user of the function registers** that REGISTERS.md reserves (key $47 $46), so those have to be built first and the ID becomes $A4.

| Function (draft numbers) | Use |
|---|---|
| $20 | bit 7 sprites on; the rest reserved |
| $21, $22 | table address in the 8 MB / 256 |
| $23, $24 | load address / 256 |
| $25 | first image to load |
| $26 | write: number of images to load, starts the load; $FF loads the palettes. Read: 0 when finished |
| $28-$2B | later: which sprites touched another |
| $2C-$2E | pointer trial only: X high, X low, Y. Writing Y makes the new place count from the next frame |

- **Why not direct registers for each sprite:** the key is needed for every access, which is far too slow for movement. The table in RAM avoids that. The function registers are used at the start and when images change.
- **Addresses are physical,** not through the MMU, so changing a bank never disturbs the sprites.
- Reset clears $20, unless KEEP is set.

## Changes in the core

1. **Function registers,** as reserved. A change of its own, before any sprite work.
2. **Copying from RAM,** outside the picture, through the same reads the picture uses.
   - Standard rows read nothing there, so the time is free.
   - **Wide and 450-line rows do read there:** the source starts their read-ahead on every line, border included. On lines well inside the border those bytes are never shown, so the copy can go first. On the line before the picture opens it must not.
   - Refresh keeps its turn, as with the wide rows.
3. **Drawing a line ahead:** a new module goes through the 32 entries and draws the ones on the next line into a small line buffer, back to front. It uses only the FPGA's own memory.
4. **Mixing:** one new stage between `gime_beam_video` and `gime_beam_output`, choosing the sprite's colour or the picture's. The new stage delays colour, position and flags alike, so the picture should not move.
   - Sprite dots must also clear the PMODE 4 artifact mark, or that path would recolour them.
   - "Behind" needs one more signal from the picture path: whether the dot is colour 0 or, in text, background.

### Does it fit?

| Work | Needs | Has | Basis |
|---|---|---|---|
| Drawing 32 sprites on one line, 16 dots wide | about 1,200 clocks | 7,296 a line | calculated: 32 half dots and about 6 clocks to start each; larger sizes under "Sizes" |
| The same with collisions | about 2,200 clocks | 7,296 | estimate: two clocks a half dot |
| Copying the table | 64 words | 157 a line at worst | read limit simulated for the 640-byte rows |
| Loading palettes | 128 words | 157 a line | the same |
| Loading all 128 images | 4,096 words, up to 27 lines | 38 lines outside a 225-line picture, 23 outside 240 | calculated: one frame at 225 lines, two at 240 |

| Cost | Figure | Basis |
|---|---|---|
| Memory blocks | 11: images 8, table 1, palettes 1, line buffer 1 | counted from sizes, not compiled |
| 32 x 32 and doubling | no further block | the same images and line buffer; a little more logic |
| Fine sprites | no further block | two lines of up to 1,024 half dots, 9 bits each (colour, palette, behind), fill one block of 2,048 x 9 exactly; one more bit a dot would need a second |
| Total | about 21 of 46 | STATUS.md gives 10 in use; it does not say for which variant |
| Logic | roughly 500 to 1,000 LUTs, up to 5% | estimate; today 23% basic, 35% full |
| Timing | **unknown** | today's best files: 1.140 ns basic, 1.743 ns full |

The setup menu proposal estimates about 4 more blocks; both together would still fit.

## Further options, not decided

Thought of after the main design. None is counted in the figures above.

| Option | What for | Cost (estimate) | View |
|---|---|---|---|
| **Scroll offset:** one X and Y taken off every sprite, with a bit for each sprite to ignore it | scrolling games: sprites keep their place in the level, and one write moves them all with the background | small; 8 more table bytes, shared with the next | **include** |
| **Window:** first and last line where sprites may show | split screens: sprites can't stray into the text or status area | small | **include** |
| **Shadow colour:** one palette colour that darkens the picture instead of covering it | shadows, smoke, dimmed areas | small, but in the mixing stage, where margin matters | later, if the margin allows |
| **Linked sprites:** place counted from the sprite before | large figures from several sprites | small | leave out; 32 x 32 and the scroll offset cover most of it |
| **More image memory** | more animation | one block for each 2K | easy to change later |
| **Order other than by number** | games seen from above, where lower on the screen is in front | sorting in the core | leave out; the program can sort the table |
| **Free scaling, rotation, 256-colour sprites** | effects | large | leave out |

The offset and window could be a 33rd entry in the table: bytes 0-1 scroll X, 2-3 scroll Y, 4 first line, 5 last line, 6-7 reserved. The copy grows from 64 to 66 words. The bit to ignore the offset would be byte 6 bit 3.

## Alternatives considered

| Option | For | Against |
|---|---|---|
| **A. Table in RAM, images in the FPGA (proposed)** | no CPU cycles, nothing read during the picture, all sprites on one line | 11 memory blocks; 128 images at a time |
| **B. Images read from RAM for every line** | thousands of images | up to 64 more words a line; does not fit beside 640-byte rows |
| **C. Sprite registers at their own addresses** | quick single writes | needs addresses the owner wants kept free |
| **D. A block copier (DMA) instead** | also scrolls, fills and draws backgrounds | competes with the CPU and picture for memory; background still has to be restored |
| **E. Colour cells or a tilemap first** | already on file; helps backgrounds | does not move single objects |

A and E go well together: a tilemap could take its settings through the same function registers.

## Risks

1. **Timing margin.** Space is plentiful, margin is not. Drawing works a line ahead and can be spread over many clocks. The new mixing stage has 8 clocks a dot. The memory blocks may still push other parts further apart.
2. **The shared memory reads.** The copy must not make any picture read late, above all when the picture opens.
3. **Programs that hold the border open** (the full-border trick) have no time outside the picture. The table copy should then give way to the picture and take what is left.
4. **A table updated too late** shows a mixture of old and new positions for one frame.
5. **Small audience.** No existing program gains anything, and XRoar can't run it. Software could only be tried in our simulation or on a Tang.

## If approved: suggested checks

- Sprites off: every still, raster program and enhanced screen the same as before, and no bus change (requirement 8).
- Sprites on: every dot against a picture worked out separately, over all row lengths and colour depths, text and CoCo 1/2 modes, at three speeds, 50 and 60 Hz, 192 to 225 lines and 450-line modes.
- Fine and normal sprites side by side, odd and even X, over 320- and 640-dot screens.
- Both sizes with every mix of doubling, fine and flips.
- All 32 on one line, all in one place, each flip, every edge, negative positions, front and behind.
- Table copy and image load under a program that uses memory all the time: no late picture read, no longer CPU cycle, refresh kept up.
- Base variant passes all three timing option sets; full variant built and reported.
- Then test screens on a bare Tang. Way back: `dev` dc130fe, or the known-good commit when work starts.

## Steps, each its own change

1. Function registers.
2. **Trial: a mouse pointer.** One fine sprite, its image fixed in the FPGA, its place set through $2C-$2E, drawn through the real line buffer and mixing stage. Simulation, timing build, then a bare Tang. **Stop here if the margin suffers.**
3. The table from RAM, 8 sprites, images still fixed. The trial's registers go.
4. Images and palettes from RAM, 32 sprites. The 8 image blocks come in here, so **judge the margin again.**
5. Flips, "behind", 32 x 32 and doubling.
6. Collisions, if still wanted.

## Decisions wanted

1. **Worth having at all,** given that only new software would use it? My view: yes as an option, but behind the first run in a CoCo and the setup menu.
2. **32 sprites, of 16 x 16 and 32 x 32?** Suggested: yes. 64 looks possible in drawing time (about 2,400 clocks), but the program has to move them too.
3. **15 colours with own palettes?** Suggested: yes. It keeps the screen's palette free, for one memory block.
4. **Cut off at the picture's edge, or drawn over the border too?** Suggested: at the edge.
5. **Collisions?** Suggested: leave for last. Comparing positions in software is often enough.
6. **If only the pointer is wanted,** stop after step 2 and keep its three registers? It would cost far less than the rest. Suggested: decide when the trial is on the monitor.
7. **Scroll offset and window?** Suggested: both. They should be settled before the table's layout is fixed.
8. **Both variants, or full only?** Suggested: basic too, if step 2 shows no loss of margin.

## Links to the other proposals

- **Function registers:** needed first.
- **Full border:** X 0 is the left edge of whichever picture is shown, so sprites would work there unchanged.
- **Setup menu:** sprites must be hidden while the menu is open.

## What this rests on

- **Read in the source:** the picture path, where the mixing stage would go, read-ahead during the border, the artifact mark.
- **Read in the repo docs:** logic, memory block and timing figures, reserved function registers.
- **Simulated earlier (ENHANCED-MODES.md):** 157 words a line as the worst read limit.
- **Calculated or estimated:** all drawing, copying, size and CPU cycle figures.
- **General knowledge, not checked here:** the 64 steps of the usual joystick reading.
- **Untested:** everything proposed.

## Notes from the review (2026-12-31)

- The layout in RAM is the one in sprites-load-list.md, shared with the tiles; settled before step 3. Functions $23-$25 go.
- The ID $A4 goes to the full-border modes, so the function registers get the next number.
- Size and timing now (`dev` dc130fe): 27 % of the logic basic, 40 % full; best files 1.453 and 0.778 ns.
- With 240 lines about 115 of the 128 images can be loaded in one frame (calculated).
- In 450 and 480 lines the picture path carries two colours a dot, one for each row; the mixing stage has to treat both.

## The trial (step 2, 2027-01-01)

Built on branch `sprites`: [gime_sprites.v](../../fpga/rtl/gime_sprites.v), one fine sprite of 16 x 16 dots with a fixed image, a white arrow with a black edge ([mkpointer.py](../../fpga/menu/mkpointer.py)). It goes through the parts
32 sprites would use: a buffer of two lines, 9 bits a dot, drawn a line ahead, and the mixing stage between the beam and HDMI. Registers: $20 and $2C-$2E in [REGISTERS.md](../REGISTERS.md). It shows only while the enhanced modes are on.

- **Simulated, every dot** (`sim/beam/pointer.py`): 792 screens, 22 kinds of screen from CoCo text to 704 x 480, 18 places each, over all edges, at three speeds, with and without a busy memory: each is the screen without the
  pointer with the pointer laid over it. 0 wrong, no late picture read.
- **Simulated, moving** (`sim/sprites_move.sh`, the module alone): 3,000 frames, 11,308 moves at any moment: every frame shows one whole pointer. A version made to tear on purpose was found out.
- **Timing (Gowin, ten builds):** none fails. Best files 1.502 ns base and 1.131 full (1.465 and 1.273 without it); least of the six sign-off builds 0.313 ns (0.316 without it). The first try failed by 0.14 ns on S0-S2, which then
  got a copy of one address register of their own.
- **Cost:** one memory block (12 of 46 now in use), about 215 LUTs and 184 flip-flops.
- **Bare Tang 3 (2027-01-01):** very smooth on all four screens of `SET=pointer` (owner, by eye).
- **Not run yet** in a CoCo.
