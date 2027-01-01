# GIME-TANG: on-screen setup menu (proposal)

> **Status:** **Agreed (owner, 2026-12-31). Step 1, the box on HDMI with fixed pages, is built and right on a bare Tang (Tang 3);** nothing in the menu works yet. The rest after the first run in a CoCo.
> The text below is from before the work, less a few parts ([why](README.md)); the notes at the end say what has changed. [All proposals](README.md)

2026-12-31.

**State:** the owner has agreed what is listed under "Decided"; the points under "Decisions wanted" are open. **Nothing is built or simulated.**

Written against `dev` at [0fc2f2d](https://github.com/coco-workshop/coco3-gime87-tang/commit/0fc2f2d0fc09a81dc2d19e527c1fff402cf4cb5f), from reading
[gime_tang_top.v](../../fpga/rtl/gime_tang_top.v),
[coco3_dvi.sv](../../fpga/rtl/coco3_dvi.sv),
[REGISTERS.md](../REGISTERS.md) and
[REQUIREMENTS.md](../../hardware/REQUIREMENTS.md), from qbancoffee's 26-3334 board file and the CoCo 3 ROM.

## Summary

- **Goal:** change GIME-TANG's settings from the CoCo's own keyboard, with the case closed and no added button.
- **Two ways in, one menu:**
  - **Reset setup:** hold the reset button about 2 seconds. Always available, but the running program is lost.
  - **Live setup:** a special key sequence. The program is paused and carries on afterwards. Works with many programs, not all.
- **How:** the menu is a small 6809 program inside the FPGA. The CoCo's CPU runs it and reads the keyboard through the PIA as usual. The picture is an overlay on HDMI.
- **No board change and no new public address.**
- **Parity:** nothing on the CPU's bus changes until the user asks for the menu.

## Why the CPU has to read the keys

| Fact | Basis | Consequence |
|---|---|---|
| The carrier's data buffer points outward in every read | read in the source | The FPGA never sees which key a program read |
| The FPGA sees every write to $FF02, the keyboard column | read in the source | It knows which column is being scanned |
| All seven keyboard rows go through IC14 (74LS30) and IC15 to /IL1, a GIME pin | read in the board file; the Tandy board not checked | It knows that *some* key in that column is down, not which |
| The joystick buttons share rows 1 to 4 | read in the board file | They look like keys on /IL1 |
| /HALT and /NMI don't reach the GIME socket | REQUIREMENTS.md | The FPGA cannot halt the CPU |
| The FPGA already answers $FFEF itself and keeps the ROM off the bus | read in the source | The same method can supply the menu's code |

So the FPGA can *suspect* a key combination by itself, but only code running on the CPU can *confirm* it. The live option uses both.

For the watcher: a write to $FF02 is a column only while $FF03 bit 2 is 1; otherwise it sets the port's direction. /IL1 needs time to settle after a column change, so take it when the program reads $FF00.

## Way in 1: reset setup

1. The user holds reset. After about 2 seconds the overlay shows `RELEASE FOR SETUP`. A shorter press is a normal reset.
2. On release the CPU reads its reset vector. The FPGA answers with the menu's address instead of the ROM's.
3. The menu runs with its code, stack and variables in FPGA memory. CoCo RAM is not touched.
4. On leaving, with ENTER or BREAK, the FPGA pulses /RESET, a line it already drives while loading. The CoCo then starts as after any reset, with every chip in its normal state.

Details to respect:
- Only a reset held by the user counts, not power-up, FPGA loading, or the pulse in step 4.
- CTRL+ALT+reset still works with a short press.
- The HDMI encoder and frame timing are not reset by the CoCo's reset (read in the source), so the message should be able to show while reset is held. Not simulated.

This also settles the reset-button toggle listed under "Still to settle" in REGISTERS.md.

## Way in 2: live setup

### The key sequence

**Hold F1 and F2 together for 1 second, let go, then press F1 and F2 together again within 3 seconds.**

| Step | What the FPGA does | Effect on the program |
|---|---|---|
| 1. F1+F2 held for 1 s | Sees keys down in both columns, by the program's own keyboard scan | none |
| 2. Prompt | Shows `SETUP? PRESS F1+F2 AGAIN` on HDMI for 3 s | none |
| 3. F1+F2 again | Waits for the program's next interrupt and answers its vector with the menu's address | paused |
| 4. Check | Menu code reads the keyboard. If it isn't really F1 *and* F2, it returns at once | a delay of roughly 100 to 200 CPU cycles (estimate), only on a false alarm |
| 5. Menu | Opens | paused until the user leaves |

- **Two safeguards:** a chance combination in a game can at most bring up the prompt. Opening needs the second press and a check of the real keys.
- The FPGA accepts step 1 only if the program scans the two columns separately. A program that selects all columns at once would make any held key look like F1+F2.
- F1 and F2 suit this because CoCo 1 and 2 software cannot know them, and the joystick buttons are not on their row. NitrOS-9 and other CoCo 3 programs may use them singly; not checked.
- The program also sees these key presses. The menu waits until all keys are up before it returns.

### Pausing and resuming

1. **Entry on the program's own interrupt.** The FPGA never raises one. An IRQ or FIRQ the program was due to get has just saved the return address on a valid stack.
2. **Recognising it:** reads of $FFF8 or $FFF6 after a run of stack writes. That tells an interrupt from a program that reads the vectors as data.
3. **A 4K window at $E000-$EFFF** then answers from FPGA memory, whatever the MMU says. Writes there go to FPGA memory too, so CoCo RAM under it is safe.
4. The menu masks interrupts, saves all registers the interrupt did not, and moves the stack into the window.
5. **On leaving** it puts back the column register, CPU registers and stack, and ends with RTI. The window closes as that last instruction is fetched, so its stack reads come from the program's memory.
6. **The program's interrupt is still waiting,** as the menu never acknowledged it. The CPU takes it straight away.

Points that need care:
- **PIA flags.** Reading $FF02 clears the vertical sync flag, so the menu never reads it; the FPGA remembers the last column written. Reading $FF00 is unavoidable and clears the horizontal sync flag. A program that uses that PIA interrupt loses one.
- **PIA caught in setup:** if $FF01 or $FF03 shows a direction register selected, the menu returns at once.
- **An FIRQ just as the menu starts** (from a cartridge, for example) must end up in the menu, not in the program's handler, which the window may cover. Idea: answer that vector with the menu's address too, and let the menu drop the extra stack frame. To be worked out and simulated.
- **NMI cannot be masked.** One arriving while the menu is open would go to the program's handler. **Not solved.** Disk transfers use NMI, but with interrupts masked, when the menu can't open.
- **6309 native mode** stacks more bytes. RTI takes them back in the same mode, so it should work. To be tested.

### When it cannot open

| Program | What happens |
|---|---|
| Keeps interrupts masked, or uses none | Never opens. The message below appears |
| Scans all columns at once, or only reads the joystick | No prompt |
| In a disk or serial transfer with interrupts masked | Opens if the transfer ends within 2 seconds, otherwise the message below. Try again afterwards |
| Crashed | Usually does not open |

If the prompt was answered but no interrupt comes within 2 seconds, the FPGA gives up waiting and the overlay shows `CAN'T PAUSE NOW - HOLD RESET` for 3 seconds.

### BASIC

Live setup should open at the `OK` prompt, during `INPUT` and while a BASIC program runs.

- **Key scan:** the CoCo 3 ROM's routine at $A1CB selects one column at a time on every call (read in the ROM), as the FPGA needs. BASIC calls it between statements to check for BREAK.
- **Interrupts:** BASIC runs a 60 Hz interrupt for `TIMER` (general knowledge, not traced in the ROM).
- **Stray character:** the ROM gives F1 the code $67, `g`. The sequence can type one or two at the prompt, and `INKEY$` can pick them up. F2 gives $04, not a letter.
- `TIMER` falls behind while the menu is open.
- Disk and cassette transfers run with interrupts masked, so the menu can't open until they end.
- Code started with `EXEC` is judged like any other program.

### Side effects of a pause

- Time stops for the program: clocks kept by counting interrupts fall behind.
- HDMI sound from the DAC and virtual cards should be muted while the menu is open, or a note would hang. The motherboard's own sound output can't be muted.
- Programs timed to the picture pick up at a different line for one frame.
- A serial or network program may lose data or time out. A running disk motor stays on.

## The menu

```
+------------------------------+
|       GIME-TANG SETUP        |
|                              |
| > ORCHESTRA-90         ON    |
|   COCO PSG             OFF   |
|   GAME MASTER          OFF   |
|   SYMPHONY 12          OFF   |
|   DAC VOLUME           8     |
|   CARD VOLUME          8     |
|   ARTIFACT COLOURS     BLUE  |
|   SCANLINES            OFF   |
|   ENHANCED MODES       OFF * |
|   LIVE SETUP KEYS      ON    |
|                              |
| ARROWS: CHANGE   ENTER: DONE |
| BREAK: CANCEL  *AFTER RESET  |
+------------------------------+
```

| Setting | Today | Applies |
|---|---|---|
| Four sound cards | $FF89 | At once. The same flip-flops as the register, not copies |
| DAC and card volume | Fixed | At once. New |
| Artifact colours: off, blue/orange, reversed | Fixed when the core is built | At once. New |
| Scanlines | None | At once. In the core since 2027-01-01 (`SCANLINES`: off, 25, 50, 75 %), not yet joined to the menu |
| Enhanced modes | $FF8A bit 0 | After a reset. Changing it under a running program could spoil its picture |
| Live setup keys | None | At once. New: turns way 2 off completely |

- The basic variant leaves out the sound card lines.
- The menu reaches these settings through addresses that exist only inside its window. $FF89 and $FF8A stay the only two public ones.
- Cancel restores what was set on entry.
- **Enhanced modes and the reset pulse:** a reset clears $FF8A unless KEEP is set. So ON must set bits 0 and 1 together ($03), and OFF must clear both. In live setup the choice is held back and applied at the next reset.

**Keeping settings after power-off** is a separate later step. The Tang's configuration flash is the natural place, but writing it from the running core, and which area is safe, are not checked. Until then settings last until power-off, as $FF89 does.

## Changes in the core

1. **Overlay** in `coco3_dvi.sv`: 32 x 16 characters, each dot doubled, 512 x 256 on the HDMI picture. It is added after the picture, so it cannot affect the CPU or GIME timing.
2. **Menu memory:** 4K for code, 2K for text, variables and stack.
3. **Bus:** the window and the three vectors ($FFF6, $FFF8, $FFFE). S0-S2 = 7 while the FPGA answers, and CPU writes in the window kept from the SDRAM.
4. **Watchers:** reset held; column and /IL1; interrupt entry.
5. **Reset pulse** on `reset_drive`, separate from the loading hold.
6. **The menu program** in 6809 assembly, built with lwasm.

| Cost | Figure | Basis |
|---|---|---|
| Memory blocks | about 4 | Estimate: 2 code, 1 text and stack, 1 font. STATUS.md gives 9 of 46 in use for the 450-line build |
| Logic | small to moderate | Estimate, not compiled |
| Timing | unknown | The window adds one source to the CPU read path and one term to S0-S2, both tight before |

HDMI only, like everything on Rev A.

## Alternatives considered

| Option | For | Against |
|---|---|---|
| **A. Reset and live, one shared menu (proposed)** | Always a way in, and a quick one for most programs | Live entry needs careful testing |
| **B. Reset only** | Simple, safe | Loses the running program every time |
| **C. Keys followed by the FPGA alone** (arrows, ENTER and SPACE are in different columns) | Program need not pause | Knows columns, not keys; stops working if the program stops scanning; the game gets every key press |
| **D. A button on a cable** | Works any time | Case work. All 34 header pins are used; only the Tang's SD card pins are free |
| **E. A CoCo program,** as `software/carts` | Exists for the sound cards | Has to be loaded, and can't run beside another program |
| **F. The FPGA raises its own interrupt** | More programs could be paused | Could wake a program waiting in SYNC at the wrong moment |

E remains useful beside A.

## Risks

1. **Requirement 8, no stolen cycles.** Live setup breaks it on purpose, but only after the second press. Before that the watchers only listen.
2. **Resuming cleanly** is the hard part. A fault there crashes the user's program.
3. **Timing** in the CPU read path, above all in the full variant.
4. **A user who habitually holds reset** will meet the menu. BREAK leaves it.

## Steps, each its own change

| Step | Content | Way back |
|---|---|---|
| 1 | Overlay alone, showing fixed text | `dev` 0fc2f2d, or the known-good commit when work starts |
| 2 | Reset setup with sound cards and artifact colours | step 1 |
| 3 | Live setup | step 2, or switched off in the menu |
| 4 | Volumes and scanlines | step 3 |
| 5 | Settings kept after power-off | step 4 |

Live setup comes after reset setup because it uses the same menu and window and adds the difficult part.

## If approved: suggested checks

- **Menu not used:** bus cycles, interrupts and every still and program picture the same as before the change, at 0.89, 1.79 and 2.86 MHz.
- **Reset:** short and long presses, power-up, exit pulse; CoCo RAM the same before and after; BASIC restarts warm with its program intact.
- **Key sequence:** right, too short, too late, one key, joystick buttons, LEFT+RIGHT (the same columns), all columns selected at once.
- **Pause and resume:** a test program that checks its registers, stack, RAM and MMU after every pause, entered at random points from IRQ and FIRQ, on 6809 and 6309 native mode, all three speeds.
- **Interrupt corner cases:** FIRQ at entry, both interrupts at once, CWAI and SYNC, NMI.
- Base variant passes all three timing option sets; full variant built and reported.
- On a bare Tang with the built-in 6809, then in a CoCo with BASIC, NitrOS-9 and several games.

## Decided (owner, 2026-12-31)

- Both ways in: after a reset, and live from the keyboard.
- Live entry needs a special key sequence, against accidental entry.

## Decisions wanted

1. **Build reset setup first and live setup second?** Suggested: yes.
2. **The exact sequence:** F1+F2 held, then F1+F2 again? Suggested: yes; the keys are easy to change.
3. **Live setup on at power-up?** Suggested: yes, with the menu switch to turn it off. Off would mean using reset setup first every time until settings can be saved.
4. **Reset hold time:** 2 seconds? Suggested: yes; judge on the machine.
5. **Which settings first?** Suggested: sound cards and artifact colours.
6. **When?** Suggested: step 1 any time; the rest after the first run in a CoCo, as it touches the CPU's bus.

## What this rests on

- **Read in the source, board file or CoCo 3 ROM:** BASIC's key scan and key codes, bus direction, $FF02 writes, /IL1's gate, $FFEF method, reset wiring, fixed artifact setting.
- **General 6809 and CoCo knowledge, not tested here:** keyboard columns, interrupt stacking, RTI, PIA flag behaviour.
- **Estimated:** memory, logic, length of a false alarm. **Unknown:** timing, flash writing.
- **Untested:** everything proposed.

## Notes from the review (2026-12-31)

- **Decided:** reset setup first, live setup second; F1+F2 held, then again; 2 seconds for reset; sound cards and artifact colours first, with the enhanced modes, the font and semigraphics 6. **Live setup stays off at power-up** until it is proven in a CoCo.
- **Design agreed (2026-12-31), in place of the single page above:** three pages, chosen with the keys 1 to 3; the basic variant has no Sound page. `fpga/menu/mkmenu.py` holds them as drawn. Rows are 20 HDMI lines high, so the box is 512 x 320.

  | Page | Setting | Choices, the power-up one first |
  |---|---|---|
  | Sound | Orchestra-90; CoCo PSG, Game Master, Symphony 12 | on; off |
  | Sound | Card clock: for cards that run from the CPU's clock (bit 7 of $FF89), so far the Symphony 12 only | fixed, follows the CPU |
  | Video | Artifact colors | blue first, red first, off |
  | Video | Enhanced modes | by program (locked until the key, as now); always on; locked, the key does nothing |
  | Video | Enhanced font, semigraphics 6 | off, on |
  | System | Memory | 8 MB, 2 MB, 512K. A GIME87 has no bank bits above 512K; today they always act |
  | System | Turbo 2.86 MHz | by program (as now), off |
  | System | Plain GIME87; power-up settings | one key press each: every addition off, or everything as at power-up |
  | System | Version, ID, results of the RAM and ROM checks | shown only |

  "Always on" is offered but never the default: an old program that sets a bit a GIME87 ignores could get a wrong picture. Left for later: volumes, scanlines, the switch for live setup, keeping the settings.
- $FF8A has two more bits since (font, semigraphics 6). The menu must leave them alone or show them.
- **Power-up defaults instead of KEEP:** the menu sets what $FF8A goes back to after a reset. With 0 it is a plain GIME87.
- **NMI while the menu is open:** answer its vector with a routine that only returns. The program may lose that NMI; it does not crash.
- **CWAI** saves the registers long before the vector is read, so step 2 under "Pausing and resuming" would not recognise it. To be worked out.
- The choice of the menu's memory has to come early in the cycle: in the memory window a late one cost timing margin.
- 10 of 46 memory blocks are in use now.
