* GUNDEF: what a GIME87 does with the mode values it leaves undefined (docs/ENHANCED-MODES.md, step 1)
* CRES = 11 in $FF99, $FF98 bit 6, $FF99 bit 7: the values the GIME-X uses for its enhanced modes.
* Native graphics, picture memory physical $60000-$6FFFF: each 256-byte page starts with a 4-byte coloured mark, the rest
* black, so the pattern of marks shows each mode's row length and the marks' look shows its colour depth.
* Palette 0-15: black, blue, green, cyan, red, magenta, yellow, white, then dark blue, dark green, dark cyan, dark red,
* dark magenta, dark yellow, dark grey, light grey.
* Each key press moves to the next step (after 8, back to 1). The border colour says which step is showing:
*   1 RED      reference: 16 colours, 80 bytes a row, 192 lines ($FF98 $80, $FF99 $16)
*   2 GREEN    the same with CRES = 11 ($FF99 $17)          compare with 1, 3 and 4
*   3 BLUE     4 colours ($FF99 $15)                         reference
*   4 YELLOW   2 colours ($FF99 $14)                         reference
*   5 CYAN     step 1 with $FF98 bit 6 set ($FF98 $C0)       compare with 1
*   6 MAGENTA  reference: 16 colours, 16 bytes a row ($FF98 $80, $FF99 $02)
*   7 WHITE    step 6 with $FF98 bit 6 set ($FF98 $C0)       compare with 6
*   8 ORANGE   step 1 with $FF99 bit 7 set ($FF99 $96)       compare with 1
* LOADM"GUNDEF":EXEC     Runs until reset. Builds with lwasm or build.py.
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
* palette
        ldx     #pal
        ldu     #$FFB0
palp    lda     ,x+
        sta     ,u+
        cmpx    #pal+16
        bne     palp
* picture memory: blocks $30-$37 (physical $60000-$6FFFF) through MMU slot 2 ($4000-$5FFF). Every 256-byte page
* starts with 4 bytes of one colour (both pixels of each byte the same; the colour steps through palette 15, 1-14, 15
* page by page), then 252 bytes of colour 0 (black). Where the coloured marks land shows each mode's row length.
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
* steps
again   ldx     #steps
step    lda     ,x
        sta     $FF9A
        lda     1,x
        sta     $FF98
        lda     2,x
        sta     $FF99
        jsr     waitkey
        leax    3,x
        cmpx    #stepend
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
        ldy     #$4000
dly     leay    -1,y
        bne     dly
        rts

colb    fcb     $FF,$11,$22,$33,$44,$55,$66,$77,$88,$99,$AA,$BB,$CC,$DD,$EE,$FF
pal     fcb     $00,$09,$12,$1B,$24,$2D,$36,$3F,$01,$02,$03,$04,$05,$06,$07,$38
*               border, $FF98, $FF99
steps   fcb     $24,$80,$16
        fcb     $12,$80,$17
        fcb     $09,$80,$15
        fcb     $36,$80,$14
        fcb     $1B,$C0,$16
        fcb     $2D,$80,$02
        fcb     $3F,$C0,$02
        fcb     $26,$80,$96
stepend
        end     start
