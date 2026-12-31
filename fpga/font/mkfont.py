"""Makes rtl/gime_tang_font.vh, the enhanced text font (docs/ENHANCED-MODES.md, section 8), from the GIME87's letters (rtl/gime87_font.vh) and glyphs.txt.
`python3 mkfont.py` writes it; `python3 mkfont.py check` tells whether the file is up to date; `python3 mkfont.py chart out.png` draws all 256 (needs Pillow).
Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later."""
import os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); RTL = os.path.join(HERE, '..', 'rtl')
def gime87():
    f = 0
    for w, h in re.findall(r"(\d+)'h([0-9a-f]+)", open(RTL + '/gime87_font.vh').read()): f = f << int(w) | int(h, 16)
    return {c: [(f >> (c << 3 | r) * 5 & 31) << 2 for r in range(8)] for c in range(128)}       # a blank dot, the letter's five, two blank
def font():
    """code -> eight lines of 8 dots"""
    old = gime87(); g = dict(old); g[0x5e] = old[0x60]; g[0x5f] = old[0x7f]                      # true ASCII: ^ and _
    for l in open(HERE + '/glyphs.txt', encoding='utf8'):
        if l[0] != '#': g[int(l[:2], 16)] = [int(x, 16) for x in l[4:27].split()]
    assert sorted(g) == list(range(256)) and g[0x80] == old[0x5e] and g[0x81] == old[0x5f]       # the core finds the GIME87's three moved ones there
    return g
# Characters that have to join the row below: in rows of more than 8 lines they go on, the others are blank there as on a GIME87. The shades ($B0-$B2) go on
# with lines 6 and 7 in turn, the others with line 7.
JOIN = set(range(0x84, 0x88)) | set(range(0x96, 0xac)) | set(range(0xb0, 0xe0)) | {0xf4, 0xf5}
def dots(g, c, r): return g[c][r] if r < 8 else 0 if c not in JOIN else g[c][6 | r & 1 if 0xb0 <= c <= 0xb2 else 7]
def verilog():
    g = font(); w = [(c in JOIN) << 8 | g[c][r] for c in range(256) for r in range(8)]; n = 64; out = []
    for i in range(len(w), 0, -n): out.append("  %d'h%0*x" % (9 * n, 9 * n // 4, sum(x << 9 * k for k, x in enumerate(w[i - n:i]))))
    return ('// Made by fpga/font/mkfont.py from gime87_font.vh and glyphs.txt: do not edit. 256 characters x 8 lines x 9 bits, entry {code, line} at FONT2[{code,line}*9+:9]:\n'
            '// bits 7-0 the dots, bit 7 left; bit 8 the character goes on below line 7.\n// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang). GPL-3.0-or-later.\nlocalparam [18431:0] FONT2 = {\n' + ',\n'.join(out) + '};\n')
def chart(path):
    from PIL import Image, ImageDraw, ImageFont
    g = font(); im = Image.new('RGB', (16 * 44 + 40, 16 * 60 + 40), (190, 190, 196)); d = ImageDraw.Draw(im); f = ImageFont.load_default()
    for i in range(16): d.text((56 + i * 44, 14), '%X' % i, font=f, fill='black', anchor='mm'); d.text((16, 62 + i * 60), '%X0' % i, font=f, fill='black', anchor='mm')
    for c in range(256):
        x, y = 40 + c % 16 * 44, 32 + c // 16 * 60; d.rectangle((x, y, x + 31, y + 47), fill=(0, 0, 85))
        for r in range(8):
            for k in range(8):
                if g[c][r] >> 7 - k & 1: d.rectangle((x + k * 4, y + r * 6, x + k * 4 + 3, y + r * 6 + 5), fill='white')
    im.save(path)
if __name__ == '__main__':
    a = sys.argv[1:]; p = RTL + '/gime_tang_font.vh'
    if a[:1] == ['chart']: chart(a[1])
    elif a[:1] == ['check']: ok = open(p).read() == verilog(); print('up to date' if ok else 'OUT OF DATE: run mkfont.py'); sys.exit(not ok)
    else: open(p, 'w').write(verilog())
