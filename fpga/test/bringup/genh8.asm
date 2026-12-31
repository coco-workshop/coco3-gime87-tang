* GENH8: 80-column text above, a 320-dot picture in 256 colours below, switched in every frame. For bring-up test T5, SET=enhanced.
* Timed by counting cycles from field sync, as our GIME87 tests do. Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.
SCR     equ     $4000           text, then the picture straight behind it: physical $60000
W       equ     320
LINES   equ     97              96 and one more, the same as the last
CELL    equ     6
PPAGE   equ     $30
PSTART  equ     11*160+320      the step from the last row of text is already a wide one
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
        lbsr    unlock
        ldu     #deftab
        clrb
        lbsr    load256
        lbsr    draw
        lda     #$30
        sta     $FFA2
        ldx     #SCR
        ldd     #$2000
cd1     std     ,x++
        cmpx    #SCR+12*160
        bne     cd1
        ldy     #texts
cd2     ldx     ,y++
        beq     cd9
cd3     lda     ,y+
        beq     cd2
        sta     ,x++
        bra     cd3
cd9     ldx     #pal
        ldy     #$FFB0
rg1     lda     ,x+
        sta     ,y+
        cmpy    #$FFC0
        bne     rg1
        lda     #$C0
        sta     $FF9D
        clra
        sta     $FF9C
        sta     $FF9E
        sta     $FF9F
        lda     #$24            a red border, to see the line between
        sta     $FF9A
        lda     #$35            field sync wakes the CPU (the interrupt itself stays masked)
        sta     $FF03
        lda     $FF02
loop    sync
        lda     $FF02
        lda     #$03            text
        sta     $FF98
        lda     #$15
        sta     $FF99
        ldx     #1962           to the border between lines 137 and 138: 8 cycles a round
dl      leax    -1,x
        bne     dl
        ldd     #$C007
        std     $FF98           both at once
        bra     loop
mkline  lda     yy
        cmpa    #96
        lbne    chart
        rts
pal     fcb     0,0,0,0,0,0,0,0,63,0,0,0,0,0,0,0
texts   include "genhtext.asm"
        fdb     0
        include "genhlib.asm"
        include "genhtab.asm"
linebuf rmb     320
        end     start
