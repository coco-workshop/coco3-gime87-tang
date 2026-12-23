* GPHASE: where the horizontal raster sits against the CPU clock (E), for every video mode (requirement 8)
* The GIME87's /HS and HBORD move against E by whole 2-dot steps with the video mode (seen in the width captures).
* This holds each mode for 4 frames so a logic analyser can measure the /HS-to-E phase, then checks the phase is the
* same however the mode write lands in the line. Nothing useful shows on screen; reset to leave.
* Marker B pulses N times (marker A low) before each window, then marker A is high for the window:
*  N=1-8    graphics, $FF99 HRES 0-7, 2 colours          N=9-16   text, HRES 0-7, no attributes
*  N=17-24  text, HRES 0-7, attributes                    N=25     CoCo-compatible (VDG) text
*  N=26     graphics HRES 2, after a mode write at a stepped point in the line (16 windows, 3 frames each)
*  N=27-29  0.89 MHz: graphics HRES 0, 2, 4
* Runs at 1.79 MHz except N=27-29; interrupts masked; repeats forever.
* LOADM"GPHASE":EXEC     Builds with lwasm or build.py. Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.

MODE    equ     $2F80
K       equ     $2F81

        org     $3000
start   orcc    #$50
        lds     #$2F00
        lda     #$6C            INIT0: native video, MMU, GIME IRQ enabled (polled only), vector RAM, standard SCS
        sta     $FF90
        clra
        sta     $FF91
        sta     $FF92
        sta     $FF93
        sta     $FF94
        sta     $FF95
        ldx     #$FFA0          MMU as BASIC: $38-$3F in both tasks
        ldb     #16
        lda     #$38
mmu     sta     ,x+
        inca
        cmpa    #$40
        bne     mmu2
        lda     #$38
mmu2    decb
        bne     mmu
        lda     #$34            PIA0 interrupts off, flags cleared
        sta     $FF01
        sta     $FF03
        lda     $FF00
        lda     $FF02
        clra
        sta     $FF9A
        sta     $FF9B
        sta     $FF9C
        sta     $FF9E
        sta     $FF9F
        lda     #$E8
        sta     $FF9D
        lda     #$08            VBORD only, polled
        sta     $FF92
        lda     $FF92
        lda     #$02            markers low
        sta     $FF20

main    sta     $FFD9           1.79 MHz
        clra
        sta     MODE
mloop   ldb     MODE            $FF99: HRES = MODE bits 0-2; attributes (CRES 1) for MODE 16-23
        lda     MODE
        anda    #7
        lsla
        lsla
        cmpb    #16
        blo     m1
        adda    #1
m1      sta     $FF99
        lda     #$80            graphics for MODE 0-7, text otherwise
        cmpb    #8
        blo     m2
        clra
m2      sta     $FF98
        incb
        jsr     mark
        ldb     #4
        jsr     frames
        jsr     unmark
        lda     MODE
        inca
        sta     MODE
        cmpa    #24
        bne     mloop

        lda     #$EC            CoCo-compatible text: INIT0 COCO on, VDG text
        sta     $FF90
        clra
        sta     $FF22
        ldb     #25
        jsr     mark
        ldb     #4
        jsr     frames
        jsr     unmark
        lda     #$6C
        sta     $FF90

        lda     #$80            graphics, then HRES 2 written at a stepped point after VBORD
        sta     $FF98
        clra
        sta     K
kloop   clra
        sta     $FF99           HRES 0 for 2 frames
        ldb     #2
        jsr     frames
        ldb     K               wait 5K cycles
        incb
kd      decb
        bne     kd
        lda     #$08
        sta     $FF99           HRES 2
        ldb     #26
        jsr     mark
        ldb     #3
        jsr     frames
        jsr     unmark
        lda     K
        adda    #3              steps of 15 cycles: every residue of the 4-cycle fetch period, and wider
        sta     K
        cmpa    #48
        blo     kloop

        sta     $FFD8           0.89 MHz: graphics HRES 0, 2, 4
        clra
        sta     $FF99
        ldb     #27
        jsr     mark
        ldb     #4
        jsr     frames
        jsr     unmark
        lda     #$08
        sta     $FF99
        ldb     #28
        jsr     mark
        ldb     #4
        jsr     frames
        jsr     unmark
        lda     #$10
        sta     $FF99
        ldb     #29
        jsr     mark
        ldb     #4
        jsr     frames
        jsr     unmark
        jmp     main

* marker B pulses B times with marker A low, then marker A high
mark    lda     #$42
        sta     $FF20
        lda     #$02
        sta     $FF20
        decb
        bne     mark
        lda     #$82
        sta     $FF20
        rts
unmark  lda     #$02
        sta     $FF20
        rts

* wait for B VBORDs
frames  lda     $FF92
fr1     lda     $FF92
        bita    #$08
        beq     fr1
        decb
        bne     fr1
        rts
        end     start
