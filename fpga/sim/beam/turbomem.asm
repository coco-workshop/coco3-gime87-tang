* SPDX-License-Identifier: GPL-3.0-or-later
* Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
* Turbo RAM check under the heaviest picture (160 bytes a row, 16 colours): blocks written with PSHU, STD and CLR bursts, read back
* and compared, for ever. $7D00-01 = blocks done, $7D02-03 = bytes wrong. SPEED is replaced by the value for $FFD9.
 org $3000
start orcc #$50
 lds #$7cf0
 lda #$4c
 sta $ff90
 clra
 sta $ff91
 lda #$34
 sta $ff01
 sta $ff03
 clr >$7d00
 clr >$7d01
 clr >$7d02
 clr >$7d03
 lda #$80
 sta $ff98
 lda #$1e
 sta $ff99
 lda #$c0
 sta $ff9d
 clra
 sta $ff9c
 sta $ff9e
 sta $ff9f
 lda #SPEED
 sta $ffd9
 lda #1
loop sta seed
* write 240 bytes downwards: 20 x (D X Y = 6 bytes, U stack) x 2
 ldu #$5100
 ldb seed
 ldx #$1234
 ldy #$a5c3
 lda #20
 sta cnt
w1 tfr b,a
 pshu d,x,y
 pshu d,x,y
 incb
 abx
 dec cnt
 bne w1
 std $5200
 std $5202
 std $5204
 clr $5206
 clr $5207
 stx $5208
* read back
 ldu #$5100
 ldb seed
 ldx #$1234
 lda #20
 sta cnt
r1 leau -12,u
 stb tmp
 lda tmp
 cmpa ,u
 lbne bad
 cmpa 1,u
 lbne bad
 cmpa 6,u
 lbne bad
 cmpa 7,u
 lbne bad
 cmpx 2,u
 lbne bad
 cmpx 8,u
 lbne bad
 cmpy 4,u
 lbne bad
 cmpy 10,u
 lbne bad
 incb
 abx
 dec cnt
 bne r1
 cmpx $5208
 bne bad
 ldd $5206
 bne bad
 ldd >$7d00
 addd #1
 std >$7d00
next lda seed
 inca
 lbra loop
bad ldd >$7d02
 addd #1
 std >$7d02
 bra next
seed fcb 0
cnt fcb 0
tmp fcb 0
 end start
