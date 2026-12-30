* CARTS: turns GIME-TANG's virtual cartridges on and off ($FF89, opened at $FF8A, docs/REGISTERS.md). LOADM"CARTS":EXEC from Disk BASIC, any CPU, any WIDTH.
* Copyright (c) 2026 Daniel Spears (coco-workshop). GPL-3.0-or-later. Builds with lwasm (build.sh).
* -DFAKE: for a test in an emulator, a few bytes of RAM play the registers; FAKE is what the build has (setting bits).

CHROUT  equ     $A002           BASIC's vectors: print A; read a key (Z set: none)
POLCAT  equ     $A000
CLRSCR  equ     $A928           BASIC's CLS (32 columns)
HRWIDTH equ     $E7             0 = 32 columns
BITS    equ     %11111000       the bits this program offers: 3 Orchestra-90, 4 PSG, 5 Game Master, 6 Symphony 12, 7 the sound clock

        org     $3000
start   lbsr    read
        lda     id
        anda    #$F0
        cmpa    #$A0            high half A: GIME-TANG
        beq     found
no      ldx     #m_no
        lbra    print
found   lda     id
        cmpa    #$A3            $FF89 came with version 3
        blo     no
        lda     set             what does this build have? Absent parts' bits stay 0.
        sta     keep
        ora     #BITS
        lbsr    write
        lbsr    read
        lda     set
        anda    #BITS
        sta     have
        lda     keep
        lbsr    write
menu    lda     have
        lbeq    none
        lbsr    read
        tst     <HRWIDTH        32 columns: clear the screen
        bne     mn1
        jsr     CLRSCR
mn1     ldx     #m_top
        lbsr    print
        ldy     #items
it1     ldx     ,y              a line for each cartridge
        beq     it9
        lbsr    print
        ldb     2,y
        ldx     #m_unused       the clock without a card that runs from it
        tstb
        bmi     it3
        ldx     #m_absent
it3     bitb    have
        beq     it2
        ldx     3,y             its word for off
        bitb    set
        beq     it2
        ldx     5,y             and for on
it2     lbsr    print
        leay    7,y
        bra     it1
it9     ldx     #m_foot
        lbsr    print
key     jsr     [POLCAT]
        beq     key
        cmpa    #13             ENTER or BREAK: done
        beq     done
        cmpa    #3
        beq     done
        cmpa    #'0'
        beq     alloff
        suba    #'1'
        blo     key
        cmpa    #4
        bhi     key
        ldb     #7
        mul
        ldx     #items+2
        abx
        ldb     ,x
        bitb    have
        beq     key             not in this build
        eorb    set
        tfr     b,a
        bra     put
alloff  lda     set
        anda    #^BITS
put     lbsr    write
        lbra    menu
done    ldx     #m_done
        bra     print
none    ldx     #m_none

print   lda     ,x+
        beq     prt9
        pshs    x
        jsr     [CHROUT]
        puls    x
        bra     print
prt9    rts

        ifndef  FAKE
* the key, then the devices; the control byte, which is left alone, and the identification: the second read locks
read    pshs    cc
        orcc    #$50
        bsr     knock
        lda     $FF89
        sta     set
        lda     $FF8A
        lda     $FF8A
        sta     id
        puls    cc,pc
* the key, then A as the new devices; two reads lock
write   pshs    cc,a
        orcc    #$50
        bsr     knock
        lda     1,s
        sta     $FF89
        lda     $FF8A
        lda     $FF8A
        puls    cc,a,pc
knock   lda     $FF8A           drops a key left half entered
        lda     #$47
        sta     $FF8A
        lda     #$54
        sta     $FF8A
        rts
        else
read    lda     cell
        sta     set
        lda     #$A3
        sta     id
        rts
write   pshs    a
        anda    #FAKE
        sta     cell
        puls    a,pc
cell    fcb     $08
        endc

CR      equ     13
items   fdb     i1
        fcb     %00001000
        fdb     m_off,m_on
        fdb     i2
        fcb     %00010000
        fdb     m_off,m_on
        fdb     i3
        fcb     %00100000
        fdb     m_off,m_on
        fdb     i4
        fcb     %01000000
        fdb     m_off,m_on
        fdb     i5
        fcb     %10000000
        fdb     m_fix,m_cpu
        fdb     0
i1      fcn     "1 ORCHESTRA-90    "
i2      fcn     "2 COCO PSG        "
i3      fcn     "3 GAME MASTER     "
i4      fcn     "4 SYMPHONY 12     "
i5      fcn     "5 SOUND CLOCK     "
m_on    fcb     'O','N',CR,0
m_off   fcb     'O','F','F',CR,0
m_fix   fcc     "FIXED"
        fcb     CR,0
m_cpu   fcc     "FOLLOWS CPU"
        fcb     CR,0
m_unused fcc    "NOT USED"
        fcb     CR,0
m_absent fcc    "NOT BUILT IN"
        fcb     CR,0
m_top   fcb     CR
        fcc     "GIME-TANG VIRTUAL CARTRIDGES"
        fcb     CR,CR,0
m_foot  fcb     CR
        fcc     "1-5 CHANGE   0 ALL OFF"
        fcb     CR
        fcc     "ENTER DONE"
        fcb     CR,CR
        fcc     "TURN A CARTRIDGE OFF HERE IF"
        fcb     CR
        fcc     "THE REAL ONE IS PLUGGED IN."
        fcb     CR
        fcc     "SYMPHONY 12 OFF WITH COCOFLASH."
        fcb     CR,0
m_done  fcb     CR
        fcc     "KEPT UNTIL POWER-OFF."
        fcb     CR,0
m_no    fcb     CR
        fcc     "NO GIME-TANG WITH VIRTUAL"
        fcb     CR
        fcc     "CARTRIDGES FOUND."
        fcb     CR,0
m_none  fcb     CR
        fcc     "GIME-TANG FOUND, BUILT WITHOUT"
        fcb     CR
        fcc     "VIRTUAL CARTRIDGES."
        fcb     CR,0
set     fcb     0
id      fcb     0
have    fcb     0
keep    fcb     0
        end     start
