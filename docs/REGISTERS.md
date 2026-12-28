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
| Read | Returns the current setting; a **second read** returns the identification byte `$A1`, then it locks again |

A write after the first read is not a setting (it may start a new knock). On a stock GIME, a GIME-X or a GIME-Z the two
reads return ROM bytes instead, so software can safely test for GIME-TANG.

**Setting byte:**

| Bit | Device | Addresses | At power-up |
|---|---|---|---|
| 0 | Speech/Sound Cartridge | $FF7D-$FF7E | off |
| 1 | Orchestra-90 (stereo over HDMI) | $FF7A-$FF7B, write only | on |
| 2 | Glenside IDE on the Tang's TF card | $FF50-$FF58 | off |
| 3 | enhanced modes ([ENHANCED-MODES.md](ENHANCED-MODES.md)); prototype, branch `enhanced-modes` only | $FF99 CRES 11, $FF98 bit 6, $FFB0-$FFBF and $FF9A bits 7-6, $FFE0 | off |
| 4-7 | reserved: write 0 | | 0 |

Bits 0-2 survive the CoCo's reset button and go back to the power-up values when power is removed. Bit 3 also goes off with the reset button.

**Turn off any virtual device whose real cartridge is plugged in** (a real Speech/Sound Cartridge, or any card using
$FF50-$FF5F): both would answer the same reads. Orchestra-90 is write-only and can stay on beside a real one.

**Identification byte `$A1`:** high nibble `A` = GIME-TANG, low nibble = version of this register (1).

### Examples

BASIC, turn on the Speech/Sound Cartridge and Orchestra-90:

```
POKE &HFFF0,71:POKE &HFFF0,84:POKE &HFFF0,3
```

BASIC, read the setting and check for GIME-TANG:

```
POKE &HFFF0,71:POKE &HFFF0,84:S=PEEK(&HFFF0):I=PEEK(&HFFF0)
IF I=&HA1 THEN PRINT "GIME-TANG, DEVICES";S
```

6809 assembly, test for GIME-TANG (A = setting, B = ID; Z set if found):

```
        LDA   #$47
        STA   $FFF0
        LDA   #$54
        STA   $FFF0
        LDA   $FFF0        setting
        LDB   $FFF0        identification
        CMPB  #$A1
```

## Still to settle

- $FFF0 is to be confirmed against GIME-X and GIME-Z documentation before release (no conflict known).
- A physical toggle (for example, holding the reset button) with feedback is planned, not built.
- During the knock, between the key and the read-back, a 6309 trap (which reads $FFF0 as its vector) would read the
  setting instead. Normal programs never trap there.
