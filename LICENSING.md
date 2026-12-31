# Licensing

**Copyright (c) 2026 Daniel Spears (coco-workshop).** Everything here that the table below calls our own, and our changes to the rest: boards, code, tests, measurements, pictures and
documentation. Source: <https://github.com/coco-workshop/coco3-gime87-tang>. The other parts belong to the people named with them.

**If you use this work, keep these notices and say where it comes from:**

> Based on GIME-TANG by Daniel Spears (coco-workshop), https://github.com/coco-workshop/coco3-gime87-tang

- **Boards (CERN-OHL-S-2.0):** keep the notices in the files, say what you changed and when, and give the people who get a board the changed design files or the address where they are.
- **Code (GPL-3.0-or-later):** keep the copyright lines, mark your changes with a date, and pass on the source under the same licence.
- **Documentation and pictures (CC BY-SA 4.0):** credit as above, link the licence, say what you changed, and share changed versions under the same licence.

This is a summary; the licence texts decide. `CITATION.cff` has the same for a reference list.

The repository is public (from 2026-12-17). Licence texts are in `LICENSES/`. The top-level `LICENSE` is the GPL-3.0 text
(the main licence, so GitHub can show it); the table below says which licence covers which part.

| What | Position |
|---|---|
| `fpga/rtl`, `docs/port-scripts` | Derived from [CoCoTANG](https://github.com/lfantoniosi/CoCoTANG) (lfantoniosi, commit 5ae5314). CoCoTANG is GPL-3.0-or-later (its LICENSE and README, commit 2b01dce, 2026-12-13), so these are **GPL-3.0-or-later**. Full text: `LICENSES/GPL-3.0.txt`. Each derived file has a header naming CoCoTANG and our modification (GPL-3.0 section 5a); `fpga/rtl/gime_socket_bus.v` is our own, also GPL-3.0-or-later |
| CoCo3FPGA character and video reference used by CoCoTANG | Copyright (c) 2008 Gary Becker; redistribution allowed with notice. Full text: `fpga/COCO3FPGA_VIDEO_LICENSE.txt`; named in the headers of the files that follow it |
| `fpga/rtl/hdmi_packets.v`, `fpga/rtl/hdmi_encoder.v` (HDMI packets and data islands) | Ported from Sameer Puri's HDMI core ([hdl-util/hdmi](https://github.com/hdl-util/hdmi), MIT OR Apache-2.0), used under MIT; notice in each file, full text `fpga/HDMI_CORE_LICENSE.txt` |
| `fpga/rtl/gime_jt49.v` (from [JT49](https://github.com/jotego/jt49)) and `fpga/rtl/jt89/` (from [JT89](https://github.com/jotego/jt89)), Jose Tejada | Changed copies; our changes are named in each changed file. **GPL-3.0-or-later**; full text `fpga/rtl/jt89/LICENSE` and `LICENSES/GPL-3.0.txt` |
| `fpga/rtl/gime_cart_*.v`, `fpga/rtl/gime_sound_mix.v`, `software/` | Our own work, **GPL-3.0-or-later** |
| `hardware/` | Our own work (uses only facts from CoCoTANG's files: the Tang Nano 20K pin mapping and header spacing; `hardware/netcheck.py` reads CoCoTANG's schematic at check time, nothing copied); **CERN-OHL-S-2.0**. Full text: `LICENSES/CERN-OHL-S-2.0.txt` |
| Our own scripts and test benches outside `hardware/` | **GPL-3.0-or-later**. Full text: `LICENSES/GPL-3.0.txt` |
| Documentation | **CC BY-SA 4.0**. Full text: `LICENSES/CC-BY-SA-4.0.txt` |

## Third-party code the FPGA build uses from the CoCoTANG checkout (not copied into this repository)
| Code | Used for | Licence (as stated by its source) |
|---|---|---|
| `video/hdmi/tmds_channel.sv` (Sameer Puri) | TMDS encoding | MIT OR Apache-2.0 (upstream LICENSE-MIT/-APACHE; CoCoTANG carries no licence text) |
| `third_party/jt49` (Jose Tejada, commit 47301ed) | the parts of JT49 we did not change (CoCo PSG, Symphony 12, SSC) | GPL-3.0-or-later (LICENSE in that folder) |
| `third_party/ssc_speech` (Speech256, trcwm, commit 4c311cf) | SSC speech chip (dropped 2026-12-28: only with `ENABLE_SSC=1`) | source headers GPL-3.0-or-later, upstream LICENSE says LGPL-3.0; treated as GPL-3.0 (as CoCoTANG does) |
| `audio/coco_ssc_tts_rom.v` (generated from nrl_tts, Greg Kennedy) | text-to-speech rules (as above) | Unlicense |
| other CoCoTANG files (`coco_orchestra90.v`, `coco_psg_mix.v`, ...) | as named | CoCoTANG: GPL-3.0-or-later |

If any of these are ever copied into this repository, their licence texts come with them. All of them are compatible
with GPL-3.0-or-later. Not a licence matter but worth knowing before any product is sold: the HDMI core's README notes
that HDMI is not royalty-free and commercial products may need an adopter agreement with HDMI LA (not legal advice).

Never add the CoCo 3 BASIC ROM, or files built from it, to this repository.
