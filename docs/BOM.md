# Parts list: carrier, socket board and debug socket board

Quantities are for one carrier with one socket board of either kind. References and values come from `hardware/main/bom.csv` and
`hardware/plug/bom.csv`. Part numbers are the ones chosen for this build; an equal part has to meet the notes beside it.

## Boards

| Item | Layers | Size | Notes |
|---|---|---|---|
| Carrier | 4 | 74.1 x 67.5 mm | |
| Socket board | 2 | 29.6 x 39.8 mm | |
| Debug socket board | 4 | 35.4 x 39.8 mm | takes the same parts as the socket board; only one of the two is fitted at a time |

All 1.6 mm thick, 1 oz copper, lead-free solder finish (gold is not needed: every part is through-hole), green mask (the gap between plug pads is too
small for black or white). The rings round the component holes are small: 0.185 mm on the socket board, 0.155 mm on the debug socket board, 0.25 mm on the
carrier, so the board maker must accept 0.18 mm on 2 layers and 0.15 mm on 4. Both socket boards have a 3.2 and a 2.8 mm unplated hole.

## Chips

| Part | Qty | Where | Notes |
|---|---|---|---|
| Tang Nano 20K, round gold pin headers soldered on | 1 | U1 | v3923. Buy it **without** headers: square ones do not fit the strips below ([BUILD.md](BUILD.md), part 0) |
| TI SN74LVC245AN, DIP-20 | 4 | U2-U5 | not LV, HC or AHC types: these must accept 5 V on a 3.3 V supply |
| TI SN74AHCT245N, DIP-20 | 1 | U6 | not HC or AHC: needs TTL-level inputs |
| TI CD74ACT05E, DIP-14 | 1 | U7 | **not CD74AC05E**: its inputs need more than the Tang's 3.3 V to be sure of a high |
| Mill-Max 310-47-120-41-001000, 1 x 20 machined strip | 2 | under the Tang | or 310-43-120-41-001000: the same strip with thicker gold |

The chips are soldered in, without sockets (owner, 2026-12-28). DIP-20 sockets are about 10.2 mm wide, which leaves 1.8 mm between them, less than the
2.6 mm body of C3-C7; and a socket for U7, under the Tang, would need a second pair of strips to raise the Tang.

## Connectors and cables

| Part | Qty | Where | Notes |
|---|---|---|---|
| Double-plastic pin header, 1 x 40, 2.54 mm, 15 mm long: A 3, B 6, C 6 mm | 1 | J5-J7 | cut into three 1 x 12; 6 mm ends down. See [BOARDS.md](BOARDS.md) |
| Amphenol HLW20R-2C7LF, 20-way 1.0 mm | 4 | J3, J4 on both boards | |
| Samtec TMS-117-01-L-S, 17 pins, 1.27 mm | 4 | socket board J1 | |
| Molex 0151670360, flat cable, 20-way 1.0 mm, 76 mm, **opposite-side contacts** | 1 | J3 | 76 to 80 mm |
| Molex 0151670364, flat cable, 20-way 1.0 mm, 127 mm, **opposite-side contacts** | 1 | J4 | 120 to 127 mm; 100 mm is too short. GCT 10-20-D-0127-C-4-08-4-T matches it on paper (0.3 mm ends) but is stiffer |
| HDMI cable or adapter, right-angle plug, full size | 1 | the Tang | metal end toward you, wide side up, cable to your right; 20 mm deep or less |

## Resistors (33), through-hole

| Value | Part | Body | Qty | Where |
|---|---|---|---|---|
| 33 ohm | Stackpole CF14JT33R0 | 1/4 W, 6.3 mm | 8 | R1-R8 |
| 100 ohm | CF14JT100R | 1/4 W, 6.3 mm | 2 | R24, R26 |
| 220 ohm | CF14JT220R | 1/4 W, 6.3 mm | 1 | R27 |
| 220 ohm | CF18JT220R | **1/8 W, 3.6 mm** | 2 | R29, R30 |
| 4.7 k | CF14JT4K70 | 1/4 W, 6.3 mm | 7 | R12, R13, R19-R22, R31 |
| 10 k | CF14JT10K0 | 1/4 W, 6.3 mm | 8 | R9-R11, R14-R18 |
| 10 k | CF18JT10K0 | **1/8 W, 3.6 mm** | 5 | R23, R25, R28, R32, R33 |

The seven small ones sit in 7.62 mm spaces, some of them under the Tang: a 1/4 W body (6.3 mm) is too long there.

## Capacitors (9) and diode

| Value | Part | Qty | Where | Notes |
|---|---|---|---|---|
| 47 uF 25 V, radial | Panasonic ECA-1EM470 | 1 | C1 | 10 V or more, 5 mm across, 2 mm lead spacing, 12.5 mm tall or less |
| 22 uF 50 V, radial | Wurth 860010672010 | 1 | C2 | the same limits |
| 10 uF 35 V, radial | Wurth 860010572002 | 1 | C8 | the same limits |
| 100 nF X7R, radial | Vishay K104K15X7RF5TL2 | 5 | C3-C7 | 2.5 mm lead spacing, body 4.0 x 2.6 mm |
| 100 nF X7R, **axial** | Vishay A104K15X7RF5TAA | 1 | C9 | lies flat beside U7: body 3.8 x 2.6 mm, 7.5 mm between leads |
| 1N5817, DO-41 | onsemi 1N5817G | 1 | D1 | |

## Key block and assembly

| Item | Qty | Notes |
|---|---|---|
| Key block and washer | 1 each per socket board | printed in ASA, `hardware/plugkey/` |
| ruthex RX-M3x5x4 heat-set insert | 1 per socket board | |
| M3 x 10 button head screw (ISO 7380) | 1 per socket board | not longer |
| Kapton (polyimide) tape | a strip | over the socket board's trimmed tails, under the J4 cable |

Leads under the carrier are trimmed to 1 mm, the socket board's tails to 0.5 mm.
