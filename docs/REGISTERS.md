# GIME-TANG registers for programmers

Draft (2026-12-10): simulated, not yet run on hardware. Everything a stock GIME87 has
($FF90-$FFBF, $FFC0-$FFDF) behaves as on the real chip. This page lists only what GIME-TANG adds.

## Device switch and identification: $FFF0

GIME-TANG adds virtual devices (cartridges built into the FPGA). One register switches them and identifies the chip.
$FFF0 is the 6809's reserved vector: no software writes it, and on other hardware writes to it do nothing.

**Unlock ("knock"):** write `$47` then `$54` ("GT") to $FFF0. Only accesses to $FFF0 count, so other code may run in
between (a BASIC POKE sequence works). Any other byte written to $FFF0 starts over.

After the knock, **one** of:

| Next access to $FFF0 | Effect |
|---|---|
| Write a setting byte | Switches the devices (table below), then locks again |
| Read | Returns the current setting; a **second read** returns the identification byte `$A2`, then it locks again |

A write after the first read is not a setting (it may start a new knock). On a stock GIME, a GIME-X or a GIME-Z the two
reads return ROM bytes instead, so software can safely test for GIME-TANG.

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
POKE &HFFF0,71:POKE &HFFF0,84:POKE &HFFF0,66
```

BASIC, read the setting and check for GIME-TANG:

```
POKE &HFFF0,71:POKE &HFFF0,84:S=PEEK(&HFFF0):I=PEEK(&HFFF0)
IF (I AND 240)=160 THEN PRINT "GIME-TANG, SETTING";S
```

6809 assembly, test for GIME-TANG (A = setting; Z set if found):

```
        LDA   #$47
        STA   $FFF0
        LDA   #$54
        STA   $FFF0
        LDA   $FFF0        setting
        LDB   $FFF0        identification
        ANDB  #$F0
        CMPB  #$A0
```

## Still to settle

- $FFF0 is to be confirmed against GIME-X and GIME-Z documentation before release (no conflict known).
- A physical toggle (for example, holding the reset button) with feedback is planned, not built.
- During the knock, between the key and the read-back, a 6309 trap (which reads $FFF0 as its vector) would read the
  setting instead. Normal programs never trap there.
