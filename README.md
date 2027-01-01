# coco3-gime87-tang (GIME-TANG)

A replacement for the CoCo 3's GIME chip: a Tang Nano 20K FPGA board on an adapter that plugs into the 68-pin GIME socket.
1987 GIME behaviour, 8 MB of memory, 2.86 MHz turbo, HDMI video.

**Early design. No board has been built and nothing has run in a CoCo. Do not plug anything into a CoCo yet.** The FPGA code is
simulated, and has been loaded on a bare Tang Nano 20K only.
Known limitation: on a TV, turn HDMI-CEC off (Anynet+, Bravia Sync, SimpLink, and so on); the Tang's CEC pin carries a
memory address line (docs/BRINGUP.md, item 5).
Licensing: GPL-3.0-or-later (FPGA core and software), CERN-OHL-S-2.0 (boards), CC BY-SA 4.0 (documentation); see [LICENSING.md](LICENSING.md).

Branches: new work goes to `dev` first; `main` is as of 2026-12-23. Both are newer than the last release (v0.4.1). See [CHANGELOG.md](CHANGELOG.md) ("Unreleased") and [docs/STATUS.md](docs/STATUS.md).

| Path | What |
|---|---|
| [docs/STATUS.md](docs/STATUS.md) | Where the project stands, decisions, what is next |
| [docs/VARIANTS.md](docs/VARIANTS.md) | The basic and full variants: what each includes and where each part stands |
| [fpga/](fpga/README.md) | The FPGA core, pin wiring, simulation, compiling |
| [fpga/test/gtiming/](fpga/test/gtiming/README.md) | GIME87 test programs, their results and our core's |
| [docs/BUILD.md](docs/BUILD.md) | Building the boards and the first power-up, step by step (not tried yet) |
| [docs/proposals/](docs/proposals/README.md) | Proposals: what was planned before it was built, what is agreed, what is only an idea |
| [docs/VIDEO-MODES.md](docs/VIDEO-MODES.md) | Every video mode, the registers that select it, and whether a GIME87 has it |
| [docs/VIRTUAL-CARTS.md](docs/VIRTUAL-CARTS.md), [docs/REGISTERS.md](docs/REGISTERS.md) | Virtual cartridges and HDMI sound; GIME-TANG's own registers, $FF89 and $FF8A |
| [software/carts/](software/carts/README.md) | CARTS: turns the virtual cartridges on and off from Disk BASIC |
| [docs/BOARDS.md](docs/BOARDS.md) | The boards (carrier, socket board, debug socket board): pictures, parts, cables, check results |
| [hardware/](hardware/REQUIREMENTS.md) | Adapter boards: requirements, KiCad files, the scripts that generate and check them (`build.sh`) |
| `docs/port-scripts/` | The scripts that first adapted CoCoTANG's files, kept for the record |

![Carrier, socket board and debug socket board, to the same scale](docs/img/boards-to-scale.png)

The boards, to the same scale: the carrier (main board) holds the Tang and the chips; the socket board plugs into the GIME
socket; the debug socket board is used instead of the socket board on the bench and adds a header for the 21 unused GIME pins.

## Using this work

Copyright (c) 2026 Daniel Spears (coco-workshop). You may use, change and share it, also in things you sell, under its licences: boards CERN-OHL-S-2.0, code GPL-3.0-or-later,
documentation CC BY-SA 4.0. Keep the notices, share your changes under the same terms, and please credit it as

> Based on GIME-TANG by Daniel Spears (coco-workshop), https://github.com/coco-workshop/coco3-gime87-tang

What each licence asks for: [LICENSING.md](LICENSING.md). For a reference list: [CITATION.cff](CITATION.cff).

## Credits

GIME-TANG is a [coco-workshop](https://github.com/coco-workshop) project by Daniel Spears. It builds on other people's work;
thank you to all of them. Licences and exact versions are in
[LICENSING.md](LICENSING.md).

**Collaborator:** thank you to Baz ([DEBazinet](https://github.com/DEBazinet)), who runs the related
[Open Development GIME Replacement](https://github.com/DEBazinet/Open-Development-GIME-Replacement) project, for his feedback
on GIME-TANG.

**The FPGA core**
- [CoCoTANG](https://github.com/lfantoniosi/CoCoTANG) by lfantoniosi: the CoCo core for the Tang Nano 20K that ours is derived
  from.
- CoCo3FPGA by Gary Becker: the character and video reference that parts of the core follow.
- [HDMI core](https://github.com/hdl-util/hdmi) by Sameer Puri: HDMI encoding, sound and data packets.
- For the virtual sound cartridges: [JT49](https://github.com/jotego/jt49) and [JT89](https://github.com/jotego/jt89) by Jose Tejada (sound chips); the
  [Philharmonic 12](https://github.com/go4retro/Philharmonic12) schematic by go4retro (how a Symphony 12 is wired).
- For the Speech/Sound Cartridge, since dropped but still in the code: [Speech256](https://github.com/trcwm/Speech256) by Niels Moseley (speech chip) and
  [p5-NRL-TextToPhoneme](https://github.com/greg-kennedy/p5-NRL-TextToPhoneme) by Greg Kennedy (text-to-speech rules).

**How the GIME really works**
- [gime-die](https://github.com/brazilofmux/gime-die) by Stephen Dennis: the logic of the 1986 and 1987 GIME read from die
  photos, with Verilog and simulations of both chips (code and notes: MIT licence;
  [write-up](https://claude.ai/artifact/FWXp99JqrxmxNtzGMLoWLP)). A reference we check our core against. The die photos it
  is read from are by Sean Riddle, Erik Gavriluk and Roger Taylor; the 1987 font ROM transcription is Sean Riddle's.
- [gime-measurements](https://github.com/Frozenbeefpie/gime-measurements) by Luc Dion: *Tandy GIME (TCC1014) timing, measured
  on working 1986 and 1987 chips*, 2026, [doi.org/10.5281/zenodo.25545154](https://doi.org/10.5281/zenodo.25545154),
  [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Measurements we compare ours with.

**The boards and testing**
- [coco_motherboards](https://github.com/qbancoffee/coco_motherboards) by qbancoffee: the recreated CoCo 3 motherboard
  (26-3334), our reference for the GIME socket's wiring and the space around it.
- [MC6809 core](https://github.com/cavnex/mc6809) by Greg Miller: the cycle-accurate CPU in our simulations, and built into bring-up test T5 (`fpga/test/bringup/MC6809_LICENSE.txt`).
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
