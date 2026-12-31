* SPDX-License-Identifier: GPL-3.0-or-later
* Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
* ROM for the still-screen tests: takes register writes from RAM at $7E02 when $7E00 is $A5
 org $8000
start orcc #$50
 clra
 sta $ff90
 sta $ff91
 sta $ff92
 sta $ff93
 sta $ffd9
 ldb #$80
 stb $ff90
loop lda >$7e00
 cmpa #$a5
 bne loop
 clr >$7e00
 ldx #$7e02
n ldy ,x++
 beq loop
 lda ,x+
 sta ,y
 bra n
 fill $12,$fffe-*
 fdb start
