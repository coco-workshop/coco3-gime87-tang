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

## Credits

GIME-TANG is a [coco-workshop](https://github.com/coco-workshop) project by Daniel Spears. It builds on other people's work;
thank you to all of them. Licences and exact versions are in
[LICENSING.md](https://github.com/coco-workshop/coco3-gime87-tang/blob/dev/LICENSING.md).

**Collaborator:** thank you to Baz ([DEBazinet](https://github.com/DEBazinet)), who runs the related
[Open Development GIME Replacement](https://github.com/DEBazinet/Open-Development-GIME-Replacement) project, for his feedback
on GIME-TANG.

**The FPGA core**
- [CoCoTANG](https://github.com/lfantoniosi/CoCoTANG) by lfantoniosi: the CoCo core for the Tang Nano 20K that ours is derived
  from.
- CoCo3FPGA by Gary Becker: the character and video reference that parts of the core follow.
- [HDMI core](https://github.com/hdl-util/hdmi) by Sameer Puri: HDMI encoding, sound and data packets.
- For the optional Speech/Sound Cartridge (on the `dev` branch): [JT49](https://github.com/jotego/jt49) by Jose Tejada (sound chip),
  [Speech256](https://github.com/trcwm/Speech256) by Niels Moseley (speech chip) and
  [p5-NRL-TextToPhoneme](https://github.com/greg-kennedy/p5-NRL-TextToPhoneme) by Greg Kennedy (text-to-speech rules).

**The boards and testing**
- [coco_motherboards](https://github.com/qbancoffee/coco_motherboards) by qbancoffee: the recreated CoCo 3 motherboard
  (26-3334), our reference for the GIME socket's wiring and the space around it.
- [MC6809 core](https://github.com/cavnex/mc6809) by Greg Miller: the cycle-accurate CPU in our simulations.
- The XRoar and MAME emulators: stand-ins to compare against where a real GIME had not been measured.
- Sipeed: the Tang Nano 20K, and its published schematics and drawings.

**Tools:** KiCad, Freerouting, Gowin EDA, Verilator, Icarus Verilog, LWTOOLS, ToolShed, trimesh and Shapely.

The Color Computer 3 and its GIME chip were Tandy's products. This project is not affiliated with Tandy or endorsed
by any of the people, projects and companies named here.

## Other GIME replacements

| Project | By | Notes |
|---|---|---|
| [GIME-X](https://thezippsterzone.com/2019/03/27/gime-x/) | Ed Snider (The Zippster Zone), with Gary Becker | No longer made |
| [GIME-Z](https://cocobits.org/products/gime-z-upgrade-for-the-color-computer-3) | AC's 8-Bit Zone | Sold through CoCo Bits |
