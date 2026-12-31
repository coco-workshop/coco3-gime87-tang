* SPDX-License-Identifier: GPL-3.0-or-later
* Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
* GTEXT: 80 x 50 and 80 x 56 text (SC=32), the enhanced font (33), semigraphics 6 (34), registers read back and the memory window (35), for bring-up test T5
* with SET=text; the same rows and the font with the full border, 88 and 44 columns (36, 37) with SET=btext. A card first; S1: the next step; after the last the card again. t5_prep.py makes genhtext.asm, gfont.bin, gfont88.bin, gfont44.bin and gsg6.asm.
SCR     equ     $2000           the card, physical $72000
PIC     equ     $4000           the pictures, physical $74000
PIC2    equ     $7000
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
        lbsr    prepare
        lbsr    show
loop    tst     $FF03
        bpl     loop
        lda     $FF02
        clr     $FF02
        lbsr    key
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
show    lda     step
        asla
        ldx     #steps
        jmp     [a,x]
card    lda     #$01
        lbsr    knock
        ldx     #cpal
        lbsr    pals
        ldd     #$0315
        std     $FF98
        lda     #$E4
        sta     $FF9D
        lda     #$4C
        sta     $FF90
rest    clra
        sta     $FF9C
        sta     $FF9E
        sta     $FF9F
        lda     #$09
        sta     $FF9A
        rts
pals    ldy     #$FFB0
pl1     lda     ,x+
        sta     ,y+
        cmpy    #$FFC0
        bne     pl1
        rts
* A = the control byte
knock   ldb     #$47
        stb     $FF8A
        ldb     #$54
        stb     $FF8A
        sta     $FF8A
        rts
* text from PIC: Y = $FF98, $FF99; A = control
tshow   pshs    y
        lbsr    knock
        ldx     #tpal
        lbsr    pals
        puls    y
        sty     $FF98
        lda     #$E8
        sta     $FF9D
        ifge    SC-36           the full border: red strips left and right
        bsr     rest
        lda     #36
        sta     $FF9A
        rts
        else
        bra     rest
        endc
* the page at PIC2
tshow2  bsr     tshow
        lda     #$EE
        sta     $FF9D
        rts
* background 0-7, letters 8-15
tpal    fcb     0,1,8,9,32,33,34,7,63,54,27,18,45,36,56,38
cpal    fcb     9,0,0,0,0,0,0,0,63,0,0,0,0,0,0,0

ROWS32  set     SC-32
        ifeq    SC-36           ---- with the full border: 88 x 60 and 88 x 30 from one page, 44 x 30 from another
ROWS32  set     0
        endc
        ifeq    ROWS32          ---- 57 numbered rows of 80 letters, each row another colour, the numbers at both ends
        ifeq    SC-36
STEPS   equ     4
steps   fdb     card,t60,t30,t44
t60     ldy     #$43D1
        bra     t5x
t30     ldy     #$4351
        bra     t5x
t44     lda     #$01
        ldy     #$4341
        lbra    tshow2
prepare lda     #60             rows, letters between the numbers
        ldb     #84
        std     rows
        ldx     #PIC
        bsr     page
        lda     #30
        ldb     #40
        std     rows
        ldx     #PIC2
        bra     page
        else
STEPS   equ     3
steps   fdb     card,t50,t56
prepare lda     #57
        ldb     #76
        std     rows
        ldx     #PIC
        bra     page
        endc
t50     ldy     #$04F5
        bra     t5x
t56     ldy     #$03F5
t5x     lda     #$01
        lbra    tshow
page    clr     row
pr1     lda     row             colour: letters 8-15 in turn; every other row on blue
        anda    #7
        asla
        asla
        asla
        ldb     row
        bitb    #1
        beq     pr2
        inca
pr2     sta     attr
        lda     row
        inca
        ldb     #-1
pr3     incb
        suba    #10
        bcc     pr3
        adda    #10+$30
        addb    #$30
        exg     a,b
        std     digits
        ldy     #line
        lda     row
        ldb     #3
        mul
        leay    d,y             the text three letters further in every row
        lbsr    two
        ldb     lets
pr4     lda     ,y+
        bne     pr5
        ldy     #line
        lda     ,y+
pr5     lbsr    put
        decb
        bne     pr4
        lbsr    two
        inc     row
        lda     row
        cmpa    rows
        lbne    pr1
        rts
rows    fcb     0
lets    fcb     0
two     lda     digits
        lbsr    put
        lda     digits+1
put     sta     ,x+
        lda     attr
        sta     ,x+
        rts
