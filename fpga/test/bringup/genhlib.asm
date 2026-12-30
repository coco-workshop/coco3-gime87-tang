* Shared by the enhanced-mode test programs (genh.asm, and gturbo.asm as changed by t5_prep.py): unlocking, palettes, drawing.
* Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later. Builds with lwasm (t5_prep.py, which also makes genhtab.asm).
unlock  lda     #$0A            enhanced modes and Orchestra-90's bit
        bra     knock
lock    lda     #$02
knock   pshs    a
        lda     #$47
        sta     $FF8A
        lda     #$54
        sta     $FF8A
        puls    a
        sta     $FF8A
        rts

* 256 entries from the table at U (high byte, low byte each), the first to entry B
load256 ldx     #256
ld1     pulu    a
        sta     $FFB0
        pulu    a
        sta     $FFB0
        stb     $FFE0
        incb
        leax    -1,x
        bne     ld1
        rts

* The picture at physical $60000 (+ pstart), LINES lines of W bytes made one by one by mkline
draw    lda     #$30
        sta     dpage
        sta     $FFA2
        ldu     #$4000+PSTART
        clr     yy
draw1   pshs    u
        lbsr    mkline
        puls    u
        ldx     #linebuf
draw2   lda     ,x+
        sta     ,u+
        cmpu    #$6000
        bne     draw3
        ldu     #$4000
        inc     dpage
        lda     dpage
        sta     $FFA2
draw3   cmpx    #linebuf+W
        bne     draw2
        inc     yy
        lda     yy
        cmpa    #LINES
        bne     draw1
        rts

* chart: 16 x 16 cells, colour = row * 16 + column
chart   tst     yy
        bne     ch0
        clr     cbase
        clr     csub
ch0     ldx     #linebuf
        lda     cbase
ch1     ldb     #W/16
ch2     sta     ,x+
        decb
        bne     ch2
        inca
        cmpx    #linebuf+W
        bne     ch1
        inc     csub
        lda     csub
        cmpa    #CELL
        bne     ch9
        clr     csub
        lda     cbase
        adda    #16
        sta     cbase
ch9     rts
dpage   fcb     0
yy      fcb     0
cbase   fcb     0
csub    fcb     0
