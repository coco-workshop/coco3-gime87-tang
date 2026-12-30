* GMATCH: how loud each virtual cartridge is against the CoCo's DAC, by ear, for bring-up test T5 with SET=match (t5_prep.py). gsound.asm with four new
* screens: the same four notes from the DAC and from a cartridge in turn; S1 makes the DAC 3 dB softer (0 to 8). Then sounds 7, 6 and 1 of gsound.asm.
* Needs T5. Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later. Builds with lwasm.

SCR     equ     $2000           screen, physical $72000, 80 columns with attributes
CPU     equ     1789773         cycles a second
C4      equ     262
E4      equ     330
G4      equ     392
A4      equ     440
C5      equ     523
HP      macro                   a note: half a wave in turns of tone's loop (8 cycles each, 39 round it), and how many for so many ms
        fdb     (CPU/(2*\1)-39)/8,\2*\1/1000
        endm

        org     $3000
start   orcc    #$50
        lds     #$2FF0
        lda     #$4C            native video, MMU on, interrupts off
        sta     $FF90
        clr     $FF21           PIA 1 port A: DAC outputs
        lda     #$FE
        sta     $FF20
        lda     #$34
        sta     $FF01
        sta     $FF03
        sta     $FF21
        lda     #$3C            sound on
        sta     $FF23
        ldx     #SCR
        ldd     #$2000
clr1    std     ,x++
        cmpx    #SCR+24*160
        bne     clr1
        ldx     #$FFB0          paper blue, ink white, both colour sets
        ldd     #$093F
pal1    sta     ,x+
        cmpx    #$FFB8
        bne     pal1
pal2    stb     ,x+
        cmpx    #$FFC0
        bne     pal2
        ldd     #$0315          text, 8 lines a row, 192 lines, 80 columns, attributes
        std     $FF98
        lda     #$E4
        sta     $FF9D
        clra
        sta     $FF9A
        sta     $FF9C
        sta     $FF9E
        sta     $FF9F
        ldb     $FFE0
        stb     prog
        aslb
        ldx     #cards
        ldy     b,x
        ldx     #SCR+2*160+4
        lbsr    lines
        ldx     #SCR+20*160+4
        ldy     #foot
        lda     prog
        cmpa    #5
        bne     st0
        ldy     #foot6
        bra     st1a
st0     cmpa    #4
        bhs     st1a
        ldy     #footm
st1a    lbsr    lines
        clr     source
        clr     dstep
restart lds     #$2FF0
        lbsr    quiet
rel     lda     $FF00           S1 still down? Wait: looking at it slows the loops and their notes
        bita    #1
        beq     rel
        clr     keyst           it is up: the next press counts at once, not only after the first note
again   ldb     prog
        aslb
        ldx     #tests
        jsr     [b,x]
        ldb     #40
        lbsr    wait
        bra     again
tests   fdb     mo,mp,mg,ms,t7,t6,t1

* ---- 1: the CoCo's own DAC, as BASIC's and most games' sound
t1      ldy     #n_dac
        lbsr    say
scdac   ldu     #scale
sc1     ldd     ,u++
        beq     sc9
        ldx     ,u++
        bsr     tone
        lbsr    poll
        bra     sc1
sc9     rts
scale   HP      C4,400
        HP      E4,400
        HP      G4,400
        HP      C5,700
        fdb     0

* D = half a wave, X = how many: a square wave over the DAC's whole range
tone    std     hp
        ldb     #$FC
to1     stb     $FF20
        comb
        ldy     hp
to2     leay    -1,y
        bne     to2
        lda     $FF00           S1, in every half wave
        bita    #1
        beq     to4
        clr     keyst
to3     leax    -1,x
        bne     to1
        rts
to4     lbsr    poll
        bra     to3
* the same on both sides of Orchestra-90 (5 cycles a half wave longer)
qtone   std     hp
        ldb     #$FF
qt1     stb     $FF7A
        stb     $FF7B
        comb
        ldy     hp
