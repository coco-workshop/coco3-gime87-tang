* GTURBO: RAM and the switch in and out of turbo (2.86 MHz) under a full picture, for bring-up test T5. Shows its own results.
* Picture: 80-column text with attributes, 160 bytes a row on every line, the most the picture ever reads. The rows of letters
* under the results never change: a picture read that comes too late shows there as a wrong letter.
* Each block, in turbo: 250 bytes written with PSHU, STD, STX and CLR bursts, read back and compared, at another place and in another
* of 56 pages (448K) each time. Then out of turbo and back in, four times, at changing points of the raster.
* The last three results are counted by T5 itself, not by this program ($FFE1-$FFE6, t5_top.v).
* Key (S1): first press, one byte is written wrong on purpose: BLOCKS WRONG must go up by 1 and the border turn red.
* Second press: everything is counted again from 0. Border green: no error of any kind so far.
* Needs T5. Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later. Builds with lwasm (t5_prep.py).

SCR     equ     $2000           screen, physical $72000
HW      equ     $FFE0           +1,2 picture reads late  +3 longest turbo RAM cycle  +4 turbo RAM cycles over 40 clocks  +5,6 cycles a frame

        org     $3000
start   orcc    #$50
        lds     #$2FF0
        lda     #$4C            native video, MMU on, interrupts off
        sta     $FF90
        lda     #$34            PIA interrupts off
        sta     $FF01
        sta     $FF03
        ldx     #SCR            the unchanging letters, colours by column
        ldb     #'A'
fill    lda     #0
        pshs    b
        stb     ,x+
        subb    #'A'
        andb    #7
        aslb
        aslb
        aslb
        orb     #1
        stb     ,x+
        puls    b
        incb
        cmpb    #'Z'+1
        bne     fill1
        ldb     #'A'
fill1   cmpx    #SCR+24*160
        bne     fill
        ldx     #SCR            twelve rows for the results
        ldd     #$2020
        lda     #$20
        ldb     #$38
clr1    std     ,x++
        cmpx    #SCR+12*160
        bne     clr1
        ldy     #texts
txt     ldx     ,y++
        beq     txt9
txt1    lda     ,y+
        beq     txt
        sta     ,x++
        bra     txt1
txt9    ldx     #pal
        ldy     #$FFB0
pal1    lda     ,x+
        sta     ,y+
        cmpy    #$FFC0
        bne     pal1
        lda     #$03            text, 8 lines a row
        sta     $FF98
        lda     #$15            192 lines, 80 columns, attributes
        sta     $FF99
        lda     #$E4
        sta     $FF9D
        clra
        sta     $FF9C
        sta     $FF9E
        sta     $FF9F
again   ldx     #blocks         counts from 0
zero    clr     ,x+
        cmpx    #zend
        bne     zero
        lda     $FFE7           T5's own counts from 0
        lda     #$5A
        sta     $FFD9           turbo

* ---- one block
main    inc     seed
        lda     page
        inca
        cmpa    #$38
        blo     pg
        clra
pg      sta     page
        sta     $FFA2           $4000-$5FFF
        lda     seed
        anda    #$1E
        adda    #$41
        clrb
        std     base
        tfr     d,u
        ldb     seed
        ldx     #$1234
        ldy     #$A5C3
        lda     #20
        sta     cnt
w1      tfr     b,a
        pshu    d,x,y
        pshu    d,x,y
        incb
        abx
        dec     cnt
        bne     w1
        ldu     base
        std     ,u
        std     2,u
        std     4,u
        clr     6,u
        clr     7,u
        stx     8,u
        lda     inject          the wrong byte on purpose
        beq     read
        clr     inject
        com     -100,u
read    ldb     seed
        ldx     #$1234
        lda     #20
        sta     cnt
r1      leau    -12,u
        stb     tmp
        lda     tmp
        cmpa    ,u
        bne     bad
        cmpa    1,u
        bne     bad
        cmpa    6,u
        bne     bad
        cmpa    7,u
        bne     bad
        cmpx    2,u
        bne     bad
        cmpx    8,u
        bne     bad
        cmpy    4,u
        bne     bad
        cmpy    10,u
        bne     bad
        incb
        abx
        dec     cnt
        bne     r1
        ldu     base
        cmpx    8,u
        bne     bad
        tfr     b,a
        deca
        cmpd    ,u
        bne     bad
        cmpd    4,u
        bne     bad
        ldd     6,u
        beq     good
bad     ldx     #wrong+4
        bsr     bcd
good    ldx     #blocks+4
        bsr     bcd

* ---- out of turbo and back, four times
        lda     #4
        sta     cnt
sw      sta     $FFD8           out (0.89 MHz)
        ldx     chk             the reads straight after are the ones that went wrong before
        cmpx    #$3CA5
        beq     sw1
        ldx     #wrong+4
        bsr     bcd
