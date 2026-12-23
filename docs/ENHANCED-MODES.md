# Enhanced modes: specification draft (2026-12-17)

Part of the basic variant (`docs/VARIANTS.md`). **Draft: nothing here is built, and the decisions marked OPEN are the
owner's.** Written in our own words; no text, tables or code are copied from the sources below.

## Where the definition comes from
- **Main source:** Gary Becker, *CoCo3FPGA Users Guide for Version 5.0* (October 2024), in the CoCo3FPGA group's files
  on groups.io (members only; not redistributed here). Gary Becker co-designed the GIME-X; the guide treats the
  GIME-X and CoCo3FPGA as one register set (its version byte has a bit that says which of the two a machine is) and
  sets its 2.86 MHz speed to match the GIME-X. It is the designer's documentation, **not verified on any hardware by
  us**, and no GIME-X is available to check against.
- **Earlier versions differ:** the 4.1 guide (2017) took the 256-colour palette entry number at $FF7E; 5.0 moved it to
  $FFE0. The MiSTer port of CoCo3FPGA still uses $FF7E and adds its own turbo codes. We follow 5.0.
- **The GIME-Z** has turbo and 2 MB but no enhanced video modes that we could find; our turbo already follows it.
- **Software that uses these modes:** only a few demo programs for the CoCo3FPGA board (2015-2017), none public.
  NitrOS-9 never gained a driver for them.

## Rules for GIME-TANG
- Requirement 8 stands: with the enhanced modes off, the bus, interrupts and picture are cycle-exact with a GIME87.
- An enhanced feature may only change timing or the picture while a program has switched it on.
- Our own Verilog, written from the behaviour described here (GPL-3.0-or-later). Our own test programs.

## Features

### 1. 2.86 MHz turbo (done)
Select 1.78 MHz, then write $5A to $FFD9. Already built (`fpga/README.md`), matched to our GIME-Z measurement. The guide
describes the same sequence for the GIME-X. Nothing to add.

### 2. 256-colour graphics
- **Selected by** CRES = 11 in $FF99 (bits 1-0), the combination the GIME87 leaves undefined. One byte per pixel.
- **Row length:** $FF98 bit 6 (unused on a GIME87) becomes a fourth row-length bit. With it clear, rows are the
  GIME87's 16 to 160 bytes; with it set, the same three $FF99 bits (4-2) give 256, 320, 512 or 640 bytes. So 320 x 225
  and 640 x 225 with one byte per pixel become possible.
- **Colours:** each pixel byte picks one of 256 palette entries, each 12 bits (4 bits per red, green and blue).
- **Power-up palette:** the common 8-bit colour layout (3 bits red, 3 green, 2 blue). How the 3- and 2-bit values are
  widened to 4 bits is not stated: OPEN (to choose, and to record).
- **Changing an entry:** put the colour in palette register 0, then write the entry number (0-255) to $FFE0; the colour
  is copied into that entry.
- **Memory:** 640 x 225 at one byte per pixel is 144,000 bytes per screen.

### 3. 12-bit palette registers
The 16 GIME palette registers ($FFB0-$FFBF) widen to 12 bits, 4 per colour. A normal write sets the usual 2 bits per
colour and copies the same value into the 2 extra low bits, so GIME software sees no change. A write with bits 7-6 = 10
sets only the 2 extra low bits of each colour. The bit order of that write, and whether the border colour widens too, are
not stated: OPEN.

On HDMI all 12 bits show. On a future RGB output only the GIME's 2 bits per colour would.

### 4. Double vertical resolution (HDMI only)
$FF99 bit 7 (unused on a GIME87) makes each CoCo line show once instead of twice on a 31 kHz picture, so 225 lines
become 450 (640 x 450 x 256 colours = 288,000 bytes). A CoCo RGB monitor cannot show it. Our HDMI picture has 526 lines
per frame, so it could. OPEN: include it or not.

### 5. The missing semigraphics modes
SG8, SG12 and SG24, as on the CoCo 1 and 2 (the GIME87 has only SG4). SG6 shares its select bit with the CoCo 3's
lower-case text, so it needs a separate switch: OPEN (leave out, or a setting bit).

### 6. Memory window ($FFE1-$FFE9)
Reads and writes any byte of the 8 MB without the MMU:
- $FFE1-$FFE3: write address (high, middle, low byte); $FFE4-$FFE6: read address;
- $FFE7: bit 0 = add 1 to the write address after each write, bit 1 = add 1 to the read address after each read;
- $FFE8 (and $FFE9 for a second byte): data.

The guide's 16-bit use of $FFE8/$FFE9 is not fully described: OPEN (how the two bytes and the increment combine).
The window's accesses must fit our SDRAM timing without slowing any normal CPU cycle.

### 7. Version bytes ($FFEE, $FFEF)
On the GIME-X / CoCo3FPGA these report the version, which features are present, and whether the machine is a GIME-X or a
CoCo3FPGA. OPEN: whether GIME-TANG answers them (and as what), or leaves them as on a GIME87 and keeps $FFF0 for its own
identification (`docs/REGISTERS.md`).

## Decisions for the owner (OPEN)
1. **How the modes are switched on.** As described, they turn on when a program writes values the GIME87 leaves undefined
   (CRES = 11, $FF98 bit 6, $FF99 bit 7). A GIME87 program that happens to write those values would then behave
   differently from a GIME87, which requirement 8 forbids. Options: (a) as described: GIME-X programs run unchanged,
   but our parity relies on no GIME87 program writing those values; (b) a master enable, off at power-up (for example
   a bit in $FFF0): parity is guaranteed, but GIME-X programs need the bit set first. First, measure what a GIME87
   actually does with those values (step 1 below).
2. Which features: all of 2-7, or a subset (256-colour and the palette first).
3. The OPEN details above: palette widening, the 12-bit write's bit order and the border colour, SG6, the memory window's
   16-bit use, the version bytes.

## Steps, each built, simulated and checked before the next
1. **Measure the GIME87** (owner's CoCo 3, a test program, the screen; no circuits): what CRES = 11, $FF98 bit 6 and
   $FF99 bit 7 do today. Our core follows the result whatever is decided.
2. 256-colour mode up to 160 bytes per row, palette RAM and $FFE0; 12-bit palette registers.
3. Rows of 256-640 bytes: the video fetch has to read up to four times what it reads now (640 bytes per line) while CPU
   cycles stay exact. The main engineering risk; simulate the SDRAM schedule first.
4. Semigraphics modes; memory window; double vertical (if chosen).
5. Timing sign-off as usual (base variant, three option sets) and the picture regressions.

## Resource estimate (ESTIMATE)
Palette RAM: 256 x 12 bits, one block RAM. Row buffer for 640-byte rows: one or two more block RAMs. Logic: a few hundred
LUTs. The earlier estimate (all enhanced modes plus the cartridges in about 65-78 % of the logic) stands until compiled.
