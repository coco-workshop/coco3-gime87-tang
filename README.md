# coco3-gime87-tang (GIME-TANG)

A replacement for the CoCo 3's GIME chip: a Tang Nano 20K FPGA board on an adapter that plugs into the 68-pin GIME socket.
1987 GIME behaviour, 8 MB of memory, 2.86 MHz turbo, HDMI video.

**Early design. Nothing has run on real hardware. Do not plug anything into a CoCo yet.**
Known limitation: on a TV, turn HDMI-CEC off (Anynet+, Bravia Sync, SimpLink, and so on); the Tang's CEC pin carries a
memory address line (docs/BRINGUP.md, item 5).
Licensing: GPL-3.0-or-later (FPGA core and software), CERN-OHL-S-2.0 (boards), CC BY-SA 4.0 (documentation); see [LICENSING.md](LICENSING.md).

Branches: `main` holds the last release (v0.4.1, boards). `dev` holds all FPGA work since (virtual cartridges, GIME87
timing match, 50 Hz); see [CHANGELOG.md](CHANGELOG.md) ("Unreleased") and [docs/STATUS.md](docs/STATUS.md).

| Path | What |
|---|---|
| [docs/STATUS.md](docs/STATUS.md) | Where the project stands, decisions, what is next |
| [docs/VARIANTS.md](docs/VARIANTS.md) | The basic and full variants: what each includes and where each part stands |
| [fpga/](fpga/README.md) | The FPGA core, pin wiring, simulation, compiling |
| [fpga/test/gtiming/](fpga/test/gtiming/README.md) | GIME87 test programs, their results and our core's (`dev`) |
| [docs/VIRTUAL-CARTS.md](docs/VIRTUAL-CARTS.md), [docs/REGISTERS.md](docs/REGISTERS.md) | Virtual cartridges and HDMI sound; the $FFF0 device switch (`dev`) |
| [docs/BOARDS.md](docs/BOARDS.md) | The boards (carrier, socket board, debug socket board): pictures, parts, cables, check results |
| [hardware/](hardware/REQUIREMENTS.md) | Adapter boards: requirements, KiCad files, the scripts that generate and check them (`build.sh`) |
| `docs/port-scripts/` | The scripts that first adapted CoCoTANG's files, kept for the record |

| Carrier (main board), Tang and chips | Socket board (plug), in the GIME socket | Debug socket board, used instead of the socket board on the bench: adds a header for the 21 unused GIME pins |
|---|---|---|
| ![Carrier](docs/img/main-board-3d-top.png) | ![Socket board](docs/img/plug-board-3d-top.png) | ![Debug socket board](docs/img/plugdbg-board-3d-top.png) |
