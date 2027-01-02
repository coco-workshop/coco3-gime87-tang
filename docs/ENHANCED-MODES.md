# Enhanced modes: specification draft (2026-12-28)

Part of the basic variant (`docs/VARIANTS.md`). **Draft. A prototype of sections 2 (rows up to
320 bytes) and 3 runs in the core (`dev`): "Prototype" below. Its test screens are right on a bare Tang (2026-12-28); it has not run in a CoCo. What is decided and
what is open is under "Decisions".** Written in our own words; no text, tables or code are copied from the sources below.

## Where the definition comes from
- **Main source:** Gary Becker, *CoCo3FPGA Users Guide for Version 5.0* (October 2024), in the CoCo3FPGA group's files
  on groups.io (members only; not redistributed here). Gary Becker co-designed the GIME-X; the guide treats the
  GIME-X and CoCo3FPGA as one register set (its version byte has a bit that says which of the two a machine is) and
  sets its 2.86 MHz speed to match the GIME-X. It is the designer's documentation, **not verified on any hardware by
  us**, and no GIME-X is available to check against.
- **The GIME-X itself has less than that guide describes (found 2026-12-30):** see "GIME-X and CoCo3FPGA are not the same" below. Where this page says "the guide", it means
  CoCo3FPGA 5.0.
- **Earlier versions differ:** the 4.1 guide (2017) took the 256-colour palette entry number at $FF7E; 5.0 moved it to
  $FFE0. The MiSTer port of CoCo3FPGA still uses $FF7E and adds its own turbo codes. We follow 5.0.
- **Default colours differ too:** the 4.1 guide and its colour chart (2016) use the 64 GIME colours at four brightness levels (bits 7-6; levels
  0-3 times 2, 3, 4 or 5, read from the chart: every one of the 256 fits). 5.0 replaced them. The chart is not for 5.0.
- **Second source for details the guide leaves out:** the MiSTer port's code (`rtl/coco3fpga.sv`, read 2026-12-28; nothing copied). A port by
  others, so a hint about the original, not proof.
- **The GIME-Z** has turbo and 2 MB but no enhanced video modes that we could find; our turbo already follows it.
- **Software that uses these modes:** only a few demo programs for the CoCo3FPGA board (2015-2017), none public.
  NitrOS-9 never gained a driver for them.

## GIME-X and CoCo3FPGA are not the same (2026-12-30)
Read, not verified on hardware. GIME-X: its hardware designer's page (Ed, "Zippster", thezippsterzone.com, 2019-2020) and an undated CoCo / GIME / GIME-X register reference
(macmess.org). CoCo3FPGA: the 5.0 guide and the 4.1 source code. "Not stated" = the sources don't say; "probably" = our reading of them.

| | GIME-TANG | GIME-X | CoCo3FPGA |
|---|---|---|---|
| 256 colours, 64 to 160 dots | yes | probably | yes |
| 256 colours, 256 dots | yes | probably | yes |
| 256 colours, 320 dots | yes | yes | yes |
| 256 colours, 512 dots | yes | not stated | yes |
| 256 colours, 640 dots | yes, up to 225 lines | yes, 112 lines; other heights, and how it is selected, not stated | yes, up to 225 lines |
| 16 colours, 512 dots | yes | probably | yes |
| 16 colours, 640 dots | yes | yes | yes |
| 210 lines ($FF99 bits 6-5 = 10) | yes | yes (VCC's author compared it with a real one) | yes |
| 450 lines ($FF99 bit 7), text, and graphics rows of up to 320 bytes | yes, HDMI only | not stated; the reference has bit 7 unused | yes |
| 450 lines, 256 colours, 512 and 640 dots | not built ("Possible experiment", below) | not stated | yes |
| Semigraphics 8, 12 and 24 | yes | yes | yes |
| Semigraphics 6 | yes, bit 3 of $FF8A | not stated | yes, a board switch |
| Full border, 352 and 704 dots, 240 and 480 lines | yes | not stated | not stated |
| Text with the full border, 88 x 60, 88 x 30 and 44 x 30 | yes | not stated | not stated |
| Colours to choose from | 4096 (12 bits) | 512 (9 bits) | 4096 (12 bits) |

So of the modes known to be on a GIME-X, 640 x 112 in 256 colours is the only one not here as such; 640 dots in 256 colours at 192 lines and more is.
The others not built are CoCo3FPGA's.

## Rules for GIME-TANG
- Requirement 8 stands: with the enhanced modes off, the bus, interrupts and picture are cycle-exact with a GIME87.
- An enhanced feature may only change timing or the picture while a program has switched it on.
- Our own Verilog, written from the behaviour described here (GPL-3.0-or-later). Our own test programs.

## Features

### 1. 2.86 MHz turbo (done)
Select 1.79 MHz, then write $5A to $FFD9. Already built (`fpga/README.md`), matched to our GIME-Z measurement. **$5A is confirmed on a GIME-Z and is the only value we use.**

$5A is right for the GIME-X too: the author of VCC's GIME-X emulation (VCCE/VCC pull request 634) tried both on a real one, and $5A gave turbo while $A5 did not (his
measurement, read in extracts 2026-12-30). The register reference above and the MiSTer port, which say $A5, are wrong about the GIME-X.

