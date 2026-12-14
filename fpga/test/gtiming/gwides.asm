* GWIDES: GWIDE at 0.89 MHz (slowgen.py). HBORD/VBORD in the video modes GTIMING's width pass left out, and 50 Hz (requirement 8; analyser + photo)
* Same clips as GTIMING (E, Q, R/W, /IRQ, /HS, /FS, markers A and B; fpga/test/gtiming/README.md).
* LOADM"GWIDES":EXEC   - runs in rounds forever; press reset to leave.
* Each round, at 0.89 MHz, for each of 17 settings: marker B pulses N times (N = the setting number, marker A low),
* then 64 HBORD + 2 VBORD with marker A high (for the analyser), then HBORD counted over 10 frames (VBORD to VBORD,
* shown on screen in hex; 263 lines a frame gives $0A46, 313 gives $0C3A; 0FFF = no VBORD, stopped after 4095 lines).
*  1  native graphics HRES 000 (reference, measured before: HBORD 160 dots before /HS)
*  2-5  native graphics HRES 010, 011, 110, 111          (hr1 = 1: not in GTIMING's width pass)
*  6-9  native text HRES 010, 011, 110, 111, no attributes
*  10-12 CoCo mode (VDG text), $FF99 HRES 000 (BASIC), 001, 101 (hr0 = 1: not measured before)
*  13-16 native graphics HRES 000 at 50 Hz ($FF98 bit 3), $FF99 LPF 0, 1, 2, 3
*  17 CoCo mode with $FF98 bit 3 set (does the 50 Hz bit act in CoCo mode?)
* Native settings use 1 line per row, 2 colours, 192 lines unless stated. After each round the CoCo text screen shows
* the counts (P01 to P17) for about 10 s at 0.89 MHz: photograph it then.
* Interrupts stay masked (ORCC #$50); the CPU only polls $FF92. Waits give up after about 0.7 s.
* Builds with lwasm or build.py. Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.

CNTS    equ     $2F00           17 counts, 16 bit
IDX     equ     $2F30           setting index 0-16
RND     equ     $2F31
TPTR    equ     $2F32           table pointer
CPTR    equ     $2F34           count pointer
TMPC    equ     $2F36           count
RB      equ     $2F38           screen row address
SCREEN  equ     $0400

        org     $3000
start   orcc    #$50            interrupts off
        lds     #$2F00
* GIME: CoCo-compatible video, MMU on, GIME IRQ on, FIRQ off, vector RAM, standard SCS
        lda     #$EC
        sta     $FF90
        clra
        sta     $FF91           task 0, timer on the line clock
        sta     $FF92
        sta     $FF93
        sta     $FF94
        sta     $FF95
        sta     $FF98
        sta     $FF99
        sta     $FF9A
        sta     $FF9B
        sta     $FF9E
        sta     $FF9F
        lda     #$0F            $FF9C and $FF9D as BASIC sets them (its table at $C22E):
        sta     $FF9C           vertical scroll $0F, and the CoCo-mode screen in the
        lda     #$E0            top 64K ($70000), where SAM $0400 points
        sta     $FF9D
* MMU: both tasks map $38-$3F, as BASIC does
        ldx     #$FFA0
        ldb     #16
        lda     #$38
mmu     sta     ,x+
        inca
        cmpa    #$40
        bne     mmu2
        lda     #$38
mmu2    decb
        bne     mmu
* SAM: text mode, display at $0400
        sta     $FFC0
        sta     $FFC2
        sta     $FFC4
        sta     $FFC6
        sta     $FFC9
        sta     $FFCA
        sta     $FFCC
        sta     $FFCE
        sta     $FFD0
        sta     $FFD2
* PIA0: interrupts off and flags cleared. Its IRQA/IRQB share the CPU's /IRQ line with the GIME,
* and BASIC leaves the field-sync interrupt on, which would hold /IRQ low and hide the GIME's.
        lda     #$34            data register, CA2/CB2 out low, CA1/CB1 interrupts off
        sta     $FF01
        sta     $FF03
        lda     $FF00           clear the HS and FS flags
        lda     $FF02
* PIA1: port A bits 7-1 out (DAC: markers), port B bits 7-3 out (VDG text, sound off)
        lda     #$30
        sta     $FF21
        lda     #$FE
        sta     $FF20
        lda     #$34
        sta     $FF21
        lda     #$02
        sta     $FF20
        lda     #$30
        sta     $FF23
        lda     #$F8
        sta     $FF22
        lda     #$34
        sta     $FF23
        clra
        sta     $FF22
        clr     RND
round   sta     $FFD8           0.89 MHz
        clr     IDX
        ldx     #table
        stx     TPTR
        ldx     #CNTS
        stx     CPTR
pass    ldx     TPTR
        lda     ,x+             $FF90
        sta     $FF90
        lda     ,x+             $FF98
        sta     $FF98
        lda     ,x+             $FF99
        sta     $FF99
        stx     TPTR
        lda     #$E0            screen at $70400 (native) / the CoCo screen as BASIC
        sta     $FF9D
        clr     $FF9E
        ldb     IDX             marker B: IDX+1 pulses, marker A low
        incb
pmb     lda     #$42
        sta     $FF20
        lda     #$02
        sta     $FF20
        decb
        bne     pmb
        lda     #$82            marker A high: 64 HBORD then 2 VBORD
        sta     $FF20
        lda     #$10
        sta     $FF92
        lda     $FF92
        ldb     #64
        jsr     wait
        lda     #$08
        sta     $FF92
        lda     $FF92
        ldb     #2
        jsr     wait
        lda     #$02            marker A low
        sta     $FF20
        lda     #$18            count HBORD over 10 frames, VBORD to VBORD
        sta     $FF92
        lda     $FF92
        ldy     #0
csync   lda     $FF92
        bita    #$08
        bne     csok
        leay    -1,y
        bne     csync
csok    ldx     #0
        ldb     #10
ccnt    lda     $FF92
        beq     ccnt
        bita    #$10
        beq     ccnt1
        leax    1,x
        cmpx    #$0FFF
        beq     cdone
ccnt1   bita    #$08
        beq     ccnt
        decb
        bne     ccnt
cdone   stx     TMPC
        ldx     CPTR
        lda     TMPC
        sta     ,x+
        lda     TMPC+1
        sta     ,x+
        stx     CPTR
        clr     $FF92
        inc     IDX
        lda     IDX
        cmpa    #17
        beq     results
        jmp     pass
* results on the CoCo text screen, then hold about 3 s at 0.89 MHz
results lda     #$EC
        sta     $FF90
        clr     $FF98
        clr     $FF99
        lda     #$E0
        sta     $FF9D
        clr     $FF9E
        sta     $FFD8           0.89 MHz
        inc     RND
        ldx     #SCREEN
        lda     #$60
cls     sta     ,x+
        cmpx    #SCREEN+512
        bne     cls
        ldx     #SCREEN
        ldu     #title
        jsr     prstr
        ldx     #SCREEN+27
        lda     RND
        jsr     phex
        ldx     #SCREEN+64
        stx     RB
        ldy     #CNTS
        clr     IDX
show    ldx     RB              even settings at column 0, odd at column 16 of the same row
        lda     IDX
        bita    #1
        beq     show1
        leax    15,x
        leax    1,x
show1   ldu     #lp
        jsr     prstr
        lda     IDX
        inca
        jsr     pdec2
        leax    1,x
        lda     ,y+
        jsr     phex
        lda     ,y+
        jsr     phex
        lda     IDX
        bita    #1
        beq     show2
        ldx     RB              next row
        leax    15,x
        leax    15,x
        leax    2,x
        stx     RB
show2   inc     IDX
        lda     IDX
        cmpa    #17
        bne     show
        lda     #$08            hold: 600 VBORD (10 s at 60 Hz)
        sta     $FF92
        lda     $FF92
        ldx     #600
hold    lda     $FF92
        bita    #$08
        beq     hold
        leax    -1,x
        bne     hold
        clr     $FF92
        jmp     round

* print A (0-99) as two decimal digits at X
pdec2   ldb     #$70
pd1     cmpa    #10
        blo     pd2
        adda    #246            minus 10
        incb
        bra     pd1
pd2     adda    #$70
        stb     ,x+
        sta     ,x+
        rts

wait    ldy     #0
wait1   lda     $FF92
        bne     wait2
        leay    -1,y
        bne     wait1
        rts
wait2   lda     #$C2
        sta     $FF20
        lda     #$82
        sta     $FF20
        decb
        bne     wait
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

title   fcc     "GWIDES (HEX COUNTS)  ROUND"
        fcb     0
lp      fcc     "P"
        fcb     0

* $FF90, $FF98, $FF99 for settings 1-17
table   fcb     $6C,$80,$00
        fcb     $6C,$80,$08
        fcb     $6C,$80,$0C
        fcb     $6C,$80,$18
        fcb     $6C,$80,$1C
        fcb     $6C,$00,$08
        fcb     $6C,$00,$0C
        fcb     $6C,$00,$18
        fcb     $6C,$00,$1C
        fcb     $EC,$00,$00
        fcb     $EC,$00,$04
        fcb     $EC,$00,$14
        fcb     $6C,$88,$00
        fcb     $6C,$88,$20
        fcb     $6C,$88,$40
        fcb     $6C,$88,$60
        fcb     $EC,$08,$00

        end     start
