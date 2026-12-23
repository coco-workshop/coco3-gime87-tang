* GSCR1: screen start ($FF9D) written mid-picture (requirement 8, scroll tests; photo only)
* Every VBORD sets screen A; the 171st HBORD after it (near picture line 100) sets screen B. A GIME that loads the
* screen start only in vertical blank shows A everywhere; one that takes it mid-frame shows B (digits) below a line.
* Native 40-column text, 8 lines a row, 24 rows; screen A at physical $74000 holds A-Z repeating byte by byte,
* screen B at $76000 holds 0-9. White on blue, black border. 1.79 MHz, interrupts masked. Reset to leave.
* LOADM"GSCR1":EXEC     Builds with lwasm or build.py. Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.

SCRA    equ     $4000           physical $74000 (MMU slot 2)
SCRB    equ     $6000           physical $76000 (MMU slot 3)
CNT     equ     $2F80

        org     $3000
start   orcc    #$50
        lds     #$2F00
        lda     #$6C            INIT0: native video, MMU, GIME IRQ (polled / SYNC only), vector RAM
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
        ldx     #SCRA           screen A: A-Z repeating
        lda     #$41
fa1     sta     ,x+
        inca
        cmpa    #$5B
        bne     fa2
        lda     #$41
fa2     cmpx    #SCRA+960
        bne     fa1
        ldx     #SCRB           screen B: 0-9 repeating
        lda     #$30
fb1     sta     ,x+
        inca
        cmpa    #$3A
        bne     fb2
        lda     #$30
fb2     cmpx    #SCRB+960
        bne     fb1
        lda     #$03            text, 8 lines a row
        sta     $FF98
        lda     #$04            192 lines, 40 columns, no attributes
        sta     $FF99
        clra
        sta     $FF9A
        sta     $FF9B
        sta     $FF9C
        sta     $FF9E
        lda     #$00
        sta     $FF9F
        lda     #$E8            screen A
        sta     $FF9D
        lda     #$09            palette 0 blue (background), 1 white (text)
        sta     $FFB0
        lda     #$3F
        sta     $FFB1
        sta     $FFD9           1.79 MHz
        lda     #$18            HBORD + VBORD (masked: SYNC only)
        sta     $FF92
        lda     $FF92
        clr     CNT
loop    sync
        lda     $FF92
        bita    #$08
        bne     vb
        dec     CNT
        bne     loop
        lda     #$EC            screen B
        sta     $FF9D
        bra     loop
vb
        lda     #$E8            screen A
        sta     $FF9D
        lda     #171
        sta     CNT
        bra     loop
        end     start
