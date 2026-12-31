* SPDX-License-Identifier: GPL-3.0-or-later
* Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
* As still.asm, with a loop that writes to RAM all the time
 org $8000
start orcc #$50
 clra
 sta $ff90
 sta $ff91
 sta $ff92
 sta $ff93
 sta $ffd9
 lds #$7d80
 ldb #$80
 stb $ff90
 ldy #$1234
 ldu #$5678
loop lda >$7e00
 cmpa #$a5
 beq go
 pshs cc,d,dp,x,y,u
 pshs cc,d,dp,x,y,u
 puls cc,d,dp,x,y,u
 std >$7d90
 std >$7d92
 stx >$7d94
 puls cc,d,dp,x,y,u
 bra loop
go clr >$7e00
 ldx #$7e02
n ldy ,x++
 beq loop
 lda ,x+
 sta ,y
 bra n
 fill $12,$fffe-*
 fdb start
