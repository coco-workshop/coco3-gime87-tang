* SPDX-License-Identifier: GPL-3.0-or-later
* Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
* Start-up ROM for the program tests: a state like BASIC leaves, then the program at $3000
 org $8000
start orcc #$50
w lda >$7e00
 cmpa #$a5
 bne w
 clr >$7e00
 clra
 tfr a,dp
 lds #$7fd0
 sta $ff91
 sta $ff92
 sta $ff93
 sta $ffd8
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
 lda #$cc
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
 jmp $3000
pal fcb 18,54,9,36,63,27,45,38,0,18,0,63,0,18,0,38
 fill $12,$8c1b-*
go lbra start                   $FFFF holds $1b, as in the CoCo 3 ROM (regs.py, empty)
 fill $12,$fff0-*
 fdb start,$feee,$fef1,$fef4,$fef7,$fefa,$fefd,go
