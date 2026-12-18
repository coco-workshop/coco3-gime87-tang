* GPALGAP2: which palette-register access disturbs the picture - write, read, or read-then-write? (GIME87 check)
* Follow-up to GPALGAP, where CLR $FFBF (a read then a write on the 6809) left a pair of black dots per line on a GIME87.
* Picture all colour 1 (white), palette 0 blue, border black. Each line SYNCs on HBORD, waits t cycles and accesses
* palette 15 ($FFBF, a colour no pixel uses) one way only. t grows by one cycle every 9 HBORDs counted from VBORD
* (4-35 cycles over the frame; the border lines take the first ones), so there is one staircase, each step 9 lines
* tall. Any dot that is not white is a disturbance.
* 1.79 MHz. A key press moves to the next step (after 6, back to 1); the key is read in VBORD.
*   1 RED      2 colours, 256 pixels ($FF99 $08)   STA $FFBF (write only, the value already there)
*   2 GREEN    2 colours, 256 pixels                LDA $FFBF (read only)
*   3 BLUE     2 colours, 256 pixels                CLR $FFBF (read, then write)
*   4 YELLOW   16 colours, 320 pixels ($FF99 $1E)   STA $FFBF
*   5 CYAN     16 colours, 320 pixels               LDA $FFBF
*   6 MAGENTA  16 colours, 320 pixels               CLR $FFBF
* LOADM"GPALGAP2":EXEC     Runs until reset. Builds with lwasm or build.py.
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
        clr     $FFBF           palette 15 black
        sta     $FFD9           1.79 MHz
        ldx     #steps
        stx     STEP
        clr     KEYUP
        jsr     setup
        lda     #$18            HBORD + VBORD (masked: SYNC only)
        sta     $FF92
        lda     $FF92
        ldu     #table
        jmp     [STEP2]

* three copies of the line loop, one per kind of access; each ends a frame at vb with U reset
lsta    sync
        lda     $FF92
        bita    #$08
        bne     vb
        clra
        jsr     [,u++]
        sta     $FFBF           write only (A = 0, the value already in palette 15)
        bra     lsta
llda    sync
        lda     $FF92
        bita    #$08
        bne     vb
        clra
        jsr     [,u++]
        lda     $FFBF           read only
        bra     llda
lclr    sync
        lda     $FF92
        bita    #$08
        bne     vb
        clra
        jsr     [,u++]
        clr     $FFBF           read, then write
        bra     lclr
vb      ldu     #table          VBORD: restart the staircase, read the keys
        clr     $FF02
        lda     $FF00
        anda    #$7F
        cmpa    #$7F
        bne     down
        lda     #1
        sta     KEYUP
        jmp     [STEP2]
down    tst     KEYUP
        beq     same
        clr     KEYUP
        ldx     STEP
        leax    5,x
        cmpx    #stepend
        bne     st1
        ldx     #steps
st1     stx     STEP
        jsr     setup
        lda     $FF92           drop any HBORD/VBORD seen while filling
        ldu     #table
same    jmp     [STEP2]

STEP2   equ     $2F84           the current step's loop address

* set the border and mode of the step at STEP, its loop address, and fill physical $60000-$67FFF with its pattern
setup   ldx     STEP
        lda     ,x
        sta     $FF9A
        lda     1,x
        sta     $FF99
        ldd     3,x
        std     STEP2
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

*               border, $FF99, pattern byte, loop
steps   fcb     $24,$08,$FF
        fdb     lsta
        fcb     $12,$08,$FF
        fdb     llda
        fcb     $09,$08,$FF
        fdb     lclr
        fcb     $36,$1E,$11
        fdb     lsta
        fcb     $1B,$1E,$11
        fdb     llda
        fcb     $2D,$1E,$11
        fdb     lclr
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

* per HBORD after VBORD (280 entries: the bottom and top border lines come first, as in GRASTER): t = 4 + n/9
* cycles; even t -> sEr - t/2, odd -> sOb - (t-3)/2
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
