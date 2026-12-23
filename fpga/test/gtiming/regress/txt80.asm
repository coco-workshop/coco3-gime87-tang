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
        ldx     #$FFB0          palette: 16 distinct entries
        lda     #$00
pal     sta     ,x+
        adda    #$05
        cmpx    #$FFC0
        bne     pal
        ldx     #SCRN
        ldb     #$20
fill    stb     ,x+
        incb
        lda     #$41            character, then attribute
        sta     -1,x
        stb     ,x+
        incb
        cmpx    #SCRN+3840
        bne     fill
        lda     #$03
        sta     $FF98
        lda     #$15
        sta     $FF99
        lda     #$12
        sta     $FF9A
        clra
        sta     $FF9B
        sta     $FF9C
        sta     $FF9E
        sta     $FF9F
        lda     #$E8
        sta     $FF9D
hang    bra     hang
        end     start
