* GSCR6: when $FF9F is taken in a line (requirement 8, scroll tests; photo only)
* Each text row writes $FF9F = 4 (shift 8 characters) one CPU cycle (8 dots at 1.79 MHz) later than the row
* above, after its HBORD; the line resets it to 0 well after its picture start. Row r writes about 106 - 8r
* dots before its first picture dot (r = 0 is GSCR3's timing, which a GIME87 takes; r = 12 is GSCR2's, which
* it does not). Shifted rows wrote before the GIME took $FF9F; the first unshifted row marks the take point.
* Native 40-column text, 8 lines a row, 24 rows; screen A at physical $74000 holds A-Z repeating byte by byte,
* screen B at $76000 holds 0-9. White on blue, black border. 1.79 MHz, interrupts masked. Reset to leave.
* LOADM"GSCR6":EXEC     Builds with lwasm or build.py. Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.

SCRA    equ     $4000           physical $74000 (MMU slot 2)
SCRB    equ     $6000           physical $76000 (MMU slot 3)
CNT     equ     $2F80
VEC     equ     $2F82           address of this line's write block (jmp [VEC])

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
        lda     #186            line count: lines then fall in 8-line bands matching the text rows
        sta     CNT
        ldx     #b0
        stx     VEC
loop    sync
        fcb     $6E,$9F,$2F,$82 jmp [VEC]: 8 cycles, the same for every row

b0      nop
        lda     #$04
        sta     $FF9F           row 0: written 17 cycles after the wake
        jmp     after
b1      brn     b1
        lda     #$04
        sta     $FF9F           row 1: written 18 cycles after the wake
        jmp     after
b2      nop
        nop
        lda     #$04
        sta     $FF9F           row 2: written 19 cycles after the wake
        jmp     after
b3      brn     b3
        nop
        lda     #$04
        sta     $FF9F           row 3: written 20 cycles after the wake
        jmp     after
b4      nop
        nop
        nop
        lda     #$04
        sta     $FF9F           row 4: written 21 cycles after the wake
        jmp     after
b5      brn     b5
        nop
        nop
        lda     #$04
        sta     $FF9F           row 5: written 22 cycles after the wake
        jmp     after
b6      nop
        nop
        nop
        nop
        lda     #$04
        sta     $FF9F           row 6: written 23 cycles after the wake
        jmp     after
b7      nop
        brn     b7
        nop
        nop
        lda     #$04
        sta     $FF9F           row 7: written 24 cycles after the wake
        jmp     after
b8      nop
        nop
        nop
        nop
        nop
        lda     #$04
        sta     $FF9F           row 8: written 25 cycles after the wake
        jmp     after
b9      nop
        nop
        brn     b9
        nop
        nop
        lda     #$04
        sta     $FF9F           row 9: written 26 cycles after the wake
        jmp     after
b10     nop
        nop
        nop
        nop
        nop
        nop
        lda     #$04
        sta     $FF9F           row 10: written 27 cycles after the wake
        jmp     after
b11     nop
        nop
        nop
        brn     b11
        nop
        nop
        lda     #$04
        sta     $FF9F           row 11: written 28 cycles after the wake
        jmp     after
b12     nop
        nop
        nop
        nop
        nop
        nop
        nop
        lda     #$04
        sta     $FF9F           row 12: written 29 cycles after the wake
        jmp     after
b13     nop
        nop
        nop
        nop
        brn     b13
        nop
        nop
        lda     #$04
        sta     $FF9F           row 13: written 30 cycles after the wake
        jmp     after
b14     nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        lda     #$04
        sta     $FF9F           row 14: written 31 cycles after the wake
        jmp     after
b15     nop
        nop
        nop
        nop
        nop
        brn     b15
        nop
        nop
        lda     #$04
        sta     $FF9F           row 15: written 32 cycles after the wake
        jmp     after
b16     nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        lda     #$04
        sta     $FF9F           row 16: written 33 cycles after the wake
        jmp     after
b17     nop
        nop
        nop
        nop
        nop
        nop
        brn     b17
        nop
        nop
        lda     #$04
        sta     $FF9F           row 17: written 34 cycles after the wake
        jmp     after
b18     nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        lda     #$04
        sta     $FF9F           row 18: written 35 cycles after the wake
        jmp     after
b19     nop
        nop
        nop
        nop
        nop
        nop
        nop
        brn     b19
        nop
        nop
        lda     #$04
        sta     $FF9F           row 19: written 36 cycles after the wake
        jmp     after
b20     nop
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
        lda     #$04
        sta     $FF9F           row 20: written 37 cycles after the wake
        jmp     after
b21     nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        brn     b21
        nop
        nop
        lda     #$04
        sta     $FF9F           row 21: written 38 cycles after the wake
        jmp     after
b22     nop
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
        lda     #$04
        sta     $FF9F           row 22: written 39 cycles after the wake
        jmp     after
b23     nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        brn     b23
        nop
        nop
        lda     #$04
        sta     $FF9F           row 23: written 40 cycles after the wake
        jmp     after
after   lda     $FF92           which edge woke us (reading clears it)
        bita    #$08
        beq     hb
        lda     #186            VBORD: restart the line count
        sta     CNT
        bra     look
hb      inc     CNT
look    lda     CNT
        lsra
        lsra
        lsra                    text row (8 lines)
        lsla
        ldx     #table
        fcb     $AE,$86         ldx a,x
        stx     VEC
        clr     $FF9F           0 again, long after this line's picture start
        jmp     loop
table   fdb     b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,b10,b11
        fdb     b12,b13,b14,b15,b16,b17,b18,b19,b20,b21,b22,b23
        fdb     b23,b23,b23,b23,b23,b23,b23,b23
        end     start
