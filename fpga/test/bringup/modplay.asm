* SPDX-License-Identifier: GPL-3.0-or-later
* Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
* MODPLAY: plays a MOD song of 4, 6 or 8 channels with GIME-TANG's sample player, for bring-up test T5 with SET=mod (t5_prep.py, which also makes modtab.asm).
* The song comes byte by byte from $FFE1, a port of the test machine: from the FPGA's own memory or from the Tang's flash chip. It is copied to $080000 and checked first.
* Everything musical happens in the timer's interrupt, one tick at a time; the loop below only draws. The sound itself needs no CPU: GIME-TANG reads the samples from RAM.
* Effects: 0-7, 9-D, E1, E2, E5, E6, E9-EE, F. Not: 8 and E8 (panning), E0 (filter), E3, E4, E7, EF. Vibrato and tremolo are always sines.
* S1: on to the next position. S2 (the machine's reset): from the start.
*
* CPU memory: $0000 variables, $1000 program, $4000 screen (page $3A), $6000-$9FFF the song for drawing, $A000-$DFFF the song for the interrupt
NEXT    equ     $FFE1           the song's next byte
READY   equ     $FFE2           not 0: there is one
SCR     equ     $4000           28 rows of 80 characters with attributes
RATES   equ     $5200           by period: rate for the player
NOTES   equ     $0900           by period: number of the note
PMAX    equ     1712
SONGPG  equ     $40             the song's first page
TABLE   equ     $0100           the sample player's table: 16 bytes a voice. Physical $070100
CH      equ     $0200           channels, 32 bytes each
SMP     equ     $0300           samples 0-31, 16 bytes each: flags, ft, vol, 0, 0, 0, page (2), place (2), length (3), loop (3)
POS     equ     $0500           128 positions
NPAL    equ     16
        setdp   0
* ---- direct page
        org     0
size    rmb     3               the song's, from its header
got     rmb     3               bytes read
sum     rmb     2
left    rmb     3
chs     rmb     1               channels
npos    rmb     1
npat    rmb     1
wpage   rmb     1
tmp     rmb     4
tmp2    rmb     4
* the interrupt's
tick    rmb     1
speed   rmb     1
tempo   rmb     1
pos     rmb     1
row     rmb     1
patofs  rmb     3               the pattern's place in the song
jump    rmb     1               1: go to npos1, nrow1 after this row
npos1   rmb     1
nrow1   rmb     1
pdel    rmb     1               rows to repeat
fresh   rmb     1               1: this tick is a row's first
starts  rmb     1
upds    rmb     1
chn     rmb     1
ibits   rmb     1               bit of this channel's voice
iper    rmb     2
ivol    rmb     1
iptr    rmb     2
itmp    rmb     4
loopto  rmb     1               pattern loop: row, $FF none
skip    rmb     1               S1 was pressed
seen    rmb     1               changes with every row
vlate   rmb     1
* the drawing's
drawn   rmb     1
held    rmb     1
attr    rmb     1
dcnt    rmb     1
drow    rmb     1
dpat    rmb     1
dptr    rmb     2
dscr    rmb     2
barw    rmb     1
* ---- a channel
PER     equ     0               period, before vibrato and arpeggio. 0: nothing played yet
TGT     equ     2               tone portamento's aim
INS     equ     4
FT      equ     5
VOL     equ     6
CMD     equ     7
PAR     equ     8
PSPD    equ     9
VSPD    equ     10
VDEP    equ     11
VPOS    equ     12
TSPD    equ     13
TDEP    equ     14
TPOS    equ     15
OFFS    equ     16
LROW    equ     17
LCNT    equ     18
NIDX    equ     19
DPER    equ     20              note of a delayed start
ALT     equ     22              0 or 4: up to four channels use two voices each, so that the old sound fades under the new one
ON      equ     23              1: start at this tick
SHOWN   equ     24              note shown, $FF none
BAR     equ     25              the level bar
HIT     equ     26
NINS    equ     27              sample of the sound that plays

        org     $1000
start   orcc    #$50
        lds     #$08F0
        clra
        tfr     a,dp
        sta     $FFDF           RAM everywhere
        sta     $FFD9
        lda     #$4C
        sta     $FF90
        ldx     #$0000
cl1     clr     ,x+
        cmpx    #$0900
        bne     cl1
        lda     #$3A
        sta     $FFA2
* colours, and the screen: enhanced modes, enhanced font, the sample player
        ldx     #pal
        ldy     #$FFB0
cl2     lda     ,x+
        sta     ,y+
        cmpy    #$FFC0
        bne     cl2
        clr     $FF9A
        ldx     #SCR
        ldd     #$2000
cl3     std     ,x++
        cmpx    #SCR+29*160
        bne     cl3
        lda     $FF8A
        ldd     #$4754
        sta     $FF8A
        stb     $FF8A
        ldd     #$0405          devices: PCM. Enhanced modes, font
        std     $FF89
        ldd     #$0375
        std     $FF98
        clr     $FF9C
        ldd     #$E800
        std     $FF9D           $74000
        clr     $FF9F
        ldx     #$FF01          PIAs: no interrupts, data registers
        lda     #$34
        sta     $FF01
        sta     $FF03
        ldy     #tx0
        lbsr    texts
        lbsr    tables
        lbsr    load
        lbsr    setup
* ---- the drawing loop: one round a frame
main    tst     $FF03
        bpl     main
        lda     $FF02
        lbsr    bars
        lda     seen
        cmpa    drawn
        beq     mn1
        sta     drawn
        lbsr    status
        lbsr    notes
mn1     lda     #$FD            S1: column 1 of the keyboard
        sta     $FF02
        lda     $FF00
        clr     $FF02
        anda    #$7F
        cmpa    #$7F
        beq     mn2
        tst     held
        bne     main
        inc     held
        inc     skip
        bra     main
mn2     clr     held
        bra     main

* ---- RATES: 4,842,694 / period, at most $FFFF. NOTES: the first note whose period is not longer
tables  ldy     #107
        ldu     #RATES+2*107
tb1     lda     #$49            24 bits by 16, the quotient's low 16 bits. 4,842,694 = $49E4C6
        sta     tmp+2
        ldd     #$E4C6
        std     tmp
        sty     tmp2
        ldb     #24
        stb     dcnt
        ldd     #0
tb2     lsl     tmp+1
        rol     tmp
        rol     tmp+2
        rolb
        rola
        cmpd    tmp2
        blo     tb3
        subd    tmp2
        inc     tmp+1
tb3     dec     dcnt
        bne     tb2
        ldd     tmp
        std     ,u++
        leay    1,y
        cmpy    #PMAX+1
        bne     tb1
        ldx     #NOTES+PMAX+1   from the longest down
        ldy     #finetab
        ldd     #PMAX
        std     tmp
        clr     dcnt
tb4     ldd     tmp
        cmpd    ,y
        bhs     tb5
        lda     dcnt
        cmpa    #59
        beq     tb5
        inca
        sta     dcnt
        leay    2,y
        bra     tb4
tb5     lda     dcnt
        sta     ,-x
        ldd     tmp
        subd    #1
        std     tmp
        bne     tb4
        rts

* ---- the song: header first, for its size; then all of it, with a check sum. X: where in the window; the window is blocks 3 and 4
load    ldy     #tx1
        lbsr    texts
        ldx     #0
ld0     tst     READY           a second's patience
        bne     ld1
        leax    -1,x
        bne     ld0
ld1     lda     #SONGPG
        sta     wpage
        sta     $FFA3
        ldx     #$6000
ld2     lbsr    byte
        cmpx    #$6000+1084
        bne     ld2
        lbsr    header
        lbne    nosong
* what is left, size - 1084 (never 0)
        ldd     size+1
        subd    #1084
        std     left+1
        lda     size
        sbca    #0
        sta     left
        ldx     #$6000+1084
ld3     tfr     x,d             sixteen at a time where that is possible: the sum in X then, which ABX adds to
        bitb    #$0F
        bne     ld3s
        tst     left
        bne     ld3f
        ldd     left+1
        cmpd    #16
        blo     ld3s
ld3f    tfr     x,y
        ldx     sum
        ldb     NEXT
        stb     ,y+
        abx
        ldb     NEXT
        stb     ,y+
        abx
        ldb     NEXT
        stb     ,y+
        abx
        ldb     NEXT
        stb     ,y+
        abx
        ldb     NEXT
        stb     ,y+
        abx
        ldb     NEXT
        stb     ,y+
        abx
        ldb     NEXT
        stb     ,y+
        abx
        ldb     NEXT
        stb     ,y+
        abx
        ldb     NEXT
        stb     ,y+
        abx
        ldb     NEXT
        stb     ,y+
        abx
        ldb     NEXT
        stb     ,y+
        abx
        ldb     NEXT
        stb     ,y+
        abx
        ldb     NEXT
        stb     ,y+
        abx
        ldb     NEXT
        stb     ,y+
        abx
        ldb     NEXT
        stb     ,y+
        abx
        ldb     NEXT
        stb     ,y+
        abx
        stx     sum
        tfr     y,x
        ldd     left+1
        subd    #16
        bra     ld4
ld3s    lbsr    byte
        ldd     left+1
        subd    #1
ld4     std     left+1
        bcc     ld5
        dec     left
ld5     cmpx    #$8000
        blo     ld6
        ldx     #$6000
        inc     wpage
        lda     wpage
        sta     $FFA3
        suba    #SONGPG+1       a block for each 8K
        lsla
        ldy     #SCR+12*160+18
        tfr     a,b
        clra
        leay    d,y
        lda     #$DB
        sta     ,y
ld6     ldd     left+1
        lbne    ld3
        tst     left
        lbne    ld3
        ldd     sum
        cmpd    #XSUM
        bne     bad
        ldd     size+1
        cmpd    #XSIZE&$FFFF
        bne     bad
        lda     size
        cmpa    #XSIZE/65536
        bne     bad
        rts
byte    lda     NEXT
        sta     ,x+
        tfr     a,b
        clra
        addd    sum
        std     sum
        rts
bad     ldy     #tx2
        bra     halt
nosong  ldy     #tx3
halt    lbsr    texts
        ldx     #SCR+15*160+60  what was found: check sum and size
        lda     sum
        lbsr    hex
        lda     sum+1
        lbsr    hex
        ldx     #SCR+16*160+60
        lda     size
        lbsr    hex
        lda     size+1
        lbsr    hex
        lda     size+2
        lbsr    hex
        ldx     #SCR+17*160+60
        ldu     #$6000
ha1     lda     ,u+
        lbsr    hex
        leax    2,x
        cmpu    #$6008
        bne     ha1
        bra     *

* the header in the window: channels, positions, patterns, size. Z: a song
header  ldd     $6000+1080
        ldy     $6000+1082
        ldu     #tags
hd1     cmpd    ,u
        bne     hd2
        cmpy    2,u
        beq     hd3
hd2     leau    5,u
        tst     ,u
        bne     hd1
        lda     #1
        rts
hd3     lda     4,u
        sta     chs
        lda     $6000+950
        lbeq     hd9
        cmpa    #128
        lbhi     hd9
        sta     npos
        ldx     #$6000+952
        ldu     #POS
        clrb
hd4     lda     ,x+
        sta     ,u+
        cmpa    #128
        lbhs     hd9
        pshs    b
        cmpa    npat
        bls     hd5
        sta     npat
hd5     puls    b
        incb
        cmpb    #128
        bne     hd4
        inc     npat
* size = 1084 + patterns x channels x 256 + samples
        lda     npat
        ldb     chs
        mul
        std     size
        clr     size+2
        ldd     size+1
        addd    #1084
        std     size+1
        bcc     hd6
        inc     size
hd6     ldx     #$6000+20
        ldy     #SMP+16
hd7     ldd     size            this sample's place: page and place in it
        lsra
        rorb
        lsra
        rorb
        lsra
        rorb
        lsra
        rorb
        lsra
        rorb
        addd    #SONGPG
        std     6,y
        ldd     size+1
        anda    #$1F
        std     8,y
        lda     24,x
        anda    #$0F
        sta     1,y
        lda     25,x
        cmpa    #64
        bls     hd7a
        lda     #64
hd7a    sta     2,y
        ldd     22,x            length in words
        bsr     twice
        std     11,y
        lda     tmp
        sta     10,y
        lda     #$80
        sta     ,y
        ldd     28,x            loop: longer than one word
        cmpd    #1
        bls     hd8
        lda     #$C0
        sta     ,y
        ldd     26,x
        bsr     twice
        std     14,y
        lda     tmp
        sta     13,y
        ldd     26,x            the sound ends where the loop ends, unless that is past its end
        addd    28,x
        bcs     hd8
        cmpd    22,x
        bhs     hd8
        pshs    d
        bsr     twice
        std     11,y
        lda     tmp
        sta     10,y
        puls    d
hd8     ldd     22,x
        bsr     twice
        addd    size+1
        std     size+1
        lda     tmp
        adca    size
        sta     size
        leax    30,x
        leay    16,y
        cmpy    #SMP+512
        lbne     hd7
        clra
        rts
hd9     lda     #1
        rts
twice   clr     tmp             D x 2 in tmp, D
        lslb
        rola
        rol     tmp
        rts
tags    fcc     "M.K."
        fcb     4
        fcc     "M!K!"
        fcb     4
        fcc     "FLT4"
        fcb     4
        fcc     "4CHN"
        fcb     4
        fcc     "6CHN"
        fcb     6
        fcc     "8CHN"
        fcb     8
        fcc     "CD81"
        fcb     8
        fcc     "OKTA"
        fcb     8
        fcb     0

* ---- the fixed parts of the screen, the player's first state, and the interrupt
setup   ldx     #SCR
        ldd     #$2000
se0     std     ,x++
        cmpx    #SCR+29*160
        bne     se0
        ldy     #tx4
        lbsr    texts
        lda     #SONGPG
        sta     $FFA3
        ldx     #SCR+2*160+16   the song's name
        ldu     #$6000
        ldy     #20
        lda     #$10
        sta     attr
se1     lda     ,u+
        beq     se2
        lbsr    putc
        leay    -1,y
        bne     se1
se2     ldx     #SCR+2*160+68
        lda     chs
        ora     #$30
        lbsr    putc
        ldx     #SCR+4*160+34
        lda     npos
        lbsr    dec2
        lda     #6
        sta     speed
        lda     #$FF
        sta     loopto
        ldx     #CH
se3     sta     SHOWN,x
        leax    32,x
        cmpx    #CH+256
        bne     se3
        lda     #1
        sta     tick
        sta     jump            begins as if it jumped to position 0, row 0
        ldd     #$4007          the table's place: $070100
        lbsr    fn
        ldd     #$4101
        lbsr    fn
        lda     #$7E
        sta     $FEF7
        ldd     #irq
        std     $FEF8
        lda     #125
        lbsr    settempo
        lda     #$20            the timer's interrupt, at the CPU's /IRQ
        sta     $FF92
        lda     $FF92
        lda     #$6C            MMU, IRQ on, $FExx steady
        sta     $FF90
        andcc   #$EF
        rts
fn      pshs    d               B to function register A
        lda     $FF8A
        ldd     #$4746
        sta     $FF8A
        stb     $FF8A
        puls    d
        std     $FF89
        rts

* ---- the timer's interrupt: one tick of the music
irq     lda     $FF92
        clr     starts
        clr     upds
        clr     fresh
        dec     tick
        bne     ir5
        lda     speed
        sta     tick
        tst     pdel
        beq     ir1
        dec     pdel            EE: the row again, without its notes
        bra     ir5
ir1     lbsr    nextrow
        inc     fresh
        bra     ir6
ir5     lbsr    effects
ir6     lbsr    output
        lda     $FF8A           one look at how the player is doing
        ldd     #$4746
        sta     $FF8A
        stb     $FF8A
        lda     #$45
        sta     $FF89
        lda     $FF8A
        sta     vlate
        rti

* to the next row, and its notes
nextrow lda     skip
        beq     nr0
        clr     skip
        lda     pos
        inca
        sta     npos1
        clr     nrow1
        bra     nr1
nr0     lda     jump
        beq     nr3
        lda     npos1
nr1     clr     jump
        cmpa    npos
        blo     nr2
        clra
nr2     sta     pos
        lda     nrow1
        sta     row
        bra     nr4
nr3     lda     loopto
        bmi     nr3a
        sta     row
        lda     #$FF
        sta     loopto
        bra     nr4
nr3a    inc     row
        lda     row
        cmpa    #64
        blo     nr4
        clr     nrow1
        lda     pos
        inca
        bra     nr1
nr4     lda     pos             the pattern's place: number x channels x 256 + 1084
        ldx     #POS
        lda     a,x
        ldb     chs
        mul
        std     patofs
        lda     patofs+1
        ldb     #$3C
        adda    #4
        std     patofs+1
        bcc     nr5
        inc     patofs
nr5     lda     row             + row x channels x 4
        ldb     chs
        mul
        lslb
        rola
        lslb
        rola
        addd    patofs+1
        std     itmp+1
        lda     patofs
        adca    #0
        sta     itmp
        ldb     itmp+1          page: bits 20-13
        lsra
        rorb
        lsra
        rorb
        lsra
        rorb
        lsra
        rorb
        lsra
        rorb
        addb    #SONGPG
        stb     $FFA5
        incb
        stb     $FFA6
        ldd     itmp+1
        anda    #$1F
        adda    #$A0
        tfr     d,y
        inc     seen
        ldx     #CH
        clr     chn
nr6     sty     iptr
        bsr     cell
        ldy     iptr
        leay    4,y
        leax    32,x
        inc     chn
        lda     chn
        cmpa    chs
        bne     nr6
        rts

* one note of channel X at Y
cell    lda     2,y
        anda    #$0F
        sta     CMD,x
        ldb     3,y
        stb     PAR,x
        lda     ,y              sample
        anda    #$F0
        sta     itmp
        lda     2,y
        lsra
        lsra
        lsra
        lsra
        ora     itmp
        anda    #$1F
        beq     ce2
        sta     INS,x
        ldb     #16
        mul
        addd    #SMP
        tfr     d,u
        lda     1,u
        sta     FT,x
        lda     2,u
        sta     VOL,x
        ldd     ,y              another sample without a note: its loop goes on from here, at the same pitch
        anda    #$0F
        bne     ce2
        tstb
        bne     ce2
        ldd     PER,x
        beq     ce2
        lda     INS,x
        cmpa    NINS,x
        beq     ce2
        lda     ,u
        anda    #$40
        beq     ce2
        lda     #2
        sta     ON,x
ce2     lda     CMD,x
        cmpa    #$0E
        bne     ce3
        lda     PAR,x
        anda    #$F0
        cmpa    #$50            E5: finetune, before the note
        bne     ce3
        lda     PAR,x
        anda    #$0F
        sta     FT,x
ce3     ldd     ,y
        anda    #$0F
        std     iper
        lbeq    ce7
        cmpd    #PMAX
        bhi     ce7
        ldu     #NOTES
        ldb     d,u
        stb     NIDX,x
        stb     SHOWN,x
        lbsr    notper          D = its period with the finetune
        std     iper
        lda     CMD,x
        cmpa    #3
        beq     ce4
        cmpa    #5
        bne     ce5
ce4     ldd     iper
        std     TGT,x
        ldd     PER,x
        bne     ce7
ce5     ldd     iper
        std     DPER,x
        lda     CMD,x
        cmpa    #$0E            ED x: later
        bne     ce6
        lda     PAR,x
        anda    #$F0
        cmpa    #$D0
        bne     ce6
        lda     PAR,x
        anda    #$0F
        bne     ce7
ce6     lbsr    strike
ce7     lda     CMD,x           what an effect does at the first tick
        lsla
        ldu     #first
        jmp     [a,u]
first   fdb     none,none,none,f3,f4,none,none,f7,none,f9,none,fb,fc,fd,fe,ff
* the note in DPER begins. A tone slide that has not reached its aim goes on with the next 3 or 5, as in ProTracker
strike  ldd     DPER,x
        beq     none
        std     PER,x
        lda     #1
        sta     ON,x
        sta     HIT,x
        clr     VPOS,x
        clr     TPOS,x
none    rts
f3      ldb     PAR,x
        beq     none
        stb     PSPD,x
        rts
f4      lda     PAR,x
        tfr     a,b
        anda    #$F0
        beq     f4a
        lsra
        lsra
        lsra
        lsra
        sta     VSPD,x
f4a     andb    #$0F
        beq     none
        stb     VDEP,x
        rts
f7      lda     PAR,x
        tfr     a,b
        anda    #$F0
        beq     f7a
        lsra
        lsra
        lsra
        lsra
        sta     TSPD,x
f7a     andb    #$0F
        beq     none
        stb     TDEP,x
        rts
f9      lda     PAR,x
        beq     none
        sta     OFFS,x
        rts
fb      lda     PAR,x
        sta     npos1
        clr     nrow1
        lda     #1
        sta     jump
        rts
fc      lda     PAR,x
        cmpa    #64
        bls     fc1
        lda     #64
fc1     sta     VOL,x
        rts
fd      lda     PAR,x           decimal
        tfr     a,b
        lsra
        lsra
        lsra
        lsra
        pshs    b
        ldb     #10
        mul
        puls    a
        anda    #$0F
        pshs    b
        adda    ,s+
        cmpa    #63
        bls     fd1
        clra
fd1     sta     nrow1
        lda     jump            B in the same row has said where
        bne     fd2
        lda     pos
        inca
        sta     npos1
        lda     #1
        sta     jump
fd2     rts
ff      lda     PAR,x
        beq     fd2
        cmpa    #32
        lbhs    settempo
        sta     speed
        sta     tick
        rts
fe      lda     PAR,x
        anda    #$0F
        sta     itmp
        lda     PAR,x
        lsra
        lsra
        lsra
        lsra
        lsla
        ldu     #firste
        jmp     [a,u]
firste  fdb     fd2,fe1,fe2,fd2,fd2,fd2,fe6,fd2,fd2,fd2,fea,feb,fec,fd2,fee,fd2
fe1     ldb     itmp
        bra     perdn
fe2     ldb     itmp
        bra     perup
fe6     lda     itmp            pattern loop
        bne     fe6a
        lda     row
        sta     LROW,x
        rts
fe6a    ldb     LCNT,x
        bne     fe6b
        sta     LCNT,x
        bra     fe6c
fe6b    dec     LCNT,x
        beq     fd2
fe6c    lda     LROW,x
        sta     loopto
        rts
fea     lda     VOL,x
        adda    itmp
        bra     fc2
feb     lda     VOL,x
        suba    itmp
        bcc     fc2
        clra
fc2     cmpa    #64
        bls     fc3
        lda     #64
fc3     sta     VOL,x
        rts
fec     lda     itmp
        bne     fc4
        clr     VOL,x
fc4     rts
fee     lda     itmp
        sta     pdel
        rts
* period - B (higher) and + B (lower), within what the songs of the time could play
perdn   stb     itmp+3
        clr     itmp+2
        ldd     PER,x
        beq     pe9
        subd    itmp+2
        cmpd    #113
        bge     pe8
        ldd     #113
pe8     std     PER,x
pe9     rts
perup   ldu     PER,x
        beq     pe9
        clra
        leau    d,u
        tfr     u,d
        ldu     #856
        pshs    u
        ldu     #PMAX
        pshs    a
        lda     chs
        cmpa    #4
        puls    a
        beq     pu1
        stu     ,s
pu1     cmpd    ,s
        bls     pu2
        ldd     ,s
pu2     leas    2,s
        bra     pe8

* B = note, FT: D = its period
notper  lda     FT,x
        pshs    b
        ldb     #120
        mul
        ldu     #finetab
        leau    d,u
        puls    b
        cmpb    #59
        bls     np1
        ldb     #59
np1     clra
        lslb
        ldd     d,u
        rts

* tempo A: 39,249 / A lines of 63.7 us a tick
settempo sta    tempo
        sta     itmp+2
        lsra                    rounded
        tfr     a,b
        clra
        addd    #39249
        std     itmp
        ldb     #16
        stb     itmp+3
        clra
st1     lsl     itmp+1
        rol     itmp
        rola
        bcs     st2
        cmpa    itmp+2
        blo     st3
st2     suba    itmp+2
        inc     itmp+1
st3     dec     itmp+3
        bne     st1
        ldd     itmp
        subd    #1              a GIME87 counts one more
        stb     $FF95
        sta     $FF94
        rts

* ---- the ticks between rows
effects ldx     #CH
        clr     chn
ef1     lda     CMD,x
        lsla
        ldu     #between
        jsr     [a,u]
        leax    32,x
        inc     chn
        lda     chn
        cmpa    chs
        bne     ef1
        rts
between fdb     fc4,b1,b2,b3,b4,b5,b6,b7,fc4,fc4,ba,fc4,fc4,fc4,be,fc4
b1      ldb     PAR,x
        lbra     perdn
b2      ldb     PAR,x
        lbra     perup
b5      bsr     b3
ba      lda     PAR,x
        anda    #$F0
        beq     ba1
        lsra
        lsra
        lsra
        lsra
        adda    VOL,x
        lbra    fc2
ba1     lda     VOL,x
        ldb     PAR,x
        andb    #$0F
        stb     itmp
        suba    itmp
        bcc     ba2
        clra
ba2     sta     VOL,x
        rts
b3      ldd     TGT,x
        beq     b39
        cmpd    PER,x
        beq     b3e
        bhi     b3u
        ldb     PSPD,x          up in pitch: the period falls
        stb     itmp+3
        clr     itmp+2
        ldd     PER,x
        subd    itmp+2
        bcs     b3e
        cmpd    TGT,x
        bhs     b38
b3e     ldd     TGT,x           there: the aim is used up
        clr     TGT,x
        clr     TGT+1,x
b38     std     PER,x
b39     rts
b3u     ldb     PSPD,x
        clra
        addd    PER,x
        cmpd    TGT,x
        bls     b38
        bra     b3e
b6      bsr     b4
        bra     ba
b4      lda     VPOS,x
        adda    VSPD,x
        anda    #$3F
        sta     VPOS,x
        rts
b7      lda     TPOS,x
        adda    TSPD,x
        anda    #$3F
        sta     TPOS,x
        rts
be      lda     PAR,x
        anda    #$0F
        sta     itmp
        lda     speed           this tick's number
        suba    tick
        sta     itmp+1
        lda     PAR,x
        anda    #$F0
        cmpa    #$90
        beq     be9
        cmpa    #$C0
        beq     bec
        cmpa    #$D0
        bne     b39
        lda     itmp+1
        cmpa    itmp
        lbeq    strike
        rts
bec     lda     itmp+1
        cmpa    itmp
        bne     b39
        clr     VOL,x
        rts
be9     lda     itmp
        beq     b39
        lda     itmp+1
be9a    suba    itmp
        bhi     be9a
        bne     b39
        ldd     PER,x
        std     DPER,x
        lbra    strike

* ---- every channel's pitch and volume to the sample player's table, and the starts
output  ldx     #CH
        clr     chn
ou1     ldd     PER,x
        std     iper
        lbeq    ou9
        ldb     VOL,x
        stb     ivol
        lda     CMD,x
        beq     oarp
        tst     fresh           vibrato and tremolo rest at a row's first tick
        lbne     ou3
        cmpa    #4
        beq     ovib
        cmpa    #6
        beq     ovib
        cmpa    #7
        bne     ou3
        lda     TPOS,x
        suba    TSPD,x
        ldb     TDEP,x
        bsr     wave
        lslb                    x 2: depth x sine / 64
        rola
        tfr     a,b
        lda     TPOS,x
        suba    TSPD,x
        bita    #$20
        bne     ot1
        addb    ivol
        cmpb    #64
        bls     ot2
        ldb     #64
        bra     ot2
ot1     pshs    b
        ldb     ivol
        subb    ,s+
        bcc     ot2
        clrb
ot2     stb     ivol
        bra     ou3
wave    anda    #$1F            D = sine at A (0-255) x B x 2
        ldu     #sine
        lda     a,u
        mul
        lslb
        rola
        rts
ovib    lda     VPOS,x
        suba    VSPD,x          as it was before this tick's step
        anda    #$3F
        pshs    a
        ldb     VDEP,x
        bsr     wave
        tfr     a,b
        clra
        std     itmp
        puls    a
        bita    #$20
        bne     ov1
        ldd     iper
        addd    itmp
        bra     ov2
ov1     ldd     iper
        subd    itmp
ov2     std     iper
        bra     ou3
oarp    lda     PAR,x
        beq     ou3
        lda     speed           tick number mod 3
        suba    tick
oa1     suba    #3
        bcc     oa1
        adda    #3
        beq     ou3
        ldb     PAR,x
        deca
        bne     oa2
        lsrb
        lsrb
        lsrb
        lsrb
oa2     andb    #$0F
        addb    NIDX,x
        lbsr    notper
        std     iper
ou3     ldd     iper
        cmpd    #107            the player itself stops at 32,000 samples a second, period 110.8
        bge     ou4
        ldd     #107
ou4     cmpd    #PMAX
        bls     ou5
        ldd     #PMAX
ou5     lslb
        rola
        ldu     #RATES
        ldd     d,u
        std     iper
        lda     ON,x
        lbeq     ou7
* a start: the voice's whole entry. Two voices a channel: the other one, and this one fades
        lda     chs
        cmpa    #4
        bhi     ou5a
        ldb     ALT,x
        lbsr    entry
        clr     ,y
        clr     4,y
        clr     5,y
        ora     upds
        sta     upds
        lda     ALT,x
        eora    #4
        sta     ALT,x
ou5a    lda     INS,x
        sta     NINS,x
        ldb     #16
        mul
        addd    #SMP
        tfr     d,u
        ldb     ALT,x
        lbsr    entry
        ldb     10,u            a sample without anything in it: silence
        orb     11,u
        orb     12,u
        beq     ou6z
        ora     starts
        sta     starts
        ldd     ,u
        sta     ,y
        ldd     6,u
        std     6,y
        ldd     8,u
        std     8,y
        ldd     10,u
        std     10,y
        ldd     12,u
        std     12,y
        ldd     14,u
        std     14,y
        lda     ON,x
        cmpa    #2
        beq     ou6l
        lda     CMD,x
        cmpa    #9
        lbne    ou7
        lda     OFFS,x          9: from OFFS x 256 on
        beq     ou7
        sta     itmp
        ldd     10,y            past its end: nothing
        subb    itmp
        sbca    #0
        bcs     ou6z2
        std     10,y
        lda     itmp
        anda    #$1F
        adda    8,y
        sta     8,y
        ldb     itmp
        lsrb
        lsrb
        lsrb
        lsrb
        lsrb
        clra
        addd    6,y
        std     6,y
        ldd     13,y            the loop comes as much sooner, or from the beginning
        subb    itmp
        sbca    #0
        bcc     ou6b
        clra
        clrb
        clr     15,y
ou6b    std     13,y
        bra     ou7
ou6z2   lda     ibits
        coma
        anda    starts
        sta     starts
        lda     ibits
ou6z    ora     upds
        sta     upds
        clr     ,y
        bra     ou7
* only the loop: from the loop's first sample, and round
ou6l    ldd     14,u
        addd    8,u
        std     8,y             under 64K + 8K only for loops that begin below 56K; the rest goes to the page
        lda     13,u
        beq     ou6m
        ldd     6,y             + 64K: eight pages
        addd    #8
        std     6,y
ou6m    ldd     11,u
        subd    14,u
        std     11,y
        lda     10,u
        sbca    13,u
        sta     10,y
        clr     13,y
        clr     14,y
        clr     15,y
ou7     ldb     ALT,x
        lbsr    entry
        ora     upds
        sta     upds
        ldd     iper
        std     2,y
        lda     ivol            near side and far side
        ldb     chs
        cmpb    #4
        bhi     ow1
        ldb     #4              four channels: louder
        mul
        tsta
        beq     ow0
        ldb     #255
ow0     pshs    b
        lda     ivol
        ldb     #3
        mul
        lsrb
        bra     ow2
ow1     ldb     #3
        mul
        pshs    b
        lda     ivol
        lsra
        lsra
        adda    ivol
        tfr     a,b
ow2     lda     chn             left, right, right, left
        inca
        bita    #2
        puls    a
        beq     ow3
        exg     a,b
ow3     std     4,y
        lda     ivol            the bar: up at once, down by itself
        tst     HIT,x
        bne     ow4
        cmpa    BAR,x
        bhs     ow5
ow4     sta     BAR,x
ow5     clr     HIT,x
        clr     ON,x
ou9     leax    32,x
        inc     chn
        lda     chn
        cmpa    chs
        lbne    ou1
        lda     starts          starts read the whole entry, so they need no update
        coma
        anda    upds
        tfr     a,b
        lda     #$43
        lbsr    fn
        ldb     starts
        lda     #$42
        lbra    fn
* Y = entry of voice chn + B, A = its bit (also in ibits)
entry   addb    chn
        pshs    b
        ldy     #bits
        lda     b,y
        sta     ibits
        ldb     ,s+
        lslb
        lslb
        lslb
        lslb
        ldy     #TABLE
        clra
        leay    d,y
        lda     ibits
        rts
bits    fcb     1,2,4,8,16,32,64,128

* ---- drawing
* texts at Y: place, attribute, characters, 0; the end: place 0
texts   ldx     ,y++
        beq     tx9
        lda     ,y+
        sta     attr
txl     lda     ,y+
        beq     texts
        bsr     putc
        bra     txl
tx9     rts
putc    ldb     attr
        std     ,x++
        rts
hex     pshs    a
        lsra
        lsra
        lsra
        lsra
        bsr     hex1
        puls    a
hex1    anda    #$0F
        adda    #$30
        cmpa    #$39
        bls     putc
        adda    #7
        bra     putc
dec3    ldb     #$2F            A, three digits
d31     incb
        suba    #100
        bcc     d31
        adda    #100
        pshs    a
        tfr     b,a
        bsr     putc
        puls    a
dec2    ldb     #$2F            A, two digits
d21     incb
        suba    #10
        bcc     d21
        adda    #$3A
        pshs    a
        tfr     b,a
        bsr     putc
        puls    a
        bra     putc

* position, pattern, row, speed, tempo, late
status  lda     #$00
        sta     attr
        ldx     #SCR+4*160+22
        lda     pos
        inca
        bsr     dec2
        ldx     #SCR+4*160+62
        lda     pos
        ldu     #POS
        lda     a,u
        bsr     dec3
        ldx     #SCR+4*160+82
        lda     row
        bsr     dec2
        ldx     #SCR+4*160+102
        lda     speed
        bsr     dec2
        ldx     #SCR+4*160+122
        lda     tempo
        bsr     dec3
        ldx     #SCR+4*160+142
        lda     vlate
        bra     dec3

* the level bars. Up to four channels: two rows each. A cell for each step of the volume
bars    ldu     #CH
        clr     dcnt
        ldx     #SCR+6*160+4
ba0     pshs    x
        lda     #$18
        sta     attr
        lda     dcnt
        adda    #$31
        lbsr     putc
        leax    4,x
        lda     SHOWN,u
        bsr     note
        leax    4,x
        lda     BAR,u
        suba    #1
        bcc     bb1
        clra
bb1     sta     BAR,u
        ldb     dcnt
        clr     attr
        ldy     #colors
        lda     b,y
        sta     attr
        lda     BAR,u           a cell for each step of the volume
        sta     barw
        pshs    a
        beq     bb3
        ldb     attr
        lda     #$DB
bb2     std     ,x++
        dec     ,s
        bne     bb2
bb3     lda     #65
        suba    barw
        sta     ,s
        ldb     attr
        lda     #32
bb5     std     ,x++
        dec     ,s
        bne     bb5
        leas    1,s
bb6     puls    x
        leax    160,x
        lda     chs
        cmpa    #4
        bhi     bb7
        leax    160,x
bb7     leau    32,u
        inc     dcnt
        lda     dcnt
        cmpa    chs
        bne     ba0
        rts
colors  fcb     $08,$18,$10,$30,$08,$18,$10,$30
* the name of note A, or three dashes
note    cmpa    #$FF
        bne     no1
        lda     #$2D
        lbsr    putc
        lbsr    putc
        lbra    putc
no1     ldb     #$30
no2     suba    #12
        bcs     no3
        incb
        bra     no2
no3     adda    #12
        pshs    b
        ldy     #names
        lsla
        leay    a,y
        lda     ,y
        lbsr    putc
        lda     1,y
        lbsr    putc
        puls    a
        lbra    putc
names   fcc     "C-C#D-D#E-F-F#G-G#A-A#B-"

* thirteen rows of the pattern round the one that plays, which is at the middle
notes   lda     pos
        ldx     #POS
        ldb     a,x
        stb     dpat
        lda     row
        suba    #6
        sta     drow
        ldx     #SCR+14*160
nt1     stx     dscr
        clrb
        lda     drow
        cmpa    row
        bne     nt2
        ldb     #$01            the bar behind it
nt2     stb     attr
        cmpa    #64
        blo     nt3
        ldd     #$2000          before the first row or after the last: empty
        ldy     #80
nt2a    std     ,x++
        leay    -1,y
        bne     nt2a
        lbra    nt8
nt3     ldb     chs             the row's place: pattern x channels x 256 + 1084 + row x channels x 4
        mul
        lslb
        rola
        lslb
        rola
        addd    #1084
        std     tmp+1
        lda     dpat
        ldb     chs
        mul
        addb    tmp+1
        stb     tmp+1
        adca    #0
        sta     tmp
        ldb     tmp+1
        lsra
        rorb
        lsra
        rorb
        lsra
        rorb
        lsra
        rorb
        lsra
        rorb
        addb    #SONGPG
        stb     $FFA3
        incb
        stb     $FFA4
        ldd     tmp+1
        anda    #$1F
        adda    #$60
        tfr     d,u
        lda     #$20
        lbsr    putc
        lda     drow
        lbsr    dec2
        lda     chs
        sta     dcnt
nt4     lda     #$20
        lbsr    putc
        lbsr    putc
        ldd     ,u
        anda    #$0F
        bne     nt5
        tstb
        bne     nt5
        lda     #$FF
        bra     nt6
nt5     ldy     #NOTES
        cmpd    #PMAX
        bls     nt5a
        ldd     #PMAX
nt5a    lda     d,y
nt6     lbsr    note
        lda     #$20
        lbsr    putc
        lda     ,u
        anda    #$F0
        sta     tmp
        lda     2,u
        lsra
        lsra
        lsra
        lsra
        ora     tmp
        bne     nt6a
        lda     #$20
        lbsr    putc
        lbsr    putc
        bra     nt6b
nt6a    lbsr    hex
nt6b    lda     chs
        cmpa    #4
        bhi     nt7
        lda     #$20            the effect, where there is room
        lbsr    putc
        lda     2,u
        anda    #$0F
        bne     nt6c
        tst     3,u
        bne     nt6c
        lda     #$20
        lbsr    putc
        lbsr    putc
        lbsr    putc
        bra     nt6d
nt6c    lbsr    hex1
        lda     3,u
        lbsr    hex
nt6d    lda     #$20
        lbsr    putc
        lbsr    putc
        lbsr    putc
        lbsr    putc
nt7     leau    4,u
        dec     dcnt
        lbne    nt4
        ldd     dscr            the rest of the row
        addd    #160
        std     dscr
        lda     #$20
nt7a    cmpx    dscr
        bhs     nt9
        lbsr    putc
        bra     nt7a
nt8     ldd     dscr
        addd    #160
        std     dscr
nt9     ldx     dscr
        inc     drow
        cmpx    #SCR+27*160
        lblo    nt1
        rts

* front 0 white 1 green 2 yellow 3 blue-green 4 grey 5 orange 6 blue 7 black; back 0 black 1 dark blue
pal     fcb     0,1,0,0,0,0,0,0,63,18,54,27,56,38,11,0
sine    fcb     0,24,49,74,97,120,141,161,180,197,212,224,235,244,250,253,255,253,250,244,235,224,212,197,180,161,141,120,97,74,49,24
tx0     fdb     SCR+160*0
        fcb     $01
        fcn     " GIME-TANG SAMPLE PLAYER                          MOD SONGS FROM RAM, OVER HDMI "
        fdb     0
tx1     fdb     SCR+10*160+48
        fcb     $00
        fcn     "READING THE SONG AND CHECKING IT"
        fdb     0
tx2     fdb     SCR+13*160+40
        fcb     $28
        fcn     "THE SONG IS DAMAGED OR NOT THE ONE EXPECTED"
        fdb     SCR+15*160+40
        fcb     $20
        fcn     "CHECK SUM"
        fdb     SCR+16*160+40
        fcb     $20
        fcn     "SIZE"
        fdb     SCR+17*160+40
        fcb     $20
        fcn     "BEGINS"
        fdb     0
tx3     fdb     SCR+13*160+40
        fcb     $28
        fcn     "NO SONG FOUND"
        fdb     SCR+15*160+40
        fcb     $20
        fcn     "CHECK SUM"
        fdb     SCR+17*160+40
        fcb     $20
        fcn     "BEGINS"
        fdb     0
tx4     fdb     SCR
        fcb     $01
        fcn     " GIME-TANG SAMPLE PLAYER                          MOD SONGS FROM RAM, OVER HDMI "
        fdb     SCR+2*160+4
        fcb     $20
        fcn     "SONG"
        fdb     SCR+2*160+70
        fcb     $20
        fcn     " CHANNELS"
        fdb     SCR+2*160+94
        fcb     $20
        fcn     "CHECKED: COMPLETE"
        fdb     SCR+4*160+4
        fcb     $20
        fcn     "POSITION    OF       PATTERN       ROW     SPEED     TEMPO      LATE"
        fdb     SCR+27*160+4
        fcb     $20
        fcn     "S1: NEXT POSITION     S2: FROM THE START"
        fdb     0
        include "modtab.asm"
        end     start
