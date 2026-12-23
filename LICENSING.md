# Licensing

The repository is public (from 2026-12-17). Licence texts are in `LICENSES/`. The top-level `LICENSE` is the GPL-3.0 text
(the main licence, so GitHub can show it); the table below says which licence covers which part.

| What | Position |
|---|---|
| `fpga/rtl`, `docs/port-scripts` | Derived from [CoCoTANG](https://github.com/lfantoniosi/CoCoTANG) (lfantoniosi, commit 5ae5314). CoCoTANG is GPL-3.0-or-later (its LICENSE and README, commit 2b01dce, 2026-12-13), so these are **GPL-3.0-or-later**. Full text: `LICENSES/GPL-3.0.txt`. The per-file headers naming CoCoTANG and our changes are on the `dev` branch and come to `main` with the next release |
| CoCo3FPGA character and video reference used by CoCoTANG | Copyright (c) 2008 Gary Becker; redistribution allowed with notice. Full text: `fpga/COCO3FPGA_VIDEO_LICENSE.txt` |
| `hardware/` | Our own work (uses only facts from CoCoTANG's files: the Tang Nano 20K pin mapping and header spacing; `hardware/netcheck.py` reads CoCoTANG's schematic at check time, nothing copied); **CERN-OHL-S-2.0**. Full text: `LICENSES/CERN-OHL-S-2.0.txt` |
| Our own scripts and test benches | **GPL-3.0-or-later**. Full text: `LICENSES/GPL-3.0.txt` |
| Documentation | **CC BY-SA 4.0**. Full text: `LICENSES/CC-BY-SA-4.0.txt` |

Never add the CoCo 3 BASIC ROM, or files built from it, to this repository.
