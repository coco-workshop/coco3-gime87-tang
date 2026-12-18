* GNARROW3: the colour of the gaps in 16-colour HRES 000 and 001 on a GIME87
* Follow-up to GNARROW: in 16 colours a GIME87 draws each byte of HRES 000 and 001 in the left half of its space and
* leaves the right half dark. GNARROW's palette 0 was black, so dark could be palette 0 or forced black. Here palette
* 0 is orange (1-15 white); picture as GNARROW (staircase, bands 16-19), $FF98 $83.
*   1 RED      HRES 000, 16 colours ($FF99 $02), S = 16
*   2 GREEN    HRES 001, 16 colours ($FF99 $06), S = 20
* Reading: orange gaps beside the white bytes -> palette 0; black gaps on the orange picture -> forced black.
* LOADM"GNARROW3":EXEC     Runs until reset. Builds with lwasm or build.py.
* Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.

STRIDE  equ     $2F80           row stride of the current step (16-bit)
ROW     equ     $2F82           band counter

        org     $3000
start   orcc    #$50
        lds     #$2F00
        lda     #$4C            INIT0: native video, MMU on, no GIME interrupts, vector RAM, standard SCS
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
        lda     #$34            PIA0 interrupts off, flags cleared
        sta     $FF01
        sta     $FF03
        lda     $FF00
        lda     $FF02
* palette: 0 orange, 1-15 white
        ldu     #$FFB0
        lda     #$26
        sta     ,u+
        lda     #$3F
palp    sta     ,u+
        cmpu    #$FFC0
        bne     palp
* picture start physical $60000, no scrolling
        clra
        sta     $FF9C
        sta     $FF9E
        sta     $FF9F
        lda     #$C0
        sta     $FF9D
        lda     #$83            graphics, 8 lines per row
        sta     $FF98
* steps: border, $FF99, stride
again   ldy     #steps
step    lda     ,y
        sta     $FF9A
        lda     1,y
        sta     $FF99
        ldd     2,y
        std     STRIDE
        jsr     fill
        jsr     waitkey
        leay    4,y
        cmpy    #stepend
        bne     step
        bra     again

* fill picture memory (block $30 through MMU slot 2, $4000) for the row stride in STRIDE
fill    pshs    y
        lda     #$30
        sta     $FFA2
        ldx     #$4000          clear the whole block
        clra
clr1    sta     ,x+
        cmpx    #$6000
        bne     clr1
* bands 0-15: byte r of row r
        ldx     #$4000
        clr     ROW
stair   ldb     ROW
        lda     #$FF
        sta     b,x
        ldd     STRIDE
        leax    d,x
        inc     ROW
        lda     ROW
        cmpa    #16
        bne     stair
* band 16: $F0, band 17: $0F (x is at row 16)
        lda     #$F0
        sta     ,x
        ldd     STRIDE
        leax    d,x
        lda     #$0F
        sta     ,x
        ldd     STRIDE
        leax    d,x
* band 18: all bytes lit
        ldb     STRIDE+1
        lda     #$FF
b18     sta     ,x+
        decb
        bne     b18
* band 19: $FF, $00 in turn (x is at row 19)
        ldb     STRIDE+1
        lsrb
b19     lda     #$FF
        sta     ,x+
        clr     ,x+
        decb
        bne     b19
        lda     #$3A            slot 2 back to BASIC's block
        sta     $FFA2
        puls    y,pc

* wait for all keys up, then a key down, then a short delay
waitkey clr     $FF02
rel     lda     $FF00
        anda    #$7F
        cmpa    #$7F
        bne     rel
press   lda     $FF00
        anda    #$7F
        cmpa    #$7F
        beq     press
        ldx     #$4000
dly     leax    -1,x
        bne     dly
        rts

*               border, $FF99, stride
steps   fcb     $24,$02
        fdb     16
        fcb     $12,$06
        fdb     20
stepend
        end     start
