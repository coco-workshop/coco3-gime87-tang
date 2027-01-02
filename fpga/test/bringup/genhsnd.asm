* SPDX-License-Identifier: GPL-3.0-or-later
* Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
* SET=samples: 32,768 samples into RAM at $68000, pages $34-$37, and the sample player started on them (voice 0): eight notes, each dying away, or (TONE) one steady tone of 500 Hz.
* Included after unlock. Made from one wave of 64 samples, unsigned, its middle at 127.
sound   lda     #$34
        sta     sndpg
        sta     $FFA2
        ldx     #$4000
        ldy     #notes
sn1     ldd     ,y++            a note: 4,096 samples. Its pitch: 65,536 x Hz / 32,000
        std     nin
        ldd     #0
        std     phs
        lda     #255
        sta     vol
        clr     cvol
sn2     ldd     phs
        addd    nin
        std     phs
        lsra
        lsra
        ldu     #sine
        lda     a,u
        ldb     vol
        mul
        adda    cvol
        sta     ,x+
        tfr     x,d
        bitb    #$0F
        bne     sn2
        ifndef  TONE
        pshs    d
        dec     vol             softer every 16 samples; cvol keeps the middle where it is
        ldb     vol
        comb
        lsrb
        stb     cvol
        puls    d
        endc
        anda    #$0F
        cmpd    #0
        bne     sn2
        cmpx    #$6000
        bne     sn1
        ldx     #$4000
        inc     sndpg
        lda     sndpg
        sta     $FFA2
        cmpa    #$38
        bne     sn1
        lda     #$34            the player's table: one entry in the sound's first 256 bytes, which are not played
        sta     $FFA2
        ldx     #$4000
        ldy     #voice
sn3     lda     ,y+
        sta     ,x+
        cmpx    #$4010
        bne     sn3
        lda     #$38
        sta     $FFA2
        lda     $FF8A
        ldd     #$4754          $FF89 bit 2: the device
        sta     $FF8A
        stb     $FF8A
        lda     #$04
        sta     $FF89
        lda     #$01            and the enhanced modes
        sta     $FF8A
        ldd     #$4006          the table: $0680 x 256
        bsr     sfn
        ldd     #$4180
        bsr     sfn
        ldd     #$4201          go
sfn     pshs    d               B to function register A
        lda     $FF8A
        ldd     #$4746
        sta     $FF8A
        stb     $FF8A
        puls    d
        std     $FF89
        rts
slate   lda     $FF8A           B = samples that came too late
        ldd     #$4746
        sta     $FF8A
        stb     $FF8A
        lda     #$45
        sta     $FF89
        ldb     $FF8A
        rts
* signed or not: bit 5, a loop: bit 6; rate 32,000; both sides half as loud as they can be, as the trial was; page $34, place $100; length 32,512; the loop is all of it
voice   fcb     $E0,0,$AA,$AB,128,128,0,$34,1,0,0,$7F,0,0,0,0
sndpg   fcb     0
nin     fdb     0
phs     fdb     0
vol     fcb     0
cvol    fcb     0
        ifdef   TONE
notes   fdb     1024,1024,1024,1024,1024,1024,1024,1024
        else
notes   fdb     1072,1350,1606,2143,1606,1350,1606,1350
        endc
