# GIME-TANG registers for programmers

Draft (2026-12-10): simulated, not yet run on hardware. Everything a stock GIME87 has
($FF90-$FFBF, $FFC0-$FFDF) behaves as on the real chip. This page lists only what GIME-TANG adds.

## GIME-TANG's own registers: $FF89 and $FF8A

Two registers switch everything GIME-TANG adds to a GIME87 and identify the chip. Both are locked: until the key is written to $FF8A, reads and writes do nothing.

### $FF89 (65417) Virtual Devices - VDEV

| Bit | Name | Options | At power-up | Addresses it opens |
|---|---|---|---|---|
| Bit 7 | SCLK | Sound clock, for cards that run from the CPU's clock:<br>0 = fixed, normal pitch at any CPU speed<br>1 = follows the CPU, as the real card | 0 | |
| Bit 6 | S12 | 0 = off<br>1 = Symphony 12 | 0 | $FF60-$FF67 |
| Bit 5 | GMC | 0 = off<br>1 = Game Master Cartridge, its sound | 0 | $FF41, write only |
| Bit 4 | PSG | 0 = off<br>1 = CoCo PSG, its sound | 0 | $FF5D-$FF5F |
| Bit 3 | O90 | 0 = off<br>1 = Orchestra-90 | **1** | $FF7A-$FF7B, write only |
| Bit 2 | PCM | 0 = off<br>1 = sample player, **trial** ([proposals/sample-player.md](proposals/sample-player.md)), worked through the function registers $40-$44 | 0 | |
| Bits 1-0 | | Free for more devices; read 0 | 0 | |

The reset button leaves this register as it is; power-off puts it back to $08.

### $FF8A (65418) Control - CTRL

