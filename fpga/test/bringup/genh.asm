* GENH1-GENH9, GENH11, GENH12: screens for the enhanced modes (docs/ENHANCED-MODES.md), for bring-up test T5 with SET=enhanced; GENH21-GENH24 with
* SET=modes, GENH31 with SET=text, GENH41-GENH43 with SET=border, GENH51-GENH57 with SET=border2, GENH58 and GENH59 with SET=long, GENH71 and GENH72 with SET=double, four of these with a pointer (PTR) with SET=pointer, two with sound (SMP) with SET=samples. SC picks the screen.
* A card first says what to expect; S1 changes between the card and the picture. Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.
SCR     equ     $2000           the card, physical $72000
        ifne    (SC-23)*(SC-24)
        ifne    (SC-56)*(SC-57)*(SC-71)*(SC-72)
LINES   equ     SC/31*18+SC/41*30+192   210 on screen 31, 240 on 41-43 and 51-55
        else
LINES   equ     480
        endc
        else
LINES   equ     450
        endc
        ifgt    SC-20
PPAGE   equ     $10             the big pictures from physical $20000 on
        else
        ifdef   SMP
PPAGE   equ     $10             the samples are on pages $34-$37
        else
PPAGE   equ     $30
        endc
        endc
CELL    equ     SC/42*3+12      15 on screen 42
PSTART  equ     0
        ifeq    SC-1
W       equ     160
V98     equ     $80
V99     equ     $1F
        endc
        ifeq    (SC-2)*(SC-7)
W       equ     256
V98     equ     $C0
V99     equ     $03
        endc
        ifeq    SC-11
W       equ     320             640 dots, two in a byte
V98     equ     $C0
V99     equ     $06
        endc
        ifeq    SC-12
W       equ     256             512 dots
V98     equ     $C0
V99     equ     $02
        endc
        ifeq    SC-21
W       equ     512             256 colours, 512 dots
V98     equ     $C0
V99     equ     $0B
        endc
        ifeq    SC-22
W       equ     640             256 colours, 640 dots
V98     equ     $C0
V99     equ     $0F
        endc
        ifeq    SC-23
W       equ     320             450 lines, 16 colours, 640 dots
V98     equ     $C0
V99     equ     $E6
        endc
        ifeq    SC-24
W       equ     320             450 lines, 256 colours, 320 dots
V98     equ     $C0
V99     equ     $E7
        endc
        ifeq    SC-31
W       equ     320             210 lines, 256 colours, 320 dots
V98     equ     $C0
V99     equ     $47
        endc
        ifeq    SC-41
W       equ     176             full border: 240 lines, 16 colours, 352 dots
V98     equ     $C0
V99     equ     $52
        endc
        ifeq    SC-42
W       equ     176             the same in 256 colours, 176 dots
V98     equ     $C0
V99     equ     $53
        endc
        ifeq    SC-43
W       equ     256             352 of 512 dots, scrolling
V98     equ     $C0
V99     equ     $52
        endc
        ifeq    SC-51
W       equ     352             full border: 704 dots, 16 colours
V98     equ     $C0
V99     equ     $56
        endc
        ifeq    SC-52
W       equ     352             full border: 352 dots, 256 colours
V98     equ     $C0
V99     equ     $57
        endc
        ifeq    SC-53
W       equ     176             full border: 704 dots, 4 colours
V98     equ     $C0
V99     equ     $51
        endc
        ifeq    SC-54
W       equ     88              full border: 352 dots, 4 colours
V98     equ     $C0
V99     equ     $59
        endc
        ifeq    SC-55
W       equ     88              full border: 704 dots, 2 colours
V98     equ     $C0
V99     equ     $58
        endc
        ifeq    SC-56
W       equ     176             full border: 352 x 480, 16 colours
V98     equ     $C0
V99     equ     $D2
        endc
        ifeq    SC-57
W       equ     176             full border: 704 x 480, 4 colours
V98     equ     $C0
V99     equ     $D1
        endc
        ifeq    SC-71
