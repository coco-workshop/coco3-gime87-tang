# Changelog

Versions follow vMAJOR.MINOR.PATCH.

## v0.3.3 (2026-12-09)

- Current signal list added to `docs/STATUS.md`.

## v0.3.2 (2026-12-08)

- Slow-signal simulation added: HSYNC and VSYNC need 220 ohms in series (not on the board yet).
- Independent review's findings recorded in `docs/STATUS.md`; notes corrected; FPGA core recompiled.
- CoCo3FPGA licence text (Gary Becker) added.

## v0.3.1 (2026-12-08)

- Board labels cleaned up; no routing changes.
- HLW20R-2C7LF footprint confirmed against the manufacturer's drawing.

## v0.3.0 (2026-12-08)

- Plug board made compact (about 30 x 40 mm, no tail) and centred on the socket.
- Cables changed to two 20-way 1.0 mm flat cables (Amphenol HLW20R-2C7LF at both ends). Both boards rerouted.
- Signal order on the cables and the memory-address traces changed.

## v0.2.1 (2026-12-08)

- 45-degree chamfers on both board outlines; Tang moved 0.6 mm to clear the cut; main board rerouted.

## v0.2.0 (2026-12-08)

- Redesigned as two through-hole boards: a main board on the memory connectors and a plug board in the GIME socket.
- Ribbon simulations; the turbo clock can no longer stall on a late signal.

## v0.1.0 (2026-12-08)

First import. Design stage, nothing tested on hardware.

- FPGA core for the GIME socket, adapted from CoCoTANG, with 2.86 MHz turbo.
- Adapter schematic and first routed board draft.
- Simulation, generator and checking scripts.
