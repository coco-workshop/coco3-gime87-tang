* GLPR: $FF98 LPR 111 ("infinite lines per row") in native graphics (photo of the screen; GIME87 reference)
* Native 256-pixel 2-colour graphics, 192 lines. Picture memory: row 0 is vertical bars (byte $F0: 4 white, 4 black
* pixels); rows 1-191 are horizontal bands, 8 rows white ($FF), 8 rows black ($00), starting black.
* The program alternates every 3 s (180 VBORDs), switching at VBORD:
*   LPR 000 (one line per row), border BLUE:  horizontal bands, with one line of bars at the top
*   LPR 111, border RED:                      if no row advance: vertical bars over the whole picture
* LOADM"GLPR":EXEC     Runs until reset. Builds with lwasm or build.py.
* Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.

RC      equ     $2F00           row counter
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
* row 0: vertical bars
        ldx     #SCRN
        lda     #$F0
r0      sta     ,x+
        cmpx    #SCRN+32
        bne     r0
* rows 1-191: bands of 8 rows, black first
        clr     RC              row counter (rows 1..191)
        ldy     #191
band    inc     RC
        lda     RC
        anda    #$08
        beq     bk
        lda     #$FF
bk      ldb     #32
bl      sta     ,x+
        decb
        bne     bl
        leay    -1,y
        bne     band
        lda     #$08            192 lines, 32 bytes a row (256 pixels), 2 colours
        sta     $FF99
        clra
        sta     $FF9B
        sta     $FF9C
        sta     $FF9E
        sta     $FF9F
        lda     #$E8            screen at physical $74000
        sta     $FF9D
        clra
        sta     $FFB0           palette 0 black
        lda     #$3F
        sta     $FFB1           palette 1 white
        sta     $FFD9           1.79 MHz
        lda     #$08            VBORD (masked: SYNC only)
        sta     $FF92
        lda     $FF92
loop    lda     #$80            graphics, LPR 000
        ldb     #$09            border blue
        jsr     phase
        lda     #$87            graphics, LPR 111
        ldb     #$24            border red
        jsr     phase
        jmp     loop

* wait for VBORD, then set $FF98 = A and border = B, and hold 180 VBORDs
phase   pshs    a
vw      sync
        lda     $FF92
        bita    #$08
        beq     vw
        puls    a
        sta     $FF98
        stb     $FF9A
        ldy     #180
hw      sync
        lda     $FF92
        bita    #$08
        beq     hw
        leay    -1,y
        bne     hw
        rts

        end     start