W       equ     352             full border: 704 x 480, 16 colours
V98     equ     $C0
V99     equ     $D6
        endc
        ifeq    SC-72
W       equ     352             full border: 352 x 480, 256 colours
V98     equ     $C0
V99     equ     $D7
        endc
        ifeq    (SC-58)*(SC-59)
W       equ     704             full border: 704 dots, 256 colours
V98     equ     $C0
V99     equ     $5F
        endc
        ifne    (SC-1)*(SC-2)*(SC-7)*(SC-8)*(SC-11)*(SC-12)*(SC-21)*(SC-22)*(SC-23)*(SC-24)*(SC-31)*(SC-41)*(SC-42)*(SC-43)*(SC-51)*(SC-52)*(SC-53)*(SC-54)*(SC-55)*(SC-56)*(SC-57)*(SC-58)*(SC-59)*(SC-71)*(SC-72)
W       equ     320
V98     equ     $C0
V99     equ     $07
        endc

        org     $3000
start   orcc    #$50
        lds     #$2FF0
        lda     #$4C
        sta     $FF90
        clra
        sta     $FF91
        lda     #$34
        sta     $FF01
        sta     $FF03
        lbsr    regs16
        lbsr    card
        lbsr    unlock
        ifne    SC-1            the first screen shows the colours the core powers up with
        ldu     #deftab
        clrb
        lbsr    load256
        endc
        ifeq    SC-5
        ldu     #ramptab
        clrb
        lbsr    load256
        endc
        lbsr    regs16          loading leaves palette register 0 changed
        ifgt    SC-20
        lda     #$5A            drawn in turbo, or it takes too long
        sta     $FFD9
        endc
        lbsr    draw
        ifdef   SMP
        lbsr    sound
        endc
        clr     $FFD9
        ldd     #240
        std     wait            the card stays 4 seconds more, or until S1
        clr     onpic
loop    tst     $FF03
        bpl     loop
        lda     $FF02
        ifdef   PTR
        lbsr    point
        endc
        tst     onpic
        beq     lp1
        lbsr    anim
        bra     lp2
lp1     ldd     wait
        beq     lp2
        subd    #1
        std     wait
        bne     lp2
        lbsr    pic
lp2     clr     $FF02
        lda     $FF00
        anda    #$7F
        cmpa    #$7F
        bne     dn
        clr     held
        bra     loop
dn      tst     held
        bne     loop
        inc     held
        ldd     #0
        std     wait
        tst     onpic
        bne     tocard
        lbsr    pic
        bra     loop
tocard  clr     onpic
        lbsr    unlock
        lbsr    regs16
        lbsr    cardreg
        bra     loop

pic     inc     onpic
        ldd     #0
        std     frame
        lda     #V98
        sta     $FF98
        lda     #V99
        sta     $FF99
        lda     #PPAGE*4
        sta     $FF9D
        clra
        sta     $FF9E
        sta     $FF9C
        sta     $FF9F
        ifeq    SC-9
        lda     #$12            green: the flat colour is the usual border's blue
        else
        ifgt    SC-40
        lda     #$24            red: what the picture leaves of the border
        else
        lda     #$09
        endc
        endc
        sta     $FF9A
        ifeq    SC-43
        lda     #$80
        sta     $FF9F
        endc
        ifeq    (SC-11)*(SC-12)*(SC-23)*(SC-41)*(SC-43)*(SC-51)*(SC-53)*(SC-54)*(SC-55)*(SC-56)*(SC-57)*(SC-71)
        ldx     #pal16
        lbra    rg0
        endc
        rts

        ifdef   PTR
* ---- SET=pointer: the sprite pointer, 2 dots across and 1 line down a frame, turning a little beyond the edges, over the card and the picture
point   ldd     ptx
        addd    ptdx
        std     ptx
        ifgt    SC-40
        cmpd    #712            just beyond the right edge
        else
        cmpd    #648
        endc
        bge     pt1
        cmpd    #-16
        bgt     pt2