qt2     leay    -1,y
        bne     qt2
        lda     $FF00
        bita    #1
        beq     qt4
        clr     keyst
qt3     leax    -1,x
        bne     qt1
        rts
qt4     lbsr    poll
        bra     qt3

* ---- 2: Orchestra-90, sine waves from a table, 28.4 thousand samples a second
t2      ldy     #n_left
        ldx     #$FF7A
        stx     d1
        stx     d2
        bsr     t2s
        ldy     #n_right
        ldx     #$FF7B
        stx     d1
        stx     d2
        bsr     t2s
        ldy     #n_both
        ldx     #$FF7A
        stx     d1
        leax    1,x
        stx     d2
t2s     lbsr    say
scorc   ldu     #oscale
os1     ldd     ,u++
        beq     os9
        std     inc
        ldd     ,u++
        std     cnt
        pshs    u
        ldu     #sine
        ldx     d1
        ldy     d2
os2     ldd     phase
        addd    inc
        std     phase
        anda    #$3F
        ldb     a,u
        stb     ,x
        stb     ,y
        lda     $FF00
        bita    #1
        beq     os4
os3     ldd     cnt
        subd    #1
        std     cnt
        bne     os2
        puls    u
        lbsr    poll
        bra     os1
os9     rts
os4     lbsr    poll
        bra     os3
SPS     equ     CPU/63
oscale  fdb     C4*16384/SPS,11400,E4*16384/SPS,11400,G4*16384/SPS,11400,C5*16384/SPS,19900,0

* ---- 3: CoCo PSG
PS      equ     125000          2 MHz / 16
psgw    macro
        ldd     #(\1)*256+(\2)
        std     $FF5E
        endm
t3      ldy     #n_one
        lbsr    say
        psgw    7,$38
        psgw    8,15
        ldy     #pscale
p1      ldx     ,y++
        beq     p2
        lda     #0
        lbsr    pper
        ldb     #27
        lbsr    wait
        bra     p1
p2      psgw    8,0
        ldy     #n_chord
        lbsr    say
        ldx     #PS/C4
        lda     #0
        lbsr    pper
        ldx     #PS/E4
        lda     #2
        lbsr    pper
        ldx     #PS/G4
        lda     #4
        lbsr    pper
        psgw    8,16            all three by the envelope: 1.5 s down
        psgw    9,16
        psgw    10,16
        psgw    11,$C6
        psgw    12,$2D
        psgw    13,0
        ldb     #100
        lbsr    wait
        ldy     #n_noise
        lbsr    say
        psgw    7,$37           noise in A alone, three bursts of 0.4 s
        psgw    9,0
        psgw    10,0
        psgw    12,$0C
        psgw    6,2
        psgw    13,0
        ldb     #30
        lbsr    wait
        psgw    6,10
        psgw    13,0
        ldb     #30
        lbsr    wait
        psgw    6,31
        psgw    13,0
        ldb     #30
        lbsr    wait
        psgw    8,0
        rts
* X = period into registers A (low) and A + 1
pper    pshs    a
        pshs    x
        ldb     1,s
        std     $FF5E
        lda     2,s
        inca
        ldb     ,s
        std     $FF5E
        leas    3,s
        rts
pscale  fdb     PS/C4,PS/E4,PS/G4,PS/C5,0

* ---- 4: Game Master
t4      ldy     #n_one
        lbsr    say
        lda     #$90
        sta     $FF41
        ldy     #pscale         4 MHz / 32: the same periods
g1      ldx     ,y++
        beq     g2
        lda     #$80
        lbsr    gper
        ldb     #27
        lbsr    wait
        bra     g1
g2      ldy     #n_chord
        lbsr    say
        ldx     #PS/C4
        lda     #$80
        lbsr    gper
        ldx     #PS/E4
        lda     #$A0
        lbsr    gper
        ldx     #PS/G4
        lda     #$C0
        lbsr    gper
        clr     cnt             volume 0 to 15 = 2 dB down each
