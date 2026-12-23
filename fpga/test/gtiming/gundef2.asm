* GUNDEF2: what colour a GIME87 shows for CRES = 11 ($FF99 bits 1-0) - true black, palette 0 or another entry
* Follow-up to GUNDEF, whose step 2 (CRES = 11) showed a black picture area on a GIME87; GUNDEF's palette 0 is black,
* so that result could not tell forced black from palette 0.
* Same picture memory as GUNDEF (physical $60000-$6FFFF: each 256-byte page starts with a 4-byte coloured mark, the
* rest colour 0). $FF98 $80 throughout. Each key press moves to the next step (after 3, back to 1):
*   1 RED      reference: $FF99 $16 (16 colours), palette 0 orange, 1-15 as GUNDEF
*                         -> orange picture area with the coloured marks
*   2 GREEN    $FF99 $17 (CRES = 11), the same palette
*   3 BLUE     $FF99 $17 (CRES = 11), palette 0 black, palette 1-15 all white
* Reading: step 2 orange -> CRES = 11 shows palette 0; step 2 black and step 3 white -> it shows a palette entry
* other than 0; black in both -> forced black. Anything else: describe it.
* LOADM"GUNDEF2":EXEC     Runs until reset. Builds with lwasm or build.py.
* Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.

BLK     equ     $2F80           picture block being filled
PGC     equ     $2F81           pages left in the block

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
* picture memory, as GUNDEF: blocks $30-$37 through MMU slot 2 ($4000-$5FFF)
        ldx     #colb
        lda     #$30
        sta     BLK
fblk    lda     BLK
        sta     $FFA2
        ldy     #$4000
        lda     #32
        sta     PGC
page    lda     ,x+
        cmpx    #colb+16
        bne     pg1
        ldx     #colb
pg1     sta     ,y+
        sta     ,y+
        sta     ,y+
        sta     ,y+
        lda     #0
        ldb     #252
zero    sta     ,y+
        decb
        bne     zero
        dec     PGC
        bne     page
        inc     BLK
        lda     BLK
        cmpa    #$38
        bne     fblk
        lda     #$3A            slot 2 back to BASIC's block
        sta     $FFA2
* picture start physical $60000, no scrolling
        clra
        sta     $FF9C
        sta     $FF9E
        sta     $FF9F
        lda     #$C0
        sta     $FF9D
        lda     #$80            native graphics, 1 line per row
        sta     $FF98
* steps: border, $FF99, palette table
again   ldy     #steps
step    lda     ,y
        sta     $FF9A
        lda     1,y
        sta     $FF99
        ldx     2,y
        ldu     #$FFB0
palp    lda     ,x+
        sta     ,u+
        cmpu    #$FFC0
        bne     palp
        jsr     waitkey
        leay    4,y
        cmpy    #stepend
        bne     step
        bra     again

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

colb    fcb     $FF,$11,$22,$33,$44,$55,$66,$77,$88,$99,$AA,$BB,$CC,$DD,$EE,$FF
* palette 0 orange, 1-15 as GUNDEF
palm    fcb     $26,$09,$12,$1B,$24,$2D,$36,$3F,$01,$02,$03,$04,$05,$06,$07,$38
* palette 0 black, 1-15 white
palw    fcb     $00,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F
*               border, $FF99, palette
steps   fcb     $24,$16
        fdb     palm
        fcb     $12,$17
        fdb     palm
        fcb     $09,$17
        fdb     palw
stepend
        end     start
