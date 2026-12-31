* SPDX-License-Identifier: GPL-3.0-or-later
* Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
* GTIMING: GIME interrupt timing test (requirement 8, hardware/REQUIREMENTS.md)
* Runs the same on a stock CoCo 3, the Athena and GIME-TANG, and in the simulation
* (fpga/sim/boot_sync.sv, GTEST=1), so the results can be compared directly.
*
* LOADM"GTIMING":EXEC   - runs forever; press reset to leave.
* It sets every register it depends on itself and never returns to BASIC.
*
* Each round, at 0.89 MHz and then at 1.79 MHz:
*  1. HBORD: 64 interrupts      } marker A (PIA1 PA7) high for 1-3; marker B (PA6)
*  2. VBORD: 2 interrupts       } pulses after each $FF92 read that saw an interrupt.
*  3. timer, 279 ns clock, reload 99: 32 interrupts
*  4. lost-interrupt count: HBORD + VBORD + timer (line clock, reload 6) together for
*     60 frames, polling $FF92 with no markers. Shown on screen as hex counts:
*     HB = lines in 60 frames, TM = timer interrupts. A GIME that never loses one shows
*     the same numbers every round, and TM = HB / 7 (one more or less at the ends).
*  After each pair of speeds, in the native CoCo 3 video mode (graphics, $FF90 COCO=0) at 1.79 MHz, for
*  each $FF99 lines-per-field setting (bits 6-5 = 00, 01, 10, 11; 192, 200, ?, 225 lines): marker B
*  pulses mode+1 times (marker A low), then 64 HBORD + 2 VBORD with marker A high as above, then HBORD
*  counted over 10 frames, shown in the NATIVE rows (hex; 263 lines a frame gives $0A46; 0FFF = no VBORD,
*  counting stopped after 4095 lines). Every wait gives up after about 0.7 s, so no mode can hang the test.
*  Then, at 1.79 MHz, a latch test for HBORD, VBORD and the timer (32 trials each, hex counts on screen):
*  OFF = source disabled, its event allowed to pass, $FF92 read: bit set?
*  ON  = source disabled, its event allowed to pass, then enabled and $FF92 read at once: bit set?
*  ON = 20 means the GIME latches events while they are disabled; ON near 0 means it does not (one or two can be
*  chance: an event landing in the few cycles between enabling and reading).
*  Then the sweep, at 1.79 MHz in CoCo-compatible mode: SYNC on an HBORD (or VBORD), disable it, wait, enable it and
*  read $FF92 at once. Row "H:" steps the wait 5 cycles (2.8 us) at a time across a line, 24 steps, 4 trials each
*  (digit = hits 0-4); row "V:" steps it 1041 cycles (9.1 lines) at a time across a frame, 29 steps, 2 trials each.
*  The digits show where in the line / frame the HBORD / VBORD level is active.
*  Width pass (first in the native pass, 192 lines, marker A low between): for each video width, marker B pulses
*  1-8 times, then 64 HBORD + 2 VBORD with marker A high, for the analyser. 1-4: graphics with $FF99 HRES 000, 001,
*  100, 101 (128/160/256/320 pixels... the GIME's hr2/hr0 pairs); 5-8: text with the same HRES (32/40/64/80 columns).
*  FIRQ test (CoCo-compatible mode, 1.79 MHz, row 4): HBORD counted through $FF93 over 10 frames (expect as IRQ) and
*  the ON latch test through $FF93 for HBORD and VBORD (HL / VL, out of 20).
* Logic analyser: E, Q, R/W, /IRQ on the 6809; /HS (PIA0 CA1), /FS (PIA0 CB1); A, B.
*
* Interrupts stay masked (ORCC #$50); the CPU only polls $FF92.
* Builds with lwasm (lwasm --format=decb -o GTIMING.BIN gtiming.asm) or with
* build.py here, which also makes the disk image and the simulation copy.
*
* Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.

HBC     equ     $2F00           counts (16 bit)
TMC     equ     $2F02
SPD     equ     $2F04           0 = 0.89 MHz, 1 = 1.79 MHz
RND     equ     $2F05           round counter
MODE    equ     $2F06           native mode index 0-3 ($FF99 bits 6-5)
NATC    equ     $2F08           native line counts, 4 x 16 bit
LBIT    equ     $2F10           latch test: the $FF92 bit under test
DELX    equ     $2F11           latch test: delay loop count (8 cycles each)
CNTA    equ     $2F13           latch test: OFF count (read while disabled)
CNTB    equ     $2F14           latch test: ON count (read right after enabling)
LRES    equ     $2F15           latch test results: HB OFF, ON, VB OFF, ON, TM OFF, ON
SN      equ     $2F1B           sweep: step
SC      equ     $2F1C           sweep: hits at this step
SR      equ     $2F1D           sweep: repeats left
FQHB    equ     $2F1E           FIRQ: HBORD count over 10 frames (16 bit)
FQL     equ     $2F20           FIRQ: ON latch counts, HBORD then VBORD
SCREEN  equ     $0400

        org     $3000
start   orcc    #$50            interrupts off
        lds     #$2F00
* GIME: CoCo-compatible video, MMU on, GIME IRQ on, FIRQ off, vector RAM, standard SCS
        lda     #$EC
        sta     $FF90
        clra
        sta     $FF91           task 0, timer on the line clock
        sta     $FF92
        sta     $FF93
        sta     $FF94
        sta     $FF95
        sta     $FF98
        sta     $FF99
        sta     $FF9A
        sta     $FF9B
        sta     $FF9E
        sta     $FF9F
        lda     #$0F            $FF9C and $FF9D as BASIC sets them (its table at $C22E):
        sta     $FF9C           vertical scroll $0F, and the CoCo-mode screen in the
        lda     #$E0            top 64K ($70000), where SAM $0400 points
        sta     $FF9D
* MMU: both tasks map $38-$3F, as BASIC does
        ldx     #$FFA0
        ldb     #16
        lda     #$38
mmu     sta     ,x+
        inca
        cmpa    #$40
        bne     mmu2
        lda     #$38
mmu2    decb
        bne     mmu
* SAM: text mode, display at $0400
        sta     $FFC0
        sta     $FFC2
        sta     $FFC4
        sta     $FFC6
        sta     $FFC9
        sta     $FFCA
        sta     $FFCC
        sta     $FFCE
        sta     $FFD0
        sta     $FFD2
* PIA0: interrupts off and flags cleared. Its IRQA/IRQB share the CPU's /IRQ line with the GIME,
* and BASIC leaves the field-sync interrupt on, which would hold /IRQ low and hide the GIME's.
        lda     #$34            data register, CA2/CB2 out low, CA1/CB1 interrupts off
        sta     $FF01
        sta     $FF03
        lda     $FF00           clear the HS and FS flags
        lda     $FF02
* PIA1: port A bits 7-1 out (DAC: markers), port B bits 7-3 out (VDG text, sound off)
        lda     #$30
        sta     $FF21
        lda     #$FE
        sta     $FF20
        lda     #$34
        sta     $FF21
        lda     #$02
        sta     $FF20
        lda     #$30
        sta     $FF23
        lda     #$F8
        sta     $FF22
        lda     #$34
        sta     $FF23
        clra
        sta     $FF22
* clear the screen and print the title
        ldx     #SCREEN
        lda     #$60
cls     sta     ,x+
        cmpx    #SCREEN+512
        bne     cls
        ldx     #SCREEN
        ldu     #title
        jsr     prstr
        ldx     #SCREEN+64
        ldu     #lslow
        jsr     prstr
        ldx     #SCREEN+96
        ldu     #lfast
        jsr     prstr
        ldx     #SCREEN+160
        ldu     #lrnd
        jsr     prstr
        ldx     #SCREEN+128
        ldu     #lfq
        jsr     prstr
        ldx     #SCREEN+224
        ldu     #lnat
        jsr     prstr
        ldx     #SCREEN+256
        ldu     #ln0
        jsr     prstr
        ldx     #SCREEN+288
        ldu     #ln1
        jsr     prstr
        ldx     #SCREEN+320
        ldu     #ln2
        jsr     prstr
        ldx     #SCREEN+352
        ldu     #ln3
        jsr     prstr
        ldx     #SCREEN+416
        ldu     #lla
        jsr     prstr
        ldx     #SCREEN+448
        ldu     #llb
        jsr     prstr
        ldx     #SCREEN+480
        ldu     #llc
        jsr     prstr
        clra
        sta     SPD
        sta     RND

round   lda     SPD
        bne     fast
        sta     $FFD8           0.89 MHz
        bra     spdok
fast    sta     $FFD9           1.79 MHz (A = 1, so never the $5A turbo key)
spdok
* 1. HBORD
        lda     #$82            marker A high
        sta     $FF20
        lda     #$10
        sta     $FF92
        lda     $FF92           clear anything already pending
        ldb     #64
        jsr     wait
* 2. VBORD
        lda     #$08
        sta     $FF92
        lda     $FF92
        ldb     #2
        jsr     wait
* 3. timer, 279 ns clock, reload 99
        lda     #$20
        sta     $FF91
        sta     $FF92
        lda     #99
        sta     $FF95
        clra
        sta     $FF94           starts the timer
        lda     $FF92
        ldb     #32
        jsr     wait
        clra
        sta     $FF92
        sta     $FF94
        sta     $FF95
        sta     $FF91           line clock (the timer stays stopped: reload 0)
        lda     #$02            marker A low
        sta     $FF20
* 4. lost-interrupt count
        lda     #6
        sta     $FF95
        clra
        sta     $FF94           timer every 7 lines
        lda     #$38
        sta     $FF92           TMR + HBORD + VBORD
        lda     $FF92
sync    lda     $FF92           start on a VBORD
        bita    #$08
        beq     sync
        ldx     #0
        ldy     #0
        ldb     #60
cnt     lda     $FF92
        beq     cnt
        bita    #$10
        beq     cnt1
        leax    1,x
cnt1    bita    #$20
        beq     cnt2
        leay    1,y
cnt2    bita    #$08
        beq     cnt
        decb
        bne     cnt
        stx     HBC
        sty     TMC
        clra
        sta     $FF92
        sta     $FF94
        sta     $FF95
* show the counts on this speed's row
        ldx     #SCREEN+64+11
        lda     SPD
        beq     row
        ldx     #SCREEN+96+11
row     lda     HBC
        jsr     phex
        lda     HBC+1
        jsr     phex
        leax    4,x
        lda     TMC
        jsr     phex
        lda     TMC+1
        jsr     phex
        lda     SPD
        eora    #1
        sta     SPD
        bne     round2
        jsr     native
        inc     RND
        ldx     #SCREEN+160+6
        lda     RND
        jsr     phex
round2  jmp     round

* native CoCo 3 video modes, at 1.79 MHz: HBORD/VBORD phase and a 10-frame line count for each $FF99 LPF
native  sta     $FFD9           1.79 MHz
        lda     #$6C            INIT0: COCO=0 (native video), MMU, GIME IRQ, vector RAM, standard SCS
        sta     $FF90
        lda     #$80            graphics, one line per row
        sta     $FF98
        lda     #$E0            screen at $70400
        sta     $FF9D
        lda     #$80
        sta     $FF9E
        jsr     widths
        ldu     #NATC
        clra
        sta     MODE
nmode   lda     MODE
        lsla
        lsla
        lsla
        lsla
        lsla
        sta     $FF99           LPF = MODE, 2-colour 128 pixels
        ldb     MODE            marker B: MODE+1 pulses, marker A low
        incb
nmb     lda     #$42
        sta     $FF20
        lda     #$02
        sta     $FF20
        decb
        bne     nmb
        lda     #$82            marker A high: HBORD then VBORD
        sta     $FF20
        lda     #$10
        sta     $FF92
        lda     $FF92
        ldb     #64
        jsr     wait
        lda     #$08
        sta     $FF92
        lda     $FF92
        ldb     #2
        jsr     wait
        lda     #$02            marker A low
        sta     $FF20
        lda     #$18            count HBORD over 10 frames (VBORD to VBORD)
        sta     $FF92
        lda     $FF92
        ldy     #0              start on a VBORD; give up after about 0.7 s
nsync   lda     $FF92
        bita    #$08
        bne     nsok
        leay    -1,y
        bne     nsync
nsok
        ldx     #0
        ldb     #10
ncnt    lda     $FF92
        beq     ncnt
        bita    #$10
        beq     ncnt1
        leax    1,x
        cmpx    #$0FFF          no VBORD in about 15 frames: stop and show $0FFF
        beq     ndone
ncnt1   bita    #$08
        beq     ncnt
        decb
        bne     ncnt
ndone   stx     ,u
        leau    2,u
        clra
        sta     $FF92
        inc     MODE
        lda     MODE
        cmpa    #4
        beq     nfin
        jmp     nmode
* back to the CoCo-compatible text screen, as set at start
nfin
        lda     #$EC
        sta     $FF90
        clra
        sta     $FF98
        sta     $FF99
        sta     $FF9E
        lda     #$E0
        sta     $FF9D
        jsr     latch
        jsr     sweep
        jsr     firq
        sta     $FFD8           0.89 MHz, as the round loop expects
        ldx     #SCREEN+256+15
        lda     NATC
        jsr     phex
        lda     NATC+1
        jsr     phex
        ldx     #SCREEN+288+15
        lda     NATC+2
        jsr     phex
        lda     NATC+3
        jsr     phex
        ldx     #SCREEN+320+15
        lda     NATC+4
        jsr     phex
        lda     NATC+5
        jsr     phex
        ldx     #SCREEN+352+15
        lda     NATC+6
        jsr     phex
        lda     NATC+7
        jsr     phex
        ldx     #SCREEN+416+13
        lda     LRES
        jsr     phex
        leax    4,x
        lda     LRES+1
        jsr     phex
        ldx     #SCREEN+448+13
        lda     LRES+2
        jsr     phex
        leax    4,x
        lda     LRES+3
        jsr     phex
        ldx     #SCREEN+480+13
        lda     LRES+4
        jsr     phex
        leax    4,x
        lda     LRES+5
        jsr     phex
        rts

* width pass: HBORD and VBORD positions for each video width (analyser), 192 lines
widths  clra
        sta     MODE
wloop   clra                    $FF99: LPF 0, HRES from MODE bits 0 (hr0) and 1 (hr2), 2 colours
        ldb     MODE
        bitb    #1
        beq     wa
        adda    #$04
wa      bitb    #2
        beq     wb
        adda    #$10
wb      sta     $FF99
        lda     #$80            graphics for MODE 0-3, text for 4-7
        bitb    #4
        beq     wc
        clra
wc      sta     $FF98
        incb                    marker B: MODE+1 pulses, marker A low
wmb     lda     #$42
        sta     $FF20
        lda     #$02
        sta     $FF20
        decb
        bne     wmb
        lda     #$82
        sta     $FF20
        lda     #$10
        sta     $FF92
        lda     $FF92
        ldb     #64
        jsr     wait
        lda     #$08
        sta     $FF92
        lda     $FF92
        ldb     #2
        jsr     wait
        lda     #$02
        sta     $FF20
        clra
        sta     $FF92
        inc     MODE
        lda     MODE
        cmpa    #8
        bne     wloop
        lda     #$80            back to graphics, as the LPF loop expects
        sta     $FF98
        rts

* FIRQ test: the same events through $FF93 (CoCo-compatible mode, 1.79 MHz)
firq    lda     #$FC            INIT0 as at start, plus FEN (GIME FIRQ on)
        sta     $FF90
        clra
        sta     $FF92
        lda     #$18
        sta     $FF93
        lda     $FF93
        ldy     #0
fsync   lda     $FF93
        bita    #$08
        bne     fsok
        leay    -1,y
        bne     fsync
fsok    ldx     #0
        ldb     #10
fcnt    lda     $FF93
        beq     fcnt
        bita    #$10
        beq     fcnt1
        leax    1,x
        cmpx    #$0FFF
        beq     fdone
fcnt1   bita    #$08
        beq     fcnt
        decb
        bne     fcnt
fdone   stx     FQHB
        lda     #$10
        sta     LBIT
        ldx     #40
        jsr     fltest
        sta     FQL
        lda     #$08
        sta     LBIT
        ldx     #6000
        jsr     fltest
        sta     FQL+1
        clra
        sta     $FF93
        lda     $FF93
        lda     #$EC
        sta     $FF90
        ldx     #SCREEN+128+6
        lda     FQHB
        jsr     phex
        lda     FQHB+1
        jsr     phex
        ldx     #SCREEN+128+14
        lda     FQL
        jsr     phex
        ldx     #SCREEN+128+20
        lda     FQL+1
        jsr     phex
        rts

* FIRQ ON latch test: 32 trials, disabled, wait X x 8 cycles, enable in $FF93, read $FF93 at once; A = hits
fltest  stx     DELX
        clr     CNTB
        ldb     #32
fl1     clra
        sta     $FF93
        lda     $FF93
        ldx     DELX
fl2     leax    -1,x
        bne     fl2
        lda     LBIT
        sta     $FF93
        lda     $FF93
        anda    LBIT
        beq     fl3
        inc     CNTB
fl3     decb
        bne     fl1
        clra
        sta     $FF93
        lda     $FF93
        lda     CNTB
        rts

* latch test: HBORD (delay about 2.8 lines), VBORD (about 1.6 frames), timer (279 ns clock, reload 255 = 71.5 us, running)
latch   lda     #$10
        sta     LBIT
        ldx     #40
        stx     DELX
        jsr     ltest
        lda     CNTA
        sta     LRES
        lda     CNTB
        sta     LRES+1
        lda     #$08
        sta     LBIT
        ldx     #6000
        stx     DELX
        jsr     ltest
        lda     CNTA
        sta     LRES+2
        lda     CNTB
        sta     LRES+3
        lda     #$20            timer: fast clock, reload 255 (71.5 us), running throughout
        sta     $FF91
        lda     #$FF
        sta     $FF95
        clra
        sta     $FF94
        lda     #$20
        sta     LBIT
        ldx     #40
        stx     DELX
        jsr     ltest
        lda     CNTA
        sta     LRES+4
        lda     CNTB
        sta     LRES+5
        clra
        sta     $FF94
        sta     $FF95
        sta     $FF91
        rts

* sweep: where in the line (HBORD) and the frame (VBORD) enabling the interrupt fires it at once
sweep   ldx     #SCREEN+192
        ldu     #lh
        jsr     prstr
        lda     #1
        sta     SN
hs1     clr     SC
        lda     #4
        sta     SR
hs2     lda     #$10            sync on an HBORD
        sta     $FF92
        lda     $FF92
        sync
        clra                    disable and clear it
        sta     $FF92
        lda     $FF92
        ldb     SN              wait 5 cycles per step
hd      decb
        bne     hd
        lda     #$10            enable and read at once
        sta     $FF92
        lda     $FF92
        anda    #$10
        beq     hs3
        inc     SC
hs3     dec     SR
        bne     hs2
        lda     SC
        adda    #$70
        sta     ,x+
        inc     SN
        lda     SN
        cmpa    #25
        bne     hs1
        ldx     #SCREEN+384
        ldu     #lv
        jsr     prstr
        lda     #1
        sta     SN
vs1     clr     SC
        lda     #2
        sta     SR
vs2     lda     #$08            sync on a VBORD
        sta     $FF92
        lda     $FF92
        sync
        clra
        sta     $FF92
        lda     $FF92
        ldb     SN              wait about 9.1 lines per step
vd0     ldy     #129
vd1     leay    -1,y
        bne     vd1
        decb
        bne     vd0
        lda     #$08
        sta     $FF92
        lda     $FF92
        anda    #$08
        beq     vs3
        inc     SC
vs3     dec     SR
        bne     vs2
        lda     SC
        adda    #$70
        sta     ,x+
        inc     SN
        lda     SN
        cmpa    #30
        bne     vs1
        clra
        sta     $FF92
        lda     $FF92
        rts

ltest   clr     CNTA
        clr     CNTB
        ldb     #32
lt1     clra                    OFF: disabled, event passes, read
        sta     $FF92
        lda     $FF92
        ldx     DELX
ld1     leax    -1,x
        bne     ld1
        lda     $FF92
        anda    LBIT
        beq     lt2
        inc     CNTA
lt2     clra                    ON: disabled, event passes, enable, read
        sta     $FF92
        lda     $FF92
        ldx     DELX
ld2     leax    -1,x
        bne     ld2
        lda     LBIT
        sta     $FF92
        lda     $FF92
        anda    LBIT
        beq     lt3
        inc     CNTB
lt3     decb
        bne     lt1
        clra
        sta     $FF92
        lda     $FF92
        rts

* wait for B interrupts: poll $FF92, pulse marker B after each one. Gives up after about 65536 polls
* (0.7 s at 1.79 MHz) without one, so a mode with no VBORD cannot hang the test.
wait    ldy     #0
wait1   lda     $FF92
        bne     wait2
        leay    -1,y
        bne     wait1
        rts
wait2   lda     #$C2
        sta     $FF20
        lda     #$82
        sta     $FF20
        decb
        bne     wait
        rts

* print the ASCII string at U (ends with 0) at X, as screen codes
prstr   lda     ,u+
        beq     prdone
        cmpa    #$40
        bhs     prch
        adda    #$40            digits, punctuation, space: +$40
prch    sta     ,x+
        bra     prstr
prdone  rts

* print A as two hex digits at X
phex    pshs    a
        lsra
        lsra
        lsra
        lsra
        bsr     nib
        puls    a
        anda    #$0F
nib     cmpa    #10
        blo     dig
        adda    #$37            A-F: screen codes $41-$46
        sta     ,x+
        rts
dig     adda    #$70            0-9: screen codes $70-$79
        sta     ,x+
        rts

title   fcc     "GIME TIMING TEST"
        fcb     0
lslow   fcc     "0.89MHZ HB=     TM="
        fcb     0
lfast   fcc     "1.79MHZ HB=     TM="
        fcb     0
lrnd    fcc     "ROUND"
        fcb     0
lnat    fcc     "NATIVE, 10 FRAMES:"
        fcb     0
ln0     fcc     "LPF 0 (192) HB="
        fcb     0
ln1     fcc     "LPF 1 (200) HB="
        fcb     0
ln2     fcc     "LPF 2 (?)   HB="
        fcb     0
ln3     fcc     "LPF 3 (225) HB="
        fcb     0
lfq     fcc     "FQ HB=     HL=   VL="
        fcb     0
lh      fcc     "H:"
        fcb     0
lv      fcc     "V:"
        fcb     0
lla     fcc     "HB LATCH OFF=   ON="
        fcb     0
llb     fcc     "VB LATCH OFF=   ON="
        fcb     0
llc     fcc     "TM LATCH OFF=   ON="
        fcb     0
        end     start
