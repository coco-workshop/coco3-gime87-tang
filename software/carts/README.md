# CARTS

Turns GIME-TANG's virtual cartridges on and off: Orchestra-90, CoCo PSG, Game Master, Symphony 12 and the sound clock
([docs/VIRTUAL-CARTS.md](../../docs/VIRTUAL-CARTS.md)).

- **Run:** `LOADM"CARTS":EXEC` from Disk BASIC. 1-5 changes a line, 0 turns all off, ENTER ends it. A cartridge this build does not have says NOT BUILT IN.
- **5 SOUND CLOCK:** FIXED keeps the normal pitch at any CPU speed; FOLLOWS CPU is what a real card does that runs from the CPU's clock. Of the cards so far only the
  Symphony 12 uses it; without one it says NOT USED.
- The setting stays through the reset button and is lost at power-off.
- Without a GIME-TANG it says so and changes nothing (writes to $FF8A and $FF89, where a CoCo 3 has nothing).
- **Build:** `build.sh [out dir]` (LWTOOLS; with ToolShed also a disk image) makes `CARTS.BIN`, `CARTS.DSK`.

Tested in XRoar with the CoCo 3's ROMs: no GIME-TANG, in 32 and 80 columns; the menu in 32 and 40 columns with `-DFAKE=n`, where RAM plays the registers. Again in 32
columns for $FF89 and the sound clock line (2026-12-30). Not yet run with a real GIME-TANG.
