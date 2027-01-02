* SPDX-License-Identifier: GPL-3.0-or-later
* Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
* GTEXT2: text in 16 colours (SC=91) and letters from fonts that the program loads (SC=92), for bring-up test T5 with SET=text2. A card first; S1: the next step; after
* the last the card again. t5_prep.py makes genhtext.asm (the card) and t2page1.bin, t2page2.bin, t2fonts.bin. Function registers: docs/REGISTERS.md.
SCR     equ     $2000           the card, physical $72000
PIC     equ     $4000           pages of 80 x 25, physical $74000
PIC2    equ     $5000           $75000
FONTS   equ     $6000           two fonts, $76000 and $76800
ROLL    equ     FONTS+$800+$80*8 characters $80-$8F of font 2: a band of 128 x 8 dots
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
loop    tst     $FF03           once a frame
        bpl     loop
        lda     $FF02
        clr     $FF02
        tst     moving
        beq     lp0
        lbsr    roll
lp0     lbsr    key
        beq     loop
        lda     step
        inca
        cmpa    #STEPS
        blo     lp1
        clra
lp1     sta     step
        lbsr    show
        bra     loop
* a new press of S1? A not 0 then
key     lda     $FF00
        anda    #$7F
        cmpa    #$7F
        bne     kdn
        clr     held
        clra
        rts
kdn     lda     held
        bne     kno
        inc     held
        lda     #1
        rts
kno     clra
        rts
show    clr     moving
        lda     step
        asla
        ldx     #steps
        jmp     [a,x]
* ---- the card, in the GIME87's letters
card    ldd     #$1000
        bsr     fn
        lda     #$01
        bsr     knock
        ldx     #cpal
        ldy     #$0315
        lda     #$E4
* X = palette, Y = $FF98 and $FF99, A = $FF9D
scrn    sta     $FF9D
        sty     $FF98
        ldy     #$FFB0
pl1     lda     ,x+
        sta     ,y+
        cmpy    #$FFC0
        bne     pl1
        clra
        sta     $FF9C
        sta     $FF9E
        sta     $FF9F
        lda     #$09
        sta     $FF9A
        rts
* A = the control byte
knock   ldb     #$47
        stb     $FF8A
        ldb     #$54
        stb     $FF8A
        sta     $FF8A
        rts
* function A = B
fn      pshs    d
        ldd     #$4746
        sta     $FF8A
        stb     $FF8A
        puls    d
        std     $FF89
        rts

        ifeq    SC-91           ---- 16 colours: on, the same bytes with it off, on in 450 lines
STEPS   equ     4
steps   fdb     card,on,off,on450
on      ldd     #$1001
        ldy     #$0475
        bra     on1
off     ldd     #$1000
        ldy     #$0475
        bra     on1
on450   ldd     #$1001
        ldy     #$04F5
on1     bsr     fn
        lda     #$01
        bsr     knock
        ldx     #tpal
        lda     #$E8
        bra     scrn
roll    rts
        else                    ---- fonts: 1, 2, both on one screen with a band that moves a dot a frame
STEPS   equ     4
steps   fdb     card,one,two,both
one     ldd     #$1004
        bra     on1
two     ldx     #band+128       the characters that belong there, after the last screen used them
        lbsr    put
        ldd     #$1008
on1     lda     #$E8
on2     pshs    a
        lda     #$10
        lbsr    fn
        lbsr    load
        lda     #$05            the font bit as well
        lbsr    knock
        ldx     #tpal
        ldy     #$0475
        puls    a
        lbra    scrn
both    inc     moving
        ldx     #band
        lbsr    put
        ldb     #$0C
        lda     #$EA
        bra     on2
* 16 characters from X to $80-$8F of font 2, in RAM
put     ldy     #ROLL
pu1     ldd     ,x++
        std     ,y++
        cmpy    #ROLL+128
        bne     pu1
        rts
load    ldd     #$1107          both fonts: from $076000
        lbsr    fn
        ldd     #$1260
        lbsr    fn
        ldd     #$1303
        lbra    fn
* the band one dot to the left, in RAM; then font 2 again from there. The FPGA copies it below the picture, so no half-moved letters
roll    ldx     #ROLL
        ldb     #8
        pshs    b
ro1     lda     ,x
        asla                    the leftmost dot comes in again at the right
        ldb     #16
        leay    128,x
ro2     rol     -8,y
        leay    -8,y
        decb
        bne     ro2
        leax    1,x
        dec     ,s
        bne     ro1
        puls    b
        ldd     #$1268
        lbsr    fn
        ldd     #$1302          font 2 alone, 2,048 bytes further
        lbra    fn
        endc

        ifeq    SC-91
* all sixteen different, 0-7 dark, 8-15 light, and entry 8 + n is the light one of n
tpal    fcb     0,1,2,3,4,5,6,7,56,11,22,31,38,47,54,63
        else
tpal    fcb     0,1,8,9,32,33,34,7,63,54,27,18,45,36,56,38
        endc
cpal    fcb     9,0,0,0,0,0,0,0,63,0,0,0,0,0,0,0
step    fcb     0
held    fcb     0
moving  fcb     0
        ifeq    SC-92
band    includebin "t2band.bin"
        endc
texts   include "genhtext.asm"
        fdb     0
        org     PIC
        includebin "t2page1.bin"
        ifeq    SC-92
        org     PIC2
        includebin "t2page2.bin"
        org     FONTS
        includebin "t2fonts.bin"
        endc
        end     start