line    fcc     "The quick brown fox jumps over the lazy dog. 0123456789 PACK MY BOX WITH FIVE DOZEN JUGS! "
        fcc     "(a+b)*c/d=[42] {x;y} @#$%& "
        fcc     "The quick brown fox jumps over the lazy dog. 0123456789 PACK MY BOX WITH FIVE DOZEN JUGS! "
        fcb     0
        endc

        ifeq    SC-33           ---- the enhanced font: on, off, on in 450 lines
STEPS   equ     4
steps   fdb     card,fon,foff,f50
fon     lda     #$05
        bra     fo1
foff    lda     #$01
fo1     ldy     #$0475          25 rows of 9 lines
        lbra    tshow
f50     lda     #$05
        ldy     #$04F5
        lbra    tshow
prepare ldx     #PIC            the page twice, for 50 rows
        ldu     #PIC+4000
pr1     ldd     ,x++
        std     ,u++
        cmpx    #PIC+4000
        bne     pr1
        rts
        endc

        ifeq    SC-37           ---- the enhanced font with the full border: 88 x 30, 88 x 60 (the page twice), 44 x 30
STEPS   equ     4
steps   fdb     card,f30,f60,f44
f30     ldy     #$4351
        bra     fo2
f60     ldy     #$43D1
fo2     lda     #$05
        lbra    tshow
f44     lda     #$05
        ldy     #$4341
        lbra    tshow2
prepare ldx     #PIC
        ldu     #PIC+5280
pr1     ldd     ,x++
        std     ,u++
        cmpx    #PIC+5280
        bne     pr1
        rts
        endc

        ifeq    SC-34           ---- semigraphics 6: both colour sets, then the same bytes without it
STEPS   equ     4
steps   fdb     card,s0,s1,s4
s0      lda     #$08
        ldb     #$10
        bra     sg
s1      lda     #$08
        ldb     #$18
        bra     sg
s4      clra
        ldb     #$10
sg      stb     $FF22
        lbsr    knock
        ldx     #basic
        lbsr    pals
        ldx     #$FFC0          V = 0
        sta     ,x
        sta     2,x
        sta     4,x
        ldx     #$FFC6          F = 32
sh5     sta     ,x++
        cmpx    #$FFD4
        bne     sh5
        sta     $FFD1
        clra
        clrb
        std     $FF98
        std     $FF9E
        sta     $FF9A
        lda     #$E0
        sta     $FF9D
        lda     #$0F
        sta     $FF9C
        lda     #$CC
        sta     $FF90
        rts
prepare rts                     the page comes with the program
basic   fcb     18,54,9,36,63,27,45,38,0,18,0,63,0,18,0,38
        endc

        ifeq    SC-35           ---- registers read back and the memory window: tested without end, the counts on screen
* A block: 256 bytes written through the window and read through the MMU, 256 written through the MMU and read through the window, 32 far up in the 8 MB, and the
* registers. Blocks go through physical $20000-$6FFFF, at 0.89 MHz, 1.79 MHz and in turbo in turn. S1: one byte written wrong on purpose; S1: from 0.
* It never comes back to the main loop.
STEPS   equ     1
steps   fdb     card
prepare lbsr    show
        ldu     #zero
zr      clr     ,u+
        cmpu    #zend
        bne     zr
        lda     #$02
        sta     padr
        clr     held
block   lda     speed
        beq     sp0
        clr     $FFD9
        deca
        beq     sp1
        lda     #$5A
        sta     $FFD9
        bra     sp1
sp0     clr     $FFD8
sp1     ldd     seed
        addd    #$1D4B
        std     seed
* 1. written through the window, read through the MMU
        lda     #3
        sta     $FFE7
        lbsr    setdst
        ldd     seed
        ldx     #128
b1      std     $FFE8           two bytes in consecutive cycles
        addd    #$3B17
        leax    -1,x
        bne     b1
        lda     padr            the MMU's page and the place in it
        ldb     padr+1
        lsrb
        lsrb
        lsrb
        lsrb
        lsrb
        pshs    b
        asla
        asla
        asla
        ora     ,s+
        sta     $FFA3
        lda     padr+1
        anda    #$1F
        ora     #$60
        clrb
        std     maddr
        tfr     d,x
        tst     inject
        beq     b2
        clr     inject
        com     ,x              the wrong byte
b2      ldd     seed
        ldy     #128
b3      cmpd    ,x++
        beq     b4
        lbsr    wrongw
b4      addd    #$3B17
        leay    -1,y
        bne     b3
* 2. written through the MMU, read through the window
        ldx     maddr
        ldd     seed
        ldy     #128
b5      addd    #$2A6D
        std     ,x++
        leay    -1,y
        bne     b5
        lda     padr
        sta     $FFE4
        ldd     padr+1
        std     $FFE5
        ldd     seed
        ldx     #128
b6      addd    #$2A6D
        cmpd    $FFE8
        beq     b7
        lbsr    wrongw