pt1     ldd     #0
        subd    ptdx
        std     ptdx
pt2     lda     pty
        adda    ptdy
        sta     pty
        beq     pt3
        ifeq    SC-3            a little below each picture's last line
        cmpa    #194
        else
        ifeq    SC-23
        cmpa    #227
        else
        cmpa    #242
        endc
        endc
        bne     pt4
pt3     neg     ptdy
pt4     lda     #$20
        ldb     #$80            on
        bsr     func
        lda     #$2C
        ldb     ptx
        bsr     func
        lda     #$2D
        ldb     ptx+1
        bsr     func
        lda     #$2E            this one makes the new place count, from the next frame on
        ldb     pty
func    pshs    d               B to function register A
        lda     $FF8A
        lda     #$47
        sta     $FF8A
        lda     #$46
        sta     $FF8A
        puls    d
        std     $FF89
        rts
ptx     fdb     100
ptdx    fdb     2
pty     fcb     40
ptdy    fcb     1
        endc

* ---- what moves, once a frame
anim    ldd     frame
        addd    #1
        std     frame
        ifeq    SC-6            colours run round, 2 entries a frame; the picture in memory does not change
        lda     frame+1
        lsla
        tfr     a,b
        negb
        ldu     #raintab
        lbra    load256
        endc
        ifeq    SC-7            scroll: 2 dots a frame, wrapping within 256
        lda     frame+1
        ora     #$80
        sta     $FF9F
        endc
        ifeq    SC-43           scroll: 4 dots a frame, round a picture of 512 dots
        lda     frame+1
        ora     #$80
        sta     $FF9F
        endc
        ifeq    SC-9            locked and unlocked in turn, about 2 seconds each
        lda     frame+1
        cmpa    #128
        lbeq    lock
        tsta
        lbeq    unlock
        endc
        rts

* ---- the picture, line by line
        ifeq    (SC-1)*(SC-2)*(SC-3)*(SC-7)*(SC-9)*(SC-42)*(SC-52)*(SC-59)
mkline  equ     chart
        endc
        ifeq    (SC-4)*(SC-21)*(SC-22)*(SC-31)*(SC-58) eight bands of 24 lines: how sharp are single dots?
mkline  ldx     #linebuf
        lda     yy
        clrb
m1      suba    #24
        bcs     m2
        addb    #2
        bra     m1
m2      ldy     #bands
        ldy     b,y
        clrb                    B = dot number, low 8 bits
m3      jsr     ,y
        sta     ,x+
        incb
        cmpx    #linebuf+W
        bne     m3
        lda     #$FF            a frame round it, one dot wide
        sta     linebuf
        sta     linebuf+W-1
        ldb     yy
        beq     m5
        cmpb    #LINES-1
        bne     m6
m5      ldx     #linebuf
m7      sta     ,x+
        cmpx    #linebuf+W
        bne     m7
m6      rts
bands   fdb     b0,b1,b2,b3,b4,b5,b6,b7,b3,b6   the ninth in 210 lines, the tenth in 240
b0      tfr     b,a             every other dot
        anda    #1
        bra     bw
b1      tfr     b,a             two and two
        anda    #2
        bra     bw
b2      lda     yy              every other line
        anda    #1
        bra     bw
b3      tfr     b,a             both: a fine check
        eora    yy
        anda    #1
        bra     bw
b4      tfr     b,a             one dot in eight
        anda    #7
        beq     bw1
        clra
        rts
b5      pshs    b               red, green, blue, white dots
        andb    #3
        ldu     #rgbw
        lda     b,u
        puls    b,pc
b6      tfr     b,a             slanted lines
        adda    yy
        anda    #15
        beq     bw1
        clra
        rts
b7      tfr     b,a             the byte itself
        rts
bw      beq     bw9
bw1     lda     #$FF
bw9     rts
rgbw    fcb     $E0,$1C,$03,$FF
        endc
        ifeq    SC-5            eight bands: red, green, blue, grey, each in 16 steps above the GIME87's 4