### 2. 256-colour graphics
- **Selected by** CRES = 11 in $FF99 (bits 1-0), the combination the GIME87 leaves undefined. One byte per pixel.
- **Row length:** $FF98 bit 6 (unused on a GIME87) becomes a fourth row-length bit. With it clear, rows are the
  GIME87's 16 to 160 bytes; with it set, the same three $FF99 bits (4-2) give 256, 320, 512 or 640 bytes. So 320 x 225
  and 640 x 225 with one byte per pixel become possible.
- **The same rows in 16 colours:** CRES = 10 with $FF98 bit 6 gives two dots a byte, so 256 bytes are 512 dots and 320 bytes are 640. The guide does not
  spell this out; the MiSTer port's code sets the row length and the colour depth apart from each other, and the GIME-X's co-designer has shown 640 x 225 in 16 colours.
- **Colours (CRES = 11):** each pixel byte picks one of 256 palette entries, each 12 bits (4 bits per red, green and blue).
- **Power-up palette:** as 5.0: the common 8-bit colour layout (3 bits red, 3 green, 2 blue), not the 4.1 set, which a program can load
  itself. How the 3- and 2-bit values are widened to 4 bits is not stated in the guide or the code read. **Our choice, not known to match:** an even
  spread, red and green 0 2 4 6 9 11 13 15, blue 0 5 10 15.
- **Changing an entry:** put the colour in palette register 0, then write the entry number (0-255) to $FFE0; the colour
  is copied into that entry.
- **Memory:** 640 x 225 at one byte per pixel is 144,000 bytes per screen.

