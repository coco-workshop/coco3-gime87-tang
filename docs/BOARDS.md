# The boards (Rev A draft, 2026-12-19)

GIME-TANG uses two boards joined by two flat cables:

- the **carrier** (`hardware/main`, "main board"): sits on the motherboard's unused memory connectors CN4-CN6 and holds the
  Tang Nano 20K and every chip;
- the **socket board** (`hardware/plug`, "plug board"): a thin board that plugs into the GIME's 68-pin socket in place of
  the GIME and carries no parts other than its pins and two cable connectors.

A third board, the **debug socket board** (`hardware/plugdbg`), is the socket board plus a header carrying the 21 GIME pins
the socket board leaves unconnected, for bench work (below).

**For the next revision (owner, 2026-12-31):** print the licence and where the files are on each board: "Licensed under CERN-OHL-S v2" and github.com/coco-workshop/coco3-gime87-tang. Rev A, already
ordered, has only the project's name.

**Rev A. Not built yet, nothing has run on real hardware.** See [STATUS.md](STATUS.md) for what is still to check
before ordering. Both boards are all through-hole. `hardware/build.sh` regenerates the KiCad files and runs the checks; `hardware/fab.sh` then writes the Gerber and drill files.

Pictures: KiCad 10 renders of the current files (bare boards: parts that have no 3D model in the library are not drawn),
and copper plots. The 3D pictures are all shown at one scale (about 10 pixels per mm); click one for full size. The copper
plots are each at their own scale.

## Carrier (main board)

<img src="img/main-board-3d-top.png" width="840" alt="Carrier, top">
<img src="img/main-board-3d-bottom.png" width="840" alt="Carrier, underside">

![Carrier copper, top and underside](img/main-board.png)

| | |
|---|---|
| Size | 74.1 x 67.5 mm (front edge moved out 2.08 mm with J5, 2026-12-27) |
| Layers | 4: outer layers ground fill, inner 1 ground, inner 2 +3.3 V |
| Parts | 55: Tang Nano 20K (U1) on two 1 x 20 machined round-pin socket strips (Mill-Max 310-43-120-41-001000); SN74LVC245A x 4 (U2-U5), SN74AHCT245 (U6); CD74ACT05E (U7, under the Tang's USB-C end; U6 and U7 run from the Tang's 5 V, and U7 gate 4 enables U6 only while the CoCo is on); 1N5817 (D1); 33 resistors; 9 capacitors; 2 cable connectors (J3, J4: Amphenol HLW20R-2C7LF, 20-way 1.0 mm); 3 x 12-pin strips to the memory connectors (J5-J7, fitted from below) |
| Routing | Freerouting through the shared pipeline (`hardware/fr/`, best of 12 runs, 2026-12-27; 3 of them complete), 49 vias, worst detour 1.64x (DX1) |
| Power | the CoCo's 5 V (CN6 pin 11, via J7) feeds the 5 V parts directly and the Tang through D1, which stops the Tang's USB 5 V feeding back into the CoCo; the Tang supplies the 3.3 V |

Layout ("flow" placement): the Tang at the left (HDMI end at the top, USB end at the bottom; its full outline, both
ends and pin 1 are marked on the silkscreen, since nothing keys it: check its direction before power, docs/BRINGUP.md); address buffers U2 and U3 and
data buffer U4 in a row; input and output buffers U5 and U6 below them; data resistors R1-R8 at the right; the cable
connectors J3 (right) and J4 (left) at the bottom right; the memory-connector strips J5-J7 along the left and bottom edges.