g3      lda     cnt
        ora     #$90
        sta     $FF41
        adda    #$20
        sta     $FF41
        adda    #$20
        sta     $FF41
        ldb     #6
        lbsr    wait
        inc     cnt
        lda     cnt
        cmpa    #16
        bne     g3
        ldy     #n_noise
        lda     #$E4
        bsr     gnoise
        ldy     #n_buzz
        lda     #$E0
gnoise  pshs    a
        lbsr    say
        puls    a
        sta     cnt
g4      lda     cnt
        sta     $FF41
        lda     #$F0
        sta     $FF41
        ldb     #30
        lbsr    wait
        lda     #$FF
        sta     $FF41
        ldb     #4
        lbsr    wait
        inc     cnt
        lda     cnt
        anda    #3
        cmpa    #3
        bne     g4
        rts
* X = period, A = $80, $A0 or $C0: the voice
gper    sta     tmp
        tfr     x,d
        andb    #$0F
        orb     tmp
        stb     $FF41
        tfr     x,d
        lsra
        rorb
        lsra
        rorb
        lsrb
        lsrb
        stb     $FF41
        rts

* ---- 5: Symphony 12
AYC     equ     55930           0.8949 MHz / 16
t5      bsr     syinit
        ldy     #n_left
        lda     #%00000011      which chips: bit 0 = chip 1
        bsr     t5s
        ldy     #n_right
        lda     #%00001100
        bsr     t5s
        ldy     #n_twelve
        lda     #%00001111
t5s     sta     chips
        lbsr    say
        ldu     #chords
s1      ldd     ,u
        beq     s9
        lbsr    chord
        ldb     #45
        lbsr    wait
        leau    6,u
        bra     s1
s9      lbra    sysil
syinit  clr     $FF61           6821: both ports outputs
        clr     $FF63
        ldd     #$FF04
        sta     $FF60
        sta     $FF62
        stb     $FF61
        stb     $FF63
        clr     $FF62
        rts
chords  fdb     AYC/C4,AYC/E4,AYC/G4,AYC/220,AYC/C4,AYC/E4,AYC/175,AYC/220,AYC/C4,AYC/196,AYC/247,AYC/G4,0
* U = three periods: on every chip in chips, volume 15
chord   ldx     #0
ch1     ldb     ,u
        pshs    b
        ldb     1,u
        lda     #0
        bsr     ay
        puls    b
        lda     #1
        bsr     ay
        ldb     3,u
        lda     #2
        bsr     ay
        ldb     2,u
        lda     #3
        bsr     ay
        ldb     5,u
        lda     #4
        bsr     ay
        ldb     4,u
        lda     #5
        bsr     ay
        ldd     #$0738
        bsr     ay
        ldd     #$080F
        bsr     ay
        ldd     #$090F
        bsr     ay
        ldd     #$0A0F
        bra     ay
sysil   lda     #$0F
        sta     chips
        ldd     #$0800
        bsr     ay
        ldd     #$0900
        bsr     ay
        ldd     #$0A00
* register A = B in every chip in chips, all at once
ay      pshs    d
        lda     chips           bit n to bits 2n and 2n+1
        anda    #$0F
        ldx     #spread
        lda     a,x
        sta     tmp
        lda     ,s
        sta     $FF60
        lda     tmp
        sta     $FF62           BDIR and BC1: register number
        clr     $FF62
        lda     1,s
        sta     $FF60
        lda     tmp
        anda    #$AA
        sta     $FF62           BDIR: write
        clr     $FF62
        puls    d,pc
spread  fcb     $00,$03,$0C,$0F,$30,$33,$3C,$3F,$C0,$C3,$CC,$CF,$F0,$F3,$FC,$FF

* ---- 6: the same note from every source, until S1
t6      ldb     source
        aslb
        aslb
        ldx     #srcs
        abx
        ldy     ,x
        pshs    x
        lbsr    say
        puls    x
        jsr     [2,x]
t6w     ldb     #60             a chip plays on by itself
        lbsr    wait
        bra     t6w
