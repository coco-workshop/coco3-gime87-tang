#!/usr/bin/env python3
"""Writes gscr1-5.asm: GIME scroll tests (requirement 8). Run once; the .asm files are the source of record.
GPL-3.0-or-later, (c) 2026 Daniel Spears"""
HEAD = '''* {name}: {title} (requirement 8, scroll tests; photo only)
{desc}
* Native 40-column text, 8 lines a row, 24 rows; screen A at physical $74000 holds A-Z repeating byte by byte,
* screen B at $76000 holds 0-9. White on blue, black border. 1.79 MHz, interrupts masked. Reset to leave.
* LOADM"{name}":EXEC     Builds with lwasm or build.py. Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.

SCRA    equ     $4000           physical $74000 (MMU slot 2)
SCRB    equ     $6000           physical $76000 (MMU slot 3)
CNT     equ     $2F80

        org     $3000
start   orcc    #$50
        lds     #$2F00
        lda     #$6C            INIT0: native video, MMU, GIME IRQ (polled / SYNC only), vector RAM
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
        ldx     #SCRA           screen A: A-Z repeating
        lda     #$41
fa1     sta     ,x+
        inca
        cmpa    #$5B
        bne     fa2
        lda     #$41
fa2     cmpx    #SCRA+{lena}
        bne     fa1
        ldx     #SCRB           screen B: 0-9 repeating
        lda     #$30
fb1     sta     ,x+
        inca
        cmpa    #$3A
        bne     fb2
        lda     #$30
fb2     cmpx    #SCRB+960
        bne     fb1
        lda     #$03            text, 8 lines a row
        sta     $FF98
        lda     #$04            192 lines, 40 columns, no attributes
        sta     $FF99
        clra
        sta     $FF9A
        sta     $FF9B
        sta     $FF9C
        sta     $FF9E
        lda     #${ff9f:02X}
        sta     $FF9F
        lda     #$E8            screen A
        sta     $FF9D
        lda     #$09            palette 0 blue (background), 1 white (text)
        sta     $FFB0
        lda     #$3F
        sta     $FFB1
        sta     $FFD9           1.79 MHz
'''
LOOP = '''        lda     #$18            HBORD + VBORD (masked: SYNC only)
        sta     $FF92
        lda     $FF92
        clr     CNT
loop    sync
        lda     $FF92
        bita    #$08
        bne     vb
{hb}        bra     loop
vb
{vb}        bra     loop
        end     start
'''
tests = {
 'gscr1': ('screen start ($FF9D) written mid-picture', '''* Every VBORD sets screen A; the 171st HBORD after it (near picture line 100) sets screen B. A GIME that loads the
* screen start only in vertical blank shows A everywhere; one that takes it mid-frame shows B (digits) below a line.''',
  960, 0, '''        dec     CNT
        bne     loop
        lda     #$EC            screen B
        sta     $FF9D
''', '''        lda     #$E8            screen A
        sta     $FF9D
        lda     #171
        sta     CNT
'''),
 'gscr2': ('horizontal offset ($FF9F) changed at every HBORD', '''* At each HBORD the line count since VBORD (mod 16) goes into $FF9F, so each raster line starts that many 2-byte
* steps further along: a sawtooth that shows which line each write lands on.''',
  960, 0, '''        lda     CNT
        inca
        sta     CNT
        anda    #$0F
        sta     $FF9F
''', '''        clr     CNT
'''),
 'gscr3': ('horizontal offset ($FF9F) written mid-line', '''* Each HBORD sets $FF9F to 0 in the border; about 70 cycles later (mid-picture) it sets 4 (8 characters). If the
* GIME reads the offset only at the start of a line, the picture is unshifted; if it reads it as it goes, the right
* part of every line jumps 8 characters.''',
  960, 0, '''        clr     $FF9F
        ldb     #14
d1      decb
        bne     d1
        lda     #$04
        sta     $FF9F
''', ''),
 'gscr4': ('fine vertical scroll ($FF9C) written mid-picture', '''* Every VBORD sets $FF9C to 0; the 171st HBORD after it (near picture line 100) sets 3. Shows whether fine scroll
* takes effect mid-frame (rows below shift by 3 lines) or only from the next frame.''',
  960, 0, '''        dec     CNT
        bne     loop
        lda     #$03
        sta     $FF9C
''', '''        clr     $FF9C
        lda     #171
        sta     CNT
'''),
 'gscr5': ('wide screen (HVEN) wrap', '''* $FF9F = $80 + $7C: 256-byte rows, offset 248 bytes, so each 40-character line starts 8 bytes from the end of its
* 256-byte row. Shows where the GIME continues: the start of the same row (wrap) or the next row. Static picture.''',
  6144, 0xFC, '', ''),
}
for name,(title,desc,lena,ff9f,hb,vb) in tests.items():
    src = HEAD.format(name=name.upper(),title=title,desc=desc,lena=lena,ff9f=ff9f)
    if name=='gscr5': src += 'hang    bra     hang\n        end     start\n'
    else: src += LOOP.format(hb=hb,vb=vb)
    open(name+'.asm','w').write(src)
print('ok')