b7      leax    -1,x
        bne     b6
* 3. where the read address stands: 256 on
        ldd     padr+1
        inca
        cmpd    $FFE5
        beq     b8
        lbsr    wrongr
* 4. 4 MB further up, 32 bytes
b8      lda     padr
        ora     #$40
        sta     $FFE1
        sta     $FFE4
        ldd     padr+1
        std     $FFE2
        std     $FFE5
        ldd     seed
        ldx     #16
b9      coma
        std     $FFE8
        addd    #$0D35
        leax    -1,x
        bne     b9
        ldd     seed
        ldx     #16
ba      coma
        cmpd    $FFE8
        beq     bb
        lbsr    wrongw
bb      addd    #$0D35
        leax    -1,x
        bne     ba
        ldd     seed            and the low block is as it was
        addd    #$2A6D
        cmpd    [maddr]
        beq     bc
        lbsr    wrongw
* 5. the registers: palettes 1-7 and the timer, written and read; the picture's as they were set
bc      lda     blocks+3        the palette in every eighth block, and between two frames: a palette access shows as a dot in the picture, as on a GIME87
        anda    #7
        bne     bd9
        lda     $FF02
bw      tst     $FF03
        bpl     bw
        ldx     #$FFB1
        ldb     seed
bd      incb
        andb    #$3F
        stb     ,x
        cmpb    ,x
        beq     be
        lbsr    wrongr
be      leax    1,x
        cmpx    #$FFB8
        bne     bd
bd9     ldd     seed
        anda    #$0F
        std     $FF94
        cmpd    $FF94
        beq     bf
        lbsr    wrongr
bf      ldd     $FF98
        cmpd    #$0315
        beq     bg
        lbsr    wrongr
bg      ldd     $FF9D
        cmpd    #$E400
        beq     bh
        lbsr    wrongr
bh      lda     $FFEF
        cmpa    #$21
        beq     bi
        lbsr    wrongr
* 6. the next block, the counts
bi      inc     padr+1
        bne     bj
        inc     padr
        lda     padr
        cmpa    #$07
        blo     bj
        lda     #$02
        sta     padr
bj      ldx     #blocks+4
        lbsr    inc4
        lda     speed
        inca
        cmpa    #3
        blo     bk
        clra
bk      sta     speed
        clr     $FFD9
        ldx     #SCR+10*160+64
        ldy     #blocks
        lbsr    hex4
        ldx     #SCR+12*160+64
        ldy     #winbad
        lbsr    hex4
        ldx     #SCR+14*160+64
        ldy     #regbad
        lbsr    hex4
        lda     #$12            green, or red after the first wrong one
        ldx     winbad
        bne     bl
        ldx     winbad+2
        bne     bl
        ldx     regbad
        bne     bl
        ldx     regbad+2
        beq     bm
bl      lda     #$24
bm      sta     $FF9A
        lbsr    key
        lbeq    block
        lda     pressed
        inca
        anda    #1
        sta     pressed
        beq     bn
        inc     inject
        lbra    block
bn      ldu     #zero
        ldd     #0
bo      std     ,u++
        cmpu    #zcount
        blo     bo
        lbra    block
setdst  lda     padr
        sta     $FFE1
        ldd     padr+1
        std     $FFE2
        rts
wrongw  pshs    d,x
        ldx     #winbad+4
        bra     wr1
wrongr  pshs    d,x
        ldx     #regbad+4
wr1     bsr     inc4
        puls    d,x,pc
inc4    ldb     #4              the 32-bit number that ends before X
in1     inc     ,-x
        bne     in2
        decb
        bne     in1
in2     rts
hex4    ldb     #4
hx1     lda     ,y
        lsra
        lsra
        lsra
        lsra
        bsr     hx2
        lda     ,y+
        anda    #$0F
        bsr     hx2
        decb
        bne     hx1
        rts
hx2     adda    #$30
        cmpa    #$3A
        blo     hx3
        adda    #7
hx3     sta     ,x++
        rts
zero    equ     *
blocks  rmb     4
winbad  rmb     4
regbad  rmb     4
zcount  equ     *
padr    rmb     3
seed    rmb     2
maddr   rmb     2
speed   rmb     1
inject  rmb     1
pressed rmb     1
zend    equ     *
        endc

texts   include "genhtext.asm"
        fdb     0
step    fcb     0
held    fcb     0
row     fcb     0
attr    fcb     0
digits  fdb     0
        ifeq    SC-33
        org     PIC
        includebin "gfont.bin"
        endc
        ifeq    SC-37
        org     PIC
        includebin "gfont88.bin"
        org     PIC2
        includebin "gfont44.bin"
        endc
        ifeq    SC-34
        org     PIC
        include "gsg6.asm"
        endc
        end     start
