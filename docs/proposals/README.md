# Proposals

Ideas written down before anything is built. The pages in `docs/` say what the core does; a proposal says what it could do, and why. Each keeps the text it was judged by, with its status at the top and
the review's notes at the end. Left out here: comparisons with other machines and other people's hardware that nobody had checked.

| Proposal | What | Status |
|---|---|---|
| [Virtual sound cards](sound-carts.md) | Orchestra-90, CoCo PSG, Game Master and Symphony 12 over HDMI | **built** 2026-12-28 to 30 |
| [Enhanced text font](text-font.md) | 256 characters with line graphics | **built** 2026-12-31 |
| [Full-border modes](full-border.md) | 352 and 704 dots, 240 and 480 lines | **built** 2026-12-31; 704 dots in 256 colours wait for longer memory reads |
| [Function registers](function-registers.md) | 256 more registers behind $FF89 and $FF8A | **built** 2027-01-01 |
| [Setup menu](setup-menu.md) | settings on the screen, from the CoCo's own keyboard | **agreed;** step 1, the box with fixed pages, built 2026-12-31 |
| [Hardware sprites](sprites.md) | 32 sprites over any screen; first a pointer | proposed; the pointer trial is **built** 2027-01-01 |
| [Sprites: load list](sprites-load-list.md) | animation; one layout in RAM for sprites and tiles | proposed |
| [Tilemap backgrounds](tilemap.md) | one or two scrolling layers | proposed |
| [Sample player](sample-player.md) | 8 voices of sampled sound from RAM, over HDMI | **agreed;** **built** 2027-01-02, except one option: lining up the next sound of a voice to follow without a gap |
| [More columns and colours in text](text-modes.md) | 117 x 60, 16 colours, 256 colours | 16 colours **built** 2027-01-02; the rest proposed, **low priority** |
| [Fonts loaded by the program](loadable-fonts.md) | two fonts of 256 characters of the program's own, copied from RAM | **built** 2027-01-02 |

Also on file, in [ENHANCED-MODES.md](../ENHANCED-MODES.md): 640 x 450 in 256 colours (longer memory reads), palette bank and colour cells.

**Order (owner, 2026-12-31):** full-border modes, setup menu, sprite pointer trial, longer memory reads (the simulation says they fit, 2026-12-31), one-layer tile trial. The function registers come before the
pointer trial. The sample player comes after the pointer trial (owner, 2027-01-01).
