* GPALGAP4: is the palette-access mark the accessed entry's colour? (GIME87 check)
* GPALGAP and GPALGAP2 accessed palette 15 (black) and left black marks; GPALGAP3 accessed palette 0, the picture's own
* colour, and left no visible mark. If the picture shows the accessed entry's colour during an access, these marks
* take that entry's colour. 2-colour 256-pixel picture, every pixel colour 1 (white), palette 0 black, 1.79 MHz.
* Each line SYNCs on HBORD, sets the accessed entry in the border, waits t cycles (one step per 9 lines, as GPALGAP2)
* and accesses it once. A key press moves to the next step (after 4, back to 1); the key is read in VBORD.
*   1 BLUE border     read palette 15 ($FFBF), which holds green
*   2 MAGENTA border  write palette 15: green, over green
*   3 GREY border     write palette 15: yellow, over red (set red in the border each line)
*   4 ORANGE border   read palette 8 ($FFB8), which holds cyan
* What to look for: the colour of the marks in each step (green, red, yellow, cyan, black or other).
* LOADM"GPALGAP4":EXEC     Runs until reset. Builds with lwasm or build.py.
* Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.

STEP    equ     $2F80           pointer into steps
KEYUP   equ     $2F82           1 once all keys were seen up since the last step change
PREV    equ     $2F83           the entry's value set in the border
NEWV    equ     $2F84           the value a write step writes
LOOP    equ     $2F85           this step's loop
REG     equ     $2F87           the palette register accessed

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
        ldx     #$4000          every pixel colour 1 (physical $74000, 32 bytes x 192)
        lda     #$FF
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
        sta     $FFD9           1.79 MHz
        ldx     #steps
        stx     STEP
        clr     KEYUP
        jsr     setup
        lda     #$18            HBORD + VBORD (masked: SYNC only)
        sta     $FF92
        lda     $FF92
        ldu     #table
        ldx     REG
        jmp     [LOOP]

* read loop and write loop: the same cycles up to the access (LDB then LDA ,X or STB ,X: 5 + 4 cycles)
lrd     sync
        lda     $FF92
        bita    #$08
        bne     vb
        ldb     PREV            set the entry while in the border
        stb     ,x
        jsr     [,u++]          wait this line's t cycles
        ldb     NEWV
        lda     ,x              the read
        bra     lrd
lwr     sync
        lda     $FF92
        bita    #$08
        bne     vb
        ldb     PREV
        stb     ,x
        jsr     [,u++]
        ldb     NEWV
        stb     ,x              the write
        bra     lwr
vb      ldu     #table          VBORD: restart the staircase, read the keys
        clr     $FF02
        lda     $FF00
        anda    #$7F
        cmpa    #$7F
        bne     down
        lda     #1
        sta     KEYUP
        jmp     [LOOP]
down    tst     KEYUP
        beq     same
        clr     KEYUP
        ldx     STEP
        leax    7,x
        cmpx    #stepend
        bne     st1
        ldx     #steps
st1     stx     STEP
        jsr     setup
        lda     $FF92           drop any HBORD/VBORD seen while switching
        ldu     #table
same    ldx     REG
        jmp     [LOOP]

* border, register, values and loop of the step at STEP
setup   ldx     STEP
        lda     ,x
        sta     $FF9A
        ldd     1,x
        std     REG
        ldd     3,x
        sta     PREV
        stb     NEWV
        ldd     5,x
        std     LOOP
        rts

*               border, register, border-time value, written value, loop
steps   fcb     $09
        fdb     $FFBF
        fcb     $12,$12
        fdb     lrd
        fcb     $2D
        fdb     $FFBF
        fcb     $12,$12
        fdb     lwr
        fcb     $38
        fdb     $FFBF
        fcb     $24,$36
        fdb     lwr
        fcb     $26
        fdb     $FFB8
        fcb     $1B,$1B
        fdb     lrd
stepend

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

