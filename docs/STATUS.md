# Status (2026-12-08)

## Where things stand
- **Core:** boots BASIC in simulation; memtest passes all 8192K and reads GIME87-XYZ; DUNGEON matches its screenshots pixel for pixel.
  Compiles with open-source tools. Untested: real hardware, sound, disks, HEXMAP, whether a monitor accepts the 59.92 Hz timing.
- **Two boards, all through-hole, routed drafts** (`hardware/main`, `hardware/plug`; `hardware/build.sh` rebuilds and checks):
  main board about 74 x 65 mm, 4 layers; plug board 2 layers. 0 unconnected, 0 DRC errors, 0 ERC, 254 connection and position
  checks pass. Cosmetic warnings: main 33, plug 3 (almost all part outlines touching). **Not for ordering yet: see Review.**
- **Two-layer main board, tried:** the signals route, but the ground breaks into about 35 pieces with 19 missing connections.
- The earlier one-board design is in `hardware/old-one-board`.
- **Tang Nano 20K:** ordered by the owner, due January 2027.

## Decisions (owner)
- HDMI only first. No Gowin software on the owner's PC.
- Must suit both the Neo case and an original CoCo 3 case (about 40 mm headroom, owner's earlier measurement, approximate).
- **Two boards (approved 2026-12-08):** a main board on the memory connectors CN4-CN6 with the Tang and all chips, and a thin
  board in the GIME socket, joined by two 20-way 1.0 mm flat cables
  (J3 3 in, J4 4 in, contacts on opposite sides, one 45-degree fold each). All through-hole. Connector: Amphenol HLW20R-2C7LF,
  as on the keyboard boards; rated 10 (series data sheet) or 30 (product page) cycles, so leave the cables plugged into the main
  board and unplug only at the plug board. Early mock-up, since superseded: `img/mockup-memory-area.png`.

## Cable simulation (2026-12-08)
- Turbo boot with 2 ns added each way: no bad reads, no address errors. 5 ns passes, 6 ns fails (address reaches the FPGA too late).
  The ribbon should add about 0.5 ns (`hardware/sim/ribbon_e_clock.cir`).
- E noise with 8 data lines switching: 0.1-0.3 V, 0.5 V at 15 nH of ground (`hardware/sim/ribbon_ssn.py`, cable values ASSUMED).

## Slow-signal simulation (2026-12-08)
- HSYNC and VSYNC ring badly on the Z traces: in the worst case the PIA sees false edges. **220 ohms in series with each fixes it.**
- With those, IRQ, FIRQ and RESET stay well above 2 V. IRQ takes 0.25 us to rise after release, quick enough for turbo.
  (`hardware/sim/z_slow_signals.py`; trace and coupling values ASSUMED.)

## Review (2026-12-08, independent)
No wiring errors; GIME pin-out, memory connectors, cable order and cable type confirmed. To fix in the next layout:
- Add 220 ohms in series with HSYNC and with VSYNC at U6 (from the simulation, not the review).
- Plug pin holes: 0.60 mm is too small for 0.45 mm square pins. Choose the pin, then about 0.70 mm.
- Plug J3's solder tails cross the socket rim: hold the board about 2.5 mm above the rim.
- "REMOVE GIME FIRST" on both boards: a fitted GIME would fight U6 on Z4 and Z7.
- Mark the socket's chamfered corner (front left) on the plug; note the soldering order (J1 before J3 and J4).
- C1 and C2 may block the Tang's USB plug.
To check with the printed fit template: HDMI cable room behind the Tang (about 25 mm), cables beside RF1 (about 1 mm).
On the real Tang: Q_3V must stay low before the FPGA loads. Never load FPGA-Companion firmware (it drives pins 76 and 86).

## Open
- Flat cables: confirm the Molex end thickness is 0.3 +/- 0.05 mm (FCI JSA 93383).
- Cable parts: J3 Molex 0151670360 (3 in), J4 0151670362 (4 in), both opposite-side (Type D). **Not 0151670361: same-side.** Check J4's stock.
- 68-pin plug: 3D-printed body with 1.27 mm headers first; Winslow plug as the fallback.

## Next
1. Owner: printed fit template in the computer. Then fix the review items and reroute.
2. Owner: space above the GIME in the original case (flat-cable connectors are 3.9 mm tall).
3. Test print of the plug.
4. When the Tang arrives: HDMI test alone, set its clock chip, measure its current and dimensions.
5. A second review of the changes, then ordering. Nothing is ordered before the Tang tests pass.
6. Ask lfantoniosi about CoCoTANG's licence before anything is made public.
