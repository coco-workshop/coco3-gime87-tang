* GENH13: semigraphics 8, 12 and 24, for bring-up test T5 with SET=enhanced. A card first; S1: SG8, SG12, SG24, the card again.
* Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.
SCR     equ     $2000           the card, physical $72000
PIC     equ     $4000           the picture, physical $74000: SAM F = 32
        org     $3000
start   orcc    #$50
        lds     #$2FF0
        lda     #$4C
        sta     $FF90
        clra
        sta     $FF91
        lda     #$34
        sta     $FF01
        sta     $FF03
        lbsr    unlock
        ldx     #SCR
        ldd     #$2000
cd1     std     ,x++
        cmpx    #SCR+24*160
        bne     cd1
        ldy     #texts
cd2     ldx     ,y++
        beq     cd9
cd3     lda     ,y+
        beq     cd2
        sta     ,x++
        bra     cd3
cd9     clr     step
        lbsr    show
loop    tst     $FF03
        bpl     loop
        lda     $FF02
        clr     $FF02
        lda     $FF00
        anda    #$7F
        cmpa    #$7F
        bne     dn
        clr     held
        bra     loop
dn      tst     held
        bne     loop
        inc     held
        lda     step
        inca
        anda    #3
        sta     step
        lbsr    show
        bra     loop

show    lda     step
        beq     card
        deca                    the mode: V, rows of memory for each row of letters, its name
        ldb     #5
        mul
        ldu     #modes
        leau    d,u
        lda     1,u
        sta     k
        ldy     2,u
        lbsr    draw
        ldx     #$FFC0          V0 is 0 in all three
        sta     ,x
        lda     ,u
        bita    #2
        beq     sh1
        sta     $FFC3
        bra     sh2
sh1     sta     $FFC2
sh2     bita    #4
        beq     sh3
        sta     $FFC5
        bra     sh4
sh3     sta     $FFC4
sh4     ldx     #$FFC6          F = 32
sh5     sta     ,x++
        cmpx    #$FFD4
        bne     sh5
        sta     $FFD1
        ldx     #basic
        lbsr    pals
        clra
        sta     $FF98
        sta     $FF99
        sta     $FF9E
        sta     $FF9F
        sta     $FF9A
        lda     #$E0
        sta     $FF9D
        lda     #$0F
        sta     $FF9C
        lda     #$CC
        sta     $FF90
        rts
card    lda     #$4C
        sta     $FF90
        ldx     #cpal
        lbsr    pals
        ldd     #$0315
        std     $FF98
        lda     #$E4
        sta     $FF9D
        clra
        sta     $FF9C
        sta     $FF9E
        sta     $FF9F
        sta     $FF9A
        rts
pals    ldy     #$FFB0
pl1     lda     ,x+
        sta     ,y+
        cmpy    #$FFC0
        bne     pl1
        rts

* The picture, 16 rows of letters high. Row 0: the mode's name, whole letters (the same bytes in all K rows of memory). Row 1: empty.
* Below, left half: a stripe of colour in every row of memory. Right half: a slope, one block further in every row.
draw    pshs    u
        ldx     #PIC
        clr     crow
        clr     r
dr1     clr     sub
dr2     lda     crow
        cmpa    #2
        bhs     dr5
        pshs    y               letters or spaces
        ldb     #32
dr3     lda     #$60
        tst     crow
        bne     dr4
        lda     ,y+
dr4     sta     ,x+
        decb
        bne     dr3
        puls    y
        bra     dr9
dr5     lda     r
        anda    #7
        ldb     #16
        mul
        orb     #$8F
        lda     #16
dr6     stb     ,x+
        deca
        bne     dr6
        ldd     #$8080
        ldb     #16
dr7     sta     ,x+
        decb
        bne     dr7
        ldb     r
        andb    #31
        lsrb                    carry: the right one of the two blocks
        lda     #$CA            buff, left
        bcc     dr8
        lda     #$C5            right
dr8     pshs    x
        leax    -16,x
        abx
        sta     ,x
        puls    x
        inc     r
dr9     inc     sub
        lda     sub
        cmpa    k
        bne     dr2
        inc     crow
        lda     crow
        cmpa    #16
        bne     dr1
        puls    u,pc

modes   fcb     2,4
        fdb     t8
        fcb     0
        fcb     4,6
        fdb     t12
        fcb     0
        fcb     6,12
        fdb     t24
        fcb     0
t8      equ     *
        include "genh13t.asm"
basic   fcb     18,54,9,36,63,27,45,38,0,18,0,63,0,18,0,38
cpal    fcb     9,0,0,0,0,0,0,0,63,0,0,0,0,0,0,0
texts   include "genhtext.asm"
        fdb     0
step    fcb     0
held    fcb     0
k       fcb     0
r       fcb     0
crow    fcb     0
sub     fcb     0
* unlock only; the rest of genhlib.asm needs a picture of its own
unlock  lda     #$47
        sta     $FF8A
        lda     #$54
        sta     $FF8A
        lda     #$01
        sta     $FF8A
        rts
        end     start
