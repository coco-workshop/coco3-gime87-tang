# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
# Tiny hand assembler for the boot-sim speed/timing stub at $C410. Prints a Verilog byte list.
import sys
spd_a, spd_reg = sys.argv[1], sys.argv[2]           # e.g. SPD_A SPD_REG (Verilog names)
org=0xC410; code=[]; labels={}; fix=[]
def b(*xs): code.extend(xs)
def L(n): labels[n]=org+len(code)
def bra(op,n): code.append(op); fix.append((len(code),n)); code.append(0)
def lda_i(v): b(0x86,v)
def sta(a): b(0xB7,a>>8,a&255)
def ldaext(a): b(0xB6,a>>8,a&255)
def ldy(v): b(0x10,0x8E,v>>8,v&255)
b(0x86,'A'); b(0xB7,0xFF,'R')                        # LDA #speed ; STA $FFD8/$FFD9
b(0x8E,0xFF,0xA0); L('rd'); b(0xA6,0x80); b(0x8C,0xFF,0xC0); bra(0x26,'rd')   # read $FFA0-$FFBF
ldaext(0xFF92)
lda_i(0x47); sta(0xFF8A); lda_i(0x54); sta(0xFF8A); ldaext(0xFF8A); ldaext(0xFF8A)   # device switch knock, 2 reads
ldaext(0xFF22); ldaext(0xFF40); ldaext(0xFF7E)      # PIA, cartridge SCS, $FF7x
lda_i(0x20); sta(0xFF90)                            # INIT0: GIME IRQ on (MMU off, ROM map unchanged)
for en,n,lab in ((0x10,300,'h'),(0x08,4,'v')):      # HBORD 300 lines, VBORD 4 frames
    lda_i(en); sta(0xFF92); ldy(n); L(lab); ldaext(0xFF92); bra(0x27,lab); b(0x31,0x3F); bra(0x26,lab)
lda_i(0x20); sta(0xFF91); lda_i(0x20); sta(0xFF92)  # timer: fast clock, IRQ on
lda_i(0x63); sta(0xFF95); lda_i(0x00); sta(0xFF94)  # reload 99
ldy(100); L('t'); ldaext(0xFF92); bra(0x27,'t'); b(0x31,0x3F); bra(0x26,'t')
b(0x4F); sta(0xFF92); sta(0xFF90); sta(0xFF91); sta(0xFF95); sta(0xFF94)       # all off again
b(0x7E,0x8C,0x1B)                                   # JMP BASIC reset
for i,n in fix:
    off=labels[n]-(org+i+1); assert -128<=off<128; code[i]=off&255
out=[]
for x in code: out.append(spd_a if x=='A' else spd_reg if x=='R' else "8'h%02x"%x)
print(len(code)); print(",".join(out))
