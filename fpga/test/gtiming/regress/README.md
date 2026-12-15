# HDMI picture regression programs

Small programs for the picture simulator (`sim/build_pic.sh`, `vpic`), used to check that renderer changes leave
ordinary screens pixel-identical and to exercise mid-line palette writes outside the main tests. Each loads at $3000.

| Program | Shows |
|---|---|
| `txt80.asm` | native 80-column text with attributes, 16 distinct palette entries, green border |
| `gfx4.asm` | native 320-pixel 4-colour graphics, byte pattern |
| `gfx16.asm` | native 160-pixel 16-colour graphics, byte pattern |
| `graster50.asm` | GRASTER at 50 Hz (330-line table, longer than the 314-line frame) |
| `grastercc.asm` | GRASTER in CoCo mode (VDG CG6, palette 0) |

Assemble with `build.py`'s assembler (`build.assemble_file`), write `<physical address> <byte>` pairs for physical
$73000 onward (CPU $3000 with BASIC's MMU), then a `vpic` script: `run 1300`, `pokes <file>`, `type EXEC&H3000~`,
`run 300`, `shot <file.ppm>` (`shot576` for 50 Hz). Compare frames from two builds pixel by pixel.