Pins to CN4-CN6 (corrected 2026-12-27): J5-J7 stand over the openings of the motherboard's connectors, which are 2.1 mm beside
their solder holes. The layout until then had them over the solder holes and could not have been plugged in; `netcheck.py` compared with
the solder holes too, and now compares with the openings. Pin rows 40.64 mm across and 5.08 mm front to back from CN5 pin 1 to CN4 pin 1, as on
published RAM boards; each pin within 0.28 mm of the middle of its opening. From the Athena KiCad file and the connector's 3D model. **Confirmed with real pins (2026-12-28):**
three 12-pin strips in CN4-CN6 line up with a printed template of the carrier, all together, on a stock CoCo 3 and on the Athena. J6 and J7 pass between the Tang's left socket strip and R9-R22, so the Tang moved 3.46 mm left.
Assembly: solder J6 and J7 first (their joints are on the top, 0.4 mm from the strip's body) and check all 24 joints with a meter, pin to track and to the pins beside,
before fitting the Tang's strips: afterwards an iron can't reach them; and trim the leads beside them flush below.
The front edge reaches 0.5 to 0.8 mm over IC4 and IC5 (the PIAs; height not measured).

**The carrier stands 3.5 mm higher than an ordinary header would put it (2026-12-27).** On a stock CoCo 3 the relay RY1 (11 mm tall) stands about
10 mm further forward than on the Athena and reaches 8 mm under the carrier's rear edge, and C24 (13 mm tall) reaches 3 mm under it. So J5-J7
are double-plastic "board spacer" headers, 1x12 cut from 1x40: 15 mm long overall, A = 3 mm (up, through the carrier), C = 6 mm across the two plastics,
B = 6 mm (down, into CN4-CN6), 0.64 mm square pins. One plastic sits against the carrier, the other on the connector, which sets the height; the
connector's contacts close about 4.5 mm down (from its 3D model). Fitted upside down, only 3 mm would reach in, short of the contacts. One
40-pin strip makes one carrier. Figures from the seller's drawing: **measure one, and try it in CN4-CN6, before relying on them.** Fallbacks: the same header 17 mm long (C = 8 mm, 5.5 mm higher), or a Samtec ZW made to order.
Calculated on a stock CoCo 3: carrier underside 14.5 mm above the motherboard; relay about 3 mm clear (2.5 to 2.7 mm measured at a 3 mm raise), C24
about 1 to 1.5 mm, 6.5 to 7.5 mm between the HDMI connector and the lid's lowest rib. On the Athena the relay is 16 mm tall, taller than the raised
underside: the step in the rear edge clears it and must stay.
**After soldering, trim every lead under the carrier to 1 mm or less**, above all those over the relay: the rear of U2, C3, R2, R5 and R7.
J6 and J7 meet end to end with almost no gap: if both don't sit flat, file the plastic at their ends.
Part bodies: none overlap (all 50 courtyard warnings checked 2026-12-27; C2 was moved 0.5 mm away from R31, which it touched).

What each block is for:

| Block | Parts | Why |
|---|---|---|
| Address in, two halves | U2 U3 | 5 V bus into 3.3 V FPGA pins; 34 FPGA pins only |
| Data bus | U4, R1-R8 (33 ohm) | 5 V bus; the resistors tame ringing on the cable |
| Control in | U5 | R/W, /RESET, /IL0-2 are 5 V |
| Outputs | U6 | MC6809E: E high VCC - 0.75 V (4.25 V at 5 V), E low 0.4 V; Q high 2.0 V, low 0.6 V (Motorola data sheet). HD63C09E figures not yet checked |
| Open-drain | U7 (CD74ACT05E), R23 R25 R28 (10 k input pull-ups), R24 R26 (100 ohm), R27 (220 ohm), R31 (4.7 k /RESET pull-up), C9 | lines shared with the PIAs; CPU held in reset until the FPGA has loaded; replaces Q1-Q3 (2026-12-19: the transistors released /IRQ about 200 ns late) |
| Power-up defaults | R9-R18 | no chip selected, clocks low, buffers off while the FPGA loads |
| Stock RAM off | R19-R22 | /RAS, /CAS, /WE0, /WE1 pulled high so the motherboard RAM stays idle |
| HSYNC, VSYNC | R29 R30 (220 ohm) | stop ringing on the motherboard traces giving the PIA false edges (simulation) |
| Power | D1, C1-C8 | supply and decoupling |

## Socket board (plug board)

<img src="img/plug-board-3d-top.png" width="304" alt="Socket board, top">
<img src="img/plug-board-3d-bottom.png" width="304" alt="Socket board, underside">

![Socket board copper, top and underside](img/plug-board.png)

| | |
|---|---|
| Size | about 30 x 40 mm |
| Layers | 2, ground fill on both |
| Parts | J1, the 68-pin plug: Samtec TMS-117-01-L-S pin strips (posts 0.45 x 0.5 mm, measured), four per plug, every position drilled 0.70 mm (tails 0.57 mm corner to corner, measured), rows at 12.25 mm. The printed key block between the strips (`hardware/plugkey/`) stands on the socket floor; its square corner matches the socket's, but turned it still goes part way in, so go by the corner marks; an M3 x 10 button head screw through a 3.2 mm hole at the centre holds it, and its off-centre peg goes through a 2.8 mm hole beside pin 1, so it can't be screwed on turned. The strip plastic is then about 1.7 mm above the socket rim (model). Tried on a printed stand-in board in both sockets 2026-12-24: fits. J3 and J4, the same cable connectors as the carrier |
| Routing | our own router (Freerouting left 2 nets unrouted on this board) |
| Markings | pin 1; the plug's corners, three at 45 degrees and the square one at the back right; "front of computer" at the front pin row; "REMOVE THE GIME FIRST" |
| Assembly | the plug strips' tails come up through the board under the J4 cable: trim them to about 0.5 mm and cover them with Kapton tape. The key block is fitted before soldering: insert in, block up the pins with its peg in the board's hole, washer and M3 x 10 button head from the top, just snug (docs/BRINGUP.md, "Socket board assembly") |

The socket board joins each GIME pin either to a cable contact (the 30 fast signals: address, data, E, Q, R/W, S0-S2) or to
an unused Z pin of the socket (8 slow signals: /IL0-2, /FIRQ, /IRQ, /HSYNC, /VSYNC, /RESET), whose motherboard trace
carries it to CN4 and so to the carrier. No signal uses both. The full list is in [STATUS.md](STATUS.md) ("Signal list").

## Debug socket board (bench use)

<img src="img/plugdbg-board-3d-top.png" width="368" alt="Debug socket board, top">
<img src="img/plugdbg-board-3d-bottom.png" width="368" alt="Debug socket board, underside">

![Debug socket board copper: top, In1 (ground), In2, underside](img/plugdbg-board.png)

The socket board with its left edge (the GIME's pin-1 side) moved out 5.8 mm for J8, a 2 x 14 header (holes only) carrying
the 21 GIME pins the socket board leaves unconnected, with ground rows between the groups. Plug, J3, J4, the key block and
its screw are the same as on the socket board. Requirements, clearances and the per-wire table: REQUIREMENTS "Debug socket
board".

| | |
|---|---|
| Size | about 35 x 40 mm |
| Layers | 4: tracks on top, In2 and underside, ground fill on top and underside, In1 a solid ground plane |
| J8 (front to rear) | /WE0 /WE1; /CAS /RAS; GND GND; EXTAL XTAL; GND GND; R G; B CVIDEO; GND GND; RAMD0-7 in pairs; GND TEST; Z8 +5V. Pin 1 is the front inner hole; the board carries only the name J8, a square pad at pin 1 and a notch in the outline there; +5V (pin 28, rear outer hole) is not marked on it |
| +5V on J8 | VCC1, the GIME's supply (on the Athena fed from +5V through ferrite bead FB5), no protection: a short there shorts the CoCo's 5 V rail through FB5. Track 0.6 mm, kept 0.3 mm from everything else |
| Routing | Freerouting through `hardware/fr/` (best of 4 runs, 2026-12-22, re-routed for the +5V clearance). On 2 layers neither Freerouting nor our own router finished it |
| Clearance | on the Athena the strip passes over C64 (5.0 mm tall) with the board's underside about 10 mm up (rim measured, the rest from the key block model); it stops 4.6 mm from the socket wall, short of CN2 (9.5-10 mm) and L1 |

## Cables

Two 20-way 1.0 mm flat cables, contacts on opposite sides (Type D), each with one 45-degree fold:

- **J3, address:** carrier right connector to the socket board's rear one, near to near. Molex 0151670360 (3 in).
- **J4, data and timing:** carrier left connector, over J3, to the socket board's front one, far to far. Molex 0151670364 (5 in).

Each cable folds on its own (J4's over J3's), so the stack never flips. The cables carry signals and grounds only (no
power). Not 0151670361 or 0151670363: those are same-side.

## Check results (carrier 2026-12-27, socket boards 2026-12-24)

All three boards: 0 unconnected, 0 DRC errors, 0 ERC; 419 connection and position checks pass (254 for the carrier and
socket board, 165 for the debug socket board: it keeps every socket-board connection, and each J8 pin reaches the GIME pin
the Athena netlist gives for its signal); 0 silkscreen findings.
Debug socket board: courtyard warning J1-J4 as on the socket board; 2 track pieces under 0.15 mm; detour 1.11x overall,
worst RAMD4 1.79x; 13 vias; +5V at least 0.30 mm from everything else (its own rule; DRC refills the pours first); nearest track 4.04 mm from the screw's centre (keep-out 3.8 mm; the ground fill comes nearer, as on the socket board, by design). Reports under `hardware/plugdbg/`.
Plug pads moved in 0.05 mm on both socket boards (2026-12-24, rows at 12.25 mm). By hand in the saved routes, ten track runs beside
them moved in 0.04 to 0.15 mm (2 on the socket board, 8 on the debug socket board) to keep their spacing; no via moved, no
connection changed. Spacing also passes the board house's limits: socket board 0.1524 mm, debug socket board 0.127 mm.
Plug pads widened along the row on both (2026-12-28) for JLCPCB's ring limits: 0.97 to 1.07 mm (socket board) and 1.01 mm (debug socket board), which leaves
0.20 and 0.26 mm between neighbouring pads (0.30 before): check for solder bridges. Holes and pin positions unchanged. On the debug
socket board six track runs moved in 0.002 to 0.03 mm for it, no via; +5V keeps 0.30 mm except between its plug pad and the two beside it (0.26 mm).
The rest of this section is the carrier and socket board:
Warnings, by design: courtyards touching (carrier 50: resistors at 2.54 mm, decoupling capacitors beside their chips, chips
end to end, U7 beside R17, J6 and J7 between the Tang's strip and the resistors; socket board 1, J1 and J4); short track pieces under 0.15 mm (carrier 14, socket board 56).
Detours within the 2.5x target on both: carrier worst DX1 1.64x (49 vias); socket board worst D6 2.47x (43 vias), with
the copper kept clear round the key block's screw hole. The reports are `hardware/main/drc.rpt`, `erc.rpt` and the same
under `hardware/plug/`.

## Not yet confirmed

- Cable lengths: measured with paper strips on a stock CoCo 3 (2026-12-28): 65 mm (J3) and 110 mm (J4), connector ends included. The 3 in and 5 in parts
  above leave 11 and 17 mm spare; other makes at 80 mm (J3) and 120 mm (J4) leave 15 and 10 mm. 100 mm is too short for J4. Not tried with real cables.
- Plug: the fit is confirmed (2026-12-24, REQUIREMENTS "Socket board key"); electrical contact of the 68 pins is not tested
  until a board is built.
- Tang supply current in a CoCo (0.21 A measured on USB with test designs, STATUS A13). /RESET high level in a CoCo (4.0 V needed
  by an MC6809E; see REQUIREMENTS).
- Debug socket board: about 5.9 mm from its rear-left corner to the flat cables' turn toward the carrier (ASSUMED 21 mm
  cable width). The parts under it are measured (REQUIREMENTS "Debug socket board").
- HDMI: 25 mm from the Tang's connector to the back shell, over the DIN ports (stock CoCo 3, measured 2026-12-27), so a right-angle plug,
  turned sideways: the DIN ports are 18 mm tall, which leaves about 13 to 15 mm below the socket's centre, and the lid is 6.5 to 7.5 mm above it. The flat cables' clearance beside RF1 (about 1 mm) is still to check.
