* GNARROW2: rows of 20, 40 and 160 bytes on a GIME87, in 16, 4 and 2 colours
* Follow-up to GNARROW, where a GIME87 drew HRES 001 (20 bytes, 16 colours) with each new row starting 16 bytes after
* the last instead of 20, and drew HRES 000/001 16-colour bytes in the left half of their space with the right half
* black. Same picture as GNARROW (staircase: band r has only byte r lit, row stride S as the mode should have; bands
* 16-19 as GNARROW). A staircase of 16 steps touching corner to corner means the row length is right.
* $FF98 $83 (graphics, 8 lines a row). Palette 0 black, 1-15 white. A key press moves to the next step (after 8, 1):
*   1 RED      HRES 001, 4 colours  ($FF99 $05), S = 20
*   2 GREEN    HRES 001, 2 colours  ($FF99 $04), S = 20
*   3 BLUE     HRES 011, 16 colours ($FF99 $0E), S = 40
*   4 YELLOW   HRES 011, 4 colours  ($FF99 $0D), S = 40
*   5 CYAN     HRES 011, 2 colours  ($FF99 $0C), S = 40
*   6 MAGENTA  HRES 111, 16 colours ($FF99 $1E), S = 160
*   7 WHITE    HRES 111, 4 colours  ($FF99 $1D), S = 160
*   8 ORANGE   HRES 111, 2 colours  ($FF99 $1C), S = 160   (1280 dots: beyond the documented 2-colour widths)
* LOADM"GNARROW2":EXEC     Runs until reset. Builds with lwasm or build.py.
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
* palette: 0 black, 1-15 white
        ldu     #$FFB0
        clr     ,u+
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
steps   fcb     $24,$05
        fdb     20
        fcb     $12,$04
        fdb     20
        fcb     $09,$0E
        fdb     40
        fcb     $36,$0D
        fdb     40
        fcb     $1B,$0C
        fdb     40
        fcb     $2D,$1E
        fdb     160
        fcb     $3F,$1D
        fdb     160
        fcb     $26,$1C
        fdb     160
stepend
        end     start
