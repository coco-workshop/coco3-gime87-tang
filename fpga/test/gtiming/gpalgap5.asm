* GPALGAP5: width and position of the palette-access mark, against a pixel ruler, at 1.79 and 0.89 MHz (GIME87 check)
* GPALGAP4 showed that during a palette register access the picture shows the accessed entry's colour (a write: the
* old value, then the new). Here the picture is a ruler: 256-pixel 2-colour graphics, every byte $AA, so pixels
* alternate palette 1 (white) and palette 0 (black), one stripe pair = 4 dots. A mark covers both kinds of pixel in
* one colour, so its width can be counted in stripes.
*   write steps: palette 1 is set white in the border, then written yellow. Left of the mark the stripes are
*                white/black, the mark is solid white (old value) then solid yellow (new), and right of it the stripes
*                are yellow/black: the mark's start, its old part, its new part and where the write took effect
*   read steps:  palette 15 holds green and is read: the mark is solid green on the white/black stripes
*   1 RED      1.79 MHz  write   (SYNC on each HBORD, GRASTER's delay table: one cycle = 8 dots every 3 lines)
*   2 BLUE     1.79 MHz  read
*   3 MAGENTA  0.89 MHz  write   (a free-running loop of exactly 57 cycles a line after VBORD; the access moves
*   4 GREY     0.89 MHz  read     one cycle = 16 dots every 9 lines, over 16 positions)
* What to look for: in stripes (pairs), how wide each mark is, and in the write steps how wide its white and yellow
* parts are. A key press moves to the next step (after 4, back to 1); the key is read in VBORD.
* LOADM"GPALGAP5":EXEC     Runs until reset. Builds with lwasm or build.py.
* Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.

STEP    equ     $2F80           pointer into steps
KEYUP   equ     $2F82           1 once all keys were seen up since the last step change
TAB     equ     $2F83           this step's table
LOOP    equ     $2F85           this step's frame loop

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
        clr     $FFB0           palette 0 black
        lda     #$3F            palette 1 white
        sta     $FFB1
        lda     #$12            palette 15 green
        sta     $FFBF
        ldx     #steps
        stx     STEP
        clr     KEYUP
        jsr     setup
        jmp     [LOOP]

* 1.79 MHz: SYNC on every HBORD (as GPALGAP4); the access is the second half of a 7-cycle LDB #/STB or LDB #/LDA
fw18    lda     #$18            HBORD + VBORD
        sta     $FF92
        lda     $FF92
        ldu     #tab18
lw18    sync
        lda     $FF92
        bita    #$08
        bne     vb
        ldb     #$3F            palette 1 white while in the border
        stb     $FFB1
        jsr     [,u++]
        ldb     #$36
        stb     $FFB1           the write: palette 1 yellow
        bra     lw18
fr18    lda     #$18
        sta     $FF92
        lda     $FF92
        ldu     #tab18
lr18    sync
        lda     $FF92
        bita    #$08
        bne     vb
        ldb     #$3F
        stb     $FFB1
        jsr     [,u++]
        ldb     #$36
        lda     $FFBF           the read: palette 15
        bra     lr18

* 0.89 MHz: SYNC on VBORD only, then 252 lines of a loop of exactly 57 cycles:
*   preset 7 + JSR [,U++] 13 + block (p + 7 + (17-p) + RTS 5) + LEAY 5 + BNE 3 = 57
f09     lda     #$08            VBORD only
        sta     $FF92
        lda     $FF92
f09s    sync
        lda     $FF92
        jsr     keys
        ldu     TAB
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
l09     ldb     #$3F            palette 1 white
        stb     $FFB1
        jsr     [,u++]          the line's block: the access after p cycles
        leay    -1,y
        bne     l09
        bra     f09s

vb      jsr     keys            VBORD in the 1.79 MHz loops
        ldu     #tab18
        jmp     [LOOP+2]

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
        jmp     [LOOP]

* border, speed, table and loops of the step at STEP
setup   ldx     STEP
        lda     ,x
        sta     $FF9A
        lda     1,x
        beq     slow
        sta     $FFD9           1.79 MHz
        bra     sp1
slow    sta     $FFD8           0.89 MHz
sp1     ldd     2,x
        std     TAB
        ldd     4,x
        std     LOOP
        ldd     6,x
        std     LOOP+2
        rts

*               border, fast?, table, frame entry, line loop (1.79) / unused
steps   fcb     $24,1
        fdb     tab18,fw18,lw18
        fcb     $09,1
        fdb     tab18,fr18,lr18
        fcb     $2D,0
        fdb     tfw,f09,f09s
        fcb     $38,0
        fdb     tfr,f09,f09s
stepend

* 0.89 MHz line blocks: p cycles, LDB #$36 and the access (7 cycles), 17-p cycles, RTS
bw0
        ldb     #$36
        stb     $FFB1           the write: palette 1 yellow
        brn     *
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        rts
bw2
        nop
        ldb     #$36
        stb     $FFB1           the write: palette 1 yellow
        brn     *
        nop
        nop
        nop
        nop
        nop
        nop
        rts
bw3
        brn     *
        ldb     #$36
        stb     $FFB1           the write: palette 1 yellow
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        rts
bw4
        nop
        nop
        ldb     #$36
        stb     $FFB1           the write: palette 1 yellow
        brn     *
        nop
        nop
        nop
        nop
        nop
        rts
bw5
        brn     *
        nop
        ldb     #$36
        stb     $FFB1           the write: palette 1 yellow
        nop
        nop
        nop
        nop
        nop
        nop
        rts
bw6
        nop
        nop
        nop
        ldb     #$36
        stb     $FFB1           the write: palette 1 yellow
        brn     *
        nop
        nop
        nop
        nop
        rts
bw7
        brn     *
        nop
        nop
        ldb     #$36
        stb     $FFB1           the write: palette 1 yellow
        nop
        nop
        nop
        nop
        nop
        rts
bw8
        nop
        nop
        nop
        nop
        ldb     #$36
        stb     $FFB1           the write: palette 1 yellow
        brn     *
        nop
        nop
        nop
        rts
bw9
        brn     *
        nop
        nop
        nop
        ldb     #$36
        stb     $FFB1           the write: palette 1 yellow
        nop
        nop
        nop
        nop
        rts
bw10
        nop
        nop
        nop
        nop
        nop
        ldb     #$36
        stb     $FFB1           the write: palette 1 yellow
        brn     *
        nop
        nop
        rts
bw11
        brn     *
        nop
        nop
        nop
        nop
        ldb     #$36
        stb     $FFB1           the write: palette 1 yellow
        nop
        nop
        nop
        rts
bw12
        nop
        nop
        nop
        nop
        nop
        nop
        ldb     #$36
        stb     $FFB1           the write: palette 1 yellow
        brn     *
        nop
        rts
bw13
        brn     *
        nop
        nop
        nop
        nop
        nop
        ldb     #$36
        stb     $FFB1           the write: palette 1 yellow
        nop
        nop
        rts
bw14
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        ldb     #$36
        stb     $FFB1           the write: palette 1 yellow
        brn     *
        rts
bw15
        brn     *
        nop
        nop
        nop
        nop
        nop
        nop
        ldb     #$36
        stb     $FFB1           the write: palette 1 yellow
        nop
        rts
bw17
        brn     *
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        ldb     #$36
        stb     $FFB1           the write: palette 1 yellow
        rts
br0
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
br2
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
br3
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
br4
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
br5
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
br6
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
br7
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
br8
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
br9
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
br10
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
br11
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
br12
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
br13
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
br14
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
br15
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
br17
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

* delay sleds: entering k NOPs before the end gives 2k cycles (sE) or 2k+3 (sO); then RTS
sE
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
sEr     rts
sO      nop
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
sOb     brn     sOb
        rts

* 1.79 MHz delay table (GRASTER's): t = 4 + ((n/3) mod 58) cycles per HBORD after VBORD
tab18
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sOb-1
        fdb     sOb-1
        fdb     sOb-1
        fdb     sEr-3
        fdb     sEr-3
        fdb     sEr-3
        fdb     sOb-2
        fdb     sOb-2
        fdb     sOb-2
        fdb     sEr-4
        fdb     sEr-4
        fdb     sEr-4
        fdb     sOb-3
        fdb     sOb-3
        fdb     sOb-3
        fdb     sEr-5
        fdb     sEr-5
        fdb     sEr-5
        fdb     sOb-4
        fdb     sOb-4
        fdb     sOb-4
        fdb     sEr-6
        fdb     sEr-6
        fdb     sEr-6
        fdb     sOb-5
        fdb     sOb-5
        fdb     sOb-5
        fdb     sEr-7
        fdb     sEr-7
        fdb     sEr-7
        fdb     sOb-6
        fdb     sOb-6
        fdb     sOb-6
        fdb     sEr-8
        fdb     sEr-8
        fdb     sEr-8
        fdb     sOb-7
        fdb     sOb-7
        fdb     sOb-7
        fdb     sEr-9
        fdb     sEr-9
        fdb     sEr-9
        fdb     sOb-8
        fdb     sOb-8
        fdb     sOb-8
        fdb     sEr-10
        fdb     sEr-10
        fdb     sEr-10
        fdb     sOb-9
        fdb     sOb-9
        fdb     sOb-9
        fdb     sEr-11
        fdb     sEr-11
        fdb     sEr-11
        fdb     sOb-10
        fdb     sOb-10
        fdb     sOb-10
        fdb     sEr-12
        fdb     sEr-12
        fdb     sEr-12
        fdb     sOb-11
        fdb     sOb-11
        fdb     sOb-11
        fdb     sEr-13
        fdb     sEr-13
        fdb     sEr-13
        fdb     sOb-12
        fdb     sOb-12
        fdb     sOb-12
        fdb     sEr-14
        fdb     sEr-14
        fdb     sEr-14
        fdb     sOb-13
        fdb     sOb-13
        fdb     sOb-13
        fdb     sEr-15
        fdb     sEr-15
        fdb     sEr-15
        fdb     sOb-14
        fdb     sOb-14
        fdb     sOb-14
        fdb     sEr-16
        fdb     sEr-16
        fdb     sEr-16
        fdb     sOb-15
        fdb     sOb-15
        fdb     sOb-15
        fdb     sEr-17
        fdb     sEr-17
        fdb     sEr-17
        fdb     sOb-16
        fdb     sOb-16
        fdb     sOb-16
        fdb     sEr-18
        fdb     sEr-18
        fdb     sEr-18
        fdb     sOb-17
        fdb     sOb-17
        fdb     sOb-17
        fdb     sEr-19
        fdb     sEr-19
        fdb     sEr-19
        fdb     sOb-18
        fdb     sOb-18
        fdb     sOb-18
        fdb     sEr-20
        fdb     sEr-20
        fdb     sEr-20
        fdb     sOb-19
        fdb     sOb-19
        fdb     sOb-19
        fdb     sEr-21
        fdb     sEr-21
        fdb     sEr-21
        fdb     sOb-20
        fdb     sOb-20
        fdb     sOb-20
        fdb     sEr-22
        fdb     sEr-22
        fdb     sEr-22
        fdb     sOb-21
        fdb     sOb-21
        fdb     sOb-21
        fdb     sEr-23
        fdb     sEr-23
        fdb     sEr-23
        fdb     sOb-22
        fdb     sOb-22
        fdb     sOb-22
        fdb     sEr-24
        fdb     sEr-24
        fdb     sEr-24
        fdb     sOb-23
        fdb     sOb-23
        fdb     sOb-23
        fdb     sEr-25
        fdb     sEr-25
        fdb     sEr-25
        fdb     sOb-24
        fdb     sOb-24
        fdb     sOb-24
        fdb     sEr-26
        fdb     sEr-26
        fdb     sEr-26
        fdb     sOb-25
        fdb     sOb-25
        fdb     sOb-25
        fdb     sEr-27
        fdb     sEr-27
        fdb     sEr-27
        fdb     sOb-26
        fdb     sOb-26
        fdb     sOb-26
        fdb     sEr-28
        fdb     sEr-28
        fdb     sEr-28
        fdb     sOb-27
        fdb     sOb-27
        fdb     sOb-27
        fdb     sEr-29
        fdb     sEr-29
        fdb     sEr-29
        fdb     sOb-28
        fdb     sOb-28
        fdb     sOb-28
        fdb     sEr-30
        fdb     sEr-30
        fdb     sEr-30
        fdb     sOb-29
        fdb     sOb-29
        fdb     sOb-29
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sOb-1
        fdb     sOb-1
        fdb     sOb-1
        fdb     sEr-3
        fdb     sEr-3
        fdb     sEr-3
        fdb     sOb-2
        fdb     sOb-2
        fdb     sOb-2
        fdb     sEr-4
        fdb     sEr-4
        fdb     sEr-4
        fdb     sOb-3
        fdb     sOb-3
        fdb     sOb-3
        fdb     sEr-5
        fdb     sEr-5
        fdb     sEr-5
        fdb     sOb-4
        fdb     sOb-4
        fdb     sOb-4
        fdb     sEr-6
        fdb     sEr-6
        fdb     sEr-6
        fdb     sOb-5
        fdb     sOb-5
        fdb     sOb-5
        fdb     sEr-7
        fdb     sEr-7
        fdb     sEr-7
        fdb     sOb-6
        fdb     sOb-6
        fdb     sOb-6
        fdb     sEr-8
        fdb     sEr-8
        fdb     sEr-8
        fdb     sOb-7
        fdb     sOb-7
        fdb     sOb-7
        fdb     sEr-9
        fdb     sEr-9
        fdb     sEr-9
        fdb     sOb-8
        fdb     sOb-8
        fdb     sOb-8
        fdb     sEr-10
        fdb     sEr-10
        fdb     sEr-10
        fdb     sOb-9
        fdb     sOb-9
        fdb     sOb-9
        fdb     sEr-11
        fdb     sEr-11
        fdb     sEr-11
        fdb     sOb-10
        fdb     sOb-10
        fdb     sOb-10
        fdb     sEr-12
        fdb     sEr-12
        fdb     sEr-12
        fdb     sOb-11
        fdb     sOb-11
        fdb     sOb-11
        fdb     sEr-13
        fdb     sEr-13
        fdb     sEr-13
        fdb     sOb-12
        fdb     sOb-12
        fdb     sOb-12
        fdb     sEr-14
        fdb     sEr-14
        fdb     sEr-14
        fdb     sOb-13
        fdb     sOb-13
        fdb     sOb-13
        fdb     sEr-15
        fdb     sEr-15
        fdb     sEr-15
        fdb     sOb-14
        fdb     sOb-14
        fdb     sOb-14
        fdb     sEr-16
        fdb     sEr-16
        fdb     sEr-16
        fdb     sOb-15
        fdb     sOb-15
        fdb     sOb-15
        fdb     sEr-17
        fdb     sEr-17
        fdb     sEr-17
        fdb     sOb-16
        fdb     sOb-16
        fdb     sOb-16
        fdb     sEr-18
        fdb     sEr-18
        fdb     sEr-18
        fdb     sOb-17
        fdb     sOb-17
        fdb     sOb-17
        fdb     sEr-19
        fdb     sEr-19
        fdb     sEr-19
        fdb     sOb-18
* 0.89 MHz line blocks: the access after p cycles, p stepping every 9 lines
tfw
        fdb     bw0
        fdb     bw0
        fdb     bw0
        fdb     bw0
        fdb     bw0
        fdb     bw0
        fdb     bw0
        fdb     bw0
        fdb     bw0
        fdb     bw2
        fdb     bw2
        fdb     bw2
        fdb     bw2
        fdb     bw2
        fdb     bw2
        fdb     bw2
        fdb     bw2
        fdb     bw2
        fdb     bw3
        fdb     bw3
        fdb     bw3
        fdb     bw3
        fdb     bw3
        fdb     bw3
        fdb     bw3
        fdb     bw3
        fdb     bw3
        fdb     bw4
        fdb     bw4
        fdb     bw4
        fdb     bw4
        fdb     bw4
        fdb     bw4
        fdb     bw4
        fdb     bw4
        fdb     bw4
        fdb     bw5
        fdb     bw5
        fdb     bw5
        fdb     bw5
        fdb     bw5
        fdb     bw5
        fdb     bw5
        fdb     bw5
        fdb     bw5
        fdb     bw6
        fdb     bw6
        fdb     bw6
        fdb     bw6
        fdb     bw6
        fdb     bw6
        fdb     bw6
        fdb     bw6
        fdb     bw6
        fdb     bw7
        fdb     bw7
        fdb     bw7
        fdb     bw7
        fdb     bw7
        fdb     bw7
        fdb     bw7
        fdb     bw7
        fdb     bw7
        fdb     bw8
        fdb     bw8
        fdb     bw8
        fdb     bw8
        fdb     bw8
        fdb     bw8
        fdb     bw8
        fdb     bw8
        fdb     bw8
        fdb     bw9
        fdb     bw9
        fdb     bw9
        fdb     bw9
        fdb     bw9
        fdb     bw9
        fdb     bw9
        fdb     bw9
        fdb     bw9
        fdb     bw10
        fdb     bw10
        fdb     bw10
        fdb     bw10
        fdb     bw10
        fdb     bw10
        fdb     bw10
        fdb     bw10
        fdb     bw10
        fdb     bw11
        fdb     bw11
        fdb     bw11
        fdb     bw11
        fdb     bw11
        fdb     bw11
        fdb     bw11
        fdb     bw11
        fdb     bw11
        fdb     bw12
        fdb     bw12
        fdb     bw12
        fdb     bw12
        fdb     bw12
        fdb     bw12
        fdb     bw12
        fdb     bw12
        fdb     bw12
        fdb     bw13
        fdb     bw13
        fdb     bw13
        fdb     bw13
        fdb     bw13
        fdb     bw13
        fdb     bw13
        fdb     bw13
        fdb     bw13
        fdb     bw14
        fdb     bw14
        fdb     bw14
        fdb     bw14
        fdb     bw14
        fdb     bw14
        fdb     bw14
        fdb     bw14
        fdb     bw14
        fdb     bw15
        fdb     bw15
        fdb     bw15
        fdb     bw15
        fdb     bw15
        fdb     bw15
        fdb     bw15
        fdb     bw15
        fdb     bw15
        fdb     bw17
        fdb     bw17
        fdb     bw17
        fdb     bw17
        fdb     bw17
        fdb     bw17
        fdb     bw17
        fdb     bw17
        fdb     bw17
        fdb     bw0
        fdb     bw0
        fdb     bw0
        fdb     bw0
        fdb     bw0
        fdb     bw0
        fdb     bw0
        fdb     bw0
        fdb     bw0
        fdb     bw2
        fdb     bw2
        fdb     bw2
        fdb     bw2
        fdb     bw2
        fdb     bw2
        fdb     bw2
        fdb     bw2
        fdb     bw2
        fdb     bw3
        fdb     bw3
        fdb     bw3
        fdb     bw3
        fdb     bw3
        fdb     bw3
        fdb     bw3
        fdb     bw3
        fdb     bw3
        fdb     bw4
        fdb     bw4
        fdb     bw4
        fdb     bw4
        fdb     bw4
        fdb     bw4
        fdb     bw4
        fdb     bw4
        fdb     bw4
        fdb     bw5
        fdb     bw5
        fdb     bw5
        fdb     bw5
        fdb     bw5
        fdb     bw5
        fdb     bw5
        fdb     bw5
        fdb     bw5
        fdb     bw6
        fdb     bw6
        fdb     bw6
        fdb     bw6
        fdb     bw6
        fdb     bw6
        fdb     bw6
        fdb     bw6
        fdb     bw6
        fdb     bw7
        fdb     bw7
        fdb     bw7
        fdb     bw7
        fdb     bw7
        fdb     bw7
        fdb     bw7
        fdb     bw7
        fdb     bw7
        fdb     bw8
        fdb     bw8
        fdb     bw8
        fdb     bw8
        fdb     bw8
        fdb     bw8
        fdb     bw8
        fdb     bw8
        fdb     bw8
        fdb     bw9
        fdb     bw9
        fdb     bw9
        fdb     bw9
        fdb     bw9
        fdb     bw9
        fdb     bw9
        fdb     bw9
        fdb     bw9
        fdb     bw10
        fdb     bw10
        fdb     bw10
        fdb     bw10
        fdb     bw10
        fdb     bw10
        fdb     bw10
        fdb     bw10
        fdb     bw10
        fdb     bw11
        fdb     bw11
        fdb     bw11
        fdb     bw11
        fdb     bw11
        fdb     bw11
        fdb     bw11
        fdb     bw11
        fdb     bw11
        fdb     bw12
        fdb     bw12
        fdb     bw12
        fdb     bw12
        fdb     bw12
        fdb     bw12
        fdb     bw12
        fdb     bw12
        fdb     bw12
tfr
        fdb     br0
        fdb     br0
        fdb     br0
        fdb     br0
        fdb     br0
        fdb     br0
        fdb     br0
        fdb     br0
        fdb     br0
        fdb     br2
        fdb     br2
        fdb     br2
        fdb     br2
        fdb     br2
        fdb     br2
        fdb     br2
        fdb     br2
        fdb     br2
        fdb     br3
        fdb     br3
        fdb     br3
        fdb     br3
        fdb     br3
        fdb     br3
        fdb     br3
        fdb     br3
        fdb     br3
        fdb     br4
        fdb     br4
        fdb     br4
        fdb     br4
        fdb     br4
        fdb     br4
        fdb     br4
        fdb     br4
        fdb     br4
        fdb     br5
        fdb     br5
        fdb     br5
        fdb     br5
        fdb     br5
        fdb     br5
        fdb     br5
        fdb     br5
        fdb     br5
        fdb     br6
        fdb     br6
        fdb     br6
        fdb     br6
        fdb     br6
        fdb     br6
        fdb     br6
        fdb     br6
        fdb     br6
        fdb     br7
        fdb     br7
        fdb     br7
        fdb     br7
        fdb     br7
        fdb     br7
        fdb     br7
        fdb     br7
        fdb     br7
        fdb     br8
        fdb     br8
        fdb     br8
        fdb     br8
        fdb     br8
        fdb     br8
        fdb     br8
        fdb     br8
        fdb     br8
        fdb     br9
        fdb     br9
        fdb     br9
        fdb     br9
        fdb     br9
        fdb     br9
        fdb     br9
        fdb     br9
        fdb     br9
        fdb     br10
        fdb     br10
        fdb     br10
        fdb     br10
        fdb     br10
        fdb     br10
        fdb     br10
        fdb     br10
        fdb     br10
        fdb     br11
        fdb     br11
        fdb     br11
        fdb     br11
        fdb     br11
        fdb     br11
        fdb     br11
        fdb     br11
        fdb     br11
        fdb     br12
        fdb     br12
        fdb     br12
        fdb     br12
        fdb     br12
        fdb     br12
        fdb     br12
        fdb     br12
        fdb     br12
        fdb     br13
        fdb     br13
        fdb     br13
        fdb     br13
        fdb     br13
        fdb     br13
        fdb     br13
        fdb     br13
        fdb     br13
        fdb     br14
        fdb     br14
        fdb     br14
        fdb     br14
        fdb     br14
        fdb     br14
        fdb     br14
        fdb     br14
        fdb     br14
        fdb     br15
        fdb     br15
        fdb     br15
        fdb     br15
        fdb     br15
        fdb     br15
        fdb     br15
        fdb     br15
        fdb     br15
        fdb     br17
        fdb     br17
        fdb     br17
        fdb     br17
        fdb     br17
        fdb     br17
        fdb     br17
        fdb     br17
        fdb     br17
        fdb     br0
        fdb     br0
        fdb     br0
        fdb     br0
        fdb     br0
        fdb     br0
        fdb     br0
        fdb     br0
        fdb     br0
        fdb     br2
        fdb     br2
        fdb     br2
        fdb     br2
        fdb     br2
        fdb     br2
        fdb     br2
        fdb     br2
        fdb     br2
        fdb     br3
        fdb     br3
        fdb     br3
        fdb     br3
        fdb     br3
        fdb     br3
        fdb     br3
        fdb     br3
        fdb     br3
        fdb     br4
        fdb     br4
        fdb     br4
        fdb     br4
        fdb     br4
        fdb     br4
        fdb     br4
        fdb     br4
        fdb     br4
        fdb     br5
        fdb     br5
        fdb     br5
        fdb     br5
        fdb     br5
        fdb     br5
        fdb     br5
        fdb     br5
        fdb     br5
        fdb     br6
        fdb     br6
        fdb     br6
        fdb     br6
        fdb     br6
        fdb     br6
        fdb     br6
        fdb     br6
        fdb     br6
        fdb     br7
        fdb     br7
        fdb     br7
        fdb     br7
        fdb     br7
        fdb     br7
        fdb     br7
        fdb     br7
        fdb     br7
        fdb     br8
        fdb     br8
        fdb     br8
        fdb     br8
        fdb     br8
        fdb     br8
        fdb     br8
        fdb     br8
        fdb     br8
        fdb     br9
        fdb     br9
        fdb     br9
        fdb     br9
        fdb     br9
        fdb     br9
        fdb     br9
        fdb     br9
        fdb     br9
        fdb     br10
        fdb     br10
        fdb     br10
        fdb     br10
        fdb     br10
        fdb     br10
        fdb     br10
        fdb     br10
        fdb     br10
        fdb     br11
        fdb     br11
        fdb     br11
        fdb     br11
        fdb     br11
        fdb     br11
        fdb     br11
        fdb     br11
        fdb     br11
        fdb     br12
        fdb     br12
        fdb     br12
        fdb     br12
        fdb     br12
        fdb     br12
        fdb     br12
        fdb     br12
        fdb     br12
        end     start