* per HBORD after VBORD (280 entries): t = 4 + n/9 cycles
table
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sOb-1
        fdb     sOb-1
        fdb     sOb-1
        fdb     sOb-1
        fdb     sOb-1
        fdb     sOb-1
        fdb     sOb-1
        fdb     sOb-1
        fdb     sOb-1
        fdb     sEr-3
        fdb     sEr-3
        fdb     sEr-3
        fdb     sEr-3
        fdb     sEr-3
        fdb     sEr-3
        fdb     sEr-3
        fdb     sEr-3
        fdb     sEr-3
        fdb     sOb-2
        fdb     sOb-2
        fdb     sOb-2
        fdb     sOb-2
        fdb     sOb-2
        fdb     sOb-2
        fdb     sOb-2
        fdb     sOb-2
        fdb     sOb-2
        fdb     sEr-4
        fdb     sEr-4
        fdb     sEr-4
        fdb     sEr-4
        fdb     sEr-4
        fdb     sEr-4
        fdb     sEr-4
        fdb     sEr-4
        fdb     sEr-4
        fdb     sOb-3
        fdb     sOb-3
        fdb     sOb-3
        fdb     sOb-3
        fdb     sOb-3
        fdb     sOb-3
        fdb     sOb-3
        fdb     sOb-3
        fdb     sOb-3
        fdb     sEr-5
        fdb     sEr-5
        fdb     sEr-5
        fdb     sEr-5
        fdb     sEr-5
        fdb     sEr-5
        fdb     sEr-5
        fdb     sEr-5
        fdb     sEr-5
        fdb     sOb-4
        fdb     sOb-4
        fdb     sOb-4
        fdb     sOb-4
        fdb     sOb-4
        fdb     sOb-4
        fdb     sOb-4
        fdb     sOb-4
        fdb     sOb-4
        fdb     sEr-6
        fdb     sEr-6
        fdb     sEr-6
        fdb     sEr-6
        fdb     sEr-6
        fdb     sEr-6
        fdb     sEr-6
        fdb     sEr-6
        fdb     sEr-6
        fdb     sOb-5
        fdb     sOb-5
        fdb     sOb-5
        fdb     sOb-5
        fdb     sOb-5
        fdb     sOb-5
        fdb     sOb-5
        fdb     sOb-5
        fdb     sOb-5
        fdb     sEr-7
        fdb     sEr-7
        fdb     sEr-7
        fdb     sEr-7
        fdb     sEr-7
        fdb     sEr-7
        fdb     sEr-7
        fdb     sEr-7
        fdb     sEr-7
        fdb     sOb-6
        fdb     sOb-6
        fdb     sOb-6
        fdb     sOb-6
        fdb     sOb-6
        fdb     sOb-6
        fdb     sOb-6
        fdb     sOb-6
        fdb     sOb-6
        fdb     sEr-8
        fdb     sEr-8
        fdb     sEr-8
        fdb     sEr-8
        fdb     sEr-8
        fdb     sEr-8
        fdb     sEr-8
        fdb     sEr-8
        fdb     sEr-8
        fdb     sOb-7
        fdb     sOb-7
        fdb     sOb-7
        fdb     sOb-7
        fdb     sOb-7
        fdb     sOb-7
        fdb     sOb-7
        fdb     sOb-7
        fdb     sOb-7
        fdb     sEr-9
        fdb     sEr-9
        fdb     sEr-9
        fdb     sEr-9
        fdb     sEr-9
        fdb     sEr-9
        fdb     sEr-9
        fdb     sEr-9
        fdb     sEr-9
        fdb     sOb-8
        fdb     sOb-8
        fdb     sOb-8
        fdb     sOb-8
        fdb     sOb-8
        fdb     sOb-8
        fdb     sOb-8
        fdb     sOb-8
        fdb     sOb-8
        fdb     sEr-10
        fdb     sEr-10
        fdb     sEr-10
        fdb     sEr-10
        fdb     sEr-10
        fdb     sEr-10
        fdb     sEr-10
        fdb     sEr-10
        fdb     sEr-10
        fdb     sOb-9
        fdb     sOb-9
        fdb     sOb-9
        fdb     sOb-9
        fdb     sOb-9
        fdb     sOb-9
        fdb     sOb-9
        fdb     sOb-9
        fdb     sOb-9
        fdb     sEr-11
        fdb     sEr-11
        fdb     sEr-11
        fdb     sEr-11
        fdb     sEr-11
        fdb     sEr-11
        fdb     sEr-11
        fdb     sEr-11
        fdb     sEr-11
        fdb     sOb-10
        fdb     sOb-10
        fdb     sOb-10
        fdb     sOb-10
        fdb     sOb-10
        fdb     sOb-10
        fdb     sOb-10
        fdb     sOb-10
        fdb     sOb-10
        fdb     sEr-12
        fdb     sEr-12
        fdb     sEr-12
        fdb     sEr-12
        fdb     sEr-12
        fdb     sEr-12
        fdb     sEr-12
        fdb     sEr-12
        fdb     sEr-12
        fdb     sOb-11
        fdb     sOb-11
        fdb     sOb-11
        fdb     sOb-11
        fdb     sOb-11
        fdb     sOb-11
        fdb     sOb-11
        fdb     sOb-11
        fdb     sOb-11
        fdb     sEr-13
        fdb     sEr-13
        fdb     sEr-13
        fdb     sEr-13
        fdb     sEr-13
        fdb     sEr-13
        fdb     sEr-13
        fdb     sEr-13
        fdb     sEr-13
        fdb     sOb-12
        fdb     sOb-12
        fdb     sOb-12
        fdb     sOb-12
        fdb     sOb-12
        fdb     sOb-12
        fdb     sOb-12
        fdb     sOb-12
        fdb     sOb-12
        fdb     sEr-14
        fdb     sEr-14
        fdb     sEr-14
        fdb     sEr-14
        fdb     sEr-14
        fdb     sEr-14
        fdb     sEr-14
        fdb     sEr-14
        fdb     sEr-14
        fdb     sOb-13
        fdb     sOb-13
        fdb     sOb-13
        fdb     sOb-13
        fdb     sOb-13
        fdb     sOb-13
        fdb     sOb-13
        fdb     sOb-13
        fdb     sOb-13
        fdb     sEr-15
        fdb     sEr-15
        fdb     sEr-15
        fdb     sEr-15
        fdb     sEr-15
        fdb     sEr-15
        fdb     sEr-15
        fdb     sEr-15
        fdb     sEr-15
        fdb     sOb-14
        fdb     sOb-14
        fdb     sOb-14
        fdb     sOb-14
        fdb     sOb-14
        fdb     sOb-14
        fdb     sOb-14
        fdb     sOb-14
        fdb     sOb-14
        fdb     sEr-16
        fdb     sEr-16
        fdb     sEr-16
        fdb     sEr-16
        fdb     sEr-16
        fdb     sEr-16
        fdb     sEr-16
        fdb     sEr-16
        fdb     sEr-16
        fdb     sOb-15
        fdb     sOb-15
        fdb     sOb-15
        fdb     sOb-15
        fdb     sOb-15
        fdb     sOb-15
        fdb     sOb-15
        fdb     sOb-15
        fdb     sOb-15
        fdb     sEr-17
        fdb     sEr-17
        fdb     sEr-17
        fdb     sEr-17
        fdb     sEr-17
        fdb     sEr-17
        fdb     sEr-17
        fdb     sEr-17
        fdb     sEr-17
        fdb     sOb-16
        end     start
