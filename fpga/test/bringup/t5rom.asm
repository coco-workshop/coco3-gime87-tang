* GIME-TANG bring-up test T5: the start-up ROM. A state like BASIC leaves, then the chosen program, unpacked from its
* .BIN file and run. Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later. Assembled by t5_prep.py, which adds TABLE and the files.
 org $8000
start orcc #$50
 clra
 tfr a,dp
 sta $ff91
 sta $ff92
 sta $ff93
 sta $ffd8
 sta $ff94
 sta $ff95
 sta $ff98
 sta $ff99
 sta $ff9a
 sta $ff9d
 sta $ff9e
 sta $ff9f
 lda #$0f
 sta $ff9c
 ldx #$ffa0
 lda #$38
m sta 8,x
 sta ,x+
 inca
 cmpa #$40
 bne m
 lda #$ce the whole 32K ROM while the programs are unpacked: they reach past $C000
 sta $ff90
 clra
 sta $ff01
 sta $ff03
 sta $ff21
 sta $ff23
 sta $ff00
 sta $ff20
 coma
 sta $ff02
 lda #$f8
 sta $ff22
 lda #$34
 sta $ff01
 sta $ff03
 sta $ff21
 sta $ff23
 clr $ff20
 clr $ff22
 clr $ff02
 ldx #$ffb0
 ldy #pal
p lda ,y+
 sta ,x+
 cmpx #$ffc0
 bne p
 ldx #$ffc0
s sta ,x++
 cmpx #$ffd4
 bne s
 sta $ffc7
 sta $ffd9
 ldx #0
 ldd #0
c std ,x++
 cmpx #$8000
 bne c
 lds #$7fd0
 ldb $ffe0
 clra
 aslb
 ldy #table
 ldy d,y
seg lda ,y+
 bne run
 ldd ,y++
 ldx ,y++
 tfr d,u
b lda ,y+
 sta ,x+
 leau -1,u
 cmpu #0
 bne b
 bra seg
run ldx 2,y
 lda #$cc as BASIC leaves it
 sta $ff90
 jmp ,x
pal fcb 18,54,9,36,63,27,45,38,0,18,0,63,0,18,0,38
table equ *
