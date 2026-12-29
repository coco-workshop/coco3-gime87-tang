# Build and first power-up (Rev A)

Step by step: soldering the carrier and a socket board, the meter checks, then power in four stages, each with a place to stop. Tick the boxes as you go.
Why things are the way they are is in [BRINGUP.md](BRINGUP.md) (part C) and [BOARDS.md](BOARDS.md); part numbers are in [BOM.md](BOM.md).

**Nobody has built these boards yet.** Resistances and part positions come from the netlist and board files. Voltages and currents marked *calc* are
calculated, not measured. If a reading is outside its range, stop there and find out why before going on.

## Rules for the whole job
- **The GIME must be out of its socket** whenever the carrier is fitted, and the memory board out of CN4-CN6 (the carrier goes there).
- **Power off, USB unplugged,** before fitting or removing any board, chip or cable. Touch bare metal first.
- **Never load T3 or T5 with the Tang on the carrier.** They are bare-Tang tests and drive pins the carrier also drives. No card in the Tang's TF slot.
- **Eye protection when clipping leads.** Every clipped end out of the computer and off the bench before power.
- If anything smells, smokes or gets too hot to touch: power off, USB out.

## You need
Fine soldering tip, flush cutters, multimeter with thin probes, calipers, Kapton tape, a PLCC extractor for the GIME, and the parts in [BOM.md](BOM.md). Best
for part 4: a bench supply with a current limit, and two socket-ended jumper wires. One spare 220 ohm resistor, 1/4 W.

---

## 0. The Tang, before any solder

**It must come without headers, or with none soldered on.** The carrier's strips take round pins up to 0.635 mm. The square pins of a Tang sold with headers are
about 0.9 mm corner to corner: they would spread the contacts and ruin the strips.

**Test it bare on USB first.** Not every module is good: one of our first three passes the simple tests and crashes in others (2026-12-28). Every file goes to SRAM.

- [ ] Clock: on the first USB serial port (115200 baud; Ctrl+X, Ctrl+C, Enter): `clk set 0 0 28.63636M`, `clk save`. Unplug, plug in, `clk`: CLK0 still about 28636360 Hz. Close the
      terminal, or the Programmer may not get through.
- [ ] Flash erased (Gowin Programmer: exFlash Bulk Erase thru GAO-Bridge), power cycled: HDMI stays dark. A new Tang holds a demo that drives our pins.
- [ ] T2, memory: 30 minutes, bar green, 0 errors. Then S2 once: exactly 1 error.
- [ ] The base core for the carrier: steady green screen, 720x480 at 60 Hz.
- [ ] T5 with the enhanced modes (`SET=enhanced`; user codes 0x00007F1B and 0x00008C75, which crash on our bad module at once, and the newest): all ten screens twice,
      then 10 minutes on screen 10, border green; once more after a power cycle. (Not 0x0000B6CE: it has no timing margin, and a good module can fail it.)
- [ ] T5 with sound (`SET=sound`): all seven sounds, no crackle.

What each shows: `fpga/test/bringup/README.md`. **All good: it is the one to use.** Its round-pin headers are soldered in part 1, step 4, not before: until then it can still be returned.

- [ ] T3, nothing touching the header holes: no red, no yellow. Half-blue on 18, and on 26 with a monitor connected, is normal.

---

## 1. Carrier: solder

![Carrier, solder order](img/build-carrier.png)

The colours are the order: low parts first. The front of the computer is at the bottom, the Tang's USB end too.

**Before soldering**
- [ ] Look at the bare board against the light: no scratches or bridges. Meter: C1 `+` hole to C1 `-` hole, C2 the same, C8 the same: all open.
- [ ] Try the header first: one 12-pin piece, 6 mm ends down, goes fully into CN4 and is held firmly.

**Step 1, flat parts (blue)**
- [ ] The 1/4 W ones: **R12, R13, R19-R22 are 4.7 k; R9-R11, R14-R17 are 10 k.** Measure each one before it goes in.
- [ ] R23, R25, R28, R32, R33: 10 k, **1/8 W**. R29, R30: 220 ohm, **1/8 W**.
- [ ] D1: **the band to the left**, the pad marked K.
- [ ] C9 (axial, either way round), lying flat.

