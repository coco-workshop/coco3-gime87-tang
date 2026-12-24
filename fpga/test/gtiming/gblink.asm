* GBLINK: does the GIME's timer set the blink rate of text? (GIME87 check)
* Native 40-column text with attributes. The top line has the hardware blink attribute (bit 7). The three lines under it
* do not: software shows and hides them, one every timer expiry, one every 2 and one every 4. If the timer drives the
* blink, the top line keeps step with one of them (together or opposite) in steps 1 and 2.
*   1  timer 4095, line clock (one expiry about every 0.26 s)
*   2  timer 2047, line clock (about every 0.13 s): is the blink twice as fast?
*   3  timer 4095, line clock, the timer's interrupts not enabled: does it still blink? The three lines are switched by
*      counting frames here (4096 lines = one expiry), so they can slip by a frame
*   4  timer 0: does the blink stop, or run at a rate of its own? The three lines stay on
*   5  timer 4095, 279 ns clock (an expiry every 1.14 ms, about 15 a frame): if the timer drives the blink the top text is
*      broken up or flickers instead of blinking. The three lines stay on
* What to look for: which line keeps step with the top one in 1 and 2, and what the top line does in 3, 4 and 5.
* Result on a GIME87 (2026-12-23): the top line changes on every second timer expiry, so it keeps step with line B in 1 and
* 2; the same in 3; still in 4, lit or dark (the write that stops the timer counts as one more expiry); too fast to follow
* in 5.
* A key press moves to the next step (after 5, back to 1).
* LOADM"GBLINK":EXEC     Runs until reset. Builds with lwasm or build.py.
* Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.

STEP    equ     $2F80           pointer into steps
KEYUP   equ     $2F82           1 once all keys were seen up since the last step change
VBF     equ     $2F83           set by the VBORD interrupt
COUNT   equ     $2F84           expiries since the step began (low byte)
ACC     equ     $2F86           step 3: lines counted towards the next expiry
MODE    equ     $2F88           the step's mode: 0 count timer interrupts, 1 count frames, 2 neither
SCR     equ     $4000           text screen (physical $74000), 80 bytes a row
ON      equ     $08             attribute: colour 9 (white) on 0 (black)
BLINK   equ     $88             the same with the blink bit
OFF     equ     $00             colour 8 (black) on 0 (black)
WIDTH   equ     22              characters in the four lines compared

        org     $3000
start   orcc    #$50
        lds     #$2F00
        sta     $FFD8           0.89 MHz
        lda     #$7C            INIT0: native video, MMU, GIME IRQ and FIRQ, vector RAM, standard SCS
        sta     $FF90
        clra
        sta     $FF91
        sta     $FF92
        sta     $FF93
        sta     $FF94
        sta     $FF95
        ldx     #$FFA0          MMU as BASIC: $38-$3F in both tasks
        ldb     #16
        lda     #$38
mmu     sta     ,x+
        inca
        cmpa    #$40
        bne     mmu2
        lda     #$38
mmu2    decb
        bne     mmu
        lda     #$34            PIA interrupts off, flags cleared (they share /IRQ and /FIRQ)
        sta     $FF01
        sta     $FF03
        sta     $FF21
        sta     $FF23
        lda     $FF00
        lda     $FF02
        lda     $FF20
        lda     $FF22
        lda     #$7E            JMP
        sta     $FEF4           FIRQ
        sta     $FEF7           IRQ
        ldx     #firq
        stx     $FEF5
        ldx     #irq
        stx     $FEF8
        ldx     #$FFB0          palettes: all black, 9 white, 10 yellow
        ldb     #16
pal     clr     ,x+
        decb
        bne     pal
        lda     #$3F
        sta     $FFB9
        lda     #$36
        sta     $FFBA
        lda     #$03            text, 8 lines per row
        sta     $FF98
        lda     #$05            192 lines, 40 columns, attributes
        sta     $FF99
        lda     #$09            border blue
        sta     $FF9A
        clra
        sta     $FF9B
        sta     $FF9C
        sta     $FF9E
        sta     $FF9F
        lda     #$E8            screen at physical $74000
        sta     $FF9D
        ldx     #steps
        stx     STEP
        clr     KEYUP
        jsr     setup

* main loop: once a frame, step 3's count and the keys
main    clr     VBF
wait    tst     VBF
        beq     wait
        lda     MODE
        cmpa    #1
        bne     keys
        ldd     ACC             263 lines a frame; 4096 lines (timer 4095) are one expiry
        addd    #263
        cmpd    #4096
        blo     acc1
        subd    #4096
        std     ACC
        jsr     expire
        bra     keys
acc1    std     ACC
keys    clr     $FF02
        lda     $FF00
        anda    #$7F
        cmpa    #$7F
        bne     down
        lda     #1
        sta     KEYUP
        bra     main
