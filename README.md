# coco3-gime87-tang (GIME-TANG)

A replacement for the CoCo 3's GIME chip: a Tang Nano 20K FPGA board on an adapter that plugs into the 68-pin GIME socket.
1987 GIME behaviour, 8 MB of memory, 2.86 MHz turbo, HDMI video.

**Early design. Nothing has run on real hardware. Do not plug anything into a CoCo yet.**
Licensing: GPL-3.0-or-later (FPGA core and software), CERN-OHL-S-2.0 (boards), CC BY-SA 4.0 (documentation); see [LICENSING.md](LICENSING.md).

| Path | What |
|---|---|
| [docs/STATUS.md](docs/STATUS.md) | Where the project stands, decisions, what is next |
| [fpga/](fpga/README.md) | The FPGA core, pin wiring, simulation, compiling |
| [docs/BOARDS.md](docs/BOARDS.md) | The two boards (carrier and socket board): pictures, parts, cables, check results |
| [hardware/](hardware/REQUIREMENTS.md) | Adapter boards: requirements, KiCad files, the scripts that generate and check them (`build.sh`) |
| `docs/port-scripts/` | The scripts that first adapted CoCoTANG's files, kept for the record |

| Carrier (main board), Tang and chips | Socket board (plug), in the GIME socket |
|---|---|
| ![Carrier](docs/img/main-board-3d-top.png) | ![Socket board](docs/img/plug-board-3d-top.png) |