**Step 2, chips (yellow), soldered straight in**
- [ ] Read the part number and find pin 1 **twice** before soldering. U2-U5 SN74LVC245AN, U6 SN74AHCT245N, U7 CD74**ACT**05E.
- [ ] U2-U6: notch to the **rear**. **U7: notch to the front**, the other way round.
- [ ] U7 pressed right down on the board: there is only 0.4 to 0.9 mm between it and the Tang.
- [ ] For each chip solder two opposite corners, check it is flat, then the rest.
- [ ] **Now trim every lead under the board to 1 mm or less**, and those beside J5, J6 and J7 flush: once those are on, cutters no longer reach.

**Step 3, J5-J7 (purple), fitted from below**
- [ ] Cut the 1 x 40 header into three 1 x 12. The **3 mm ends go up through the carrier**, the 6 mm ends point down.
- [ ] J6 and J7 meet end to end: file the plastic if they don't both sit flat. A printed carrier template pushed over the pins from below holds
      them square (not tried).
- [ ] Solder on the **top** side: one pin of each, check it stands straight, then the rest.
- [ ] **Check all 24 joints of J6 and J7 now**, pin to its track and to both neighbours. The Tang's strips will cover them.

**Step 4, the Tang's strips (red)**
- [ ] The Tang from part 0, **round pins only**. Push its two round-pin headers into the two strips, set the strips into the carrier, and lay the Tang on the pins, HDMI end to the rear.
- [ ] Everything flat and square: solder the two end pins of each header to the Tang, then the two end pins of each strip to the carrier. That keeps the rows at the Tang's own spacing.
- [ ] Lift the Tang off, then solder the rest of both. Keep solder out of the contacts.
- [ ] T3 again on the Tang by itself, off the carrier: no red, no yellow. Red now means a solder bridge.

**Step 5, standing parts (green)**
- [ ] R1-R8 33 ohm; R24, R26 100 ohm; R27 220 ohm; R31 4.7 k; R18 10 k. All 1/4 W.
- [ ] C3-C7 100 nF, either way round.
- [ ] C1 47 uF, C2 22 uF, C8 10 uF: **long lead in the hole marked `+`**, the left one of each.
- [ ] J3 and J4: check they sit flat, cable openings as drawn on the board.
- [ ] Trim all leads under the board to 1 mm or less, above all at the rear: U2, C3, R2, R5, R7 stand over the relay.

## 2. Carrier: meter checks, no Tang, no power

**Four places to measure**, used from here on:

| Name | Where |
|---|---|
| GND | C1, the lead without `+` |
| CoCo +5 V | C1 `+` |
| Tang 5 V | C2 `+` |
| 3.3 V | C8 `+` |

- [ ] Each of the three supplies to GND: **no short**. The reading climbs while a capacitor charges; it must end well above 1 k.
- [ ] CoCo +5 V to 3.3 V, and Tang 5 V to 3.3 V: no short.
- [ ] D1 in diode mode: red on CoCo +5 V, black on Tang 5 V: 0.15 to 0.35 V. Swapped: open.
- [ ] GND to pin 10 of U2, U3, U4, U5 and U6, and pin 7 of U7: under 1 ohm.
- [ ] 3.3 V to pin 20 of U2, U3, U4 and U5: under 1 ohm. Tang 5 V to pin 20 of U6 and pin 14 of U7: under 1 ohm.
- [ ] No short between neighbouring pins on any chip. Only U5 pins 16 and 17 are joined on purpose.
- [ ] J7 pin 11 (second from the rear) to CoCo +5 V, and J5, J6, J7 pins 1 and 12 to GND: under 1 ohm.
- [ ] CoCo +5 V to J5 pin 2, J6 pin 6, J6 pin 8 and J7 pin 2: **4.7 k each** (they keep the stock RAM asleep).

Pin 1 is the left end of J5 and the front end of J6 and J7.

## 3. Socket board: solder and check

The plain and the debug socket board are built the same way. Build one first.

![Socket board pins](img/build-plug-pins.png)

- [ ] Insert in the key block: ruthex insert into the bottom face at 240-260 C, until it sits 0.5 mm below the face; let it cool, trim flush.
- [ ] Four pin strips into the board from **below**, no solder yet: thin long pins down.
- [ ] Slide the key block up the pins from their tips: its dot at the **square corner (back right)**, its peg into the small hole beside pin 1. If the peg doesn't enter,
      the block is turned. Don't force it.
- [ ] Washer on top, M3 x 10 button head from above, **just snug**. Tighter bends the board and spreads the pins.
- [ ] Solder the two end pins of each strip on the top side, holding the strip against the block. Pins square? Then the rest, a few at a time on alternate
      sides so the block stays cool. The copper rings are narrow: short joints, and don't push a pin sideways while the solder is hot.