mkline  tst     yy
        bne     r0
        clr     cbase
        clr     csub
r0      ldx     #linebuf
        lda     csub
        cmpa    #22
        blo     r1
        lda     #$80            two dark lines between
r3      sta     ,x+
        cmpx    #linebuf+W
        bne     r3
        bra     r4
r1      lda     cbase
r2      ldb     #W/16
r5      sta     ,x+
        decb
        bne     r5
        inca
        cmpx    #linebuf+W
        bne     r2
r4      inc     csub
        lda     csub
        cmpa    #24
        bne     r9
        clr     csub
        lda     cbase
        adda    #16
        sta     cbase
r9      rts
        endc
        ifeq    SC-6            diamonds: distance from the middle
mkline  lda     yy
        suba    #96
        bpl     q1
        nega
q1      sta     cbase
        ldx     #linebuf
        ldb     #160
q2      tfr     b,a
        adda    cbase
        sta     ,x+
        decb
        bne     q2
q3      tfr     b,a
        adda    cbase
        sta     ,x+
        incb
        cmpx    #linebuf+W
        bne     q3
        rts
        endc

        ifeq    (SC-11)*(SC-12) 16 colours: two bands of bars, then six of fine patterns, 24 lines each
mkline  ldx     #linebuf
        lda     yy
        cmpa    #48
        bhs     w1
        clra                    16 bars, one for each colour
w2      ldb     #W/16
w3      sta     ,x+
        decb
        bne     w3
        adda    #$11
        cmpx    #linebuf+W
        bne     w2
        bra     w8
w1      ldy     #wbands
        suba    #48
w4      cmpa    #24
        blo     w5
        suba    #24
        leay    2,y
        bra     w4
w5      ldy     ,y
        clrb                    B = byte number, low 8 bits
w6      jsr     ,y
        sta     ,x+
        incb
        cmpx    #linebuf+W
        bne     w6
w8      lda     linebuf         a frame round it, one dot wide
        ora     #$F0
        sta     linebuf
        lda     linebuf+W-1
        ora     #$0F
        sta     linebuf+W-1
        ldb     yy
        beq     w9
        cmpb    #LINES-1
        bne     w10
w9      ldx     #linebuf
        lda     #$FF
w11     sta     ,x+
        cmpx    #linebuf+W
        bne     w11
w10     rts
wbands  fdb     c1,c2,c3,c4,c5,c6
c1      lda     #$F0            every other dot
        rts
c2      tfr     b,a             two and two
        anda    #1
        beq     cw
cb      clra
        rts
c3      lda     yy              a fine check
        anda    #1
        beq     c1
        lda     #$0F
        rts
c4      tfr     b,a             one dot in eight
        anda    #3
        beq     c1
        bra     cb
c5      tfr     b,a             red, green, blue, white dots
        anda    #1
        beq     c5a
        lda     #$1F
        rts
c5a     lda     #$42
        rts
c6      tfr     b,a             slanted lines
        lsla
        adda    yy
        anda    #15
        beq     c1
        cmpa    #15
        bne     cb
        lda     #$0F
        rts
cw      lda     #$FF
        rts
        endc
        ifeq    (SC-11)*(SC-12)*(SC-23)*(SC-41)*(SC-43)*(SC-51)*(SC-56)*(SC-71)
pal16   fcb     $00,$09,$12,$1B,$24,$2D,$36,$38,$07,$01,$02,$03,$04,$05,$06,$3F
        endc
        ifeq    (SC-53)*(SC-54)*(SC-57)
pal16   fcb     $00,$12,$36,$3F,0,0,0,0,0,0,0,0,0,0,0,0
        endc
        ifeq    SC-55
pal16   fcb     $00,$3F,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        endc

        ifeq    (SC-54)*(SC-55)
BARW    equ     11              8 bars: 16 don't fit in 88 bytes
        else
BARW    equ     W/16
        endc
        ifeq    (SC-41)*(SC-51)*(SC-56)*(SC-71) one dot in the byte's left end, its right end, every other dot, the ones between
