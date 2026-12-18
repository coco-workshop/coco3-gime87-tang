* GPALGAP3: where and how wide is the palette-access mark? (GIME87 check)
* Follow-up to GPALGAP2, where each read or write of a palette register left one black mark on a GIME87. Native
* 256-pixel 2-colour graphics, every pixel palette 0, border black, as GRASTER. Each line SYNCs on HBORD, sets palette 0
* while still in the border, waits t cycles and accesses palette 0 ($FFB0); t steps one cycle every 3 lines (table
* counted from VBORD, as GRASTER).
*   write steps: palette 0 set blue in the border, then STA white: the blue/white boundary is where the write took
*                effect (GRASTER's staircase); a mark there shows as black between blue and white
*   read steps:  palette 0 set white in the border, then LDA: the picture stays white; the read's mark is black
* 1.79 MHz; each staircase step is one cycle (8 dots) per 3 lines.
*   1 RED     write (STA $FFB0)
*   2 GREEN   read  (LDA $FFB0)
* Compare: whether the write leaves a black mark at its blue/white boundary, its width, and where the read's mark sits
* against the write's boundary. A key press moves to the next step (after 2, back to 1); the key is read in VBORD.
* (0.89 MHz is left out: this per-line loop is longer than a 0.89 MHz line, 57 cycles.)
* LOADM"GPALGAP3":EXEC     Runs until reset. Builds with lwasm or build.py.
* Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.

STEP    equ     $2F80           pointer into steps
KEYUP   equ     $2F82           1 once all keys were seen up since the last step change
TAB     equ     $2F84           this step's delay table
PRE     equ     $2F86           this step's border-time palette 0 colour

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
        ldx     #$4000          clear the screen (physical $74000): every pixel palette 0
        clra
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
        ldx     #steps
        stx     STEP
        clr     KEYUP
        jsr     setup
        lda     #$18            HBORD + VBORD (masked: SYNC only)
        sta     $FF92
        lda     $FF92
        ldu     TAB
        jmp     [LOOP]

LOOP    equ     $2F88           this step's line loop

* write loop and read loop: the same cycles up to the access, both accesses extended (5 cycles)
lw      sync
        lda     $FF92
        bita    #$08
        bne     vb
        ldb     PRE             palette 0 for the border part of the line
        stb     $FFB0
        jsr     [,u++]          wait this line's t cycles
        lda     #$3F
        sta     $FFB0           the write: palette 0 white
        bra     lw
lr      sync
        lda     $FF92
        bita    #$08
        bne     vb
        ldb     PRE
        stb     $FFB0
        jsr     [,u++]
        lda     #$3F
        lda     $FFB0           the read
        bra     lr
vb      ldu     TAB             VBORD: restart the staircase, read the keys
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
        leax    8,x
        cmpx    #stepend
        bne     st1
        ldx     #steps
st1     stx     STEP
        jsr     setup
        lda     $FF92           drop any HBORD/VBORD seen while switching
        ldu     TAB
same    jmp     [LOOP]

* border, speed, table, loop and border-time colour of the step at STEP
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
        lda     6,x
        sta     PRE
        rts

*               border, fast?, table, loop, border-time palette 0, pad
steps   fcb     $24,1
        fdb     tab18,lw
        fcb     $09,0
        fcb     $12,1
        fdb     tab18,lr
        fcb     $3F,0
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

* delay table, one entry per HBORD after VBORD: t = 4 + ((n/3) mod 58) cycles (GRASTER's)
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
        end     start
