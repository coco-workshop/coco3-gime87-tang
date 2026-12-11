* GRASTER: mid-line palette-change staircase (requirement 8 raster test)
* Native 256-pixel 2-colour graphics, 192 lines, every pixel palette 0. On every line: SYNC on HBORD, set palette 0 to
* blue while still in the border, wait t cycles, set it to white. The blue/white boundary is the pixel where the write
* took effect. t grows by one CPU cycle every 3 lines (4-61 cycles, then repeats), restarting at every VBORD, so the
* boundary steps right in a staircase: each step is one CPU cycle (8 dots = 4 pixels at 1.79 MHz).
* Photograph the screen square-on; compare the boundary pixel of each step with GIME-TANG (simulation, then HDMI).
* Odd delays use a NOP sled ending in BRN (3 cycles); even ones a plain NOP sled. Runs until reset.
* LOADM"GRASTER":EXEC     Builds with lwasm or build.py. Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.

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
        lda     #$88            graphics, one line per row, 50 Hz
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
        bra     loop
vb      ldu     #table          VBORD: restart the staircase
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

* per raster line after VBORD: t = 4 + ((line / 3) mod 58) cycles (the write lands from the picture's left edge to
* ~57 dots short of HBORD, leaving time to SYNC on it); even t -> sEr - t/2, odd -> sOb - (t-3)/2
table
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
        fdb     sEr-18
        fdb     sEr-18
        fdb     sEr-18
        fdb     sOb-17
        fdb     sOb-17
        fdb     sOb-17
        fdb     sEr-19
        fdb     sEr-19
        fdb     sEr-19
        fdb     sOb-18
        fdb     sOb-18
        fdb     sOb-18
        fdb     sEr-20
        fdb     sEr-20
        fdb     sEr-20
        fdb     sOb-19
        fdb     sOb-19
        fdb     sOb-19
        fdb     sEr-21
        fdb     sEr-21
        fdb     sEr-21
        fdb     sOb-20
        fdb     sOb-20
        fdb     sOb-20
        fdb     sEr-22
        fdb     sEr-22
        fdb     sEr-22
        fdb     sOb-21
        fdb     sOb-21
        fdb     sOb-21
        fdb     sEr-23
        fdb     sEr-23
        fdb     sEr-23
        fdb     sOb-22
        fdb     sOb-22
        fdb     sOb-22
        fdb     sEr-24
        fdb     sEr-24
        fdb     sEr-24
        fdb     sOb-23
        fdb     sOb-23
        fdb     sOb-23
        fdb     sEr-25
        fdb     sEr-25
        fdb     sEr-25
        fdb     sOb-24
        fdb     sOb-24
        fdb     sOb-24
        fdb     sEr-26
        fdb     sEr-26
        fdb     sEr-26
        fdb     sOb-25
        fdb     sOb-25
        fdb     sOb-25
        fdb     sEr-27
        fdb     sEr-27
        fdb     sEr-27
        fdb     sOb-26
        fdb     sOb-26
        fdb     sOb-26
        fdb     sEr-28
        fdb     sEr-28
        fdb     sEr-28
        fdb     sOb-27
        fdb     sOb-27
        fdb     sOb-27
        fdb     sEr-29
        fdb     sEr-29
        fdb     sEr-29
        fdb     sOb-28
        fdb     sOb-28
        fdb     sOb-28
        fdb     sEr-30
        fdb     sEr-30
        fdb     sEr-30
        fdb     sOb-29
        fdb     sOb-29
        fdb     sOb-29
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
        fdb     sEr-18
        fdb     sEr-18
        fdb     sEr-18
        fdb     sOb-17
        fdb     sOb-17
        fdb     sOb-17
        fdb     sEr-19
        fdb     sEr-19
        fdb     sEr-19
        fdb     sOb-18
        fdb     sOb-18
        fdb     sOb-18
        fdb     sEr-20
        fdb     sEr-20
        fdb     sEr-20
        fdb     sOb-19
        fdb     sOb-19
        fdb     sOb-19
        fdb     sEr-21
        fdb     sEr-21
        fdb     sEr-21
        fdb     sOb-20
        fdb     sOb-20
        fdb     sOb-20
        fdb     sEr-22
        fdb     sEr-22
        fdb     sEr-22
        fdb     sOb-21
        fdb     sOb-21
        fdb     sOb-21
        fdb     sEr-23
        fdb     sEr-23
        fdb     sEr-23
        fdb     sOb-22
        fdb     sOb-22
        fdb     sOb-22
        fdb     sEr-24
        fdb     sEr-24
        fdb     sEr-24
        fdb     sOb-23
        fdb     sOb-23
        fdb     sOb-23
        fdb     sEr-25
        fdb     sEr-25
        fdb     sEr-25
        fdb     sOb-24
        fdb     sOb-24
        fdb     sOb-24
        fdb     sEr-26
        fdb     sEr-26
        fdb     sEr-26
        fdb     sOb-25
        fdb     sOb-25
        fdb     sOb-25
        fdb     sEr-27
        fdb     sEr-27
        fdb     sEr-27
        fdb     sOb-26
        fdb     sOb-26
        fdb     sOb-26
        end     start
