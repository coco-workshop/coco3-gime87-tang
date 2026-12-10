# GIME-TANG Rev A adapter: requirements and budget (draft 2026-12-08)

| # | Requirement | Source |
|---|---|---|
| 1 | Plugs into the CoCo 3 / Athena GIME socket (IC6); nothing on the motherboard changed; reversible | owner |
| 2 | HDMI only; RGB, composite not driven | owner 2026-12-07 |
| 3 | 1987 GIME behaviour; 8 MB in the FPGA; 2.86 MHz turbo | owner |
| 4 | Tang Nano 20K dev board on sockets, removable (Samtec SLW-120-01-G-S low-profile, 2026-12-09) | owner |
| 5 | Motherboard RAM and Triad not used; Triad removed | design |
| 6 | Fits both the Neo case and an original CoCo 3 case | owner 2026-12-08 |
| 7 | Surface mount allowed; through-hole preferred where it fits | owner 2026-12-08 |

## Blocks and why each is there
| Block | Parts | Requirement |
|---|---|---|
| Address in, two halves | U2 U3 | 34 FPGA pins only, 5 V bus |
| Data bus | U4 R1-R8 | 5 V bus; resistors tame ringing on the cable |
| Control in | U5 | R/W, /RESET, /IL0-2 are 5 V |
| Outputs | U6 | E and Q need 3.0 V or more (HD63C09E), more on a 68B09E |
| Open-collector | Q1-Q3 R23-R28 | lines shared with the PIAs; CPU held in reset until the FPGA runs |
| Power-up defaults | R9-R18 | no chip selected, clocks low, buffers off while the FPGA loads |
| RAM off | R19-R22 | stock DRAM must not respond |
| Power | D1 C1-C8 | 5 V from CN6 pin 11; D1 stops back-feed from USB |
| Cables | J3 J4 (both boards) | address, data, E, Q, S0-S2, R/W, 10 grounds; no power on the cables |
| Memory connectors | J5 J6 J7 | support, power, grounds; eight slow signals on Z0-Z7 |

## Future features: the direction, not agreed yet (owner 2026-12-09)
Nothing here is built until the owner and Claude agree to start it; design choices now must not block it.
| Feature | Needs | Board impact |
|---|---|---|
| Orchestra-90 ($FF7A-$FF7B) | two DACs, write-only | none: no reads to answer |
| Speech/Sound Cartridge ($FF7D-$FF7E) | sound chip, speech chip and its ROM | none: S0-S2 code no slot decodes on reads |
| Glenside IDE on the Tang TF card | SPI-mode SD reader (IO81-IO84, not on the header) | none if the card leaves DAT1/DAT2 (IO85/IO80) alone in SPI mode: bench test |
| Sound over HDMI | the CoCo's own sound rebuilt from bus writes ($FF20, $FF22, PIA0 select bits), plus the carts | none: HDMI encoder with audio instead of DVI |
| Analog sound to the CoCo's SND line (optional) | one sigma-delta pin, an RC filter, a wire to SND | one more FPGA pin; all 34 header pins are in use now |
| Each feature switchable off | so a real cartridge at the same addresses still works | none |
Dropped: Game Master Cartridge (owner 2026-12-09).

How reads are answered (qbancoffee's Athena schematic, 26-3334, checked 2026-12-09): a 74LS138 (IC9) makes /CTS and /SCS
from the GIME's S0-S2 (codes 3, 4, 5 and 7 drive nothing), and the CPU's data buffer (IC3) follows R/W, so whatever drives
the GIME's data pins on a read reaches the CPU. For a virtual cart's read, the FPGA puts out an S code that nothing decodes
and drives the data itself. With a Multi-Pak plugged in, no slot may also answer that address.

## Confirmed
- HLW20R-2C7LF footprint: matches FCI drawing JSA 96405 (2026-12-08): 0.7 +/- 0.05 mm holes, 1.0 mm contact pitch, rows 2.0 mm
  apart, 19.0 mm from contact 1 to contact 20, front pin row to the opening face 3.525 mm, contact 1 in the row nearest the opening.
- SN74LVC245A: inputs and outputs tolerate 5 V with a 3.3 V supply, partial-power-down safe, 6.3 ns max (TI SCAS218).
- SN74AHCT245: 3.8 V or more out at 8 mA, 8.5 ns max at 15 pF (TI SCLS233). Through-hole versions of both exist.

## To confirm
- Original CoCo 3: space above the GIME with the case closed, keyboard rear edge, RF modulator height (owner to measure).
- Tang supply current: ASSUMED 0.3 A from CN6 pin 11. Measure.
- That the Tang's 5 V header pin joins its USB 5 V (why D1 is fitted).
- Tang header rows centred on its board: ASSUMED. Plug pin rows at 12.30 mm (Samtec TMS strips): ASSUMED until the test print.
- Cable runs about 58 mm (J3) and 108 mm (J4): ASSUMED until the paper-strip test.
- Future features: an SD card in SPI mode leaves IO80/IO85 (DAT2/DAT1) undriven while the buffer drives /IL1 and /IL2
  (bench test); a Tandy CoCo 3 decodes /CTS and /SCS the same way as the Athena (check the Tandy schematic).
