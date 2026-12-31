* SPDX-License-Identifier: GPL-3.0-or-later
* Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
* Frame of the generated tests (programs.py): page 0 at physical $74000 blank, page 1 at $76000 striped
 org $3000
start orcc #$50
 lds #$2f00
 lda #$4c
 sta $ff90
 clra
 sta $ff91
 lda #$34
 sta $ff01
 sta $ff03
 lda $ff00
 lda $ff02
 ldx #$4000
f1 clr ,x+
 cmpx #$5e00
 bne f1
 ldx #$6000
 lda #$55
f2 sta ,x+
 cmpx #$7e00
 bne f2
 clra
 sta $ff9c
 sta $ff9e
 sta $ff9f
 sta $ffb0
 lda #$3f
 sta $ffb1
 lda #$24
 sta $ffb2
 lda #$12
 sta $ffb3
 lda #$1b
 sta $ff9a
 sta $ffd9
*INIT*
 lda #$35
 sta $ff03
 lda $ff02
*LOOP*
 end start
