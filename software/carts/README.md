# CARTS

Turns GIME-TANG's virtual cartridges on and off: Orchestra-90, CoCo PSG, Game Master, Symphony 12 and the Symphony 12's clock
([docs/VIRTUAL-CARTS.md](../../docs/VIRTUAL-CARTS.md)).

- **Run:** `LOADM"CARTS":EXEC` from Disk BASIC. 1-5 changes a line, 0 turns all off, ENTER ends it. A cartridge this build does not have says NOT BUILT IN.
- The setting stays through the reset button and is lost at power-off.
- Without a GIME-TANG it says so and changes nothing (two writes to $FFF0, which nothing uses).
- **Build:** `build.sh [out dir]` (LWTOOLS; with ToolShed also a disk image) makes `CARTS.BIN`, `CARTS.DSK`.

Tested in XRoar with the CoCo 3's ROMs (2026-12-28): no GIME-TANG, in 32 and 80 columns; the menu in 32 and 40 columns with `-DFAKE=n`, where RAM plays
$FFF0. Not yet run with a real GIME-TANG.