- [ ] J3 and J4 after the strips, with a fine tip.
- [ ] Trim the 68 tails to about 0.5 mm, then one layer of Kapton over them where the J4 cable passes.
- [ ] Calipers across the pins near the tips, both ways: **25.0 to 25.15 mm**. At 25.2 or more, don't insert it.

**Meter, no cables**
- [ ] No connection between any two neighbouring pins, all 68 of them, corners included.
- [ ] **Pin 35 connects to nothing:** not 34, not 36, not GND. The socket has the CoCo's +5 V there. (Debug board: only to J8 pin 28.)
- [ ] These pairs are joined, 1 ohm or less: 9-38, 20-34, 21-36, 22-32, 23-33, 24-40, 37-56, 41-55.

**Meter, both cables plugged into both boards.** J3 to J3 with the short cable, J4 to J4 with the long one crossing over it. Push each end straight in to its stop. Fold
each cable once, at 45 degrees, gently, away from the stiffened ends.

- [ ] GIME pin 1 to the carrier's GND: under 1 ohm.
- [ ] Every line of this table: about 1 ohm or less, the data lines about 33 ohm more at the U4 pin.
      **If the whole table is wrong or reversed, a cable is in the wrong way or is the same-side type.**

| GIME pin | Signal | Carrier point |
|---|---|---|
| 6 | E | U6 pin 17 |
| 7 | Q | U6 pin 11 |
| 8 | R/W | U4 pin 1, U5 pin 18 |
| 12 | D0 | R1 (33 ohm to U4 pin 11) |
| 13 | D1 | R2 (33 ohm to U4 pin 12) |
| 14 | D2 | R3 (33 ohm to U4 pin 13) |
| 15 | D3 | R4 (33 ohm to U4 pin 14) |
| 16 | D4 | R5 (33 ohm to U4 pin 17) |
| 17 | D5 | R6 (33 ohm to U4 pin 16) |
| 18 | D6 | R7 (33 ohm to U4 pin 18) |
| 19 | D7 | R8 (33 ohm to U4 pin 15) |
| 25 | A0 | U2 pin 13 |
| 26 | A1 | U2 pin 18 |
| 27 | A2 | U2 pin 11 |
| 28 | A3 | U2 pin 14 |
| 29 | S2 | U6 pin 16 |
| 30 | S1 | U6 pin 14 |
| 31 | S0 | U6 pin 15 |
| 43 | A4 | U2 pin 12 |
| 44 | A5 | U2 pin 15 |
| 45 | A6 | U2 pin 17 |
| 46 | A7 | U2 pin 16 |
| 47 | A8 | U3 pin 13 |
| 48 | A9 | U3 pin 18 |
| 49 | A10 | U3 pin 11 |
| 50 | A11 | U3 pin 14 |
| 51 | A12 | U3 pin 12 |
| 52 | A13 | U3 pin 15 |
| 53 | A14 | U3 pin 17 |
| 54 | A15 | U3 pin 16 |

## 4. Power on the bench, no computer

The socket board and cables stay off. Nothing may touch the pins under the carrier: stand it on something that doesn't conduct.

**Stage A: 5 V, no Tang.** Supply at 5.0 V, **limit 0.1 A**. Jumper wires: plus on J7 pin 11, minus on J7 pin 12 (the rear end pin). Check twice: they are neighbours.