| Bit | Name | Options | At power-up | Addresses it opens |
|---|---|---|---|---|
| Bits 7-4 | | Free; read 0. Write 0 | 0 | |
| Bit 3 | SG6 | 0 = $FF22 bit 4 gives lower case only, as on a GIME87<br>1 = it gives semigraphics 6 as well, on the CoCo 1/2 text screen ([ENHANCED-MODES.md](ENHANCED-MODES.md), section 5) | 0 | |
| Bit 2 | FONT | 0 = the GIME87's letters in CoCo 3 text<br>1 = the enhanced font, 256 characters with line graphics ([ENHANCED-MODES.md](ENHANCED-MODES.md), section 8) | 0 | |
| Bit 1 | KEEP | 0 = the reset button clears this register<br>1 = it stays as it is through the reset button, until power-off | 0 | |
| Bit 0 | ENH | 0 = plain GIME87<br>1 = enhanced video modes; the GIME registers can be read back | 0 | $FFE0, $FFE1-$FFE9 (the memory window), $FFEF (reads $21, for a GIME-X's; section 7 there), the new bits in $FF98, $FF99, $FF9A and $FFB0-$FFBF, and semigraphics 8, 12 and 24 ([ENHANCED-MODES.md](ENHANCED-MODES.md), [VIDEO-MODES.md](VIDEO-MODES.md)) |

The reset button clears this register, so a reset gives a plain GIME87, unless KEEP is set: write 3 to stay in the enhanced modes, 0 to leave them for good. The key and the identification byte are at this address too.

### Using them

| Step | Access | What it does |
|---|---|---|
| 1 | read $FF8A | Clears a key another program left half entered |
| 2 | write $47, then $54 ("GT") to $FF8A | The key: both registers are open |
| 3, if wanted | read or write $FF89 | The devices. Stays open |
| 4 | write $FF8A | The control byte, then locks |
| or 4 | read $FF8A twice | First the control byte, then the identification byte $A5; then locks. Changes nothing |

- **Always finish with step 4,** one way or the other: until then the registers stay open.
- **Each write sets all eight bits.** To change one device, read $FF89, change the bit and write the rest back as it was.
- **The bit of a part that is not built in reads 0, whatever is written:** write it, read it back, and you know. In the basic variant $FF89 is all 0.
- Only accesses to these two addresses count, so other code may run in between, and a BASIC POKE sequence works. `STD $FF89` after the key sets both at once.
- Any other byte in the key starts over; so does the reset button.
- **Identification byte:** high nibble `A` = GIME-TANG, low nibble = version of these registers, now 5 (4: before the function registers, 3: before the full-border modes; CARTS takes 3 and up). Test this byte, not a setting: a GIME87 has no register here and
  gives whatever byte was left on its bus.

| Version | Date | Layout |
|---|---|---|
| 5 | 2027-01-01 | as above; the function registers behind a second key |
| 4 | 2026-12-31 | as above; the full-border modes |
| 3 | 2026-12-30 | as above |
| 2 | 2026-12-28 | one register, at $FFF0 and from 2026-12-29 at $FF8A: bit 1 Orchestra-90, bit 3 enhanced modes, bits 4-7 PSG, Game Master, Symphony 12 and its clock |
| 1 | 2026-12-10 | one register at $FFF0, bits 0-2 only |

### The sound cards
- They can be on together: no two share an address.
- **SCLK** acts on the Symphony 12 only, for now. The PSG has its own clock register, the Game Master runs at a fixed 4 MHz, Orchestra-90 has no clock.
- **Symphony 12: keep it off while a real one or a CoCoFLASH ($FF64-$FF67) is plugged in**, or both answer the same reads. While the PSG or the Game Master is on, its addresses are
  kept from the cartridge port. Orchestra-90 is only written and can stay on beside a real one. More in [VIRTUAL-CARTS.md](VIRTUAL-CARTS.md).

### Examples

`software/carts` switches the sound cards from a menu.

BASIC, enhanced modes on, the devices left alone:

```
S=PEEK(&HFF8A):POKE &HFF8A,71:POKE &HFF8A,84:POKE &HFF8A,1
```

BASIC, the same, kept through the reset button until power-off or until another value is written: `POKE &HFF8A,3` as the last step.

BASIC, the enhanced text font in 80 columns, with a frame corner as a trial:

```
WIDTH 80:S=PEEK(&HFF8A):POKE &HFF8A,71:POKE &HFF8A,84:POKE &HFF8A,4:PRINT CHR$(201)
```

BASIC, Orchestra-90 (8) and the Symphony 12 (64) on, the other cards off, the control byte left alone:

```
S=PEEK(&HFF8A):POKE &HFF8A,71:POKE &HFF8A,84:POKE &HFF89,72:S=PEEK(&HFF8A):S=PEEK(&HFF8A)
```

BASIC, check for GIME-TANG and show both settings:

```
S=PEEK(&HFF8A):POKE &HFF8A,71:POKE &HFF8A,84:D=PEEK(&HFF89):C=PEEK(&HFF8A):I=PEEK(&HFF8A)
IF (I AND 240)=160 THEN PRINT "GIME-TANG, DEVICES";D;"CONTROL";C
```

6809 assembly, test for GIME-TANG (A = control byte; Z set if found):

```
        LDA   $FF8A        clears a half-entered key
        LDA   #$47
        STA   $FF8A
        LDA   #$54
        STA   $FF8A
        LDA   $FF8A        control
        LDB   $FF8A        identification; locked again
        ANDB  #$F0
        CMPB  #$A0
```

## Why these addresses

Until 2026-12-29 the register was at $FFF0, inside the vectors. Moved (owner) so that nothing of GIME-TANG's own is in $FFE0-$FFFF, and a 6309 trap, which
reads $FFF0, can never get our setting. Checked on 2026-12-29:

| Address | Used by | From |
|---|---|---|
| $FF80 | CocoFLASH cartridge (its command register) | the maker's product page |
| $FF80-$FF84 | Speech Systems Super Voice cartridge | its manual |
| $FF86-$FF87 | CoCo USB Host cartridge, as delivered; switches move it | CoCopedia's list of add-on hardware |
| $FF80-$FF88 | CoCo3FPGA 4.1 and 5.0 (clock chip, RAM disk); not in the MiSTer port | the 4.1 source, the 5.0 guide |
| $FF8E, $FF8F | CoCo3FPGA 4.1 and the MiSTer port (general-purpose pins) | their sources |
| $FF89-$FF8D | nothing found | all of the above, the CoCo 3 and Disk BASIC ROMs |
| $FF96, $FF97 | CocoMEM memory board | the maker's project page |

No register list was found for the GIME-Z. Nothing found is not proof that no cartridge uses $FF89 or $FF8A. Cartridges with address
switches can be set to $FF88-$FF8B by their owner (the USB serial card takes any multiple of four): don't. Not known: whether the Super Voice looks at every address line, or
also answers above $FF87.

Of $FFE0-$FFFF, eleven addresses work, only while bit 0 of $FF8A is set, because programs for the GIME-X look for them there ([ENHANCED-MODES.md](ENHANCED-MODES.md)): $FFE0, the 256-colour
palette entry number; $FFE1-$FFE9, the memory window (owner, 2026-12-31); and $FFEF, the version byte, read only (owner, 2026-12-30). Nothing else was found that uses them; the SAM's data sheet
reserves $FFE0-$FFEF, and no code in the CoCo 3 ROM reads or writes them.

## Function registers (owner, 2026-12-31; built 2027-01-01)

The same two addresses, with a second key, give 256 more registers of 8 bits. Nothing above changes, and no new address is used. A core with them has the identification byte `$A5` or more; on an older one
the second key is a wrong key: everything stays locked.

- **Key:** read $FF8A, then write $47, $46 ("GF") to it. Function 0 is chosen.
- **Then:** $FF89 is the function number, read or write; it stays open. $FF8A is that function's data: one read or one write, then everything locks. `STD $FF89` writes both.
- The CoCo's reset locks it. Each function says what a reset does to its own byte.

| Number | Function | Reset |
|---|---|---|
| 0 | the identification byte, read only | - |
| 1 | the devices, the register of $FF89 above: the same bits, not a copy | kept |
| 2 | the control byte, the register of $FF8A above, the same | as above, KEEP included |
| $20 | **trial:** bit 7 shows the sprite pointer; the other bits read 0 | 0, unless KEEP |
| $2C, $2D | **trial:** the pointer's X, high and low byte, signed: 0 is the left edge of the picture, one step is a dot of a 640-dot screen in every mode | 0, unless KEEP |
| $2E | **trial:** its Y, in CoCo lines, 0 is the first line of the picture. Writing it makes X and Y count together, from the next frame on | 0, unless KEEP |
| $40, $41 | **trial:** where the sound starts, / 256 (high, low): 32,768 unsigned samples, played at 32,000 a second over and over | kept |
| $42 | **trial:** bit 0 written starts it, if $FF89 bit 2 is on; reads 1 while it plays. Switching the device off stops it | 0 |
| $44 | **trial:** samples that came too late since the start, up to 255; read only | 0 |
| $21-$2B | drafted for sprites ([proposals/sprites.md](proposals/sprites.md)); not in use | |
| others | not in use: read 0, ignore writes | |

Orchestra-90 and Symphony 12 on:

```
        PSHS  CC
        ORCC  #$50        no IRQ or FIRQ until done
        LDA   $FF8A       clears an unfinished sequence
        LDA   #$47
        STA   $FF8A
        LDA   #$46
        STA   $FF8A       open, function 0
        LDD   #$0148      function 1, value $48
        STD   $FF89       number and value; locked again
        PULS  CC,PC
```

To read it: `LDA #1`, `STA $FF89`, `LDB $FF8A` in place of `LDD` and `STD`.

- **Interrupts:** mask IRQ and FIRQ from the first read to the data access, for reads too: if a handler uses these registers in between, a write is lost, but a read gives a byte that means
  nothing, and a program that changes a bit of it and writes it back stores that. The same holds for the first key.
- **Loads and stores only.** `INC`, `CLR` and the like read $FF8A first; that read is the one access, and their write is lost.
- For settings that change rarely; what a program changes within a line, or what GIME-X programs look for, keeps its own address.
- Checked in simulation (`fpga/sim/bfm_fnreg.v`) at 0.89, 1.79 and 2.86 MHz, every cycle straight after the one before. Not run on a board.

## Still to settle

- A physical toggle (for example, holding the reset button) with feedback is planned, not built.
- Reads of $FF80-$FF8F without the knock: by the gates (gime-die) a GIME87 drives the bus there with the byte left from the cycle before; GIME-TANG does not
  drive it. Not compared on hardware.