srcs    fdb     n_s1,l1,n_s2,l2,n_s3,l3,n_s4,l4,n_s5,l5,n_s6,l6,n_s7,l7,n_s8,l8
NSRC    equ     8
l1      ldd     a440            a tenth of a second at a time
        ldx     #88
        lbsr    tone
        lbsr    poll
        bra     l1
l2      ldd     a440
        ldx     #88
        lbsr    qtone
        lbsr    poll
        bra     l2
a440    fdb     (CPU/(2*A4)-39)/8
l3      psgw    7,$38
        ldx     #PS/A4
        lda     #0
        lbsr    pper
        psgw    8,15
        rts
l4      bsr     l3
        ldx     #PS/880
        lda     #2
        lbsr    pper
        ldx     #PS/220
        lda     #4
        lbsr    pper
        psgw    9,15
        psgw    10,15
        rts
l5      ldx     #PS/A4
        lda     #$80
        lbsr    gper
        lda     #$90
        sta     $FF41
        rts
l6      bsr     l5
        ldx     #PS/880
        lda     #$A0
        lbsr    gper
        ldx     #PS/220
        lda     #$C0
        lbsr    gper
        ldd     #$B0D0
        sta     $FF41
        stb     $FF41
        rts
l7      lbsr    syinit
        lda     #%00001001      chips 1 and 4: one voice a side
        sta     chips
        ldd     #$0738
        lbsr    ay
        ldd     #AYC/A4
        lbsr    ay              register 0 (the high byte is 0)
        ldd     #$080F
        lbra    ay
l8      lbsr    syinit
        lda     #$0F
        sta     chips
        ldu     #oct
        lbra    chord
oct     fdb     AYC/A4,AYC/880,AYC/220

* ---- 7: music and effects together
t7      lbsr    syinit
        ldy     #n_mix
        lbsr    say
        lda     #$0F
        sta     chips
        ldu     #chords
m1      ldd     ,u
        beq     m9
        lbsr    chord
        ldb     #40
        lbsr    wait
        pshs    u
        ldu     #fx             the DAC: a falling zap
m2      ldd     ,u++
        beq     m3
        ldx     #12
        lbsr    tone
        bra     m2
m3      ldb     #30
        lbsr    wait
        lda     #$E4            Game Master: a burst of noise
        sta     $FF41
        lda     #$F0
m4      sta     $FF41
        ldb     #2
        lbsr    wait
        inca
        bne     m4
        ldb     #20
        lbsr    wait
        puls    u
        leau    6,u
        bra     m1
m9      rts
fx      fdb     60,70,82,95,110,128,150,175,205,240,280,330,0

* ---- B frames, looking at S1 in each. Keeps A, X, Y, U
wait    pshs    a
wa1     lda     $FF02           clears the flag
wa2     lda     $FF03
        bpl     wa2
        bsr     poll
        decb
        bne     wa1
        puls    a,pc
* S1 is the key in column 1, row 0. A new press: stop or, on screen 6, the next source
poll    pshs    a
        lda     #$FD
        sta     $FF02
        lda     $FF00
        coma
        anda    #1
        cmpa    keyst
        beq     po9
        sta     keyst
        tsta
        bne     hit
po9     puls    a,pc
hit     lda     prog
        cmpa    #4
        bhs     hit0
        inc     dstep
        lda     dstep
        cmpa    #9
        blo     hitm
        clr     dstep
hitm    lbra    restart
hit0    cmpa    #5
        bne     stop
        inc     source
        lda     source
        cmpa    #NSRC
        blo     hit1
        clr     source
hit1    lbra    restart
stop    lda     stopped
        eora    #1
        sta     stopped
        lbeq    restart
        lds     #$2FF0
        lbsr    quiet
        ldy     #n_stop
        bsr     say
stop1   ldb     #1
        bsr     wait
        bra     stop1

