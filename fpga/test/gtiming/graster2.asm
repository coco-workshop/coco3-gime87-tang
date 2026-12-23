* GRASTER2: does the picture move with /HS when the mode changes? (requirement 8 raster test)
* The GIME87 moves /HS and HBORD against the CPU clock with the video mode: 256-pixel graphics (HRES 2) sits 4 dots
* earlier than 128-pixel (HRES 0). Top half of the picture: HRES 2; bottom half: HRES 0 (same 512-dot width). Both halves
* show the same staircase (one CPU cycle a step every 3 lines, from the picture's top and from its middle). If the
* picture moves with /HS, the bottom staircase sits half a step (4 dots) left of the top one against the picture edge;
* if the picture stays put, the two line up. Photograph square-on; capture as for GRASTER.
* LOADM"GRASTER2":EXEC     Builds with lwasm or build.py. Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.

SCRN    equ     $4000           screen: CPU $4000-$57FF = physical $74000 (MMU slot 2, block $3A)

        org     $3000
start   orcc    #$50
        lds     #$2F00
        lda     #$6C            INIT0: native video, MMU, GIME IRQ (for SYNC), vector RAM, standard SCS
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
        lda     #$34            PIA0 interrupts off, flags cleared (they share /IRQ)
        sta     $FF01
        sta     $FF03
        lda     $FF00
        lda     $FF02
        ldx     #SCRN           clear the screen: every pixel palette 0
        clra
cls     sta     ,x+
        cmpx    #SCRN+6144
        bne     cls
        lda     #$80            graphics, one line per row
        sta     $FF98
        lda     #$08            192 lines, 32 bytes a row (256 pixels), 2 colours
        sta     $FF99
        clra
        sta     $FF9A           border black
        sta     $FF9B
        sta     $FF9C
        sta     $FF9E
        sta     $FF9F
        lda     #$E8            screen at physical $74000
        sta     $FF9D
        lda     #$09
        sta     $FFB0
        sta     $FFD9           1.79 MHz
        lda     #$18            HBORD + VBORD (masked: SYNC only)
        sta     $FF92
        lda     $FF92
        ldu     #table
loop    sync                    wake on the next HBORD or VBORD
        lda     $FF92
        bita    #$08
        bne     vb
        ldb     #$09            palette 0 blue, in the border
        stb     $FFB0
        jsr     [,u++]          wait this line's t cycles
        lda     #$3F            palette 0 white: the boundary
        sta     $FFB0
        leay    -1,y
        bne     loop
        clr     $FF99           picture middle: HRES 0 (128 pixels) for the bottom half
        bra     loop
vb      ldu     #table          VBORD: restart the staircase, HRES 2 (256 pixels) for the top half
        ldy     #167
        lda     #$08
        sta     $FF99
        bra     loop

* delay sleds: entering k NOPs before the end gives 2k cycles (sE) or 2k+3 (sO); then RTS
sE
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
sEr     rts
sO      nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
sOb     brn     sOb
        rts

* per raster line after VBORD (picture from line 71): t = 4 + ((picture line mod 96) / 3) cycles; even t -> sEr - t/2,
* odd -> sOb - (t-3)/2
table
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sOb-1
        fdb     sOb-1
        fdb     sOb-1
        fdb     sEr-3
        fdb     sEr-3
        fdb     sEr-3
        fdb     sOb-2
        fdb     sOb-2
        fdb     sOb-2
        fdb     sEr-4
        fdb     sEr-4
        fdb     sEr-4
        fdb     sOb-3
        fdb     sOb-3
        fdb     sOb-3
        fdb     sEr-5
        fdb     sEr-5
        fdb     sEr-5
        fdb     sOb-4
        fdb     sOb-4
        fdb     sOb-4
        fdb     sEr-6
        fdb     sEr-6
        fdb     sEr-6
        fdb     sOb-5
        fdb     sOb-5
        fdb     sOb-5
        fdb     sEr-7
        fdb     sEr-7
        fdb     sEr-7
        fdb     sOb-6
        fdb     sOb-6
        fdb     sOb-6
        fdb     sEr-8
        fdb     sEr-8
        fdb     sEr-8
        fdb     sOb-7
        fdb     sOb-7
        fdb     sOb-7
        fdb     sEr-9
        fdb     sEr-9
        fdb     sEr-9
        fdb     sOb-8
        fdb     sOb-8
        fdb     sOb-8
        fdb     sEr-10
        fdb     sEr-10
        fdb     sEr-10
        fdb     sOb-9
        fdb     sOb-9
        fdb     sOb-9
        fdb     sEr-11
        fdb     sEr-11
        fdb     sEr-11
        fdb     sOb-10
        fdb     sOb-10
        fdb     sOb-10
        fdb     sEr-12
        fdb     sEr-12
        fdb     sEr-12
        fdb     sOb-11
        fdb     sOb-11
        fdb     sOb-11
        fdb     sEr-13
        fdb     sEr-13
        fdb     sEr-13
        fdb     sOb-12
        fdb     sOb-12
        fdb     sOb-12
        fdb     sEr-14
        fdb     sEr-14
        fdb     sEr-14
        fdb     sOb-13
        fdb     sOb-13
        fdb     sOb-13
        fdb     sEr-15
        fdb     sEr-15
        fdb     sEr-15
        fdb     sOb-14
        fdb     sOb-14
        fdb     sOb-14
        fdb     sEr-16
        fdb     sEr-16
        fdb     sEr-16
        fdb     sOb-15
        fdb     sOb-15
        fdb     sOb-15
        fdb     sEr-17
        fdb     sEr-17
        fdb     sEr-17
        fdb     sOb-16
        fdb     sOb-16
        fdb     sOb-16
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sOb-1
        fdb     sOb-1
        fdb     sOb-1
        fdb     sEr-3
        fdb     sEr-3
        fdb     sEr-3
        fdb     sOb-2
        fdb     sOb-2
        fdb     sOb-2
        fdb     sEr-4
        fdb     sEr-4
        fdb     sEr-4
        fdb     sOb-3
        fdb     sOb-3
        fdb     sOb-3
        fdb     sEr-5
        fdb     sEr-5
        fdb     sEr-5
        fdb     sOb-4
        fdb     sOb-4
        fdb     sOb-4
        fdb     sEr-6
        fdb     sEr-6
        fdb     sEr-6
        fdb     sOb-5
        fdb     sOb-5
        fdb     sOb-5
        fdb     sEr-7
        fdb     sEr-7
        fdb     sEr-7
        fdb     sOb-6
        fdb     sOb-6
        fdb     sOb-6
        fdb     sEr-8
        fdb     sEr-8
        fdb     sEr-8
        fdb     sOb-7
        fdb     sOb-7
        fdb     sOb-7
        fdb     sEr-9
        fdb     sEr-9
        fdb     sEr-9
        fdb     sOb-8
        fdb     sOb-8
        fdb     sOb-8
        fdb     sEr-10
        fdb     sEr-10
        fdb     sEr-10
        fdb     sOb-9
        fdb     sOb-9
        fdb     sOb-9
        fdb     sEr-11
        fdb     sEr-11
        fdb     sEr-11
        fdb     sOb-10
        fdb     sOb-10
        fdb     sOb-10
        fdb     sEr-12
        fdb     sEr-12
        fdb     sEr-12
        fdb     sOb-11
        fdb     sOb-11
        fdb     sOb-11
        fdb     sEr-13
        fdb     sEr-13
        fdb     sEr-13
        fdb     sOb-12
        fdb     sOb-12
        fdb     sOb-12
        fdb     sEr-14
        fdb     sEr-14
        fdb     sEr-14
        fdb     sOb-13
        fdb     sOb-13
        fdb     sOb-13
        fdb     sEr-15
        fdb     sEr-15
        fdb     sEr-15
        fdb     sOb-14
        fdb     sOb-14
        fdb     sOb-14
        fdb     sEr-16
        fdb     sEr-16
        fdb     sEr-16
        fdb     sOb-15
        fdb     sOb-15
        fdb     sOb-15
        fdb     sEr-17
        fdb     sEr-17
        fdb     sEr-17
        fdb     sOb-16
        fdb     sOb-16
        fdb     sOb-16
        fdb     sEr-2
        fdb     sEr-2
        fdb     sEr-2
        fdb     sOb-1
        fdb     sOb-1
        fdb     sOb-1
        fdb     sEr-3
        fdb     sEr-3
        fdb     sEr-3
        fdb     sOb-2
        fdb     sOb-2
        fdb     sOb-2
        fdb     sEr-4
        fdb     sEr-4
        fdb     sEr-4
        fdb     sOb-3
        fdb     sOb-3
        end     start
