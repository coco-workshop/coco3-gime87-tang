* GPARITY: still screens to compare a GIME87's picture with our core's, one photo each
* A title card with the screen's number shows for about a second, then the screen itself. Any key: next (after 16, back to 1).
*   1  40-column text, cells in two background colours: where the letter sits in its cell
*   2  32-column CoCo text, normal and inverse letters by turns: the same
*   3  all 128 characters, 16 to a row, each in a coloured cell
*   4-7  underline (left half of the screen) with 8, 9, 10 and 11 lines per row: which line, and how wide
*   8  semigraphics 4 with changed palettes: colour 0-7 down, the 16 shapes across. Do the blocks use the palette?
*   9  32-byte graphics rows, start address a multiple of 32. Each 256-byte page is one colour, a row is 2 lines
*  10  the same, start address 24 bytes further on. Equal bands as in 9, or bands of unequal height?
*  11  CoCo graphics, 4 colours: SAM V = 6, GM = 6 (PMODE 3), for reference
*  12  SAM V = 5, GM = 6: the two do not belong together. Row length and height?
*  13  SAM V = 3, GM = 4: the same question
*  14  SAM V = 3, GM = 3 (PMODE 0): a box of 96 rows with a line every 16 rows
*  15  SAM V = 5, GM = 5 (PMODE 2): a box of 192 rows with a line every 16 rows
*  16  160-byte rows in 2 colours: which bits of a byte show
* Screens 11 to 13, memory in 16-byte pieces: the first 96 are colours 0 and 1 by turns, the next 96 are 2 and 3, the rest 1
* and 2. 32-byte rows show the two colours side by side, 16-byte rows as stripes; how far down each pair reaches gives the
* row height.
* LOADM"GPARITY":EXEC     0.89 MHz, set here. Runs until reset. Builds with lwasm or build.py.
* Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.

STEP    equ     $2F80           pointer into steps
ROW     equ     $2F82
COL     equ     $2F83
CNT     equ     $2F84           16 bits
PIECE   equ     $2F86           16 bits
CARD    equ     $2800           title card, 40 x 24 plain text (physical $72800)
BUF     equ     $4000           picture (physical $74000), up to $7FFF
BUFEND  equ     $8000

        org     $3000
start   orcc    #$50
        lds     #$2F00
        sta     $FFD8           0.89 MHz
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
        lda     #$4C            native video, MMU on, no GIME interrupts, vector RAM, standard SCS
        sta     $FF90
        lda     #$34            PIA interrupts off
        sta     $FF01
        sta     $FF03
        sta     $FF21
        lda     #$30            PIA1 B: bits 3-7 outputs
        sta     $FF23
        lda     #$F8
        sta     $FF22
        lda     #$34
        sta     $FF23
        ldx     #$FFC6          SAM F = $20: CoCo screens at $4000
        ldb     #7
samf    sta     ,x++
        decb
        bne     samf
        sta     $FFD1
again   ldx     #steps
next    stx     STEP
        jsr     card
        jsr     clear
        ldx     STEP
        jsr     [2,x]           fill the picture
        ldx     #0              the rest of the second
wait1   leax    -1,x
        bne     wait1
        ldx     STEP
        ldy     14,x            palettes
        ldu     #$FFB0
pal     lda     ,y+
        sta     ,u+
        cmpu    #$FFC0
        bne     pal
        lda     5,x
        sta     $FF98
        lda     6,x
        sta     $FF99
        lda     7,x
        sta     $FF9A
        lda     8,x
        sta     $FF9C
        lda     9,x
        sta     $FF9D
        lda     10,x
        sta     $FF9E
        lda     12,x
        sta     $FF22
        lda     11,x
        ldy     #$FFC0          SAM V bits: even address clears, odd sets
        ldb     #3
samv    lsra
        bcs     samv1
        sta     ,y
        bra     samv2
samv1   sta     1,y
samv2   leay    2,y
        decb
        bne     samv
        lda     4,x
        sta     $FF90
        jsr     waitkey
        ldx     STEP
        leax    16,x
        cmpx    #stepend
        bne     next
        bra     again

* title card: number, name and "any key" on a 40-column screen
card    ldx     #CARD
        lda     #$20
card1   sta     ,x+
        cmpx    #CARD+960
        bne     card1
        ldy     #tnum
        ldx     #CARD+8*40+10
        bsr     str
        ldu     STEP
        lda     ,u              number, BCD
        lsra
        lsra
        lsra
        lsra
        beq     card2
        adda    #$30
        sta     ,x+
card2   lda     ,u
        anda    #$0F
        adda    #$30
        sta     ,x
        ldy     STEP
        ldy     tabname,y
        ldx     #CARD+11*40+2
        bsr     str
        lda     #$4C
        sta     $FF90
        clra
        sta     $FF9C
        sta     $FF9E
        sta     $FF9F
        sta     $FFB0
        sta     $FF9A
        lda     #$3F
        sta     $FFB1
        lda     #$E5
        sta     $FF9D
        lda     #$03
        sta     $FF98
        lda     #$04            40 columns, no attributes
        sta     $FF99
        rts