| | Reading | Expect (*calc*) |
|---|---|---|
| [ ] | Supply current | under 10 mA; not in current limit |
| [ ] | CoCo +5 V | 5.0 V |
| [ ] | Tang 5 V | 4.6 to 4.95 V |
| [ ] | U6 pin 19 | under 0.5 V (U7 has seen the CoCo's 5 V and switched U6 on) |
| [ ] | U5 pin 15 (/RESET) | 4.5 V or more |
| [ ] | Any chip warm? | no |

**Stage B: 5 V and the Tang.** Supply off. Fit the Tang: **HDMI over the rear edge, USB-C at the line "TANG USB-C END" beside D1. Backwards puts 5 V on its ground
pins.** Check the direction twice, then put a paint dot on the Tang beside the board's dot. Look along the gap: U7 must not touch the Tang. USB stays out. Limit **0.5 A**.

The Tang's flash must be empty (erased in test A4), so nothing is loaded and HDMI is dark: this is the "held in reset" state.

| | Reading | Expect (*calc*) |
|---|---|---|
| [ ] | Supply current | about 0.1 to 0.3 A |
| [ ] | Tang 5 V | 4.5 V or more |
| [ ] | 3.3 V | 3.2 to 3.4 V |
| [ ] | U5 pin 15 (/RESET) | **under 0.5 V**: the CPU would be held in reset |
| [ ] | U6 pins 17 and 11 (E, Q) | under 0.5 V |
| [ ] | U6 pins 14, 15, 16 (S1, S0, S2) | 4 V or more |

**Stage C: load the core.** Supply still on. Plug in USB and an HDMI monitor, and load the **base** bitstream to SRAM with Gowin Programmer, as in the
bare-Tang tests. Use the file tested in part 0: `dev` 064ba24, base variant, built with 1.373 ns of margin (user code 0x00001BA2), or a newer one with at least 1.0 ns
(`fpga/README.md`, "Files that go into a CoCo").

| | Reading | Expect (*calc*) |
|---|---|---|
| [ ] | HDMI | steady green picture, as in test A14 |
| [ ] | U5 pin 15 (/RESET) | rises to 4.5 V or more |
| [ ] | U6 pins 17 and 11 (E, Q) | about 2 to 3 V on the meter: they are switching |
| [ ] | Anything hot | no |

**Stage D: USB alone.** Turn the 5 V supply off and take its wires away; USB stays in. Hold a 220 ohm resistor across C1's leads: it stands in for the switched-off computer.
Without it the reading can float upwards through D1 and means nothing.

| | Reading | Expect (*calc*) |
|---|---|---|
| [ ] | CoCo +5 V, with the 220 ohm | under 0.1 V: USB does not feed the computer. Near 4.5 V: D1 is in backwards or shorted |
| [ ] | U6 pin 19 | 4 V or more: U6 is off |

No bench supply: skip A and B and do C on USB alone, with the 220 ohm across C1. U6 is then off, so E and Q don't switch and /RESET stays low; only the picture and the
temperature count. Then D. A and B's readings are then first taken in the computer, which is a bigger step.

## 5. Into the computer

**Which one:** Athena System-1 first. It has the lowest 5 V, so it is the hardest test (C2), it runs from a current-limited 12 V supply, and it saves the Tandy sockets. The rear edge of the carrier is cut
back to clear its relay, which is 16 mm tall, higher than the carrier's underside: that gap is beside the relay, not above it.
- [ ] First, with its own GIME and memory board: it works, and you know what doesn't. Note the supply current. Nothing in the cartridge port.
- [ ] Power off, everything unplugged. Memory board out, with its bank wires. If the DAT board's loose wires can touch anything, tape them.
- [ ] GIME out with the extractor, into anti-static foam.
- [ ] Look into the empty socket: contacts straight, nothing in it.

**Fit the boards**
- [ ] Carrier on the bench: Tang fitted, both cables in its J3 and J4.
- [ ] Socket board: its **square corner to the socket's square corner, pin 1 mark to pin 1**. Turned, it still starts to go in, so look before pressing. Then press evenly on two sides
      until it stops.
- [ ] Carrier onto CN4-CN6: all 36 pins started, then down evenly until the header plastic meets the connectors. Athena: relay clear of the step in the rear edge. Stock CoCo 3:
      about 3 mm over the relay, 1 mm or more over C24 (*calc*). No lead touching anything.
- [ ] Hold the carrier's right side from below while the cables go into the socket board: J3 first, J4 over it.
- [ ] Power still off, meter: CoCo +5 V to GND: no short, and about the same reading as before the boards went in or higher.

**Power 1: nothing loaded, no USB, no HDMI**

12 V supply limit at your noted current plus about 30 %, never above 1 A. Switch on, watch the current, read quickly.

| | Reading | Expect (*calc*) |
|---|---|---|
| [ ] | Supply current | no jump into the limit |
| [ ] | CoCo +5 V | 4.9 to 5.1 V |
| [ ] | Tang 5 V (**C2**) | **4.5 V or more**; write it down |
| [ ] | 3.3 V | 3.2 to 3.4 V |
| [ ] | U5 pin 15 (/RESET) | under 0.5 V |
| [ ] | After a minute: chips, Tang, regulator | warm at most |

**Power 2: the core.** Leave it on, plug in HDMI, then USB, load the base bitstream to SRAM.

- [ ] /RESET at U5 pin 15: **4.0 V or more** (**C1**; about 4.7 V *calc*).
- [ ] The CoCo's start-up text on HDMI. The CoCo's own RGB and TV outputs stay dead: the GIME made that picture.

If BASIC comes up, that is the first time this design has run a CoCo. Leave it five minutes, feel the chips, then go on. If not: part 7.

## 6. First tests, in this order

Base variant, monitor on HDMI (on a TV turn HDMI-CEC off, C4). Stop at the first failure and write down exactly what was on the screen.

| | Test | How | Pass |
|---|---|---|---|
| [ ] 1 | Keyboard | type every key | all right, no repeats |
| [ ] 2 | Screen modes | `WIDTH 40`, `WIDTH 80`, `WIDTH 32` | steady text in each |
| [ ] 3 | Speed | `POKE 65497,0`, then a long `FOR` loop; back with `POKE 65496,0` | about twice as fast, no crash |
| [ ] 4 | Sound | `SOUND 100,20` | heard over HDMI and from the CoCo's own audio output. Sound from a real cartridge or cassette comes only from the CoCo's own output |
| [ ] 5 | Reset button | press it ten times | back to BASIC every time |
| [ ] 6 | Memory (**C3**) | memtest, all speeds, 8192K, 30 minutes | 0 errors |
| [ ] 7 | Turbo | memtest at 2.86 MHz. Only with a CPU that can run that fast (63C09E): a 2 MHz 68B09E may fail through no fault of the board | 0 errors |
| [ ] 8 | Games | ones you know well | play as on a GIME87 |
| [ ] 9 | GIME87 tests | GTIMING, GCOCO, GRACE, GRACEX, GVPOS, GPARITY | the figures in `fpga/test/gtiming/README.md` |
| [ ] 10 | Joysticks, printer or serial, cartridge | only what worked with the GIME in | same as before |
| [ ] 11 | USB with the computer off (**C2b**) | CoCo off, USB in, core loaded: CoCo +5 V to GND | near 0 V |

- [ ] **Last, and only when 1 to 6 pass:** write the core to the Tang's flash, unplug USB, and switch the CoCo off and on ten times. It must start by itself every time. (Writing the flash has
      not been tried on this board yet.)
