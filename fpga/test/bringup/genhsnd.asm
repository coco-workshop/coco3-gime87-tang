* SPDX-License-Identifier: GPL-3.0-or-later
* Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
* SET=samples: 32,768 samples into RAM at $68000, pages $34-$37, and the sample player's trial started on them: eight notes, each dying away, or (TONE) one steady tone of 500 Hz.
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
        lda     $FF8A
        ldd     #$4754          $FF89 bit 2: the device
        sta     $FF8A
        stb     $FF8A
        lda     #$04
        sta     $FF89
        lda     #$01            and the enhanced modes
        sta     $FF8A
        ldd     #$4006          where: $0680 x 256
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
        lda     #$44
        sta     $FF89
        ldb     $FF8A
        rts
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
