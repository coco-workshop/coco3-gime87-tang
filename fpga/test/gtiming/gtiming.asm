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
        inc     RND
        ldx     #SCREEN+160+6
        lda     RND
        jsr     phex
round2  jmp     round

* wait for B interrupts: poll $FF92, pulse marker B after each one
wait    lda     $FF92
        beq     wait
        lda     #$C2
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
        end     start
