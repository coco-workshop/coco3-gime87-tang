# Status (2026-12-08)

## Where things stand
- **Core:** boots BASIC in simulation; memtest passes all 8192K and reads GIME87-XYZ; DUNGEON matches its screenshots pixel for pixel.
  Compiles with open-source tools. Untested: real hardware, sound, disks, HEXMAP, whether a monitor accepts the 59.92 Hz timing.
- **Two boards, all through-hole, routed drafts** (`hardware/main`, `hardware/plug`; `hardware/build.sh` rebuilds and checks):
  main board about 74 x 65 mm, 4 layers; plug board 2 layers. 0 unconnected, 0 DRC errors, 0 ERC, 254 connection and position
  checks pass. The main board has 86 cosmetic warnings (silkscreen, part outlines touching). **Not reviewed; not for ordering.**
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
  board and unplug only at the plug board. Mock-up: `img/mockup-memory-area.png`.

## Cable simulation (2026-12-08)
- Turbo boot with 2 ns added each way: no bad reads, no address errors. 5 ns passes, 6 ns fails (address reaches the FPGA too late).
  The ribbon should add about 0.5 ns (`hardware/sim/ribbon_e_clock.cir`).
- E noise with 8 data lines switching: 0.1-0.3 V, 0.5 V at 15 nH of ground (`hardware/sim/ribbon_ssn.py`, cable values ASSUMED).

## Open
- HLW20R hole pattern: extended from the 16-way footprint in neo-wireless-kb; check against the Amphenol drawing before ordering.
- J4 cable: confirm the 4 in part (Molex 0151670362?) has opposite-side contacts, and its stock.
- 68-pin plug: 3D-printed body with 1.27 mm headers first; Winslow plug as the fallback.

## Next
1. Independent review of both boards.
2. Owner: space above the GIME in the original case (flat-cable connectors are 3.9 mm tall).
3. Test print of the plug.
4. When the Tang arrives: HDMI test alone, set its clock chip, measure its current and dimensions.
5. Independent review, then ordering. Nothing is ordered before the Tang tests pass.
6. Ask lfantoniosi about CoCoTANG's licence before anything is made public.