str     lda     ,y+
        beq     str1
        sta     ,x+
        bra     str
str1    rts

clear   ldx     #BUF
        ldd     #0
clear1  std     ,x++
        cmpx    #BUFEND
        bne     clear1
        rts

* wait for all keys up, then a key down, then a short delay
waitkey clr     $FF02
rel     lda     $FF00
        anda    #$7F
        cmpa    #$7F
        bne     rel
        ldx     #$2000
dly     leax    -1,x
        bne     dly
press   lda     $FF00
        anda    #$7F
        cmpa    #$7F
        beq     press
        rts

* --- pictures ---
* A = 0 or 1: the cell's place on the checkerboard
check   lda     ROW
        eora    COL
        anda    #1
        rts

* 1: 24 rows of 40, one letter a row
fpos    ldx     #BUF
        clr     ROW
fpos1   clr     COL
fpos2   ldb     ROW
        andb    #7
        ldy     #letters
        ldb     b,y
        stb     ,x+
        bsr     check
        sta     ,x+
        inc     COL
        lda     COL
        cmpa    #40
        bne     fpos2
        inc     ROW
        lda     ROW
        cmpa    #24
        bne     fpos1
        rts
letters fcc     "HM#EWX_I"

* 2: 16 rows of 32, letters A to P, normal and inverse by turns
fvdg    ldx     #BUF
        clr     ROW
fvdg1   clr     COL
fvdg2   bsr     check
        ldb     #$40
        mul                     B = 0 or $40
        addb    ROW
        incb
        stb     ,x+
        inc     COL
        lda     COL
        cmpa    #32
        bne     fvdg2
        inc     ROW
        lda     ROW
        cmpa    #16
        bne     fvdg1
        rts

* 3: character r*16+c at column 2c, row 2r+4; the gaps are black
fchr    ldx     #BUF
        ldd     #$2002
fchr0   std     ,x++
        cmpx    #BUF+24*64
        bne     fchr0
        ldx     #BUF+4*64
        clrb
fchr1   stb     ,x+
        clr     ,x+
        leax    2,x
        incb
        bmi     fchr3
        bitb    #15
        bne     fchr1
        leax    64,x
        bra     fchr1
fchr3   rts

* 4-7: letters on the checkerboard, underlined in columns 0-19
fund    ldx     #BUF
        clr     ROW
fund1   clr     COL
fund2   ldb     #'H
        lda     COL
        bita    #2
        beq     fund3
        ldb     #'g
fund3   stb     ,x+
        jsr     check
        ldb     COL
        cmpb    #20
        bhs     fund4
        ora     #$40
fund4   sta     ,x+
        inc     COL
        lda     COL
        cmpa    #40
        bne     fund2
        inc     ROW
        lda     ROW
        cmpa    #24
        bne     fund1
        rts

* 8: two rows a colour, two columns a shape
fsem    ldx     #BUF
        clr     ROW
fsem1   clr     COL
fsem2   lda     ROW
        lsra
        ldb     #16
        mul
        lda     COL
        lsra
        sta     CNT
        orb     CNT
        orb     #$80
        stb     ,x+
        inc     COL
        lda     COL
        cmpa    #32
        bne     fsem2
        inc     ROW
        lda     ROW
        cmpa    #16
        bne     fsem1
        rts

* 9, 10: page p filled with colour p mod 16
fpage   ldx     #BUF
        clra
fpage1  clrb
fpage2  sta     ,x+
        decb
        bne     fpage2
        adda    #$11
        bcc     fpage3
        clra
fpage3  cmpx    #BUFEND
        bne     fpage1
        rts

* 11-13: 16-byte pieces, 384 of them (6 KB)
fpce    ldx     #BUF
        ldd     #0
fpce1   std     PIECE
        ldy     #pce
        cmpd    #96
        blo     fpce2
        leay    2,y
        cmpd    #192
        blo     fpce2
        leay    2,y
fpce2   andb    #1
        lda     b,y
        ldb     #16
fpce3   sta     ,x+
        decb
        bne     fpce3
        ldd     PIECE
        addd    #1
        cmpd    #384
        bne     fpce1
        rts
pce     fcb     $00,$55,$AA,$FF,$55,$AA

* 14, 15: a box of 96 or 192 rows of 16 bytes
fbox96  lda     #96
        bra     fbox
fbox192 lda     #192
fbox    sta     CNT
        deca
        sta     CNT+1           the last row
        ldx     #BUF
        clr     ROW
fbox1   lda     ROW
        cmpa    CNT+1
        beq     fbox2
        bita    #15
        beq     fbox2
        lda     #$80
        sta     ,x
        lda     #$01
        sta     15,x
        leax    16,x
        bra     fbox4
fbox2   ldd     #$FF10
fbox3   sta     ,x+
        decb
        bne     fbox3
fbox4   inc     ROW
        lda     ROW
        cmpa    CNT
        bne     fbox1
        rts

* 16: 96 rows of 160 bytes, 8 bands of 12: four bytes repeated 40 times
f160    ldx     #BUF
        ldy     #band
