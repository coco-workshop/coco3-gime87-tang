# Status (2026-12-08)

## Where things stand
- **Core:** boots BASIC in simulation; memtest passes all 8192K and reads GIME87-XYZ; DUNGEON matches its screenshots pixel for pixel.
  Compiles with open-source tools. Untested: real hardware, sound, disks, HEXMAP, whether a monitor accepts the 59.92 Hz timing.
- **Schematic:** complete. ERC 0 violations, 51 netlist checks pass.
- **Board:** routed draft, 35 x 57 mm, 4 layers, 0 unconnected, 0 errors, 3 silkscreen warnings. **Not for ordering:** it probably
  will not fit an original case, because the Tang sits under the keyboard. The layout will be redone.
- **Tang Nano 20K:** ordered by the owner, due January 2027.

## Decisions (owner)
- HDMI only first. No Gowin software on the owner's PC.
- Must suit both the Neo case and an original CoCo 3 case.
- The Tang turned 90 degrees, with a cutout or notch for C9 as needed (owner's idea).

## Open choices
- **Where the Tang goes:** moved back behind the keyboard on one board, or on a second board joined by a short ribbon cable.
  The ribbon would allow all through-hole but must be simulated at turbo speed first.
- **68-pin plug:** 3D-printed body with 1.27 mm headers, or the Winslow W9327. Through-hole if the layout allows.

## Next
1. Owner: measure the original case (space above the GIME, keyboard rear edge, RF modulator height); photo of the motherboard.
2. Simulate the ribbon cable; choose the layout; show a placement mock-up before routing.
3. Test print of the plug.
4. When the Tang arrives: HDMI test alone, set its clock chip, measure its current and dimensions.
5. Independent review, then ordering. Nothing is ordered before the Tang tests pass.
6. Ask lfantoniosi about CoCoTANG's licence before anything is made public.
