* SPDX-License-Identifier: GPL-3.0-or-later
* Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
* GTV: screens for the TV effects, for bring-up test T5 with SET=tv. SC=61: PMODE 4 with artifact colours, S1 goes from the card to $FF98 bit 5 and 4 clear, bit 5
* set, bit 4 set and back. SC=62: a page of 80-column text that stays. SC=64: the PMODE 4 picture of 61, which comes by itself. On 62 and 64 S1 is not a key
* of the CoCo but the test's own switch for the scanlines. The picture and its labels are made by t5_prep.py (gtvpic.asm: equal rows once, with a count).
SCR     equ     $2000           the card, physical $72000
PIC     equ     $6000           the picture, physical $76000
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
cd9     lbsr    card
        ifne    SC-62
        ldx     #PIC            the picture
        ldu     #runs
dr1     lda     ,u+             how many rows; 0 ends
        beq     dr9
dr2     ldb     #32
        pshs    u
dr3     pshs    a
        lda     ,u+
        sta     ,x+
        puls    a
        decb
        bne     dr3
        deca
        beq     dr4
        puls    u
        bra     dr2
dr4     leas    2,s
        bra     dr1
dr9     equ     *
        endc
        clr     step
        ldd     #420            SC=64: 7 seconds of the card
        std     wait
loop    tst     $FF03
        bpl     loop
        lda     $FF02
        clr     $FF02
        ifeq    SC-64
        ldd     wait
        beq     loop
        subd    #1
        std     wait
        bne     loop
        clra
        lbsr    pmode4
        endc
        ifeq    SC-61
        lda     $FF00
        anda    #$7F
        cmpa    #$7F
        bne     kdn
        clr     held
        bra     loop
kdn     tst     held
        bne     loop
        inc     held
        lda     step
        inca
        anda    #3
        sta     step
        bne     kd1
        lbsr    card
        bra     loop
kd1     deca                    1, 2, 3: the label, then $FF98
        pshs    a
        lsla                    16 rows of 32 bytes, 512 bytes a label
        clrb
        ldx     #labels
        leax    d,x
        ldy     #PIC
kd2     ldd     ,x++
        std     ,y++
        cmpy    #PIC+512
        bne     kd2
        puls    a
        ldx     #v98
        lda     a,x
        bsr     pmode4
        endc
        bra     loop
v98     fcb     $00,$20,$10
* PMODE 4, colour set 1, from PIC; A = $FF98
pmode4  sta     $FF98
        ldx     #rgbpal
        bsr     pals
        clr     $FF99
        clr     $FF23
        lda     #$F8
        sta     $FF22
        ldb     #$04
        stb     $FF23
        sta     $FF22
        lda     #$0F
        sta     $FF9C
        lda     #$E0
        sta     $FF9D
        clr     $FF9E
        clr     $FF9F
        sta     $FFC0           V = 6
        sta     $FFC3
        sta     $FFC5
        sta     $FFC6           F = 48: $6000
        sta     $FFC8
        sta     $FFCA
        sta     $FFCC
        sta     $FFCF
        sta     $FFD1
        sta     $FFD2
        lda     #$CC
        sta     $FF90
        rts
card    ldx     #cpal
        bsr     pals
        lda     #$4C
        sta     $FF90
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
cpal    fcb     9,0,0,0,0,0,0,0,63,0,0,0,0,0,0,0
rgbpal  fcb     18,36,11,7,63,31,9,38,0,18,0,63,0,18,0,38     as the CoCo 3 sets them for RGB
step    fcb     0
held    fcb     0
wait    fdb     0
texts   include "genhtext.asm"
        fdb     0
        ifne    SC-62
        include "gtvpic.asm"
        endc
        ifgt    *-PIC
        error   program reaches into the picture
        endc
        end     start