f1601   lda     #12
        sta     ROW
f1602   lda     #40
        sta     COL
f1603   ldd     ,y
        std     ,x++
        ldd     2,y
        std     ,x++
        dec     COL
        bne     f1603
        dec     ROW
        bne     f1602
        leay    4,y
        cmpy    #bandend
        bne     f1601
        rts
band    fcb     $FF,$FF,$00,$00
        fcb     $80,$00,$00,$00
        fcb     $40,$00,$00,$00
        fcb     $20,$00,$00,$00
        fcb     $10,$00,$00,$00
        fcb     $0F,$00,$00,$00
        fcb     $00,$FF,$00,$00
        fcb     $F0,$00,$00,$00
bandend

* palettes. Text: 0 dim blue, 1 dim red, 2 black, 8 white
ptext   fcb     $08,$20,$00,$00,$00,$00,$00,$00,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F
* CoCo: 0-7 yellow red cyan blue white green magenta orange, 8 dim blue, 9 yellow, 12 black, 13 white
pcoco   fcb     $36,$24,$1B,$09,$3F,$12,$2D,$26,$08,$36,$08,$3F,$00,$3F,$00,$3F
* sixteen different colours
ppage   fcb     $3F,$24,$12,$09,$36,$1B,$2D,$26,$38,$20,$10,$08,$30,$18,$28,$07

* +0 number (BCD), +1 unused, +2 fill, +4 $FF90, +5 $FF98, +6 $FF99, +7 $FF9A, +8 $FF9C, +9 $FF9D, +10 $FF9E, +11 SAM V,
* +12 $FF22, +13 unused, +14 palettes. The names are in a table of the same shape, tabname bytes further on.
S       macro
        fcb     \1,0
        fdb     \2
        fcb     \3,\4,\5,\6,\7,\8,\9,0,0,0
        fdb     ptext
        endm
C       macro
        fcb     \1,0
        fdb     \2
        fcb     $CC,0,0,0,$0F,$E0,0,\3,\4,0
        fdb     pcoco
        endm
steps   S       $01,fpos,$4C,$03,$05,$12,0,$E8,0
        C       $02,fvdg,0,$00
        S       $03,fchr,$4C,$03,$01,$12,0,$E8,0
        S       $04,fund,$4C,$03,$05,$12,0,$E8,0
        S       $05,fund,$4C,$04,$05,$12,0,$E8,0
        S       $06,fund,$4C,$05,$05,$12,0,$E8,0
        S       $07,fund,$4C,$06,$05,$12,0,$E8,0
        C       $08,fsem,0,$00
        fcb     $09,0
        fdb     fpage
        fcb     $4C,$82,$0A,$00,0,$E8,0,0,0,0
        fdb     ppage
        fcb     $10,0
        fdb     fpage
        fcb     $4C,$82,$0A,$00,0,$E8,3,0,0,0
        fdb     ppage
        C       $11,fpce,6,$E0
        C       $12,fpce,5,$E0
        C       $13,fpce,3,$C0
        C       $14,fbox96,3,$B0
        C       $15,fbox192,5,$D0
        fcb     $16,0
        fdb     f160
        fcb     $4C,$82,$1C,$12,0,$E8,0,0,0,0
        fdb     ptext160
stepend
tabname equ     *-steps
N       macro
        fdb     \1
        rmb     14
        endm
        N       n1
        N       n2
        N       n3
        N       n4
        N       n5
        N       n6
        N       n7
        N       n8
        N       n9
        N       n10
        N       n11
        N       n12
        N       n13
        N       n14
        N       n15
        N       n16
* 0 black, 1 white
ptext160 fcb    $00,$3F,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

tnum    fcc     "GPARITY SCREEN "
        fcb     0
n1      fcc     "LETTER POSITION, 40 COLUMNS"
        fcb     0
n2      fcc     "LETTER POSITION, COCO TEXT"
        fcb     0
n3      fcc     "ALL 128 CHARACTERS"
        fcb     0
n4      fcc     "UNDERLINE, 8 LINES PER ROW"
        fcb     0
n5      fcc     "UNDERLINE, 9 LINES PER ROW"
        fcb     0
n6      fcc     "UNDERLINE, 10 LINES PER ROW"
        fcb     0
n7      fcc     "UNDERLINE, 11 LINES PER ROW"
        fcb     0
n8      fcc     "SEMIGRAPHICS, CHANGED PALETTE"
        fcb     0
n9      fcc     "32-BYTE ROWS, START +0"
        fcb     0
n10     fcc     "32-BYTE ROWS, START +24"
        fcb     0
n11     fcc     "COCO GRAPHICS V=6 GM=6 (REFERENCE)"
        fcb     0
n12     fcc     "COCO GRAPHICS V=5 GM=6"
        fcb     0
n13     fcc     "COCO GRAPHICS V=3 GM=4"
        fcb     0
n14     fcc     "PMODE 0"
        fcb     0
n15     fcc     "PMODE 2"
        fcb     0
n16     fcc     "160-BYTE ROWS, 2 COLOURS"
        fcb     0
        end     start