* everything off and on again: the chips are cleared, both DACs in the middle
quiet   lda     #$80
        sta     $FF20
        sta     $FF7A
        sta     $FF7B
        lda     #$FD            the key's column, for the tone loops
        sta     $FF02
        clra
        bsr     knock
        lda     #$78            Orchestra-90, PSG, Game Master, Symphony 12 at 0.895 MHz
knock   pshs    a
        lda     #$47
        sta     $FF8A
        lda     #$54
        sta     $FF8A
        lda     ,s
        sta     $FF89           the devices
        clra
        sta     $FF8A           control: none; locked
        puls    a,pc

* Y = text for the NOW line
say     ldx     #SCR+14*160+4
        pshs    x
        lda     #32
        ldb     #76
sa1     sta     ,x++
        decb
        bne     sa1
        puls    x
sa2     lda     ,y+
        beq     sa9
        sta     ,x++
        bra     sa2
sa9     rts
* Y = lines ended by 0, the last by another 0, to X on, two rows each
lines   pshs    x
li1     lda     ,y+
        beq     li2
        sta     ,x++
        bra     li1
li2     puls    x
        leax    320,x
        lda     ,y
        bne     lines
        rts

cards   fdb     cm1,cm2,cm3,cm4,c7,c6,c1
c1      fcn     "SOUND 1   THE COCO'S OWN DAC"
        fcn     "FOUR NOTES GOING UP, SQUARE WAVES, FULL VOLUME, THE SAME ON BOTH SIDES."
        fcb     0
c2      fcn     "SOUND 2   ORCHESTRA-90"
        fcn     "FOUR NOTES GOING UP, SOFT AND ROUND (SINE WAVES), CLEAN."
        fcn     "LEFT SPEAKER, THEN RIGHT, THEN BOTH."
        fcb     0
c3      fcn     "SOUND 3   COCO PSG"
        fcn     "FOUR NOTES; A CHORD FADING OUT; THREE BURSTS OF NOISE, EACH DEEPER."
        fcb     0
c4      fcn     "SOUND 4   GAME MASTER"
        fcn     "FOUR NOTES, THE SAME AS SOUND 3; A CHORD FADING IN SMALL STEPS;"
        fcn     "THREE BURSTS OF NOISE, THREE OF BUZZ, EACH DEEPER."
        fcb     0
c5      fcn     "SOUND 5   SYMPHONY 12"
        fcn     "FOUR CHORDS ON THE LEFT, ON THE RIGHT, THEN ALL TWELVE VOICES ON BOTH."
        fcb     0
c6      fcn     "SOUND 6   HOW LOUD IS EACH?"
        fcn     "ONE NOTE (A, 440 HZ) FROM ONE SOURCE UNTIL YOU PRESS S1. WHICH ARE TOO"
        fcn     "LOUD OR TOO SOFT NEXT TO THE COCO'S DAC? GOES ROUND AND ROUND."
        fcb     0
c7      fcn     "SOUND 7   MUSIC AND EFFECTS TOGETHER"
        fcn     "SYMPHONY 12 CHORDS, WITH A ZAP FROM THE DAC AND NOISE FROM THE GAME MASTER"
        fcn     "OVER THEM. THE MUSIC MUST NOT CRACKLE, DIP OR STOP."
        fcb     0
foot    fcn     "S2: NEXT SOUND     S1: STOP / START AGAIN"
        fcb     0
foot6   fcn     "S2: NEXT SOUND     S1: NEXT SOURCE"
        fcb     0
