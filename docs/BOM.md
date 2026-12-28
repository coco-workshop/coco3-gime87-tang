# Buy list: carrier, socket board and debug socket board

Draft, 2026-12-28. **Nothing on it is to be ordered until the board design is locked** ([STATUS.md](STATUS.md)); the J5-J7 headers are the
exception, bought for a fit test. Quantities are for one carrier and one
socket board of either kind, unless noted. Counts come from `hardware/main/bom.csv` and `hardware/plug/bom.csv`.
Stock must be checked live on the day of ordering: "active" below is what distributors' pages showed in a web search, not a live check.

Status: **ordered**, **on hand** (as recorded), **check** (the owner may have it), **buy**.

## Boards

All three from JLCPCB, in one order (owner, 2026-12-28), once the design is locked: five of each, 1.6 mm thick, 1 oz copper, lead-free solder
finish (gold is not needed: every part is through-hole), green mask (the gap between plug pads is too small for black or white). At the checkout, see that the import duty is included. Chinese New Year is 2027-02-06.

| Item | Layers | Size | Notes | Status |
|---|---|---|---|---|
| Carrier | 4 | 74.1 x 67.5 mm | | buy, once locked |
| Socket board | 2 | 29.6 x 39.8 mm | | buy, once locked |
| Debug socket board | 4 | 35.4 x 39.8 mm | takes the same parts as the socket board; only one of the two is fitted at a time | buy, once locked |

JLCPCB's limits (its capabilities page, read 2026-12-28) against ours: ring round a component hole 0.18 mm (2 layers) and 0.15 mm (4 layers): ours
0.185 on the socket board, 0.155 on the debug socket board, 0.25 on the carrier; spacing 0.10 mm: ours 0.15; component holes 0.45 mm apart: met. The rings are
close to the limit, so read any message from their engineers before production. In the order preview, see that the socket boards' 3.2 and 2.8 mm holes are there. They meet OSH Park's limits too. To be repeated on the final files.

## Chips and sockets

| Item | Qty | Where | Notes | Status |
|---|---|---|---|---|
| Tang Nano 20K, round gold headers soldered on | 1 | U1 | v3923 | on hand |
| SN74LVC245AN, DIP-20 | 4 | U2-U5 | active. Not LV, HC or AHC types: these must accept 5 V on a 3.3 V supply | buy |
| SN74AHCT245N, DIP-20 | 1 | U6 | active. Not HC or AHC: needs TTL-level inputs | buy |
| CD74ACT05E, DIP-14 | 1 | U7 | active. **Not CD74AC05E** (sold beside it): its inputs need more than the Tang's 3.3 V to be sure of a high | buy |
| DIP-20 socket, 0.3 inch, low profile | 5 | U2-U6 | optional (owner would like all chips socketed) | buy |
| DIP-14 socket, 0.3 inch, low profile, top 4 mm or less above the board | 1 | U7 | under the Tang; needs the second pair of strips below | buy |
| Mill-Max 310-43-120-41-001000, 1 x 20 | 4 | under the Tang | two stacked per row, which gives U7 room for its socket; 2 if U7 is soldered in. Mouser 575-143120; Digi-Key no longer carries it | buy |

## Connectors and cables

| Item | Qty | Where | Notes | Status |
|---|---|---|---|---|
| Double-plastic header 1 x 40, 15 mm, A 3 B 6 C 6 mm | 1 | J5-J7 | cut into three 1 x 12. E-Simpo assortment of eight lengths | **ordered**, due 2027-01-12 |
| Amphenol HLW20R-2C7LF, 20-way 1.0 mm | 6 | J3, J4 on all three boards | 4 if only one socket board is built; active | buy |
| Samtec TMS-117-01-L-S, 17 pins, 1.27 mm | 4 | socket board J1 | 4 per socket board. 10 samples: 6 loose, 4 in the trial plug (2026-12-28). Enough for one board with 2 spare; for the second too if the trial plug's come out undamaged | **on hand** |
| Flat cable, 20-way 1.0 mm, **opposite-side contacts**, 76 to 80 mm | 1 | J3 | Molex 0151670360 (Type D, 3 in), active. Buy 2 or 3: a fold can spoil one | buy |
| Flat cable, the same, 120 to 127 mm | 1 | J4 | Molex 0151670364 (Type D, 5 in). 100 mm is too short. Buy 2 or 3 | buy |
| HDMI cable or adapter, right-angle plug, full size | 1 | the Tang | metal end toward you, wide side up, cable to your right; 20 mm deep or less | buy |

## Resistors (33), through-hole

| Value | Body | Qty | Where |
|---|---|---|---|
| 33 ohm | 1/4 W, 6.3 mm | 8 | R1-R8 |
| 100 ohm | 1/4 W, 6.3 mm | 2 | R24, R26 |
| 220 ohm | 1/4 W, 6.3 mm | 1 | R27 |
| 220 ohm | **1/8 W, 3.6 mm** | 2 | R29, R30 |
| 4.7 k | 1/4 W, 6.3 mm | 7 | R12, R13, R19-R22, R31 |
| 10 k | 1/4 W, 6.3 mm | 8 | R9-R11, R14-R18 |
| 10 k | **1/8 W, 3.6 mm** | 5 | R23, R25, R28, R32, R33 |

The seven small ones sit in 7.62 mm spaces, some of them under the Tang: a 1/4 W body (6.3 mm) is too long there. Status: buy (the owner has some, but will buy fresh).

## Capacitors (9) and diode

| Item | Qty | Where | Notes |
|---|---|---|---|
| 47 uF, 10 V or more, radial | 1 | C1 | 5 mm across, 2 mm lead spacing, 11.5 mm tall or less |
| 22 uF, 10 V or more, radial | 1 | C2 | the same size limits |
| 10 uF, 10 V or more, radial | 1 | C8 | the same size limits |
| 100 nF ceramic, radial | 5 | C3-C7 | 2.5 mm lead spacing, body about 3 mm wide |
| 100 nF ceramic, **axial** | 1 | C9 | lies flat beside U7: body about 3.8 x 2.6 mm, 7.5 mm between leads |
| 1N5817, DO-41 | 1 | D1 | |

Status: buy.

## Key block and assembly

For one socket board; building both kinds takes two of each printed part, insert and screw.

| Item | Qty | Notes | Status |
|---|---|---|---|
| Key block and washer | 1 each per socket board | printed in ASA, `hardware/plugkey/` | print |
| ruthex RX-M3x5x4 heat-set insert | 1 | | **on hand** |
| M3 x 10 button head screw (ISO 7380) | 1 | not longer | **on hand** |
| Kapton (polyimide) tape | a strip | over the socket board's trimmed tails, under the J4 cable | **on hand** |
| Flush cutters, solder, fine iron tip | - | leads under the carrier trimmed to 1 mm, socket board tails to 0.5 mm | check |
