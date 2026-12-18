* GPALGAP: does a palette write leave a gap in the picture? (GIME87 check)
* Every pixel is colour 1 (white); palette 0 is blue, the border black. On every line the program SYNCs on HBORD, waits
* t cycles and writes palette 15 ($FFBF) - a colour no pixel uses - with the same value each time, so the write itself
* changes nothing on screen. t grows by one CPU cycle every 3 lines (as GRASTER), so if a palette write disturbs the
* screen fetch, a staircase of marks shows where each write landed. Any dot that is not white is a mark (blue: palette 0;
* black: no colour). 1.79 MHz. A key press moves to the next mode (after 5, back to 1); the key is read in VBORD.
*   1 RED     16 colours, 320 pixels ($FF99 $1E, 160 bytes a row)
*   2 GREEN   4 colours, 640 pixels  ($FF99 $1D, 160 bytes)
*   3 BLUE    2 colours, 640 pixels  ($FF99 $14, 80 bytes)
*   4 YELLOW  16 colours, 256 pixels ($FF99 $1A, 128 bytes)
*   5 CYAN    2 colours, 256 pixels  ($FF99 $08, 32 bytes): GRASTER's mode, where palette writes showed no glitch
* The border colour names the step (the border is set once per step, not per line).
* LOADM"GPALGAP":EXEC     Runs until reset. Builds with lwasm or build.py.
* Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.

STEP    equ     $2F80           pointer into steps
KEYUP   equ     $2F82           1 once all keys were seen up since the last step change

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
        lda     #$80            graphics, one line per row
        sta     $FF98
        clra
        sta     $FF9B
        sta     $FF9C
        sta     $FF9E
        sta     $FF9F
        lda     #$C0            screen at physical $60000
        sta     $FF9D
        lda     #$09            palette 0 blue
        sta     $FFB0
        lda     #$3F            palette 1 white
        sta     $FFB1
        clr     $FFBF           palette 15 black (written every line with the same value)
        sta     $FFD9           1.79 MHz
        ldx     #steps
        stx     STEP
        clr     KEYUP
        jsr     setup
        lda     #$18            HBORD + VBORD (masked: SYNC only)
        sta     $FF92
        lda     $FF92
        ldu     #table
loop    sync                    wake on the next HBORD or VBORD
        lda     $FF92
        bita    #$08
        bne     vb
        jsr     [,u++]          wait this line's t cycles
        clr     $FFBF           the palette write under test (palette 15 stays black)
        bra     loop
vb      ldu     #table          VBORD: restart the staircase, read the keys
        clr     $FF02
        lda     $FF00
        anda    #$7F
        cmpa    #$7F
        bne     down
        lda     #1
        sta     KEYUP
        bra     loop
down    tst     KEYUP
        beq     loop
        clr     KEYUP
        ldx     STEP
        leax    3,x
        cmpx    #stepend
        bne     st1
        ldx     #steps
st1     stx     STEP
        jsr     setup
        lda     $FF92           drop any HBORD/VBORD seen while filling
        ldu     #table
        bra     loop

* set the border and mode of the step at STEP, fill physical $60000-$67FFF with its pattern byte
setup   ldx     STEP
        lda     ,x
        sta     $FF9A
        lda     1,x
        sta     $FF99
        ldb     2,x
        lda     #$30
fb      sta     $FFA2
        ldy     #$4000
fl      stb     ,y+
        cmpy    #$6000
        bne     fl
        inca
        cmpa    #$34
        bne     fb
        lda     #$3A            slot 2 back to BASIC's block
        sta     $FFA2
        rts

*               border, $FF99, pattern byte (every pixel colour 1)
steps   fcb     $24,$1E,$11
        fcb     $12,$1D,$55
        fcb     $09,$14,$FF
        fcb     $36,$1A,$11
        fcb     $1B,$08,$FF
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

* per raster line after VBORD: t = 4 + ((line / 3) mod 58) cycles (the write lands from the picture's left edge to
* ~57 dots short of HBORD, leaving time to SYNC on it); even t -> sEr - t/2, odd -> sOb - (t-3)/2
table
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