n_dac   fcn     "NOW: FOUR NOTES"
n_left  fcn     "NOW: LEFT"
n_right fcn     "NOW: RIGHT"
n_both  fcn     "NOW: BOTH"
n_one   fcn     "NOW: FOUR NOTES, ONE VOICE"
n_chord fcn     "NOW: CHORD FADING OUT"
n_noise fcn     "NOW: NOISE"
n_buzz  fcn     "NOW: BUZZ"
n_twelve fcn    "NOW: ALL TWELVE VOICES"
n_mix   fcn     "NOW: TOGETHER"
n_stop  fcn     "STOPPED. IT MUST BE SILENT NOW"
n_s1    fcn     "NOW: 1 OF 8   COCO DAC"
n_s2    fcn     "NOW: 2 OF 8   ORCHESTRA-90, BOTH SIDES"
n_s3    fcn     "NOW: 3 OF 8   COCO PSG, ONE VOICE"
n_s4    fcn     "NOW: 4 OF 8   COCO PSG, THREE VOICES (THREE OCTAVES)"
n_s5    fcn     "NOW: 5 OF 8   GAME MASTER, ONE VOICE"
n_s6    fcn     "NOW: 6 OF 8   GAME MASTER, THREE VOICES (THREE OCTAVES)"
n_s7    fcn     "NOW: 7 OF 8   SYMPHONY 12, ONE VOICE A SIDE"
n_s8    fcn     "NOW: 8 OF 8   SYMPHONY 12, ALL TWELVE VOICES (THREE OCTAVES)"
* ---- the DAC and a cartridge in turn, the same four notes; the DAC dstep x 3 dB softer
mo      lbsr    mdac
        ldx     #$FF7A
        stx     d1
        leax    1,x
        stx     d2
        ldd     #oscale2
        lbra    morg
mp      lbsr    mdac
        ldy     #n_mp
        lbsr    say
        psgw    7,$38
        psgw    8,15
        psgw    9,15
        psgw    10,15
        ldy     #tri
mp1     ldx     ,y++
        beq     mp2
        lda     #0
        lbsr    pper
        ldx     ,y++
        lda     #2
        lbsr    pper
        ldx     ,y++
        lda     #4
        lbsr    pper
        ldb     #18
        lbsr    wait
        bra     mp1
mp2     psgw    8,0
        psgw    9,0
        psgw    10,0
        rts
mg      lbsr    mdac
        ldy     #n_mg
        lbsr    say
        ldd     #$90B0
        sta     $FF41
        stb     $FF41
        lda     #$D0
        sta     $FF41
        ldy     #tri
mg1     ldx     ,y++
        beq     mg2
        lda     #$80
        lbsr    gper
        ldx     ,y++
        lda     #$A0
        lbsr    gper
        ldx     ,y++
        lda     #$C0
        lbsr    gper
        ldb     #18
        lbsr    wait
        bra     mg1
mg2     ldd     #$9FBF
        sta     $FF41
        stb     $FF41
        lda     #$DF
        sta     $FF41
        rts
ms      lbsr    mdac
        ldy     #n_ms
        lbsr    say
        lbsr    syinit
        lda     #$0F
        sta     chips
        ldu     #tris
ms1     ldd     ,u
        beq     ms2
        lbsr    chord
        ldb     #18
        lbsr    wait
        leau    6,u
        bra     ms1
ms2     lbra    sysil
tri     fdb     PS/C4,PS/523,PS/131,PS/E4,PS/659,PS/165,PS/G4,PS/784,PS/196,PS/C5,PS/1047,PS/C4,0
tris    fdb     AYC/C4,AYC/523,AYC/131,AYC/E4,AYC/659,AYC/165,AYC/G4,AYC/784,AYC/196,AYC/C5,AYC/1047,AYC/C4,0
mdac    lda     dstep
        ldb     #12
        mul
        addd    #n_dl
        tfr     d,y
        lbsr    say
        ldx     #dhi
        lda     dstep
        ldb     a,x
        stb     dval
        ldx     #dma
        ldb     a,x
        stb     dmask
        ldu     #mscale
md1     ldd     ,u++
        beq     md9
        ldx     ,u++
        std     hp
        ldb     dval
md2     stb     $FF20
        eorb    dmask
        ldy     hp
md3     leay    -1,y
        bne     md3
        lda     $FF00
        bita    #1
        beq     md5
        clr     keyst
md4     leax    -1,x
        bne     md2
        lbsr    poll
        bra     md1
md5     lbsr    poll
        bra     md4
md9     rts
mscale  HP      C4,300
        HP      E4,300
        HP      G4,300
        HP      C5,300
        fdb     0