down    tst     KEYUP
        beq     main
        clr     KEYUP
        ldx     STEP
        leax    8,x
        cmpx    #stepend
        bne     st1
        ldx     #steps
st1     stx     STEP
        jsr     setup
        bra     main

* interrupts: each status register is read only in its own handler, so no expiry can be lost to a read
irq     lda     $FF92
        lda     #1
        sta     VBF
        rti
firq    pshs    d,x
        lda     $FF93
        jsr     expire
        puls    d,x
        rti

* one timer expiry: switch the three software lines and the counter on the screen
expire  inc     COUNT
        ldx     #SCR+8*80+3
        lda     COUNT
        bsr     line
        ldx     #SCR+11*80+3
        lda     COUNT
        lsra
        bsr     line
        ldx     #SCR+14*80+3
        lda     COUNT
        lsra
        lsra
line    ldb     #ON             bit 0 of A: 0 shown, 1 hidden
        bita    #1
        beq     line1
        ldb     #OFF
line1   lda     #WIDTH
line2   stb     ,x++
        deca
        bne     line2
        rts

* set up the step at STEP with interrupts off
setup   orcc    #$50
        clra
        sta     $FF92
        sta     $FF93
        lda     $FF92           drop anything pending
        lda     $FF93
        ldx     #SCR            clear the screen: spaces, white on black
        ldd     #$2000+ON
cls     std     ,x++
        cmpx    #SCR+24*80
        bne     cls
        ldy     #texts
txt     ldx     ,y++
        beq     txt2
        lda     ,y+
txt1    ldb     ,y+
        beq     txt
        stb     ,x+
        sta     ,x+
        bra     txt1
txt2    ldy     STEP
        ldy     6,y             the step's own two lines
        ldx     #SCR+2
        bsr     str
        ldx     #SCR+2*80+2
        bsr     str
        ldd     #0
        std     ACC
        clr     COUNT
        ldx     STEP
        lda     ,x              mode
        sta     MODE
        lda     1,x             timer clock
        sta     $FF91
        lda     3,x             timer low byte, then the high byte, which starts it
        sta     $FF95
        lda     2,x
        sta     $FF94
        lda     4,x             $FF93: the timer interrupt, or none
        sta     $FF93
        lda     #$08            $FF92: VBORD
        sta     $FF92
        andcc   #$AF
        rts
str     lda     #$10            colour 10, yellow
str1    ldb     ,y+
        beq     str2
        stb     ,x+
        sta     ,x+
        bra     str1
str2    rts

*               mode, $FF91, $FF94, $FF95, $FF93, unused, text
steps   fcb     0,$00,$0F,$FF,$20,0
        fdb     s1
        fcb     0,$00,$07,$FF,$20,0
        fdb     s2
        fcb     1,$00,$0F,$FF,$00,0
        fdb     s3
        fcb     2,$00,$00,$00,$00,0
        fdb     s4
        fcb     2,$20,$0F,$FF,$00,0
        fdb     s5
stepend

s1      fcc     "GBLINK STEP 1"
        fcb     0
        fcc     "TIMER 4095, LINE CLOCK"
        fcb     0
s2      fcc     "GBLINK STEP 2"
        fcb     0
        fcc     "TIMER 2047, LINE CLOCK"
        fcb     0
s3      fcc     "GBLINK STEP 3"
        fcb     0
        fcc     "TIMER 4095, ITS INTERRUPT OFF"
        fcb     0
s4      fcc     "GBLINK STEP 4"
        fcb     0
        fcc     "TIMER 0"
        fcb     0
s5      fcc     "GBLINK STEP 5"
        fcb     0
        fcc     "TIMER 4095, 279 NS CLOCK"
        fcb     0

* screen address, attribute, text, 0; ends with address 0. The four compared lines are WIDTH characters
texts   fdb     SCR+5*80+2
        fcb     BLINK
        fcc     "HARDWARE BLINK ######"
        fcc     "#"
        fcb     0
        fdb     SCR+8*80+2
        fcb     ON
        fcc     "A EVERY EXPIRY ######"
        fcc     "#"
        fcb     0
        fdb     SCR+11*80+2
        fcb     ON
        fcc     "B EVERY 2      ######"
        fcc     "#"
        fcb     0
        fdb     SCR+14*80+2
        fcb     ON
        fcc     "C EVERY 4      ######"
        fcc     "#"
        fcb     0
        fdb     SCR+18*80+2
        fcb     ON
        fcc     "WHICH LINE KEEPS STEP WITH THE TOP?"
        fcb     0
        fdb     SCR+20*80+2
        fcb     ON
        fcc     "ANY KEY: NEXT STEP"
        fcb     0
        fdb     0

        end     start