EL      equ     $F0
ER      equ     $0F
EV      equ     $F0
OD      equ     $0F
        endc
        ifeq    (SC-53)*(SC-54)*(SC-57)
EL      equ     $C0
ER      equ     $03
EV      equ     $CC
OD      equ     $33
        endc
        ifeq    SC-55
EL      equ     $80
ER      equ     $01
EV      equ     $AA
OD      equ     $55
        endc
        ifeq    (SC-41)*(SC-51)*(SC-53)*(SC-54)*(SC-55)*(SC-56)*(SC-57)*(SC-71)  a grid of 16 x 16 squares, bars, fine patterns, slanted lines, in a white frame
mkline  ldx     #linebuf
        lda     yy
        cmpa    #48
        blo     f1
        cmpa    #96
        blo     f3              48-95: 16 bars
        cmpa    #112
        blo     f5              96-111: every other dot
        cmpa    #128
        blo     f6              112-127: every other line
        cmpa    #144
        blo     f7              128-143: a fine check
        cmpa    #192
        blo     f8              144-191: slanted lines
f1      anda    #15             the grid
        beq     f2
        clrb
g1      clra
        bitb    #7
        bne     g2
        lda     #$80
g2      sta     ,x+
        incb
        cmpx    #linebuf+W
        bne     g1
        bra     f9
f2      lda     #$88
f4      sta     ,x+
        cmpx    #linebuf+W
        bne     f4
        bra     f9
f3      clra
g3      ldb     #BARW
g4      sta     ,x+
        decb
        bne     g4
        adda    #$11
        cmpx    #linebuf+W
        bne     g3
        bra     f9
f5      lda     #EV
        bra     f4
f6      anda    #1
        beq     f4
        lda     #$FF
        bra     f4
f7      anda    #1
        beq     f5
        lda     #OD
        bra     f4
f8      clrb
g5      tfr     b,a
        lsla
        adda    yy
        anda    #15
        beq     g6
        cmpa    #15
        beq     g7
        clra
        bra     g8
g6      lda     #$F0
        bra     g8
g7      lda     #$0F
g8      sta     ,x+
        incb
        cmpx    #linebuf+W
        bne     g5
f9      lda     linebuf         the frame, one dot wide
        ora     #EL
        sta     linebuf
        lda     linebuf+W-1
        ora     #ER
        sta     linebuf+W-1
        ldd     yh
        beq     g9
        cmpd    #LINES-1
        bne     g0
g9      ldx     #linebuf
        lda     #$FF
ga      sta     ,x+
        cmpx    #linebuf+W
        bne     ga
g0      rts
        endc
        ifeq    SC-43           tiles of 16 x 16 dots, each with a light and a dark edge, colours running down to the right
mkline  ldx     #linebuf
        clrb
e1      tfr     b,a             the tile's number across
        lsra
        lsra
        lsra
        sta     cbase
        lda     yy
        lsra
        lsra
        lsra
        lsra
        adda    cbase
        anda    #7
        inca                    colours 1 to 8
        sta     cbase
        lsla
        lsla
        lsla
        lsla
        ora     cbase
        sta     cbase
        lda     yy
        anda    #15
        beq     e4              its top line
        cmpa    #15
        beq     e5              its bottom line
        lda     cbase
        bitb    #7
        bne     e2
        ora     #$F0            its left edge
        bra     e3
e2      pshs    b
        andb    #7
        cmpb    #7
        puls    b
        bne     e3
        anda    #$F0            its right edge
        bra     e3
e4      lda     #$FF
        bra     e3
e5      clra
e3      sta     ,x+
        incb
        bne     e1
        rts
        endc

        ifeq    (SC-23)*(SC-24)*(SC-72) 450 or 480 lines: bands of 64 lines, a function for each
mkline  lda     yh
        lsla
        lsla
        sta     csub
        lda     yy
        lsra
        lsra
        lsra
        lsra
        lsra
        lsra
        ora     csub
        lsla
        ldy     #tbands
        ldy     a,y
        ldx     #linebuf
        clrb                    B = byte number, low 8 bits