sw1     ldb     seed            wait a changing time
        andb    #$0F
sw2     decb
        bpl     sw2
        lda     #$5A
        sta     $FFD9           in
        ldx     chk
        cmpx    #$3CA5
        beq     sw3
        ldx     #wrong+4
        bsr     bcd
sw3     ldx     #switch+4
        bsr     bcd
        ldb     cnt
        leax    b,x             one cycle more or less each time
        dec     cnt
        bne     sw

        lda     seed
        anda    #$0F
        lbne    main
        lbsr    show
        lbra    main

* add 1 to the 8-digit number that ends before X
bcd     lda     ,-x
        adda    #1
        daa
        sta     ,x
        bne     bcd9
        lda     ,-x
        adda    #1
        daa
        sta     ,x
        bne     bcd9
        lda     ,-x
        adda    #1
        daa
        sta     ,x
        bne     bcd9
        lda     ,-x
        adda    #1
        daa
        sta     ,x
bcd9    rts

* ---- the results, and the key
show    ldx     #blocks
        ldy     #SCR+3*160+80
        lbsr    p8
        ldx     #wrong
        ldy     #SCR+4*160+80
        lbsr    p8
        ldx     #switch
        ldy     #SCR+5*160+80
        lbsr    p8
        ldd     HW+1
        std     late
        ldy     #SCR+7*160+86
        lbsr    p5
        ldb     HW+3
        clra
        ldy     #SCR+8*160+86
        lbsr    p5
        ldb     HW+4
        clra
        stb     over
        ldy     #SCR+9*160+86
        lbsr    p5
        ldd     HW+5
        ldy     #SCR+10*160+86
        lbsr    p5
        lda     #18             green while nothing is wrong
        ldx     wrong
        bne     red
        ldx     wrong+2
        bne     red
        ldx     late
        bne     red
        tst     over
        beq     bord
red     lda     #36
bord    sta     $FF9A
        clr     $FF02           any key: act once a press
        lda     $FF00
        anda    #$7F
        cmpa    #$7F
        bne     down
        clr     held
        rts
down    tst     held
        bne     down9
        inc     held
        tst     pressed
        bne     zero2
        inc     pressed
        inc     inject
down9   rts
zero2   ldd     #0
        std     blocks
        std     blocks+2
        std     wrong
        std     wrong+2
        std     switch
        std     switch+2
        clr     pressed
        lda     $FFE7
        rts

p8      lda     #4              4 BCD bytes at X to the screen at Y
        sta     n
p81     lda     ,x
        lsra
        lsra
        lsra
        lsra
        adda    #$30
        sta     ,y++
        lda     ,x+
        anda    #$0F
        adda    #$30
        sta     ,y++
        dec     n
        bne     p81
        rts
p5      ldx     #tens           D as 5 digits to the screen at Y
p51     clr     n
p52     subd    ,x
        blo     p53
        inc     n
        bra     p52
p53     addd    ,x++
        pshs    a
        lda     n
        adda    #$30
        sta     ,y++
        puls    a
        cmpx    #tens+10
        bne     p51
        rts
tens    fdb     10000,1000,100,10,1

pal     fcb     0,9,0,0,0,0,0,0
        fcb     63,18,36,54,27,45,38,63
texts   fdb     SCR+1*160+4
        fcn     "GTURBO  RAM AND SPEED SWITCHES IN TURBO, UNDER A FULL PICTURE"
        fdb     SCR+3*160+4
        fcn     "BLOCKS WRITTEN AND READ BACK"
        fdb     SCR+4*160+4
        fcn     "BLOCKS WRONG"
        fdb     SCR+5*160+4
        fcn     "TIMES OUT OF TURBO AND BACK"
        fdb     SCR+7*160+4
        fcn     "PICTURE READS TOO LATE"
        fdb     SCR+8*160+4
        fcn     "LONGEST TURBO RAM CYCLE"
        fdb     SCR+8*160+100
        fcn     "CLOCKS  (MUST BE 40)"
        fdb     SCR+9*160+4
        fcn     "TURBO RAM CYCLES OVER 40"
        fdb     SCR+10*160+4
        fcn     "CPU CYCLES IN A FRAME"
        fdb     SCR+10*160+100
        fcn     "(29982 AT 1.79 MHZ)"
        fdb     0
chk     fdb     $3CA5
page    fcb     0
seed    fcb     0
base    fdb     0
cnt     fcb     0
tmp     fcb     0
n       fcb     0
held    fcb     0
pressed fcb     0
inject  fcb     0
late    fdb     0
over    fcb     0
blocks  rmb     4
wrong   rmb     4
switch  rmb     4
zend    equ     *
        end     start
