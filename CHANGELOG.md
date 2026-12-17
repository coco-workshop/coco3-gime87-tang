# Changelog

Versions follow vMAJOR.MINOR.PATCH.

## v0.4.1 (2026-12-17)

- docs/BOARDS.md: the carrier (main board) and socket board (plug board) described in one place, with KiCad 10 renders
  of both sides of each and the copper plots; README shows both boards. No connections or positions changed.
- Socket board: J1's part text now names the Samtec strips with all 68 positions (it still described the earlier printed
  body with 47 pins); schematic, board and parts list.
- Licensing: CoCoTANG is GPL-3.0-or-later (2026-12-13), so the derived files are too. The repository is public from
  2026-12-17: GPL-3.0-or-later (FPGA core, scripts), CERN-OHL-S-2.0 (boards) and CC BY-SA 4.0 (documentation) now apply,
  texts in `LICENSES/`, and the GPL-3.0 text as the top-level `LICENSE`. README, LICENSING, fpga/README and STATUS updated.

## v0.4.0 (2026-12-09)

- Main board: R29 and R30 (220 ohms) in series with HSYNC and VSYNC; Q2 and Q3 moved beside Q1; C1, C2, C8 moved clear of the
  Tang's USB plug; Tang on low-profile sockets; cables now run near-to-near (J3) and far-to-far (J4), each folding on its own.
- Plug board: Samtec TMS pin strips, every position drilled 0.65 mm, rows at 12.30 mm; chamfer mark.
- "REMOVE THE GIME FIRST" on both boards. Both boards re-placed and re-routed; all checks pass.
- Main board: "flow" placement (Tang at the left, buffers in two rows, data resistors at the right) and routed with Freerouting
  through the shared pipeline (`hardware/fr/`): 35 vias instead of 113. Cable signal order changed to suit; plug board re-routed.
- Silkscreen moved to the new layout: 0 findings on both boards.
- Requirements: future virtual cartridges (Orchestra-90, Speech/Sound Cartridge, Glenside IDE on the TF card) and HDMI sound
  recorded as the direction, not agreed yet; how the CoCo answers their reads checked on the Athena schematic.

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
