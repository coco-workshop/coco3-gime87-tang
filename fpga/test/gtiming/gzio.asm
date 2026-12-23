* GZIO: are ROM, PIA and cartridge cycles stretched in turbo? (GIME-Z reference for GIME-TANG turbo; photo only)
* Counts loop passes over 4 frames, each pass 16 reads of one target (LDA ,X) plus a $FF92 VBORD check, at 1.79 MHz
* and in turbo (POKE 65497,&H5A), for RAM ($3800), internal ROM ($8000), cartridge /CTS ($C000) and PIA0 ($FF00).
* Every pass is the same code from RAM; only the target read differs. Equal counts in a column = that target's
* cycles are as long as RAM's. A lower count = longer cycles (how much longer follows from the difference).
* Runs in ROM mode with MC1-0 = 00 ($8000-$BFFF internal ROM, $C000-$FEFF cartridge), interrupts masked; reads only
* (no cartridge I/O at $FF40-$FF5F). Ends at 0.89 MHz, all-RAM mode. Text screen at $0400. Reset to leave.
* LOADM"GZIO":EXEC     Builds with lwasm or build.py. Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.

TMP     equ     $2F80

        org     $3000
start   orcc    #$50
        lds     #$2F00
        lda     #$EC            INIT0: CoCo video, MMU, GIME IRQ (polled only), vector RAM, standard SCS, MC = 00
        sta     $FF90
        clra
        sta     $FF91
        sta     $FF93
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
        lda     #$08            VBORD only (masked: polled)
        sta     $FF92
        lda     $FF92
        ldx     #$0400          clear the text screen
        lda     #$60
cls     sta     ,x+
        cmpx    #$0600
        bne     cls
        ldx     #$0400
        ldu     #t0
        jsr     prstr
        ldx     #$0400+64+6
        ldu     #t1
        jsr     prstr
        ldx     #$0400+96
        ldu     #t2
        jsr     prstr
        ldx     #$0400+128
        ldu     #t3
        jsr     prstr
        ldx     #$0400+160
        ldu     #t4
        jsr     prstr
        ldx     #$0400+192
        ldu     #t5
        jsr     prstr
        sta     $FFDE           ROM mode
        lda     #$00
        sta     $FFD9           1.79 MHz
        ldx     #$3800
        ldu     #$0400+96+6
        jsr     one
        ldx     #$8000
        ldu     #$0400+128+6
        jsr     one
        ldx     #$C000
        ldu     #$0400+160+6
        jsr     one
        ldx     #$FF00
        ldu     #$0400+192+6
        jsr     one
        lda     #$5A
        sta     $FFD9           turbo
        ldx     #$3800
        ldu     #$0400+96+12
        jsr     one
        ldx     #$8000
        ldu     #$0400+128+12
        jsr     one
        ldx     #$C000
        ldu     #$0400+160+12
        jsr     one
        ldx     #$FF00
        ldu     #$0400+192+12
        jsr     one
        sta     $FFD8           0.89 MHz
        sta     $FFDF           all-RAM mode
        ldx     #$0400+256
        ldu     #t6
        jsr     prstr
done    bra     done

* measure target X, print the count (4 hex digits) at U
one     pshs    u
        jsr     meas
        sty     TMP
        puls    x
        lda     TMP
        jsr     phex
        lda     TMP+1
        jsr     phex
        rts

* Y = passes over 4 frames, from one VBORD to the 4th after it
meas    lda     $FF92           clear
m1      lda     $FF92
        bita    #$08
        beq     m1
        ldy     #0
        ldb     #4
loop    lda     ,x
        lda     ,x
        lda     ,x
        lda     ,x
        lda     ,x
        lda     ,x
        lda     ,x
        lda     ,x
        lda     ,x
        lda     ,x
        lda     ,x
        lda     ,x
        lda     ,x
        lda     ,x
        lda     ,x
        lda     ,x
        leay    1,y
        lda     $FF92
        bita    #$08
        beq     loop
        decb
        bne     loop
        rts

* print the ASCII string at U (ends with 0) at X, as screen codes
prstr   lda     ,u+
        beq     prdone
        cmpa    #$40
        bhs     prch
        adda    #$40            digits, punctuation, space: +$40
prch    sta     ,x+
        bra     prstr
prdone  rts

* print A as two hex digits at X
phex    pshs    a
        lsra
        lsra
        lsra
        lsra
        bsr     nib
        puls    a
        anda    #$0F
nib     cmpa    #10
        blo     dig
        adda    #$37            A-F: screen codes $41-$46
        sta     ,x+
        rts
dig     adda    #$70            0-9: screen codes $70-$79
        sta     ,x+
        rts

t0      fcc     "GZIO TURBO I/O CYCLES (HEX)"
        fcb     0
t1      fcc     "1.79  TURBO"
        fcb     0
t2      fcc     "RAM"
        fcb     0
t3      fcc     "ROM"
        fcb     0
t4      fcc     "CART"
        fcb     0
t5      fcc     "PIA"
        fcb     0
t6      fcc     "DONE, 0.89 MHZ. RESET TO LEAVE"
        fcb     0

        end     start