morg    ldy     #n_mo
        lbsr    say
        ldu     #oscale2
mo1     ldd     ,u++
        beq     mo9
        std     inc
        ldd     ,u++
        std     cnt
        pshs    u
        ldu     #organ
        ldx     d1
        ldy     d2
mo2     ldd     phase
        addd    inc
        std     phase
        anda    #$3F
        ldb     a,u
        stb     ,x
        stb     ,y
        lda     $FF00
        bita    #1
        beq     mo4
mo3     ldd     cnt
        subd    #1
        std     cnt
        bne     mo2
        puls    u
        lbsr    poll
        bra     mo1
mo9     lda     #$80
        sta     $FF7A
        sta     $FF7B
        rts
mo4     lbsr    poll
        bra     mo3
oscale2 fdb     C4*16384/SPS,8500,E4*16384/SPS,8500,G4*16384/SPS,8500,C5*16384/SPS,8500,0
dhi     fcb     252,216,192,172,160,148,144,140,136
dma     fcb     252,252,128,248,192,252,224,248,240
n_dl    fcn     "NOW: DAC  0"
        fcn     "NOW: DAC  1"
        fcn     "NOW: DAC  2"
        fcn     "NOW: DAC  3"
        fcn     "NOW: DAC  4"
        fcn     "NOW: DAC  5"
        fcn     "NOW: DAC  6"
        fcn     "NOW: DAC  7"
        fcn     "NOW: DAC  8"
n_mo    fcn     "NOW:                ORCHESTRA-90"
n_mp    fcn     "NOW:                COCO PSG"
n_mg    fcn     "NOW:                GAME MASTER"
n_ms    fcn     "NOW:                SYMPHONY 12"
cm1     fcn     "MATCH 1   ORCHESTRA-90 AGAINST THE COCO'S DAC"
        fcn     "FOUR NOTES FROM THE DAC, THEN THE SAME FROM ORCHESTRA-90, OVER AND OVER."
        fcn     "PRESS S1 UNTIL BOTH SOUND EQUALLY LOUD, AND WRITE DOWN THE DAC NUMBER."
        fcb     0
cm2     fcn     "MATCH 2   COCO PSG AGAINST THE COCO'S DAC"
        fcn     "FOUR NOTES FROM THE DAC, THEN THE SAME FROM THE PSG, OVER AND OVER."
        fcn     "PRESS S1 UNTIL BOTH SOUND EQUALLY LOUD, AND WRITE DOWN THE DAC NUMBER."
        fcb     0
cm3     fcn     "MATCH 3   GAME MASTER AGAINST THE COCO'S DAC"
        fcn     "FOUR NOTES FROM THE DAC, THEN THE SAME FROM THE GAME MASTER, OVER AND OVER."
        fcn     "PRESS S1 UNTIL BOTH SOUND EQUALLY LOUD, AND WRITE DOWN THE DAC NUMBER."
        fcb     0
cm4     fcn     "MATCH 4   SYMPHONY 12 AGAINST THE COCO'S DAC"
        fcn     "FOUR NOTES FROM THE DAC, THEN THE SAME FROM SYMPHONY 12, OVER AND OVER."
        fcn     "PRESS S1 UNTIL BOTH SOUND EQUALLY LOUD, AND WRITE DOWN THE DAC NUMBER."
        fcb     0
footm   fcn     "S2: NEXT SCREEN    S1: DAC ONE STEP SOFTER (AFTER 8 COMES 0, THE LOUDEST)"
        fcb     0
organ   includebin "organ.bin"
dstep   fcb     0
dval    fcb     0
dmask   fcb     0
sine    includebin "sine.bin"   64 samples, 1 to 255 round 128 (t5_prep.py)
prog    fcb     0
source  fcb     0
stopped fcb     0
keyst   fcb     0
chips   fcb     0
tmp     fcb     0
hp      fdb     0
cnt     fdb     0
inc     fdb     0
phase   fdb     0
d1      fdb     0
d2      fdb     0
        end     start
