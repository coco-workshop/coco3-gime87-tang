* Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
* GREADS: what $FF80-$FFBF read as, two ways. For a 1987 GIME (gime-measurements section 7; gime-die). 6809 instructions only.
* SPDX-License-Identifier: GPL-3.0-or-later
* LDA >: a 6809 reads $FFFF ($1B in the CoCo 3 ROM) in the cycle before. LDB ,X: it reads the next opcode, here $E7.
* So an address that answers nothing gives 1B and E7, and a six-bit register whose bits 7-6 are not driven gives its value + 0 and + C0.
        org     $3000
start   orcc    #$50
        lds     #$2ff0
        ldd     #0              no interrupt enabled, none waiting
        std     $ff92
        lda     $ff92
        lda     $ff93
        ldx     #$ff80
        ldy     #tab1
        ldu     #tab2
rd      stx     rda+1
rda     lda     >$ff80          extended: opcode, address, idle cycle ($FFFF), data
        sta     ,y+
        ldb     ,x              indexed: opcode, postbyte, next opcode, data
        fcb     $e7,$c0         stb ,u+
        leax    1,x
        cmpx    #$ffc0
        bne     rd
        ldx     #$ff98
        ldb     ,x              as BASIC's PEEK: LDB ,X then JMP ($7E)
        jmp     >pk
pk      stb     peek
        ldx     #$400
        ldd     #$6060
cl      std     ,x++
        cmpx    #$600
        bne     cl
        ldx     #text
        ldy     #$400
tx      lda     ,x+
        beq     hx
        cmpa    #$40
        bhs     tx1
        adda    #$40
tx1     sta     ,y+
        bra     tx
hx      ldx     #tab1
        ldy     #$460
        bsr     table
        ldx     #tab2
        ldy     #$520
        bsr     table
        lda     peek
        ldy     #$5ce
        clr     inv
        bsr     hex
        lda     tab1+$18
        ldy     #$5db
        bsr     hex
stop    bra     stop
table   clr     inv
        lda     #64
        sta     cnt
t1      lda     ,x+
        bsr     hex
        com     inv             every other byte in reverse
        dec     cnt
        bne     t1
        rts
hex     pshs    a
        lsra
        lsra
        lsra
        lsra
        bsr     dig
        puls    a
        anda    #15
dig     cmpa    #10
        blo     d1
        adda    #$41-10         A-F
        bra     d2
d1      adda    #$70            0-9
d2      tst     inv
        beq     d3
        anda    #$3f
d3      sta     ,y+
        rts
text    fcc     "GREADS 1   $FF80-$FFBF, 16 A ROW"
        fcc     "                                "
        fcc     "LDA > (EMPTY = 1B)              "
        fill    $60,128
        fcc     "                                "
        fcc     "LDB ,X (EMPTY = E7)             "
        fill    $60,128
        fcc     "                                "
        fcc     "$FF98:   PEEK        LDA        "
        fcb     0
inv     fcb     0
cnt     fcb     0
peek    fcb     0
tab1    rmb     64
tab2    rmb     64
        end     start