- [ ] Then the same boards in CoCo3 System-1, and the lid.

**Taking it out:** power and USB off, cables out of the socket board first, carrier straight up, then the socket board straight up, a little on each side in turn. Expect a click.
The PLCC extractor doesn't fit it.

## 7. If it doesn't work

| What you see | Look at first |
|---|---|
| Supply hits its limit at once | power off. Short on CoCo +5 V: C1 or D1 the wrong way round, a bridge at J7 pins 11-12, a chip the wrong way round |
| Tang 5 V missing | D1: direction, joints |
| Tang 5 V fine, 3.3 V missing or low | Tang off at once: a short on 3.3 V (U2-U5, C3-C6, C8), or the Tang the wrong way round |
| Nothing on HDMI after loading | the Tang alone on USB with the same bitstream. Clock chip still at 28.63636 MHz (`clk` on its terminal)? |
| Green picture but no text | the CPU isn't running: /RESET at 4 V or more? E and Q at GIME pins 6 and 7 switching (about 2 to 3 V)? Then the cable table again, A0-A15 and D0-D7 |
| Rubbish on the screen, or it stops soon | one address or data line: cable pushed fully home? The table again; look for bridges on the socket board |
| Text fine, keyboard dead or strange | /IRQ, /HSYNC, /VSYNC and the IL lines: they come up through J5, not the cables. J5's joints, and the pairs in part 3 |
| Works cold, fails warm, or fails at double speed only | write down speed, time and Tang 5 V. Not a soldering fault first of all: timing (C3) |
| Works on USB, not without | Tang 5 V under 4.5 V (C2), or the flash was never written |
| Picture drops out | another cable and monitor before anything else |

**To report a problem:** the step, the readings of that table, what the screen showed, which computer, USB in or out, and the bitstream's name.

## Record

| Reading | Bench | Athena System-1 | CoCo3 System-1 |
|---|---|---|---|
| Pins across, both ways (mm) | | | |
| Supply current, nothing loaded (bench 5 V, Athena 12 V) | | | |
| Supply current, BASIC running | - | | |
| CoCo +5 V | | | |
| Tang 5 V, USB out (C2) | | | |
| 3.3 V | | | |
| /RESET high (C1) | | | |
| CoCo off, USB in: CoCo +5 V (C2b) | | | |
| Gap over the relay / C24 (mm) | - | | |
| Bitstream (branch and commit) | | | |