### 3. 12-bit palette registers
The 16 GIME palette registers ($FFB0-$FFBF) widen to 12 bits, 4 per colour. A normal write sets the usual 2 bits per
colour and copies the same value into the 2 extra low bits, so GIME software sees no change. A write with bit 7 set
sets only the 2 extra low bits of each colour. Not stated in the guide, taken from the MiSTer port: the low bits come in the same order as a
normal palette write (R G B R G B), and the border register $FF9A widens the same way. That port tests bit 7 alone, and so does a real GIME-X
(VCC's author, measured). So do we since 2026-12-30; before, bits 7-6 had to be 10. A GIME-X takes only data bits 5-3 from that write, 9 bits in all; ours takes bits 5-0. A program
that writes 0 in bits 2-0 gets colours up to 1/15 darker than full. A normal write gives the GIME87's colour here, on a GIME-X a slightly darker one.
A GIME87 keeps no such bits, so this write, like the modes, works only while the enhanced modes are unlocked.

On HDMI all 12 bits show. On a future RGB output only the GIME's 2 bits per colour would.

### 4. Double vertical resolution (HDMI only)
$FF99 bit 7 (unused on a GIME87) gives each CoCo line's two passes on HDMI a row of their own, so 225 lines become 450. A CoCo RGB monitor cannot show it. **Built 2026-12-30** for CoCo 3
graphics. As in CoCo3FPGA everything down the picture then counts twice as fast: 384, 398 or 450 lines, and the lines per row in $FF98 and the first row's start in $FF9C are such half lines.
- **Included:** every row of up to 320 bytes, in 2, 4, 16 and 256 colours, so up to 640 dots in 16 and 320 dots in 256 colours, at every CPU speed.
- **Left out (owner, 2026-12-30): 256 colours in 512 and 640 dots.** They need 256 and 320 memory reads a line. The memory gives about 312 at 0.89 MHz (calculated from the simulation), 196 at 1.79 and 164 at
  2.86 at worst. It would take 8 bytes a read instead of 4, a change to the memory controller every mode depends on. CoCo3FPGA has them.
- **Also without it:** 160 bytes in 2 colours (1280 dots). There the bit does nothing.
- **Text with 450 lines, built 2026-12-31:** CoCo 3 text in 32, 40, 64 and 80 columns, with and without attributes, letters half as high, as in CoCo3FPGA. $FF98 = 4 (9 lines a row) with
  $FF99 = $F5 is 80 x 50 with attributes, 8,000 bytes; 8 lines a row ($FF98 = 3) gives 56 rows. The letters are the GIME87's; blink and underline work. Each place on a line needs a
  letter from two rows, so there is a second copy of the font (one more memory block) that is read for one row, then for the other. The GIME87's own letter path is untouched.
- Changing it partway down the picture: one line in the border colour at each change, and the picture goes on with the right row.

### 4b. 210 lines
**Built 2026-12-31.** $FF99 bits 6-5 = 10, in graphics and text, with every row length; 420 lines with bit 7. The guides do not mention it; the place is from the source code of the MiSTer port
(`rtl/Mister_Video.v`, read, nothing copied): the picture starts 8 lines before and ends 10 after that of 192 lines, raster lines 35 to 244 where 192 is 43 to 234. The vertical border interrupt
follows its end, as with the other heights. At 50 Hz, which that code does not have, it is 27 lines lower, as 192 lines on a GIME87: **our choice.** A GIME-X has 210 lines too; where it puts them we have not seen.

On a GIME87 the setting starts and ends no picture: set in the border the border stays, set in the picture the picture goes on. A program can use that to open the border. It stays so while locked
and in the CoCo 1/2 modes. **Unlocked, a program that relies on it gets 210 lines instead;** we know of none.

### 5. The missing semigraphics modes
**SG8, SG12 and SG24,** as on the CoCo 1 and 2 (the GIME87 has only SG4). **Built 2026-12-30**: with the CoCo 1/2 text screen, the SAM's V bits 010, 100 and
110 give a new row of 32 bytes every 3, 2 or 1 lines; everything else is SG4, and letters show in all of them, as the guide says. V 001, 011, 101 and 111 stay as on a GIME87. 

**SG6. Built 2026-12-31** (owner). 64 x 48 blocks on the CoCo 1/2 text screen, for programs made for a CoCo 1 or 2 that use it. A CoCo 1 or 2 selects it with $FF22 bit 4; the GIME87 took that bit
for its lower-case letters and has no SG6. So it needs a switch of its own: **bit 3 of $FF8A.** While that is set and $FF22 bit 4 is on, a byte from $80 up is six blocks, two across and three
down:

| Bits | Meaning |
|---|---|
| 7 | 1 |
| 6 | the colour: palette 2 or 3, or 6 or 7 with $FF22 bit 3 (blue and red, or magenta and orange, in BASIC's colours) |
| 5-4, 3-2, 1-0 | the top, middle and bottom pair of blocks, left and right; 0 = palette 8, black, as in SG4 |

A byte below $80 stays a letter, lower case too: CoCo3FPGA does the same, with a switch on its board. On a CoCo 1 or 2 no letters show in SG6. Bit 3 does not need bit 0. Off, at power-up and after a
reset without KEEP, all is a GIME87's. The colours and the order of the blocks are from the MiSTer port's code (read, nothing copied); no CoCo 1 or 2 was compared.
Only one bit in $FF22 is looked at, so **with bit 3 of $FF8A left on, a program that uses lower case and blocks on one screen shows SG6 blocks where it means SG4's:** set it for the program that needs it.

### 6. Memory window ($FFE1-$FFE9)
**Built 2026-12-31** (owner: this range may be used for what the GIME-X and CoCo3FPGA have there). While bit 0 of $FF8A is set, any byte of the 8 MB can be read and written without the MMU:

| Address | What it is |
|---|---|
| $FFE1, $FFE2, $FFE3 | write address, high, middle and low byte (23 bits; bit 7 of $FFE1 reads 0) |
| $FFE4, $FFE5, $FFE6 | read address, the same way |
| $FFE7 | bit 0 = add 1 to the write address after each write, bit 1 = add 1 to the read address after each read |
| $FFE8, $FFE9 | the data. Either one reads or writes one byte at the address, so LDD and STD move two bytes one after the other when the address counts up |

- The address is the RAM's own: MMU page x 8192 plus the byte. Page $38 starts at $070000.
- $FFE0-$FFE7 read back what was written, the addresses as they have counted on; $FFE0 is the last palette entry number written. A reset clears them all.
- Everything here acts at the end of the cycle, and the RAM access is one like any other, at any CPU speed, so no other cycle changes.
- Off, reads give the ROM's bytes and writes do nothing, as on a GIME87. On, the ROM is taken off the bus for $FFE0-$FFE9; $FFEA-$FFEE stay the ROM's.

From three sources that agree: the CoCo3FPGA 5.0 guide, the MiSTer port's code and VCC's GIME-X code (read, nothing copied); not compared with a real GIME-X. A GIME-X has 21 address bits, CoCo3FPGA 23.
**Not known:** what 16-bit accesses do there with counting off. Here both bytes then go to, or come from, the one address.

### 7. Version byte ($FFEF)
Built (owner, 2026-12-30): **while unlocked, $FFEF reads $21, as a GIME-X.** With bit 0 of $FF8A set, programs made for the GIME-X should run unchanged as far as we have its features, so
GIME-TANG answers as one.

**The value is not settled (found 2026-12-31).** Our sources disagree, and we have no GIME-X to ask:

| Source | $FFEF |
|---|---|
| Discussion of VCC's pull request 634 (read in extracts 2026-12-30, not seen again since) | $21, measured on a real GIME-X by the author of VCC's GIME-X emulation |
| VCC's code, in that pull request and in its main branch (`gimex.cpp`, read 2026-12-31) | $43: major version in bits 7-6, minor in bits 5-0, "1.03" |
| CoCo3FPGA 5.0 guide | its own: major version in bits 7-4, minor in bits 3-0; $FFEE lists its features |
| MiSTer port's code | build information, another byte at each read; version constant $51 |

It may also differ between versions of the GIME-X. `PRINT PEEK(&HFFEF)` on a real one would tell: 33 is $21, 67 is $43. Until then it stays $21.

Locked, and at $FFEE always, a read gives the ROM's byte as on a GIME87. In the unlocked read the ROM is taken off the bus (S0-S2 = 7), or two chips would drive it.
A program that insists on a CoCo3FPGA is not served. GIME-TANG's own identification stays at $FF8A.

### 8. Enhanced text font ($FF8A bit 2)
**Built 2026-12-31** (owner; ours, neither the GIME-X nor CoCo3FPGA has it as far as we know). While bit 2 of $FF8A is set, CoCo 3 text uses all eight bits of the character byte and shows
256 characters of 8 x 8 dots, line graphics among them. Off, at power-up and after a reset without KEEP, text is a GIME87's, which ignores bit 7. It does not need bit 0; for 450 lines
both have to be on (write 5). The CoCo 1/2 text screen, semigraphics and graphics are not touched. Colours, blink, underline, both scrolls and all widths work as before.

![The 256 characters](img/enhanced-font.png)

| Codes | Characters |
|---|---|
| $00-$1F | as the GIME87: accented letters |
| $20-$7F | ASCII. As the GIME87, but $5E is `^` (was an up arrow), $5F `_` (was a left arrow) and $60 a backtick (was `^`). $7F stays a second `_` |
| $80-$83 | arrows: up, left (the GIME87's two), right, down |
| $84-$87 | round corners for the single lines: `╭` `╮` `╯` `╰` |
| $88-$95 | triangles up, down, left, right; bullet, ring; tick, cross; box empty, chosen; spade, heart, diamond, club |
| $96-$9F | quarter blocks. With $DB-$DF and the blank every character is a grid of 2 x 2 |
| $A0-$A5, $A6-$AB | bars of 1, 2, 3, 5, 6, 7 eighths: up from the bottom; right from the left. $DC and $DD are the halves |
| $AC-$AF | copyright, Enter key, music note, ellipsis |
| $B0-$DF | shades, line graphics and blocks at their IBM PC (code page 437) codes |
| $E0-$FF | Greek and maths at their PC codes; $FF blank |

- **Rows of 9 to 11 lines:** what has to join the row below ($84-$87, $96-$AB, $B0-$DF, $F4, $F5) goes on there: the shades with their lines 6 and 7 in turn, the others with line 7. The
  other characters are blank there, as on a GIME87. So the lower half block is then taller than the upper.
- **BASIC:** `PRINT CHR$(196)` in WIDTH 80 stores 196 unchanged (tried in XRoar with the CoCo 3's ROM). `^` shows as `^` and is still "to the power of".
- **A program that leaves bit 7 set** in character bytes shows other characters with the font on.
- **In the core:** the second font memory, there for 450-line text, holds the 256 characters; the GIME87's 128 are among them. The GIME87's own letter path is unchanged, and the choice falls after
  it. The shapes are in `fpga/font/glyphs.txt`, drawn for this project; `mkfont.py` beside it makes the core's file.

### 9. Reading the registers back
**Built 2026-12-31** (owner). While bit 0 of $FF8A is set, $FF90, $FF91, $FF94, $FF95 and $FF98-$FF9F read what was last written, as on a GIME-X, so that a program can save the video settings and put
them back. $FF94 gives its four bits; $FF92 and $FF93 stay the interrupt flags; $FF96 and $FF97 give the byte left on the bus; a palette register gives its 6 bits with bits 7-6 at 0. After a
reset all read 0 until written. What was written while the bit was off is there too. From VCC's source code (`GimeRead`), which its author checked on a real GIME-X; not checked by us.
**Ours:** a write that sets only the extra colour bits (bit 7, palette and border) is not what is read back, so that writing a saved value again gives the colour and not the extra bits.
Off, a read gives the byte of the cycle before, as on a GIME87.

### 10. Full border
**Built 2026-12-31** (owner; ours, no GIME-X or CoCo3FPGA is known to have it). A picture over the border area: 352 or 704 dots across and 240 lines down, all the lines HDMI shows, with 4 dots (of 352) of
border left on each side. The CPU does nothing for it. On a real 1987 GIME a program can open the side borders by switching $FF99 twice in every line, at a price: the CPU is tied to each line, rows are
stored turned, and there is junk at the left edge (gime-die, `hwtest/overscan`).

| Mode | Bytes per row | Screen | $FF98 | $FF99 |
|---|---|---|---|---|
| 352 x 240, 4 colours | 88 | 21,120 | $C0 | $59 |
| 352 x 240, 16 colours | 176 | 42,240 | $C0 | $52 |
| 352 x 240, 256 colours | 352 | 84,480 | $C0 | $57 |
| 704 x 240, 2 colours | 88 | 21,120 | $C0 | $58 |
| 704 x 240, 4 colours | 176 | 42,240 | $C0 | $51 |
| 704 x 240, 16 colours | 352 | 84,480 | $C0 | $56 |
| 704 x 240, 256 colours (2027-01-01) | 704 | 168,960 | $C0 | $5F |
| 176 x 240, 256 colours | 176 | 42,240 | $C0 | $53 |
| 352 x 480, 16 colours | 176 | 84,480 | $C0 | $D2 |
| 704 x 480, 4 colours | 176 | 84,480 | $C0 | $D1 |
| 704 x 480, 16 colours (2027-01-01) | 352 | 168,960 | $C0 | $D6 |
| 352 x 480, 256 colours (2027-01-01) | 352 | 168,960 | $C0 | $D7 |
| Text 88 x 60, with attributes; without | 176; 88 | 10,560; 5,280 | $43 | $D1; $D0 |
| Text 88 x 30, with attributes; without | 176; 88 | 5,280; 2,640 | $43 | $51; $50 |
| Text 44 x 30, with attributes; without | 88; 48 | 2,640; 1,440 | $43 | $41; $40 |

- **How they are chosen:** $FF98 bits 7 and 6 with $FF99 bits 4-2, while unlocked: 100 = 176 bytes a row (CRES 01, 10, 11), 101 = 352 (CRES 10, 11), 110 = 88 (CRES 00, 01). On a GIME87, and here with any
  other CRES, bit 6 does nothing with these.
- **Text (2026-12-31):** $FF98 bit 6 without bit 7, and $FF99 bit 2 = 0: 88 columns with bit 4, 44 without, where a GIME87 has 64 and 32. With bit 2 = 1 (40 and 80 columns), or locked, bit 6 does nothing in text.
  Both fonts, attributes, underline and blink as in the other widths. 9, 10 and 11 lines a row (the other values of $FF98 bits 2-0) give 26, 24 and 21 whole rows in 240 lines. 44 columns without
  attributes take 48 bytes a row, the last 4 not shown, since a row starts on a multiple of 8 bytes. 44 x 60 works too ($C1, $C0).
- **480 lines:** $FF99 bit 7, as for 450 lines, with rows of 88 and 176 bytes in any of their colours. With 352 too (2027-01-01): both rows of a line are then read four words at a time, and $FF9F bit 7 does nothing in them (our choice; with 240 lines it does). With 704 bytes bit 7 does nothing.
- **Height:** $FF99 bits 6-5 = 10 is 240 lines with these rows (raster lines 17 to 256 at 60 Hz, 44 to 283 at 50 Hz) and 210 with all others. 192, 199 and 225 lines work too.
- **Why 352 and not 360:** the start address counts in steps of 8 bytes; a row of 360 dots has 180.
- **Rows** are read a line ahead like the other wide ones: changes of mode and $FF9F act as there. With $FF9F bit 7 rows are 256 bytes apart, so a ring for scrolling: with 88- and 176-byte rows; 352 don't fit.
- **Interrupts:** HBORD comes at the picture's new right edge, 32 fine dots (2.2 us) after that of 320 dots; VBORD after line 240. At 60 Hz only 23 lines are left outside the picture, 38 with 225 lines.
- **704 dots in 256 colours (2027-01-01):** rows of 704 bytes, read four words (16 bytes) at a time, the first mode to do so; all others read as before. In turbo such a read may start up to three clocks less late, and no CPU cycle gets longer. $FF99 bit 7 does nothing with these rows, nor does $FF9F bit 7: no ring of 256 bytes (our choice). The offset in $FF9F bits 0-6 works.
- **Planned (owner, 2027-01-01):** 704 x 480 in 256 colours ($DF), with 640 x 450 in 256: both need a row buffer twice as large. CALCULATED: 704 x 480 takes about 90 reads of four words a line of the 102 there are at 1.79 MHz at worst, the tightest of all; a picture is 337,920 bytes. To be simulated before it is promised.
- **How a program tests for them:** the identification byte of $FF8A is $A4 or more ([REGISTERS.md](REGISTERS.md)).

## Decisions
**Decided (owner, 2026-12-28)**
1. **Locked until switched on.** All of this is off at power-up, and GIME-TANG is then a GIME87 (requirement 8). A program unlocks it first. A program
   written for the GIME-X needs that extra step, for example a small loader. Measured on a GIME87 (GUNDEF, GUNDEF2, 2026-12-17): $FF98 bit 6 and
   $FF99 bit 7 do nothing, CRES = 11 shows palette 0 over the whole picture area; the core does the same while locked.
2. **256 colours and the 12-bit palette first** (sections 2 and 3). Sections 4 to 7 wait until something needs them.
3. **The lock:** bit 0 of the $FF8A setting byte (`REGISTERS.md`), off at power-up. Unlike the device bits it also goes off with the CoCo's reset
   button, so that a reset gives a plain GIME87, unless bit 1 (KEEP, 2026-12-30) is set too: then the byte stays until power-off.


## Steps, each built, simulated and checked before the next
1. ~~Measure what a GIME87 does with CRES = 11, $FF98 bit 6 and $FF99 bit 7.~~ Done 2026-12-17 (GUNDEF, GUNDEF2 in `fpga/test/gtiming/README.md`);
   the core matches.
2. After the basic variant has run in a CoCo: the lock, 256-colour mode up to 160 bytes per row, palette RAM and $FFE0; 12-bit palette registers.
3. Rows of 256-640 bytes: the video fetch has to read up to four times what it reads now (640 bytes per line) while CPU
   cycles stay exact. The main engineering risk; simulate the SDRAM schedule first.
4. Later, if wanted: semigraphics modes, memory window, double vertical.
5. Timing sign-off as usual (base variant, three option sets) and the picture regressions.

## Prototype (2026-12-28; simulation and a bare Tang)
Built: the lock, 256 colours with rows of 16 to 320 bytes, the 256-entry palette with $FFE0, 12-bit palette registers and border.
`ENABLE_ENHANCED=0` leaves all of it out. Since 2026-12-29 also 16 colours in rows of 256 and 320 bytes (512 and 640 dots). Since 2026-12-30 semigraphics 8, 12 and 24, and 256 colours in rows of 512 and 640 bytes (512 and 640 dots), and 450 lines. Since 2026-12-31 210 lines, 450 lines in text, the enhanced text font, the registers read back, the memory window and SG6.
$FF98 bit 6 does nothing with 512 and 640 bytes in 16 colours, nor in 2 and 4 colours.

| Check | Result |
|---|---|
| New modes on HDMI, every dot in 24-bit colour against this specification (`fpga/sim/beam/enhanced.py`): 86 screens, 38 of them with rows of 256 and 320 bytes, at the three speeds | all the same, no late memory read |
| 16 colours in 512 and 640 dots, the same way (2026-12-29): 41 screens, at three speeds, heights, lines per row, scrolling, 12-bit colours, and switching to and from other modes; and 15 settings where bit 6 must change nothing, locked and unlocked | all right, no late memory read; right on a bare Tang (2026-12-30) |
| Semigraphics 8, 12 and 24 (`fpga/sim/beam/semi.py`, 2026-12-30): each picture equal, dot for dot, to SG4 screens cut into strips, at three speeds, both colour sets, lower case, 192, 199 and 225 lines, and with a program writing all the time; the other V settings and the locked core unchanged | 54 checks, all right; no CoCo 1 or 2 was compared; right on a bare Tang (2026-12-30) |
| Semigraphics 6 (`fpga/sim/beam/semi6.py`, 2026-12-31): each picture equal, dot for dot, to three SG4 screens with SG6's blocks and colours cut into strips, at three speeds, both colour sets, 192, 199 and 225 lines, alone and with the other bits of $FF8A on, and with a program writing all the time; off, without $FF22 bit 4, and in graphics unchanged | 30 checks, all right; no CoCo 1 or 2 was compared; right on a bare Tang (Tang 3, 2026-12-31) |
| 256 colours in 512 dots, the same way (2026-12-30): 27 screens of the 156 now in `enhanced.py`, at three speeds, 192 and 225 lines, lines per row, scrolling, switching to and from other rows, locked, and with a program writing all the time | all 156 right, no late memory read; right on a bare Tang (2026-12-30) |
| 256 colours in 640 dots, the same way (2026-12-30): 33 of the 190 runs now in `enhanced.py`, as for 512 | all 190 right, no late memory read; right on a bare Tang (2026-12-30) |
| 450 lines, both rows of every line (2026-12-30): 120 of the 310 runs now in `enhanced.py`: every row length and number of colours, heights, lines per row, scrolling, $FF9C, three speeds, to and from other modes, locked | all 310 right, no late memory read; two of these screens right on a bare Tang (2026-12-30) |
| Text with 450 lines (2026-12-31): 40 screens and 6 more with a program writing all the time, against pictures worked out from RAM and the font: every width, 8 to 11 lines a row, 384 to 450 lines, both scrolls, three speeds, 12-bit colours, to and from other modes, locked; blink in both states. The same rule gives the GIME87's own text screens (16) | all right, no late memory read; right on a bare Tang (Tang 3, 2026-12-31) |
| Enhanced font (2026-12-31): 54 screens against pictures worked out from RAM and the glyphs: every width, with and without attributes, 8 to 11 lines a row, 192 to 450 lines, both scrolls, three speeds, switched on and off, with and without bit 0; graphics and the CoCo 1/2 text screen unchanged by it | all right, no late memory read; right on a bare Tang (Tang 3, 2026-12-31) |
| 210 lines (2026-12-31): 71 more runs in `enhanced.py`: graphics in 2 to 256 colours, rows of 80 to 640 bytes, 420 lines, lines per row, three speeds, to and from other heights, with a program writing all the time; text and 50 Hz against the 225-line screen. The border interrupt against 192 lines at 60 and 50 Hz (`regs.py height210`). Locked: `programs.py`, `regs.py heights` | all right, no late memory read; right on a bare Tang (Tang 3, 2026-12-31) |
| Memory window (`fpga/sim/bfm_window.v`, 2026-12-31), at the three speeds: 16 bytes written and 16 read in consecutive cycles, counting and not; each against the same RAM through the MMU, straight after the other; counting across 64 KB and from the last byte of 8 MB to the first; the registers read back; off, and at $FFEA-$FFEE, the ROM's bytes and no RAM write; after the reset button | 22 checks, all right; right on a bare Tang (Tang 3, 2026-12-31) |
| Full border (`fpga/sim/beam/border.py`, 2026-12-31): 268 runs, every dot, at the three speeds: all rows and colours, 192 to 480 lines, lines per row, both scrolls, 12-bit colours, to and from the other kinds of row, with a program writing all the time; 50 Hz; what must not change. The edges for HBORD (`fpga/sim/bfm_border.v`) and VBORD (`regs.py height210`) | all right, no late memory read; the two modes with 176 bytes in 16 and 256 colours right on a bare Tang (Tang 3, 2026-12-31), and the seven others tried there the same day |
| Text with the full border (`border.py text`, 2026-12-31): 102 screens and 24 more with a program writing all the time, against pictures worked out from RAM and the fonts: 44 and 88 columns, with and without attributes, 192 to 480 lines, 1 to 11 lines a row, both scrolls, three speeds, both fonts, to and from other modes; 50 Hz; 40 and 80 columns and the locked core unchanged | all right, no late memory read; both test screens right on a bare Tang (Tang 3, 2026-12-31) |
| Locked, against gime-die's 1987 GIME87 (`stills.py`): 60 modes, 64 SAM V / GM combinations, 80 random | as before: all the same but the known r27 |
| Locked: raster programs, height, width and border changes within the frame (`programs.py`) | as before: only the known junk at the far left of lines whose border is held open |
| Locked: timer, interrupts, VBORD and HBORD (`regs.py`, all but its last group, reads of empty registers, whose code is unchanged) | 93 checks, all the same |
| Lock (`bfm_devsw.v`, both speeds): off at power-up, set by the knock, off after the reset button with the device bits kept; at $FF8A since 2026-12-29 | pass |
| Timing, base variant, place/route 2/1, 2/2, 0/1 | 0 failing paths; least margin 0.505, 0.871, 0.977 ns (`dev` 064ba24: 1.053, 1.241, 0.120) |
| Timing, full variant | 0 failing paths, but only just: 0.022, 0.067, 0.032 ns. The version before the wide rows failed 7 and 18 paths in two of the sets, so this is luck of the placement, not margin |
| Size, base variant | 3871 logic, 7 memory blocks (`dev`: 3505, 4) |

The still screens, raster programs and turbo were run again after the wide rows went in (40 random screens; of the raster programs GRASTER, GPALGAP7, GSCR2,
GVPOS and the border and width pulses); `regs.py` and the lock were run before, and what they look at has not changed since.

The first prototype passed by only 0.016 ns. Two changes that move no cycle gave the margin: the picture's dot side takes its mode signals from
flip-flops one clock after the memory block, and the line number is compared with the six border places before the mode picks one.

The first check shows that the core does what this page says, not that a GIME-X does. Not run in a CoCo.

Our choices where the sources say nothing:
- 20-byte rows stand 16 bytes apart in memory, a fault of the GIME87 that the 256-colour mode inherits.
- A palette register read or written while the picture is drawn shows for a moment on a GIME87; in 256 colours it doesn't.
- The 256 entries survive the reset button (the lock does not); a program has to load its own palette.
- Entry writes and mode bits need the lock open first; $FFE0 does nothing while locked.

**Rows of 256 to 640 bytes: do the reads fit?** (2026-12-28, simulated with the real memory logic and SDRAM controller, `fpga/sim/beam/wide_rows.py`,
before the picture side was built.) A reader takes a whole row from the start of each line, 7296 clocks long, and waits while a refresh is due. A
scripted CPU does nothing but RAM reads, read and write alternating, stacking in bursts, block moves (TFM), a random mix, or no RAM at all.
Worst of these six, clock at which the last word is in:

| Row | Words | 0.89 MHz | 1.79 MHz | 2.86 MHz |
|---|---|---|---|---|
| 160 bytes (as now) | 40 | 1850 | 1773 | 1981 |
| 256 | 64 | 2989 | 2541 | 2917 |
| 320 | 80 | 3757 | 3066 | 3581 |
| 512 | 128 | 5946 | 4653 | 5621 |
| 640 | 160 | **does not fit: 157 to 160 words** | 6125 | 7028 |
| most it can read | | 157-165 | 196-222 | 164-177 |

- Up to 512 bytes fits at every speed; 320 needs about half of the line. 640 fits at 1.79 and 2.86 MHz and misses by up to 3 words at 0.89 MHz.
- The CPU doesn't notice: no byte wrong, no longer cycle, and its read data is ready as early as with a 160-byte row (worst case 61, 10 and 7 clocks
  before E falls).
- Refresh: 6.0 or more a line, 94,000 a second; the SDRAM controller's notes ask for 4096 in 64 ms (64,000 a second).
- Needed for it: a buffer for two rows (one shown, one filled), and the reader has to let refresh go first. Without that, refresh fell to 4.0 a line with 80
  words and to 1.0 or less with 160.
- **640 bytes at 0.89 MHz, solved (2026-12-30):** at that speed the CPU's read is in when E rises, and the SDRAM then idles for half of the cycle. While rows of 640 bytes are on, video
  reads there too (`idle_slot` in `rtl/coco3_memory.v`); in no other mode or speed. Measured the same way, 161 words, the most a row can need: last word at 3757 (0.89 MHz),
  6138 (1.79) and 7085 (2.86) of 7296; CPU data as early, no longer cycle, no byte wrong, 6.0 or more refreshes a line. Turbo is the tightest, with 3 % of the line left.
- Not simulated: a program that writes to RAM in every single cycle without end. It would give refresh no turn, with today's core as well; no 6809 or 6309
  program can do it, since instructions have to be read.

**Changes partway down the picture, rows of 256, 320, 512 and 640 bytes** (`fpga/sim/beam/wide_split.py`). Each row is read during the line before it, so:
- Horizontal scroll ($FF9F) written during line n shows from line n+1 on; in the GIME87's modes from line n. A program moves its split one line up.
- The first line after a switch into these modes from the GIME87's shows the border colour. A split screen should have an empty line there. Between two of these modes no line is lost
  (320 and 512 bytes tried, both ways).
- The start address ($FF9D, $FF9E) is taken once a frame, as in the other modes. Palette, border and 256-colour entries act at once.
- Our choice: with $FF9F bit 7 set, rows are 256 bytes apart and the column wraps within them, as in the GIME87's modes; without it, it doesn't wrap.

**Test on a bare Tang:** ten screens with a 6809 inside the FPGA, `SET=enhanced` in `fpga/test/bringup` (its README lists them). All ten right on the Tang (2026-12-28), though some builds of the test crash on the first Tang, which is probably faulty (same README).

## Possible experiment: longer memory reads, for 640 x 450 in 256 colours (simulated 2026-12-31, it fits; not built)
What stops these modes is how the core reads the memory, not the memory chip. The controller fetches one word of 4 bytes at a time and opens the memory's row again for each. 640 x 450 in 256 colours needs two rows of
640 bytes a line, 320 words; 704 dots in 256 colours, 704 x 480 in 16 and 352 x 480 in 256 need 176.

**The experiment** (`fpga/sim/beam/long_reads.py`, changes only its own scratch copy): the SDRAM is set to bursts of two words, and the picture's reads give one, two or four commands in the row they opened. The CPU's reads and writes
keep their commands and clocks. A scripted CPU reads and writes without pause in six patterns; the seventh, a write in every cycle for ever, is left out, as in `wide_rows.py`.

| Words a read | 0.89 MHz | 1.79 MHz | 2.86 MHz |
|---|---|---|---|
| 1, as built | 315 | 196 | 164 |
| 2 | 584 | 204 | 328 |
| **4** | **856** | **408** | **656** |
| 8 | 688 | 816 | 272 |

Words a line, the least in any line. Two words bring little at 1.79 MHz: today two reads fit in the picture's turn, and of the longer ones only one. Scattered reads (sprites, tiles) give the same with 4.

With 4 words a read, the clock of the 7,296 in a line at which the last word is in:

| Asked for | 0.89 MHz | 1.79 MHz | 2.86 MHz |
|---|---|---|---|
| 180 words (176 and a start that is not on a multiple of 16 bytes) | 1535 | 3376 | 2167 |
| 324 words (320, the same) | 2799 | 6064 | 3624 |

- **The CPU:** no byte wrong, no cycle longer. In turbo the picture's turn has to close two clocks sooner, or a cycle now and then lasts 42 clocks instead of 40; the figures for four words are with three, those for two and eight with none. The CPU's data is ready 7 clocks before E falls
  in turbo, as now, and 20 at 1.79 MHz (now 10). Refresh as now.
- **The memory's rules:** the model counts a row opened too early, a read from a closed row, and both sides driving the data at once: none. Every word read was compared.
- **Room for more:** 408 words at 1.79 MHz are 102 reads a line. 640 x 450 in 256 colours takes 81; two tile layers and 32 sprites about 90 (CALCULATED).
- **The SDRAM inside the FPGA takes this mode:** measured on one board, a bare Tang (Tang 3, 2026-12-31), at room temperature: test T6 (`fpga/test/bringup/t6_top.v`, with the controller the core would use, `fpga/rtl/gime_sdram.v`), 1,524 passes over
  all 8 MB without an error, short reads and writes in between. Other Tangs are still to be tried.
- **Not known yet:** the FPGA's timing margin, and the picture's reader, which has to be
  written for groups of four words.
- **Also needed for 512 and 640 dots in 450 lines:** twice the row buffer, probably one more memory block (10 of 46 are used). The modes with 176 words fit in the present one.
- **For a program:** 640 x 450 in 256 colours is 288,000 bytes, more than half of 512K. HDMI only, as all of 450 lines.

## Potential later modes: more than 16 colours at 16-colour cost (filed 2026-12-29, owner)
**An idea on file, not decided and not built.** It is GIME-TANG's own: no GIME-X or CoCo3FPGA has it, so programs using it would run on nothing else. The aim is 64 or more
colours with less RAM and less for the CPU to move than a byte a dot.

| 320 x 200 | Screen RAM, bytes | A 16 x 16 sprite, bytes | Limit |
|---|---|---|---|
| 256 colours, a byte a dot (built; can hold the 64 GIME colours) | 64,000 | 256 | none |
| 64 colours, 6 bits a dot, packed | 48,000 | 192 | dots cross bytes; slow on a 6809 unless lined up on every 4th dot. Not wanted |
| **16 colours with a palette for each 8 x 8 cell** | 33,000 | 128 | 16 colours in a cell; a sprite changes colour where cells differ |
| 16 colours | 32,000 | 128 | 16 on the screen |

**Part A, palette bank:** in a 16-colour mode the colour comes from the 256-entry palette, entry = bank x 16 + dot. One write changes all 16 colours, at once, so also partway
down the picture. Off: the 16 palette registers as now.

**Part B, colour cells:** a map in RAM, one byte for each cell 8 dots wide: bits 3-0 the cell's bank, bits 7-4 zero, kept for later. 40 x 25 cells (1,000 bytes) at 320 x 200, 80 x 25
at 640. A cell is 8, 4, 2 or 1 lines high (1 line at 320 x 200: 8,000 bytes). The map scrolls with the picture.

Proposed registers, locked, write only, cleared by reset. $FF8B-$FF8D is what is left of the free block beside our two registers ([REGISTERS.md](REGISTERS.md)):

| Address | Bits | Use |
|---|---|---|
| $FF8B | 7 | 1 = palette bank on |
| | 6 | 1 = colour cells on |
| | 5-4 | cell height: 00 = 8 lines, 01 = 4, 10 = 2, 11 = 1 |
| | 3-0 | cells off: the bank; cells on: the line of the first cell the picture starts on (smooth vertical scrolling) |
| $FF8C, $FF8D | 7-0 | where the map starts, address / 2048 and address / 8, as $FF9D and $FF9E |

**Also on file, a true tilemap:** a map that picks the 8 x 8 picture for each block, not only its colours. It needs about five registers, more than the free addresses hold. Then rather:
$FF8B control and palette bank, written directly so that it can change partway down the picture; $FF8C a register number and $FF8D its value, for everything set rarely (start
addresses). If any of this is built, start with that pair, so that programs learn one way only.

To settle first, if it is taken up: whether the reads fit when they come from two places in memory (640 dots with cells: 400 bytes a line, CALCULATED; 512 a line from one place was
simulated and fits at every speed), and the first line after switching cells on, which would show the border as in the wide rows.

## Resource estimate (ESTIMATE)
Palette RAM: 256 x 12 bits, one block RAM. Row buffer for 640-byte rows: one or two more block RAMs. Logic: a few hundred
LUTs. The earlier estimate (all enhanced modes plus the cartridges in about 65-78 % of the logic) stands until compiled.
