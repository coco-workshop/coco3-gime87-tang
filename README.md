# coco3-gime87-tang (GIME-TANG)

A replacement for the CoCo 3's GIME chip: a Tang Nano 20K FPGA board on an adapter that plugs into the 68-pin GIME socket.
1987 GIME behaviour, 8 MB of memory, 2.86 MHz turbo, HDMI video.

**Early design. Nothing has run on real hardware. Do not plug anything into a CoCo yet.**
Known limitation: on a TV, turn HDMI-CEC off (Anynet+, Bravia Sync, SimpLink, and so on); the Tang's CEC pin carries a
memory address line (docs/BRINGUP.md, item 5).
Licensing: GPL-3.0-or-later (FPGA core and software), CERN-OHL-S-2.0 (boards), CC BY-SA 4.0 (documentation); see [LICENSING.md](LICENSING.md).

Branches: `main` holds the current board drafts and documentation, and the FPGA code as released in v0.4.1.
[`dev`](https://github.com/coco-workshop/coco3-gime87-tang/tree/dev) holds all FPGA work since (virtual cartridges, GIME87
timing match, 50 Hz), which the documentation describes; see [CHANGELOG.md](CHANGELOG.md) ("Unreleased") and
[docs/STATUS.md](docs/STATUS.md). **The boards need the FPGA code on `dev`:** two pins (D6 and the /RESET drive) changed
places after v0.4.1, so don't use the FPGA code on `main` with these boards, or rebuild the boards from it.

| Path | What |
|---|---|
| [docs/STATUS.md](docs/STATUS.md) | Where the project stands, decisions, what is next |
| [docs/VARIANTS.md](docs/VARIANTS.md) | The basic and full variants: what each includes and where each part stands |
| [fpga/](fpga/README.md) | The FPGA core, pin wiring, simulation, compiling |
| [fpga/test/gtiming/](https://github.com/coco-workshop/coco3-gime87-tang/blob/dev/fpga/test/gtiming/README.md) | GIME87 test programs, their results and our core's (`dev`) |
| [docs/VIRTUAL-CARTS.md](docs/VIRTUAL-CARTS.md), [docs/REGISTERS.md](docs/REGISTERS.md) | Virtual cartridges and HDMI sound; the $FFF0 device switch (`dev`) |
| [docs/BOARDS.md](docs/BOARDS.md) | The boards (carrier, socket board, debug socket board): pictures, parts, cables, check results |
| [hardware/](hardware/REQUIREMENTS.md) | Adapter boards: requirements, KiCad files, the scripts that generate and check them (`build.sh`) |
| `docs/port-scripts/` | The scripts that first adapted CoCoTANG's files, kept for the record |

![Carrier, socket board and debug socket board, to the same scale](docs/img/boards-to-scale.png)

The boards, to the same scale: the carrier (main board) holds the Tang and the chips; the socket board plugs into the GIME
socket; the debug socket board is used instead of the socket board on the bench and adds a header for the 21 unused GIME pins.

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
