* GPALGAP7: does the palette-access mark cover the border, and does it show in text and CoCo modes (GIME87 check)
* GPALGAP4-6 measured the mark (a palette access shows the accessed entry's colour for about 3/4 of a CPU cycle) in
* 256-pixel graphics, inside the picture. Each step here reads palette 15 (green) once a line at 0.89 MHz, in
* GPALGAP5's loop of exactly 57 cycles after a VBORD SYNC, the read one cycle (16 dots) later every 9 lines. All other
* palette entries are black (even) or white (odd), so the only green on the screen is the mark. Border blue.
*   1  256-pixel graphics stripes, the first mark wholly in the left border, the next across the picture edge
*   2  the same 2 cycles later: the first mark across the picture edge
*   3  native 32-column text (no attributes), marks in the picture as GPALGAP5
*   4  CoCo mode (VDG text, as BASIC), marks in the picture
* What to look for: in steps 1 and 2, whether the first green marks show in the blue border (and in 2, whether the
* mark is cut at the picture edge); in 3 and 4, whether green marks show at all, and their width.
* A key press moves to the next step (after 4, back to 1); the key is read in VBORD.
* LOADM"GPALGAP7":EXEC     Runs until reset. Builds with lwasm or build.py.
* Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.

STEP    equ     $2F80           pointer into steps
KEYUP   equ     $2F82           1 once all keys were seen up since the last step change
TAB     equ     $2F83           unused
SCRATCH equ     $2F90           a RAM byte the line preset stores to (no palette access)

        org     $3000
start   orcc    #$50
        lds     #$2F00
        lda     #$6C            INIT0: native video, MMU, GIME IRQ (for SYNC), vector RAM, standard SCS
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
        lda     #$34            PIA0 interrupts off, flags cleared (they share /IRQ)
        sta     $FF01
        sta     $FF03
        lda     $FF00
        lda     $FF02
        ldx     #$4000          the ruler: every byte $AA (physical $74000, 32 bytes x 192)
        lda     #$AA
cls     sta     ,x+
        cmpx    #$4000+6144
        bne     cls
        lda     #$80            graphics, one line per row
        sta     $FF98
        lda     #$08            192 lines, 32 bytes a row (256 pixels), 2 colours
        sta     $FF99
        clra
        sta     $FF9B
        sta     $FF9C
        sta     $FF9E
        sta     $FF9F
        lda     #$E8            screen at physical $74000
        sta     $FF9D
        ldx     #$FFB0          palettes: even entries black, odd white, 15 green
        clrb
pal     clra
        bitb    #1
        beq     pal1
        lda     #$3F
pal1    sta     ,x+
        incb
        cmpb    #15
        bne     pal
        lda     #$12
        sta     $FFBF
        ldx     #$5800          native text screen (physical $75800): alternating 'A' and '#'
        ldd     #$4123
txt     std     ,x++
        cmpx    #$5800+768
        bne     txt
        ldx     #$400           CoCo-mode text screen ($400 up, more than BASIC uses): alternating 'X' and space
        ldd     #$5860
vtx     std     ,x++
        cmpx    #$800
        bne     vtx
        sta     $FFD8           0.89 MHz throughout
        ldx     #steps
        stx     STEP
        clr     KEYUP
        jsr     setup
        jmp     [6,x]

* keys: in VBORD; on a fresh key press, move to the next step and restart its loop (does not return then)
keys    clr     $FF02
        lda     $FF00
        anda    #$7F
        cmpa    #$7F
        bne     down
        lda     #1
        sta     KEYUP
        rts
down    tst     KEYUP
        bne     next
        rts
next    clr     KEYUP
        leas    2,s             drop the return address
        ldx     STEP
        leax    8,x
        cmpx    #stepend
        bne     st1
        ldx     #steps
st1     stx     STEP
        jsr     setup
        jmp     [6,x]

* video set-up of the step at STEP: INIT0, $FF98, $FF99, $FF9D, border; X left pointing at the step
setup   ldx     STEP
        lda     ,x
        sta     $FF90
        lda     1,x
        sta     $FF98
        lda     2,x
        sta     $FF99
        lda     3,x
        sta     $FF9D
        lda     #$09            border blue
        sta     $FF9A
        rts

*               INIT0, $FF98, $FF99, $FF9D, unused, unused, frame loop
steps   fcb     $6C,$80,$08,$E8,0,0
        fdb     fl1
        fcb     $6C,$80,$08,$E8,0,0
        fdb     fl2
        fcb     $6C,$03,$00,$EB,0,0
        fdb     fl3
        fcb     $EC,$00,$00,$E8,0,0
        fdb     fl4
stepend

* step 1: SYNC on VBORD only, then 252 lines of exactly 57 cycles (phase 37 cycles after the VBORD handling):
*   preset 7 + JSR [,U++] 13 + block (p + 7 + (17-p) + RTS 5) + LEAY 5 + BNE 3 = 57
fl1    lda     #$08            VBORD only
        sta     $FF92
        lda     $FF92
fs1    sync
        lda     $FF92
        jsr     keys
        ldu     #tab
        ldy     #252
        brn     *
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
ll1    ldb     #$3F            (as GPALGAP5's preset, but to RAM: no palette access)
        stb     SCRATCH
        jsr     [,u++]          the line's block: the read after p cycles
        leay    -1,y
        bne     ll1
        bra     fs1

* step 2: SYNC on VBORD only, then 252 lines of exactly 57 cycles (phase 39 cycles after the VBORD handling):
*   preset 7 + JSR [,U++] 13 + block (p + 7 + (17-p) + RTS 5) + LEAY 5 + BNE 3 = 57
fl2    lda     #$08            VBORD only
        sta     $FF92
        lda     $FF92
fs2    sync
        lda     $FF92
        jsr     keys
        ldu     #tab
        ldy     #252
        brn     *
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
ll2    ldb     #$3F            (as GPALGAP5's preset, but to RAM: no palette access)
        stb     SCRATCH
        jsr     [,u++]          the line's block: the read after p cycles
        leay    -1,y
        bne     ll2
        bra     fs2

* step 3: SYNC on VBORD only, then 252 lines of exactly 57 cycles (phase 40 cycles after the VBORD handling):
*   preset 7 + JSR [,U++] 13 + block (p + 7 + (17-p) + RTS 5) + LEAY 5 + BNE 3 = 57
fl3    lda     #$08            VBORD only
        sta     $FF92
        lda     $FF92
fs3    sync
        lda     $FF92
        jsr     keys
        ldu     #tab
        ldy     #252
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
ll3    ldb     #$3F            (as GPALGAP5's preset, but to RAM: no palette access)
        stb     SCRATCH
        jsr     [,u++]          the line's block: the read after p cycles
        leay    -1,y
        bne     ll3
        bra     fs3

* step 4: SYNC on VBORD only, then 252 lines of exactly 57 cycles (phase 40 cycles after the VBORD handling):
*   preset 7 + JSR [,U++] 13 + block (p + 7 + (17-p) + RTS 5) + LEAY 5 + BNE 3 = 57
fl4    lda     #$08            VBORD only
        sta     $FF92
        lda     $FF92
fs4    sync
        lda     $FF92
        jsr     keys
        ldu     #tab
        ldy     #252
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
ll4    ldb     #$3F            (as GPALGAP5's preset, but to RAM: no palette access)
        stb     SCRATCH
        jsr     [,u++]          the line's block: the read after p cycles
        leay    -1,y
        bne     ll4
        bra     fs4

* line blocks: p cycles, LDB #$36 and the read (7 cycles), 17-p cycles, RTS
b0
        ldb     #$36
        lda     $FFBF           the read: palette 15
        brn     *
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        rts
b2
        nop
        ldb     #$36
        lda     $FFBF           the read: palette 15
        brn     *
        nop
        nop
        nop
        nop
        nop
        nop
        rts
b3
        brn     *
        ldb     #$36
        lda     $FFBF           the read: palette 15
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        rts
b4
        nop
        nop
        ldb     #$36
        lda     $FFBF           the read: palette 15
        brn     *
        nop
        nop
        nop
        nop
        nop
        rts
b5
        brn     *
        nop
        ldb     #$36
        lda     $FFBF           the read: palette 15
        nop
        nop
        nop
        nop
        nop
        nop
        rts
b6
        nop
        nop
        nop
        ldb     #$36
        lda     $FFBF           the read: palette 15
        brn     *
        nop
        nop
        nop
        nop
        rts
b7
        brn     *
        nop
        nop
        ldb     #$36
        lda     $FFBF           the read: palette 15
        nop
        nop
        nop
        nop
        nop
        rts
b8
        nop
        nop
        nop
        nop
        ldb     #$36
        lda     $FFBF           the read: palette 15
        brn     *
        nop
        nop
        nop
        rts
b9
        brn     *
        nop
        nop
        nop
        ldb     #$36
        lda     $FFBF           the read: palette 15
        nop
        nop
        nop
        nop
        rts
b10
        nop
        nop
        nop
        nop
        nop
        ldb     #$36
        lda     $FFBF           the read: palette 15
        brn     *
        nop
        nop
        rts
b11
        brn     *
        nop
        nop
        nop
        nop
        ldb     #$36
        lda     $FFBF           the read: palette 15
        nop
        nop
        nop
        rts
b12
        nop
        nop
        nop
        nop
        nop
        nop
        ldb     #$36
        lda     $FFBF           the read: palette 15
        brn     *
        nop
        rts
b13
        brn     *
        nop
        nop
        nop
        nop
        nop
        ldb     #$36
        lda     $FFBF           the read: palette 15
        nop
        nop
        rts
b14
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        ldb     #$36
        lda     $FFBF           the read: palette 15
        brn     *
        rts
b15
        brn     *
        nop
        nop
        nop
        nop
        nop
        nop
        ldb     #$36
        lda     $FFBF           the read: palette 15
        nop
        rts
b17
        brn     *
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        ldb     #$36
        lda     $FFBF           the read: palette 15
        rts

tab
        fdb     b0
        fdb     b0
        fdb     b0
        fdb     b0
        fdb     b0
        fdb     b0
        fdb     b0
        fdb     b0
        fdb     b0
        fdb     b2
        fdb     b2
        fdb     b2
        fdb     b2
        fdb     b2
        fdb     b2
        fdb     b2
        fdb     b2
        fdb     b2
        fdb     b3
        fdb     b3
        fdb     b3
        fdb     b3
        fdb     b3
        fdb     b3
        fdb     b3
        fdb     b3
        fdb     b3
        fdb     b4
        fdb     b4
        fdb     b4
        fdb     b4
        fdb     b4
        fdb     b4
        fdb     b4
        fdb     b4
        fdb     b4
        fdb     b5
        fdb     b5
        fdb     b5
        fdb     b5
        fdb     b5
        fdb     b5
        fdb     b5
        fdb     b5
        fdb     b5
        fdb     b6
        fdb     b6
        fdb     b6
        fdb     b6
        fdb     b6
        fdb     b6
        fdb     b6
        fdb     b6
        fdb     b6
        fdb     b7
        fdb     b7
        fdb     b7
        fdb     b7
        fdb     b7
        fdb     b7
        fdb     b7
        fdb     b7
        fdb     b7
        fdb     b8
        fdb     b8
        fdb     b8
        fdb     b8
        fdb     b8
        fdb     b8
        fdb     b8
        fdb     b8
        fdb     b8
        fdb     b9
        fdb     b9
        fdb     b9
        fdb     b9
        fdb     b9
        fdb     b9
        fdb     b9
        fdb     b9
        fdb     b9
        fdb     b10
        fdb     b10
        fdb     b10
        fdb     b10
        fdb     b10
        fdb     b10
        fdb     b10
        fdb     b10
        fdb     b10
        fdb     b11
        fdb     b11
        fdb     b11
        fdb     b11
        fdb     b11
        fdb     b11
        fdb     b11
        fdb     b11
        fdb     b11
        fdb     b12
        fdb     b12
        fdb     b12
        fdb     b12
        fdb     b12
        fdb     b12
        fdb     b12
        fdb     b12
        fdb     b12
        fdb     b13
        fdb     b13
        fdb     b13
        fdb     b13
        fdb     b13
        fdb     b13
        fdb     b13
        fdb     b13
        fdb     b13
        fdb     b14
        fdb     b14
        fdb     b14
        fdb     b14
        fdb     b14
        fdb     b14
        fdb     b14
        fdb     b14
        fdb     b14
        fdb     b15
        fdb     b15
        fdb     b15
        fdb     b15
        fdb     b15
        fdb     b15
        fdb     b15
        fdb     b15
        fdb     b15
        fdb     b17
        fdb     b17
        fdb     b17
        fdb     b17
        fdb     b17
        fdb     b17
        fdb     b17
        fdb     b17
        fdb     b17
        fdb     b0
        fdb     b0
        fdb     b0
        fdb     b0
        fdb     b0
        fdb     b0
        fdb     b0
        fdb     b0
        fdb     b0
        fdb     b2
        fdb     b2
        fdb     b2
        fdb     b2
        fdb     b2
        fdb     b2
        fdb     b2
        fdb     b2
        fdb     b2
        fdb     b3
        fdb     b3
        fdb     b3
        fdb     b3
        fdb     b3
        fdb     b3
        fdb     b3
        fdb     b3
        fdb     b3
        fdb     b4
        fdb     b4
        fdb     b4
        fdb     b4
        fdb     b4
        fdb     b4
        fdb     b4
        fdb     b4
        fdb     b4
        fdb     b5
        fdb     b5
        fdb     b5
        fdb     b5
        fdb     b5
        fdb     b5
        fdb     b5
        fdb     b5
        fdb     b5
        fdb     b6
        fdb     b6
        fdb     b6
        fdb     b6
        fdb     b6
        fdb     b6
        fdb     b6
        fdb     b6
        fdb     b6
        fdb     b7
        fdb     b7
        fdb     b7
        fdb     b7
        fdb     b7
        fdb     b7
        fdb     b7
        fdb     b7
        fdb     b7
        fdb     b8
        fdb     b8
        fdb     b8
        fdb     b8
        fdb     b8
        fdb     b8
        fdb     b8
        fdb     b8
        fdb     b8
        fdb     b9
        fdb     b9
        fdb     b9
        fdb     b9
        fdb     b9
        fdb     b9
        fdb     b9
        fdb     b9
        fdb     b9
        fdb     b10
        fdb     b10
        fdb     b10
        fdb     b10
        fdb     b10
        fdb     b10
        fdb     b10
        fdb     b10
        fdb     b10
        fdb     b11
        fdb     b11
        fdb     b11
        fdb     b11
        fdb     b11
        fdb     b11
        fdb     b11
        fdb     b11
        fdb     b11
        fdb     b12
        fdb     b12
        fdb     b12
        fdb     b12
        fdb     b12
        fdb     b12
        fdb     b12
        fdb     b12
        fdb     b12
        end     start
