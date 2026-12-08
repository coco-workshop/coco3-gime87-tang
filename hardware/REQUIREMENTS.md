# GIME-TANG Rev A adapter: requirements and budget (draft 2026-12-08)

| # | Requirement | Source |
|---|---|---|
| 1 | Plugs into the CoCo 3 / Athena GIME socket (IC6); nothing on the motherboard changed; reversible | owner |
| 2 | HDMI only; RGB, composite not driven | owner 2026-12-07 |
| 3 | 1987 GIME behaviour; 8 MB in the FPGA; 2.86 MHz turbo | owner |
| 4 | Tang Nano 20K dev board on sockets, removable | owner |
| 5 | Motherboard RAM and Triad not used; Triad removed | design |
| 6 | Fits both the Neo case and an original CoCo 3 case | owner 2026-12-08 |
| 7 | Surface mount allowed; through-hole preferred where it fits | owner 2026-12-08 |

## Blocks and why each is there
| Block | Parts | Requirement |
|---|---|---|
| Address in, two halves | U2 U3 | 34 FPGA pins only, 5 V bus |
| Data bus | U4 R1-R8 | 5 V bus; resistors tame ringing through the socket's single ground pin |
| Control in | U5 | R/W, /RESET, /IL0-2 are 5 V |
| Outputs | U6 | E and Q need 3.0 V or more (HD63C09E), more on a 68B09E |
| Open-collector | Q1-Q3 R23-R28 | lines shared with the PIAs; CPU held in reset until the FPGA runs |
| Power-up defaults | R9-R18 | no chip selected, clocks low, buffers off while the FPGA loads |
| RAM off | R19-R22 | stock DRAM must not respond |
| Power | D1 C1-C8 | 5 V from CN6 pin 11; D1 stops back-feed from USB |
| Cables | J3 J4 (both boards) | address, data, E, Q, S0-S2, R/W, 10 grounds; no power on the cables |
| Memory connectors | J5 J6 J7 | support, power, grounds; eight slow signals on Z0-Z7 |

## Confirmed
- HLW20R-2C7LF footprint: matches FCI drawing JSA 96405 (2026-12-08): 0.7 +/- 0.05 mm holes, 1.0 mm contact pitch, rows 2.0 mm
  apart, 19.0 mm from contact 1 to contact 20, front pin row to the opening face 3.525 mm, contact 1 in the row nearest the opening.
- SN74LVC245A: inputs and outputs tolerate 5 V with a 3.3 V supply, partial-power-down safe, 6.3 ns max (TI SCAS218).
- SN74AHCT245: 3.8 V or more out at 8 mA, 8.5 ns max at 15 pF (TI SCLS233). Through-hole versions of both exist.

## To confirm
- Original CoCo 3: space above the GIME with the case closed, keyboard rear edge, RF modulator height (owner to measure).
- Tang supply current: ASSUMED 0.3 A from the socket's 5 V pin. Measure; check FB5's rating.
- That the Tang's 5 V header pin joins its USB 5 V (why D1 is fitted).
- Tang header rows centred on its board: ASSUMED. Plug pin rows at 12.35 mm: ASSUMED until the test print.
