# GIME-TANG registers for programmers

Draft (2026-12-10): simulated, not yet run on hardware. Everything a stock GIME87 has
($FF90-$FFBF, $FFC0-$FFDF) behaves as on the real chip. This page lists only what GIME-TANG adds.

## Device switch and identification: $FF8A

GIME-TANG adds virtual devices (cartridges built into the FPGA). One register switches them and identifies the chip.
$FF8A is outside the GIME87's registers, the SAM bits and the vectors, and nothing on the motherboard is selected there.

**Unlock ("knock"):** write `$47` then `$54` ("GT") to $FF8A. Only accesses to $FF8A count, so other code may run in
between (a BASIC POKE sequence works). Any other byte written to $FF8A starts over, and so does the CoCo's reset button.
Programs should read $FF8A once before the knock: that clears a key another program left half entered.

After the knock, **one** of:

| Next access to $FF8A | Effect |
|---|---|
| Write a setting byte | Switches the devices (table below), then locks again |
| Read | Returns the current setting; a **second read** returns the identification byte `$A2`, then it locks again |

A write after the first read is not a setting (it may start a new knock). Without the knock
GIME-TANG leaves the read alone. A GIME87 has no register there and gives whatever byte was left on its bus, so test the identification byte, not the setting.

**Setting byte:**

| Bit | Device | Addresses | At power-up |
|---|---|---|---|
| 0 | was the Speech/Sound Cartridge, dropped 2026-12-28 | | 0 |
| 1 | Orchestra-90 | $FF7A-$FF7B, write only | 1 (on) |
| 2 | was the Glenside IDE, dropped 2026-12-28 | | 0 |
| 3 | enhanced modes ([ENHANCED-MODES.md](ENHANCED-MODES.md)); prototype, in both variants | $FF99 CRES 11, $FF98 bit 6, $FFB0-$FFBF and $FF9A bits 7-6, $FFE0 | 0 (off) |
| 4 | CoCo PSG | $FF5D-$FF5F | 0 (off) |
| 5 | Game Master Cartridge, its sound | $FF41, write only | 0 (off) |
| 6 | Symphony 12 | $FF60-$FF67 | 0 (off) |
| 7 | the Symphony 12's clock: 0 = 0.895 MHz always, 1 = the CPU's E | | 0 |

**The bit of a part that is not built in reads 0, whatever is written:** write the bit, read it back, and you know. The basic variant has only bit 3. To change one device, read the setting, change its bit and write the rest back as it was.

The settings survive the CoCo's reset button and go back to the power-up values when power is removed. Only bit 3 also goes off with the reset button.

**Symphony 12: keep it off while a real one or a CoCoFLASH ($FF64-$FF67) is plugged in**, or both answer the same reads. While the PSG or the Game Master is on,
its addresses are kept from the cartridge port. Orchestra-90 is only written and can stay on beside a real one. More in [VIRTUAL-CARTS.md](VIRTUAL-CARTS.md).

**Identification byte:** high nibble `A` = GIME-TANG, low nibble = version of this register: 2 now. Version 1 (before 2026-12-28) had only bits 0-2.

### Examples

`software/carts` does all this from a menu.

BASIC, turn on Orchestra-90 (2) and the Symphony 12 (64), the rest off:

```
POKE &HFF8A,71:POKE &HFF8A,84:POKE &HFF8A,66
```

BASIC, read the setting and check for GIME-TANG:

```
POKE &HFF8A,71:POKE &HFF8A,84:S=PEEK(&HFF8A):I=PEEK(&HFF8A)
IF (I AND 240)=160 THEN PRINT "GIME-TANG, SETTING";S
```

6809 assembly, test for GIME-TANG (A = setting; Z set if found):

```
        LDA   $FF8A        clears a half-entered key
        LDA   #$47
        STA   $FF8A
        LDA   #$54
        STA   $FF8A
        LDA   $FF8A        setting
        LDB   $FF8A        identification
        ANDB  #$F0
        CMPB  #$A0
```

## Why $FF8A

Until 2026-12-29 the register was at $FFF0, inside the vectors. Moved (owner) so that nothing of GIME-TANG's own is in $FFE0-$FFFF, and a 6309 trap, which
reads $FFF0, can never get our setting. Checked on 2026-12-29:

| Address | Used by | From |
|---|---|---|
| $FF80 | CocoFLASH cartridge (its command register) | the maker's product page |
| $FF80-$FF84 | Speech Systems Super Voice cartridge | its manual |
| $FF86-$FF87 | CoCo USB Host cartridge, as delivered; switches move it | CoCopedia's list of add-on hardware |
| $FF80-$FF88, $FF8E, $FF8F | CoCo3FPGA (clock, SDRAM, GPIO) | its Verilog source |
| $FF89-$FF8D | nothing found | all of the above, the CoCo 3 and Disk BASIC ROMs |
| $FF96, $FF97 | CocoMEM memory board | the maker's project page |

No register list was found for the GIME-Z. Nothing found is not proof that no cartridge uses $FF8A. Cartridges with address
switches can be set to $FF88-$FF8B by their owner (the USB serial card takes any multiple of four): don't. Not known: whether the Super Voice looks at every address line, or
also answers above $FF87.

The one address in $FFE0-$FFFF that a GIME-TANG can still answer to is $FFE0, the 256-colour palette entry number: there because the GIME-X and CoCo3FPGA 5.0
have it there, write only, and dead until bit 3 is set ([ENHANCED-MODES.md](ENHANCED-MODES.md)).

## Still to settle

- A physical toggle (for example, holding the reset button) with feedback is planned, not built.
- Reads of $FF80-$FF8F without the knock: by the gates (gime-die) a GIME87 drives the bus there with the byte left from the cycle before; GIME-TANG does not
  drive it. Not compared on hardware.
