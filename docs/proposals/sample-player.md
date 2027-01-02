# GIME-TANG: sample player (proposal)

> **Status:** **Agreed (owner, 2027-01-01) and built (2027-01-02),** see "The player" at the end. What counts for a program is in [REGISTERS.md](../REGISTERS.md). Reviewed with the owner on 2027-01-01, who agreed the limit of 32,000 samples a second, the three changes in the notes at the end, and the place in the order: after the sprite pointer trial.
> The text below is from before the work. [All proposals](README.md)

2027-01-01. Written against `dev` at [1fe078f](https://github.com/coco-workshop/coco3-gime87-tang/commit/1fe078fef72c3508ce5b1c2e3119bac5fdda631e).

## Summary

- **Question (owner):** can GIME-TANG play sampled sound by itself, and should that be a virtual device or a menu setting?
- **What:** 8 voices that read 8-bit samples from RAM, each with its own pitch, left and right volume, and loop.
- **Why:** sampled sound is what costs a CoCo program most. A player that fetches the samples itself leaves the CPU only the starting of sounds.
- **Switch:** a virtual device, bit 2 of $FF89, off at power-up. The setup menu shows and changes the same bit.
- **Registers:** no new address. Settings sit in a table of 128 bytes in RAM; a few function registers start the voices.
- **Does it fit?** Calculated: about one read of four words a line for all eight voices, and three are free on the busiest screen. To be simulated first.
- **Heard over HDMI only,** as all the virtual sound cards.
- **First step suggested:** one voice on a bare Tang, under the busiest screen.

## What a program gains

| At 1.79 MHz | CPU time (estimate) |
|---|---|
| One sampled sound through the DAC at 8 kHz, an interrupt for each sample | about 20 % |
| Several voices mixed in software | most of it |
| This player, any number of its voices | the writes that start a sound: about 200 cycles |
| Music from samples, a player routine once a frame | a few per cent |

Also gone: sound that stutters when interrupts are masked, and the GIME timer being taken by sound, which a split screen needs too.

| Recorded at | Seconds in 512K | For |
|---|---|---|
| 8,000 a second | 65 | speech, hits, explosions |
| 11,025 | 47 | most effects and instruments |
| 22,050 | 24 | cymbals, clear music samples |

## The voices

| Property | Proposed |
|---|---|
| Voices | 8 |
| Samples | 8 bits, signed or unsigned |
| Rate | up to 32,000 a second, in steps of 0.73. More is held at 32,000 |
| Volume | 0 to 255, left and right each |
| Length | up to the whole 8 MB |
| Loop | from any point of the sound to its end |
| Where the samples are | anywhere in the 8 MB, whatever the MMU shows |
| Interrupt at the end | no, a flag to look at |

- **Pitch:** a sample played twice as fast sounds an octave higher, so one note makes an instrument. A sample of 11,025 can go up an octave and a half before it meets the limit; held there, a note comes out flat, but nothing crackles.
- **Unsigned** samples are what the CoCo's DAC takes, so sounds made for it can be used as they are.
- **The mixed sound stays at 48,000 a second,** HDMI's rate. That costs no memory reads: a slower voice repeats its sample.

## The table in RAM: 16 bytes for each voice

| Byte | Use | Taken over |
|---|---|---|
| 0 | bit 7 voice on, bit 6 loop, bit 5 unsigned samples, bit 4 wait for the present sound; bits 3-0 reserved, write 0 | start, update |
| 1 | reserved, write 0 | |
| 2-3 | rate: samples a second x 65,536 / 48,000. 8,000 = 10,923; 11,025 = 15,053; 32,000 = 43,691 | start, update |
| 4 | volume left | start, update |
| 5 | volume right | start, update |
| 6-7 | start: number of the 8K page | start |
| 8-9 | start: place in the page | start |
| 10-12 | length in bytes | start |
| 13-15 | where the loop begins, in bytes from the start | start |

Pages are the MMU's own numbers. A sound may run on through the pages after the first.

**Bit 4, wait for the present sound.** The new sound follows without a gap:

- when the present one ends, or, if it loops, when it reaches its end for the next time;
- at once, if the voice is silent;
- a start without bit 4 replaces both the present sound and a waiting one.

So each voice holds two sets of settings in the FPGA, the present and the waiting one.

## Registers

**$FF89 bit 2, PCM.** Free today. Off at power-up; kept through the reset button like the other devices, but a reset stops all voices. Reads 0 where the part is not built in, so a program can test for it as for the others.

**Function registers** (draft numbers, in the range $40-$7F set aside for sound), behind the second key:

| Function | Write | Read |
|---|---|---|
| $40, $41 | address of the table / 256 (high, low) | the same |
| $42 | **start:** each 1 bit reads that voice's whole entry and starts it | voices whose start or update is not yet taken; 0 = done |
| $43 | **update:** each 1 bit takes over that voice's "voice on", rate and volumes, without starting it again | voices playing now |
| $44 | each 1 bit clears that voice's flag | voices that reached the end of a sound since their flag was cleared |

- **Only the voices named are read.** Music played from an interrupt and effects from the main program can share the table: one never picks up what the other has half written.
- **After a start or update** the program waits until $42 shows 0 for that voice before changing its entry again: one to three screen lines (estimate).
- **The flags are cleared by writing,** not by reading, so two routines can both look.
- **Cost:** about 35 cycles for each function register access (estimate), with interrupts masked.
- **A write that comes while one waits** adds its bits.
- It works without the enhanced video modes ($FF8A bit 0), and its table is not part of the sprites' block, so either can be built alone.

## Why a virtual device and not only a menu setting

- A program can find it, switch it on and use it, without asking the user to set something first.
- $FF89 and `CARTS` do this already for the other sound devices, with the same rule at reset.
- The menu then adds what a user needs: seeing it, switching it off, and perhaps its level. Same bit, no second state to keep in step.

The sprites' switch stays in a function register (owner, 2027-01-01): they must go off at reset, and they are not a sound device.

## Does it fit?

### Memory reads

A line is 7,296 clocks, 15,700 lines a second. At 32,000 samples a second a voice uses 2.04 bytes a line, **eight voices 16.3 bytes: about one read of four words.**

The reads are **four words each from the start,** as `gime_sdram.v` can do and test T6 has shown on one Tang. The picture's reads stay as they are: today's modes ask for one word at a time, and only new modes are to use longer ones.

| Screen | Words the picture takes | Most in a line, lowest speed for it | Left |
|---|---|---|---|
| GIME modes, up to 160 bytes | 40 | 157 | 117 |
| 320-byte rows | 81 | 157 | 76 |
| Two tile layers (proposed) | 124 | 157 | 33 |
| **640-byte rows, turbo** | 161 | 164 | **3** |
| 640-byte rows, 1.79 MHz | 161 | 196 | 35 |
| 640 x 450 in 256 colours (planned), reads of four words | 81 reads | 102 reads | 21 reads |

The picture's figures and the limits were simulated by the repo's benches. **Calculated:** the sum with sound, and that a read of four words takes one turn in turbo, as the picture's did (164 turns a line either way). At 1.79 MHz it takes the
place of about two. Short and long reads side by side have not been simulated.

- **The picture goes first, always.** Sound asks only when neither picture nor refresh waits. Each voice keeps 32 samples in the FPGA, enough for about 15 lines at full rate.
- **The GIME's own rows are read just in time.** A sound read that has begun would delay one. So on those screens sound reads belong in the border at the side, which leaves far more turns than are needed (calculated: 34 CPU cycles of 64 clocks at 1.79 MHz).
- **No CPU cycle is used or made longer:** the reads take the turns the picture's reads take now.
- **A program that holds the side borders open** leaves no such gap. Sound then has to fit between the picture's reads, or falls silent. To be simulated.

### Mixing

- One multiplier, used in turn: 8 voices x 2 sides in the 2,386 clocks of one 48 kHz step. About 100 to 200 are needed.
- The result joins the other sounds in `gime_sound_mix.v`. It comes at 48 kHz already and needs no averaging, but its steady level is taken out like the others', so unsigned samples and stopped voices don't thump.
- A voice that is stopped or replaced in the middle of a sound fades out over a few milliseconds, or it clicks.
- The sum is limited once, as now. Level to be set by ear, like the others.

### Cost

| | Figure | Basis |
|---|---|---|
| Logic | roughly 500 to 900 LUTs, 2.5 to 4.5 % | estimate; `dev` is at 27 % basic, 40 % full |
| Memory blocks | 1 or 2 | estimate: two sets of settings and 32 samples for each voice; 10 of 46 used in `dev` |
| Multipliers | 1 | |
| Timing | **unknown** | nothing here is fast; the risk is one more asker at the memory arbiter |

## Alternatives considered

| Option | For | Against |
|---|---|---|
| **A. 8 voices from RAM (proposed)** | music and effects together | the memory arbiter gets a third customer |
| **B. 4 voices** | half the reads | an effect takes a voice from the music. Little cheaper, since one multiplier serves either |
| **C. Feed the Orchestra-90's two DACs from RAM** | smallest; two channels | the CPU still mixes, no pitch |
| **D. Samples in the FPGA's memory** | no reads from RAM | 2K a block: a fraction of a second |

## Risks

1. **The arbiter.** It is the heart of requirement 8 and has just been moved to the new controller. A third asker must not delay picture, refresh or CPU by a clock.
2. **Late samples** in the busiest modes would be heard as crackle. A late fetch should repeat the last sample, and be counted for the tests.
3. **HDMI only.** Rev A has no pin to the CoCo's sound line, so a user on a CoCo monitor hears nothing.
4. **Small audience,** as with sprites and tiles. No program uses it until one is written for it, and no emulator can play it. Games should keep their DAC sound as the fallback.
5. **No interrupt at the end of a sound.** The GIME's interrupt bits are all taken, and a new meaning for one would break parity. A program looks at $43 or $44 once a frame, or uses bit 4 to have the next piece ready.

## Suggested checks

- Device off: nothing changed at all, bus, memory turns and sound.
- Each voice against samples worked out separately: rates from very low to 32,000 and above, both sample kinds, volumes 0 and 255, length 1, loops of 1 byte and more, across 8K pages, at the end of the 8 MB.
- Start and update while playing, while one waits, and with bit 4 after a sound that ends and one that loops; one voice's entry half written while another is started; change of pitch and volume without the sound jumping; reset while playing.
- 8 voices at 32,000 under every screen mode, at three speeds, 60 and 50 Hz, with a program using memory all the time: no late picture read, no late sample, no byte wrong for the CPU, no longer cycle, refresh kept up.
- With every other sound device on; the sum limited, not wrapped.
- Base variant passes all three timing option sets; full variant built and reported. Then by ear on a bare Tang.

## Steps, each its own change

1. Function registers (shared with the sprites; agreed, not built).
2. **Trial: one voice,** fixed start, 32,000 a second, switched by $FF89 bit 2, under 640 dots in 256 colours in turbo with a program using memory all the time; then eight such readers in simulation. Timing build, bare Tang. **Stop here if the arbiter or the margin suffers.**
3. The table, start and update, and 8 voices.
4. Loop, bit 4, the flags $43 and $44.
5. Level in the mixer by ear; `CARTS` and the setup menu learn the new bit.
6. A small example: play one sound from BASIC or assembly.

## Decisions

| Question | State |
|---|---|
| Highest rate | **32,000 (owner, 2027-01-01)** |
| Place in the order | **after the sprite pointer trial (owner, 2027-01-01);** the longer memory reads come before both |
| 8 voices or 4 | **8 (owner, 2027-01-01)** |
| Which variant | **full only,** with the other sound devices (owner, 2027-01-01) |
| Smoothing between samples | **left out at first,** compared by ear later (owner, 2027-01-01) |
| Shortest loop | **none: any length (owner, 2027-01-01).** A program must not have to know about it; the player keeps a short loop in its own buffer |
| Name | suggested: PCM for the bit, "sample player" in the documents |

## What this rests on

- **Read in the source and docs of `dev` 1fe078f:** free bits of $FF89, the mixer, the arbiter, size figures, limits for memory reads.
- **Calculated:** words a line, clocks for mixing, playing times, pitch steps.
- **Estimated:** CPU times, logic, memory blocks, time until a start is taken. No CoCo program was timed for this.
- **Untested:** everything proposed.

## Notes from the review (2027-01-01)

What changed from the first draft, all agreed by the owner:

- **A start names its voices.** The draft read all eight entries at every go, so music could pick up a sound effect that was only half written. Now there is a start and an update, each for the voices named.
- **Sound has its own four-word reads.** The draft counted on the picture's longer reads to make room, but today's modes keep theirs as they are.
- **A waiting sound starts at the end or at the loop.** The draft did not say what happens after a sound that loops, which never ends.
- **32,000 a second instead of 48,000:** enough for an octave and a half above 11,025, and a third less to read.
- Also: the end flags are cleared by writing, a stopped voice fades, the steady level is taken out, and the trial starts with the hardest case.

## Second review, before the trial (2027-01-01)

Against `dev` [2ea6344](https://github.com/coco-workshop/coco3-gime87-tang/commit/2ea6344386154ba0f8ce1ca8dc453a88c3259c39), which has the function registers, the reads of four words and the sprite pointer. Read in the source and calculated; nothing simulated.

**Holds:** functions $40-$44 and bit 2 of $FF89 are free. (Bit 2 is also the dropped speech cartridge's, in builds that still have it: one or the other, never both.)

**Simpler than thought**

- **A voice's entry is exactly one read of four words,** if the table starts at a multiple of 256, as the address register has it.
- **The arbiter may not need a third asker.** Sound can use the picture's own entrance while neither the picture nor refresh asks, and the answer is steered to whoever asked. The part that decides between CPU and picture then stays as it is.
  To be tried first.

**Has to be settled**

1. **Short loops cost too much.** A read of four words brings 16 bytes. A loop of 1 or 2 bytes needs a read for each time round: 16 reads a line for eight voices at 32,000, where three are free.

   | Loop, bytes | Reads a line, 8 voices at 32,000, worst alignment |
   |---|---|
   | 1 or 2 | 16.3 |
   | 8 | 4.1 |
   | 16 | 2.0 |
   | **32** | **1.5** |
   | 64 | 1.3 |
   | none | 1.0 |

   **Decided (owner, 2027-01-01): no shortest length;** the player deals with it. Each voice gets a buffer of 64 samples, four reads, instead of 32. A loop that lies in four blocks of 16, which every one of up to 49 bytes does, stays
   there and is not read again. A longer one costs at most about 1.3 times the reads of a sound without a loop. 8 x 64 bytes still fit in the one memory block (calculated; to be built with the loops, step 4).
2. **Less time than stated.** With 32 samples held and 16 fetched at a time, a voice at full rate has 16 left when it asks: about 8 lines, not 15. Still ample if sound gets a turn in every line.
3. **640 dots in 256 colours in turbo is tight:** three turns free, one to one and a half wanted. If the trial shows it does not fit, that mode can read four words at a time, as 704 dots do: about 41 reads a line instead of 161. That changes a
   mode that works, so only then, and as a change of its own.

**Figures now:** 12 of 46 memory blocks in use; 29 % of the logic basic, 42 % full; best files 1.502 and 1.131 ns.

## The trial (step 2, 2027-01-01)

Built on branch `sample-player`: [gime_samples.v](../../fpga/rtl/gime_samples.v). One voice plays 32,768 unsigned samples at 32,000 a second from RAM, over and over. Registers: $FF89 bit 2 and functions $40-$44 in [REGISTERS.md](../REGISTERS.md).

- **Memory:** the player uses the picture's own entrance, and only when `gime_beam_video.v` says that it can wait: for rows read a line ahead once that reading is done, for the others between the picture of one line and the next. The arbiter
  between CPU and picture is unchanged.
- **Simulated** (`sim/beam/samples.py`): 22 kinds of screen, three speeds, a calm and a busy memory, 132 runs, **with eight voices at 32,000 at once.** Every picture the same with and without the sound, no picture read late, no sample late, every word
  and every sample right, no turbo cycle over 40 clocks. Longest wait for a read: 0.98 lines, of the 7.8 there is time for. Refreshes: at most 0.1 % fewer, as one may wait for a sound's read.
- **The sound itself:** about 300,000 values in the bare-Tang test's simulation, each the one worked out separately.
- **Timing (Gowin, thirteen builds):** none fails. Best files 1.180 ns base and 1.158 full; least of the six sign-off builds 0.210 ns. It took shortening some paths first: the full version's best had dropped to 0.539.
  The address compares in `coco3_memory.v` are kept in two halves, the wide rows' length is worked out from registered values, and the reset no longer holds the sprite's and the player's data.
- **Cost:** one memory block (13 of 46 in use in the full version). The basic version leaves the player out.
- **On a bare Tang 3 (2027-01-01):** all three screens of `SET=samples` sound right (owner, by ear). Under 640 dots in 256 colours in turbo, with the memory test running: 12,352 blocks, 0 wrong, no sample and no picture read too late, no turbo RAM cycle over 40 clocks.
- **Not run yet** in a CoCo.

Found on the way: after the first shortening, a sound started while another played could begin some samples in. Screen after screen with a restart in each showed it; a few screens did not.

## The player (step 4, 2027-01-02)

Branch `sample-voices`. Eight voices; table and functions as in [REGISTERS.md](../REGISTERS.md). Different from the proposal above:

- **Loops of any length,** wherever they begin (owner: a program should not have to care). A loop that fits into the voice's four blocks of 16 stays there; the same holds for loops of one sample.
- **The fade is 1.3 ms,** and a voice begins when its second block has come, so eight starts at once are not late.
- **Not built:** "wait for the sound before this one" (bit 4 of byte 0). A ProTracker song that changes a sample without a note needs something like it; the MOD player uses two voices a channel for that.

**Checked:** `sim/samples_alone.sh` holds every sample, volume and address against a model of its own: over a million ticks with random starts, changes, stops, lengths and loops, and a second run with a memory far too slow, 0 wrong. `sim/beam/samples.py`:
132 runs with eight real voices, nothing late, every picture unchanged. Registers: `sim/bfm_fnreg.v`. Thirteen builds pass; best files 1.387 ns base, 1.038 full.

**In use:** `SET=mod` of bring-up test T5 plays MOD songs of 4, 6 and 8 channels. Its interrupt takes 2,245 CPU cycles a tick on average with a busy 4-channel song, 6.3 % of the time at 1.79 MHz. On a bare Tang 3: sounds right, no sample late (owner, 2027-01-02).