t1      jsr     ,y
        sta     ,x+
        incb
        cmpx    #linebuf+W
        bne     t1
        lda     linebuf         a frame round it, one dot wide and one line high
        ora     #EDGEL
        sta     linebuf
        lda     linebuf+W-1
        ora     #EDGER
        sta     linebuf+W-1
        ldd     yh
        beq     t2
        cmpd    #LINES-1
        bne     t4
t2      ldx     #linebuf
        lda     #$FF
t3      sta     ,x+
        cmpx    #linebuf+W
        bne     t3
t4      rts
v0      lda     yy              every other line
        anda    #1
        beq     von
voff    clra
        rts
von     lda     #$FF
        rts
v7      lda     yy              one dot in eight on one line in eight
        anda    #7
        bne     voff
        endc
        ifeq    SC-23
EDGEL   equ     $F0
EDGER   equ     $0F
        tfr     b,a
        anda    #3
        bne     voff
        lda     #$F0
        rts
v1      lda     yy              a fine check
        anda    #1
        beq     vl
        lda     #$0F
        rts
vl      lda     #$F0
        rts
v2      tfr     b,a             slanted lines, one dot to the side for each line down
        lsla
        adda    yy
        anda    #15
        beq     vl
        cmpa    #15
        bne     voff
        lda     #$0F
        rts
v4      lda     yy              every line another of the 16 colours
        bra     vc
v5      tfr     b,a             bars in the 16 colours
        lsra
        lsra
        lsra
vc      anda    #15
        sta     cbase
        lsla
        lsla
        lsla
        lsla
        ora     cbase
        rts
v6      lda     yy              a check of two dots by two lines
        lsra
        stb     cbase
        eora    cbase
        anda    #1
        beq     von
        bra     voff
tbands  fdb     v0,v1,v2,v7,v4,v5,v6,v6
        endc
        ifeq    (SC-24)*(SC-72)
EDGEL   equ     $FF
EDGER   equ     $FF
        tfr     b,a
        anda    #7
        beq     von
        bra     voff
v1      stb     cbase           a fine check
        lda     yy
        eora    cbase
        anda    #1
        beq     von
        bra     voff
v2      tfr     b,a             slanted lines
        adda    yy
        anda    #15
        beq     von
        bra     voff
v3      lda     yy              every line another colour, 192 to 255
        rts
v4      tfr     b,a             all 256 colours, in cells of 16 dots by 8 lines
        lsra
        lsra
        lsra
        lsra
        sta     cbase
        lda     yy
        lsla
        anda    #$F0
        ora     cbase
        rts
tbands  fdb     v0,v1,v2,v3,v4,v4,v7,v7
        endc

* ---- the card: 80-column text
card    ldx     #SCR
        ldd     #$2000
cd1     std     ,x++
        cmpx    #SCR+24*160
        bne     cd1
        ldy     #texts
cd2     ldx     ,y++
        beq     cardreg
cd3     lda     ,y+
        beq     cd2
        sta     ,x++
        bra     cd3
cardreg lda     #$03
        sta     $FF98
        lda     #$15
        sta     $FF99
        lda     #$E4
        sta     $FF9D
        clra
        sta     $FF9C
        sta     $FF9E
        sta     $FF9F
        sta     $FF9A
        rts
regs16  ldx     #pal
rg0     ldy     #$FFB0
rg1     lda     ,x+
        sta     ,y+
        cmpy    #$FFC0
        bne     rg1
        rts
pal     fcb     9,0,0,0,0,0,0,0,63,0,0,0,0,0,0,0
texts   include "genhtext.asm"
        fdb     0
onpic   fcb     0
held    fcb     0
wait    fdb     0
frame   fdb     0
        include "genhlib.asm"
        ifdef   SMP
        include "genhsnd.asm"
sine    includebin "sine64.bin"
        endc
        include "genhtab.asm"
linebuf rmb     W
        end     start
