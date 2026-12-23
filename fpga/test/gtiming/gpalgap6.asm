* GPALGAP6: palette-write position at 0.89 MHz with SYNC on every HBORD (GIME87 check)
* GPALGAP5 put the GIME87's 0.89 MHz palette-write colour change about 14 dots before our core's, with SYNC on VBORD
* only. Here the CPU SYNCs on every HBORD instead (as GRASTER at 1.79 MHz, where the core matched the GIME87), so a
* wake-up error after the VBORD SYNC can't shift it. Same ruler: 256-pixel 2-colour graphics, every byte $AA,
* stripes of palette 1 (white) and palette 0 (black), one stripe pair = 4 dots. Each line palette 1 is set white in
* the border, then written yellow after a delay of p cycles; p steps by one cycle (16 dots) every 9 lines over
* 13 positions (no 1-cycle delay exists on a 6809, so p = 0, 2, 3 ... 13: one two-cycle jump).
* Border: magenta (as GPALGAP5 step 3). 0.89 MHz. What to look for: where the white-to-yellow change falls, counted in
* stripes from the picture's left edge, on a few steps.
* LOADM"GPALGAP6":EXEC     Runs until reset. Builds with lwasm or build.py.
* Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.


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
        lda     #$2D            border magenta
        sta     $FF9A
        sta     $FFD8           0.89 MHz
frame   lda     #$08            VBORD only: start the table at the frame
        sta     $FF92
        lda     $FF92
        sync
        lda     #$10            then HBORD only
        sta     $FF92
        lda     $FF92
        ldu     #tab
        ldb     #$3F            palette 1 white (in the border)
        lda     #$36            palette 1 yellow (the write)
line    sync
        tst     $FF92           acknowledge HBORD (7)
        stb     $FFB1           white, in the border (5)
* (no phase delay)
        ldx     ,u++            this line's block (8)
        jmp     ,x              (3): p cycles, then the write
back    cmpu    #tabend         (5)
        bne     line            (3)
        bra     frame

b0
        sta     $FFB1           the write: palette 1 yellow
        bra     back
b2
        nop
        sta     $FFB1           the write: palette 1 yellow
        bra     back
b3
        brn     *
        sta     $FFB1           the write: palette 1 yellow
        bra     back
b4
        nop
        nop
        sta     $FFB1           the write: palette 1 yellow
        bra     back
b5
        brn     *
        nop
        sta     $FFB1           the write: palette 1 yellow
        bra     back
b6
        nop
        nop
        nop
        sta     $FFB1           the write: palette 1 yellow
        bra     back
b7
        brn     *
        nop
        nop
        sta     $FFB1           the write: palette 1 yellow
        bra     back
b8
        nop
        nop
        nop
        nop
        sta     $FFB1           the write: palette 1 yellow
        bra     back
b9
        brn     *
        nop
        nop
        nop
        sta     $FFB1           the write: palette 1 yellow
        bra     back
b10
        nop
        nop
        nop
        nop
        nop
        sta     $FFB1           the write: palette 1 yellow
        bra     back
b11
        brn     *
        nop
        nop
        nop
        nop
        sta     $FFB1           the write: palette 1 yellow
        bra     back
b12
        nop
        nop
        nop
        nop
        nop
        nop
        sta     $FFB1           the write: palette 1 yellow
        bra     back
b13
        brn     *
        nop
        nop
        nop
        nop
        nop
        sta     $FFB1           the write: palette 1 yellow
        bra     back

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
tabend
        end     start
