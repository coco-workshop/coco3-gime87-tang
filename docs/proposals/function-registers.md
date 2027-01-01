# GIME-TANG: function registers behind $FF89/$FF8A (proposal)

> **Status:** **Agreed and reserved, not built.** The format is in [REGISTERS.md](../REGISTERS.md), with $47 $46 ("GF") as the second key in place of the $58 below. First needed by the sprites.
> The text below is from before the work, less a few parts ([why](README.md)); the notes at the end say what has changed. [All proposals](README.md)

2026-12-31, second draft: function mode now locks after each data access; the first draft stayed open until closed. **Nothing here is built, simulated or approved.**

Written against `dev` at [0fc2f2d](https://github.com/coco-workshop/coco3-gime87-tang/commit/0fc2f2d0fc09a81dc2d19e527c1fff402cf4cb5f), from reading
[docs/REGISTERS.md](../REGISTERS.md),
[fpga/rtl/gime_tang_top.v](../../fpga/rtl/gime_tang_top.v),
[fpga/sim/bfm_devsw.v](../../fpga/sim/bfm_devsw.v) and
[software/carts/carts.asm](../../software/carts/carts.asm).

## Summary

- **Question (owner):** can the same I/O addresses serve many functions, each with all 8 bits (virtual devices, control, future features)?
- **Answer:** yes. Use $FF89 as a function number and $FF8A as that function's data. That gives 256 function numbers of 8 bits each, with no new addresses. One `STD $FF89` after the key sets both.
- **Recommended form:** add this as a *second mode with its own key*, "GX" ($47 $58), and leave the version 3 registers and their "GT" key exactly as they are.
- **Timing:** version 3 still has 9 free bits (3 in $FF89, 6 in $FF8A), so nothing needs this today. Suggestion: agree and reserve the format now, build it when the first feature needs it.

- **Opinion after comparing the two:** version 3 does today's job better and should stay. Function registers win only on room to grow.

## Where version 3 stands

| | $FF89 VDEV | $FF8A CTRL |
|---|---|---|
| Used | bits 7-3 | bits 1-0 |
| Free | bits 2-0 | bits 7-2 |

After the key $47 $54, $FF89 is open; a write to $FF8A sets control and locks; two reads of $FF8A give control, then the ID ($A3), then lock.

`STD $FF89` after the key therefore already has a meaning: devices and control. Function registers need the same two addresses to mean something else, so the core must know which is intended.

## Proposed behaviour

### Opening and locking

| Access | Result |
|---|---|
| read $FF8A, then write $47, $54 to it | version 3, unchanged |
| read $FF8A, then write $47, $58 to it | function mode opens, function number = $00 |
| read or write $FF8A in function mode | one data access, then everything locks |
| reset button or power-up | locked, any half-entered key dropped |

On a version 3 core, $58 as the second byte is a wrong key and just locks again. Programs should still check the ID first.

### In function mode

| Access | Result |
|---|---|
| write $FF89 | choose the function; stays open |
| read $FF89 | the current function number; stays open |
| write $FF8A | write the chosen function, all 8 bits, then lock |
| read $FF8A | read the chosen function, then lock |

- **One key, one data access.** Reading a function and writing it back takes the key twice.
- **An unfinished sequence clears itself:** the first read of $FF8A, with which every program should start, locks it. So version 3 programs recover from it too.
- Key bytes are not looked for in this mode: $47 at $FF8A is data.
- Use plain loads and stores. `INC`, `CLR` and similar read $FF8A first, which locks it, and their write is lost.
- Unused functions, and unbuilt bits: writes ignored, reads 0. "Write it, read it back" keeps working as in version 3.

### Function numbers (draft map)

| Number | Use |
|---|---|
| $00 | Identification, read only. Selected on opening, so a stray data write does nothing |
| $01 | VDEV: the same register as version 3's $FF89 |
| $02 | CTRL: the same register as version 3's $FF8A control byte |
| $03-$0F | core settings |
| $10-$3F | video |
| $40-$7F | virtual sound cards |
| $80-$EF | free |
| $F0-$FF | debug and test |

So 255 numbers are usable for settings, after $00.

$01 and $02 must be the *same flip-flops* as in version 3, not copies, so the two ways can never disagree. Each function states its own reset rule; $01 and $02 keep theirs, KEEP included.

Possible first users already named in the docs: a switch for SG6, and the debugger, which is not defined yet.

### Example: Orchestra-90 and Symphony 12 on

```
        PSHS  CC
        ORCC  #$50        no IRQ/FIRQ until done
        LDA   $FF8A       clears an unfinished sequence
        LDA   #$47
        STA   $FF8A
        LDA   #$58
        STA   $FF8A       function mode open, function 0
        LDD   #$0148      function $01 (VDEV), value $48
        STD   $FF89       number and value together; locked again
        PULS  CC,PC
```

To read it instead: `LDA #1`, `STA $FF89`, `LDB $FF8A` in place of the `LDD` and `STD`.

BASIC: `S=PEEK(&HFF8A):POKE &HFF8A,71:POKE &HFF8A,88:POKE &HFF89,1:POKE &HFF8A,72`

## Interrupts

The danger is an interrupt handler that uses these same registers partway through the main program's sequence. A handler that never touches them only causes a delay.

- **Rule:** mask IRQ and FIRQ from the first read to the data access, as CARTS does for version 3. NMI cannot be masked, so an NMI handler must not use these registers.
- **If the rule is broken,** the handler's own sequence leaves everything locked. The main program's remaining accesses are then ignored: its setting is lost, but nothing goes to the wrong function.
- `STD $FF89` cannot be split, since interrupts are taken only between instructions. With the key needed each time, the whole sequence still has to be masked.

## Alternatives considered

| Option | For | Against |
|---|---|---|
| **A. Keep version 3 only** | no work, no risk; 9 bits free | runs out one day; no room for whole-byte values |
| **B. Replace version 3 with number/data** | one way of doing things | breaks existing code. CARTS accepts any version from $A3 up, so an un-updated CARTS would run and write its device byte as a function number |
| **C. Second key, version 3 kept (recommended)** | existing programs and tests unchanged | two modes to document and test; the key for every access |
| **D. One address, first write chooses, second is data** | frees $FF89 | no single instruction can do it, so every access can be split; read-modify-write instructions disturb the order |

## Risks

1. **A program that skips the first read of $FF8A.** If the one before it stopped partway, its first key byte is taken as data for the chosen function. That then locks, and the rest of its sequence is ignored. The usual first read prevents it.
2. **Read timing.** The peripheral read mux in `gime_tang_top.v` has a history of being tight. Suggest building the chosen function's value in its own register first, so that mux gains only one input. Not measured.
3. **`STD` at 2.86 MHz.** The number is written in one CPU cycle and used in the next. It should have ample time at clk108, but that must be shown in simulation.
4. **Speed-critical settings.** Anything changed during a scanline is better at its own address. The key is needed for every access here, so this mode is for settings that rarely change.
5. **GIME-X compatibility.** Registers that GIME-X programs expect ($FFE0, $FFEF, $FF98 and so on) must stay at their own addresses. Function mode is only for GIME-TANG's own settings.

## If approved: suggested checks

- `bfm_devsw.v` passes unmodified, apart from the ID value if that changes.
- New tests: open, one access, locked; each function alone; an unfinished sequence cleared by one read, also for a version 3 sequence; $01/$02 agree with version 3 both ways; unused numbers read 0; $47 $54 as data does not trigger the key; reset while open; KEEP; `STD` as two back-to-back cycles at 0.89, 1.79 and 2.86 MHz.
- With function mode never opened, bus and picture unchanged (requirement 8).
- Base variant passes all three timing option sets; full variant built and reported.
- Way back: `dev` 0fc2f2d, or the current known-good commit when work starts.

## Decisions wanted

1. **A, B or C?** Suggested: C.
2. **Lock after one data access (this draft), or stay open until closed (first draft)?** Locking recovers by itself and matches version 3, but needs the key every time. Staying open allows a run of `STD`s after one key, but a program that stops early leaves it open, and a version 3 program run next would send its key bytes to a function as data. Suggested: lock.
3. **Build now, or reserve the format in REGISTERS.md and build at first need?** Suggested: reserve.
4. **ID when built:** move to $A4? CARTS would accept it, and under C it would still work correctly.
5. **The number map** above: right groups and sizes?

## What this rests on

- **Read in the source:** version 3's behaviour, free bits, CARTS's version check.
- **General 6809 knowledge, not tested here:** `STD` write order, interrupts only between instructions. REGISTERS.md already relies on `STD $FF89` setting both.
- **Assumed:** small logic cost and enough timing margin.
- **Untested:** everything proposed, including the example code.

## Notes from the review (2026-12-31)

- The identification byte: $A4 goes to the full-border modes (owner, 2026-12-31), so these get the next number.
- $FF8A has four free bits now, not six: the text font took bit 2 and semigraphics 6 bit 3.
- $20 and up are drafted for sprites ([sprites.md](sprites.md)).
