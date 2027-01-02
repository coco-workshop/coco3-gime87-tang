# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""The enhanced modes (docs/ENHANCED-MODES.md, sections 2 and 3), on HDMI, every dot of 24 bits against a picture worked out here from RAM and
palette. There is no real chip or model to compare with: this checks our core against our specification, nothing more. Where the picture
stands is taken from a 16-colour screen with the same row length (those are checked against gime-die in stills.py)."""
import os, re, subprocess, sys
import numpy as np
from build import FPGA, OUT, SEAT, rundir
import stills as S
RAM = bytearray(S.F.ram.tobytes()); BASE = 0x20000                       # the picture: $20000 on, clear of the test ROM's mailbox
rng = np.random.default_rng(5); RAM[BASE:BASE + 175000] = rng.integers(0, 256, 175000, dtype=np.uint8).tobytes()
spread3 = [0, 2, 4, 6, 9, 11, 13, 15]
POWER_UP = [(spread3[i >> 5], spread3[i >> 2 & 7], (i & 3) * 5) for i in range(256)]
KNOCK = lambda v: [(0xff8a, 0x47), (0xff8a, 0x54), (0xff8a, v)]
UNLOCK, LOCK = KNOCK(1), KNOCK(0)
bits = lambda v: ((v >> 5 & 1) << 1 | v >> 2 & 1, (v >> 4 & 1) << 1 | v >> 1 & 1, (v >> 3 & 1) << 1 | v & 1)     # RGBRGB to three 2-bit values
def colour(hi, lo=None): lo = hi if lo is None else lo; return tuple(a << 2 | b for a, b in zip(bits(hi), bits(lo)))
def split(c):                                                              # the two writes that make a 12-bit colour
    f = lambda k: sum((c[i] >> k + 1 & 1) << 5 - i | (c[i] >> k & 1) << 2 - i for i in range(3)); return f(2), 0x80 | f(0)
def screen(ff98, ff99, border=(0x09,), hoff=0):
    v = BASE >> 3; return [(0xffd9, 0), (0xffde, 0), (0xff90, 0), (0xff98, ff98), (0xff99, ff99), (0xff9c, 0), (0xff9d, v >> 8), (0xff9e, v & 255), (0xff9f, hoff)] + [(0xff9a, b) for b in border]
PAL16 = [(0xffb0 + i, c) for i, c in enumerate(S.F.PAL)]
ROW = {0: 16, 1: 32, 2: 64, 3: 128}; bytes_row = lambda v99, v98=0: 512 if v98 & 64 and v99 & 0x1f == 0x0b else 640 if v98 & 64 and v99 & 0x1f == 0x0f else (256 if v98 & 64 and not v99 & 0x18 else ROW[v99 >> 3 & 3]) * (5 if v99 & 4 else 4) // 4
def picture(v98, v99, pal, bd, deep, hoff=0, vs=0):
    """240 raster lines of 720 dots, or 480 with $FF99 bit 7 (450 lines: everything down the picture counts half lines). deep: 1 = a byte a dot, 0 = by CRES;
    pal is indexed by it. vs: $FF9C, the first row's start"""
    lines, top = {0: (192, 26), 1: (199, 24), 2: (210, 18), 3: (225, 9)}[v99 >> 5 & 3]; n = bytes_row(v99, v98 if deep or v99 & 3 == 2 else 0); w = 640 if v99 & 4 else 512
    full = {0x11: 176, 0x12: 176, 0x13: 176, 0x16: 352, 0x17: 352, 0x18: 88, 0x19: 88, 0x1f: 704}.get(v99 & 0x1f, 0) if v98 & 0xc0 == 0xc0 else 0      # full border (border.py): bytes a row; 704 half dots, and 240 lines
    if full: n, w = full, 704; lines, top = (240, 0) if v99 >> 5 & 3 == 2 else (lines, top); v99 &= 0xff if full < 704 else 0x7f      # no 480 lines with rows of 704 bytes
    rep = (1, 1, 2, 8, 9, 10, 11)[v98 & 7]                      # as the GIME87 does it
    dv = 2 if v99 & 0x80 else 1; lines *= dv; top *= dv
    im = np.empty((240 * dv, 720, 3), np.uint8); im[:] = [x * 17 for x in bd]; P = np.array(pal, np.uint8) * 17; mem = np.frombuffer(bytes(RAM), np.uint8)
    if n == 704 or n == 352 and dv == 2 and full: hoff &= 127   # no ring of 256 bytes with these
    step = 256 if hoff & 128 else 16 if n == 20 else n         # 20-byte rows are 16 apart, a GIME87 fault kept here
    for y in range(lines):
        a = BASE + (y + vs) // rep * step; i = np.arange(n) + 2 * (hoff & 127); i = i % 256 if hoff & 128 or n < 256 and not full else i; b = mem[a + i]
        c = v99 & 3; d = b if deep else np.stack([b >> 4, b & 15] if c == 2 else [b >> 6, b >> 4 & 3, b >> 2 & 3, b & 3] if c == 1 else [b >> 7 - j & 1 for j in range(8)], 1).ravel(); im[top + y, 360 - w // 2:360 + w // 2] = P[np.repeat(d, w // len(d))]
    return im
sys.path.insert(0, FPGA + '/font'); import mkfont
NEW = mkfont.font(); FONT = 0
for _w, _h in re.findall(r"(\d+)'h([0-9a-f]+)", open(FPGA + '/rtl/gime87_font.vh').read()): FONT = FONT << int(_w) | int(_h, 16)
def text(v98, v99, pal, bd, hoff=0, vs=0, hide=0, new=0, c16=0, fonts=0, F=()):
    """CoCo 3 text, worked out from RAM and the font; lines as in picture(). hide: letters with the blink bit are hidden now. new: the enhanced font. c16: 16 colours. fonts: function $10 bits 3-2, F: the two loaded fonts (text_modes.py)"""
    lines, top = {0: (192, 26), 1: (199, 24), 2: (210, 18), 3: (225, 9)}[v99 >> 5 & 3]; dv = 2 if v99 & 0x80 else 1; lines *= dv; top *= dv
    full = v98 & 0xc0 == 0x40 and not v99 & 4                 # full border (border.py): 44 or 88 columns, and 240 lines
    if full and v99 >> 5 & 3 == 2: lines, top = 240 * dv, 0
    cols = (40 if v99 & 4 else 44 if full else 32) * (2 if v99 & 16 else 1); at = v99 & 1; n = cols * (1 + at); wd = 8 if v99 & 16 else 16; w = cols * wd
    code = v98 & 7; ends = (0, 1, 2, 8, 9, 10, 11, 0)[code]; ul = {3: 7, 4: 8, 5: 8, 6: 9}.get(code)
    im = np.empty((240 * dv, 720, 3), np.uint8); im[:] = [x * 17 for x in bd]; P = np.array(pal, np.uint8) * 17; a = BASE; row = vs
    for y in range(lines):
        i = np.arange(n) + 2 * (hoff & 127); b = [RAM[a + (int(k) if full and not hoff & 128 else int(k) % 256)] for k in i]
        for c in range(cols):
            ch, t = (b[2 * c], b[2 * c + 1]) if at else (b[c], 0); g = FONT >> ((ch & 127) << 3 | row) * 5 & 31 if row < 8 else 0
            show = c16 or not (t & 128 and hide); bits = [mkfont.dots(NEW, ch, row) >> 7 - j & 1 for j in range(8)] if new else [0] + [g >> 4 - j & 1 for j in range(5)] + [0, 0]
            if fonts and new:                                 # 8 bytes a letter, the first line first; lines 8 and on: $B0-$B2 go on with lines 6 and 7 in turn, $B3-$DF with 7, the others are blank
                z = F[1 if fonts == 2 or fonts == 3 and at and t & 64 and not c16 else 0]; r = row if row < 8 else 6 + (row & 1) if 0xb0 <= ch <= 0xb2 else 7
                bits = [z[ch * 8 + r] >> 7 - j & 1 if row < 8 or 0xb0 <= ch <= 0xdf else 0 for j in range(8)]
            for j in range(8):
                p = show and (bits[j] or (t & 64 and row == ul and not c16 and not (fonts == 3 and new))); im[top + y, 360 - w // 2 + (c * 8 + j) * wd // 8:][:wd // 8] = P[int(bool(p)) if not at else (8 | t >> 3 & 7 if p else t & 7) if not c16 else (t >> 3 & 7 | (t >> 3 & 8 ^ 8) if p else t & 7 | t >> 4 & 8)]
        row = (row + 1) % 16                              # the chip looks at some bits of the counter only, so a start past the end still ends
        if row & ends == ends and code != 7: row = 0; a += 256 if hoff & 128 else 48 if n == 44 else n                # rows start on 8 bytes
    return im
def shots(scenes, bench='still_calm', procs=int(os.environ.get('PROCS', 2)), quiet=False):
    global LATE; out = OUT + '/enh'; os.makedirs(out, exist_ok=True); open(out + '/ram', 'wb').write(RAM); ps = []; late = 0
    for k in range(procs):
        q = subprocess.Popen(SEAT + [OUT + '/%s/bench' % bench, out + '/ram', out], cwd=rundir(), stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
        q.stdin.write(''.join(n + ' ' + ' '.join('%x %x' % x for x in w) + '\n' for n, w, _ in scenes[k::procs])); q.stdin.close(); ps.append(q)
    for q in ps:
        t = q.stdout.read(); assert q.wait() == 0; late += sum(int(l.split('late=')[1].split()[0]) for l in t.splitlines() if 'late=' in l)
    bad = 0; LATE = late
    for n, w, want in scenes:
        f = np.fromfile(out + '/%s.rgb' % n, np.uint8).reshape(480, 720, 3); d = (f != (want if len(want) == 480 else np.repeat(want, 2, 0))).any(2); k = int(d.sum()); bad += k > 0
        if not quiet: print('%-22s %s' % (n, 'ok' if not k else 'WRONG dots %d, first (line, dot) %s' % (k, tuple(int(x) for x in np.argwhere(d)[0]))))
    if not quiet: print(len(scenes), 'screens,', bad, 'wrong, late memory reads', late); return bad
if __name__ == '__main__':
    T = []; G16 = [colour(c) for c in S.F.PAL]; bd = colour(0x09)
    for r in range(2, 8):                                                  # 16 and 20 bytes in 16 colours: not a usable GIME87 mode
        a = r << 2; T.append(('16col_%d' % bytes_row(a), LOCK + PAL16 + screen(0x80, a | 2), picture(0x80, a | 2, G16, bd, 0)))
    for r in range(8):
        a = r << 2 | 3; T.append(('256_%d' % bytes_row(a), PAL16 + UNLOCK + screen(0x80, a), picture(0x80, a, POWER_UP, bd, 1)))
    for l in (1, 3): T.append(('256_160_lines%d' % l, UNLOCK + screen(0x80, l << 5 | 0x1f), picture(0x80, l << 5 | 0x1f, POWER_UP, bd, 1)))
    for l in (1, 2, 3, 4, 5, 6): T.append(('256_160_rows%d' % l, UNLOCK + screen(0x80 | l, 0x1f), picture(0x80 | l, 0x1f, POWER_UP, bd, 1)))
    T.append(('256_160_scroll', UNLOCK + screen(0x80, 0x1f, hoff=0x85), picture(0x80, 0x1f, POWER_UP, bd, 1, 0x85)))
    # locked: palette 0 over the whole picture, as a GIME87 (GUNDEF)
    T.append(('locked_cres3', PAL16 + LOCK + screen(0x80, 0x1f), picture(0x80, 0x1f, [G16[0]] * 256, bd, 1)))
    # 12-bit palette registers and border
    C = [tuple(int(x) for x in rng.integers(0, 16, 3)) for _ in range(17)]; W = [(0xffb0 + i, v) for i, c in enumerate(C[:16]) for v in split(c)]
    T.append(('12bit_16col', UNLOCK + W + screen(0x80, 0x1e, split(C[16])), picture(0x80, 0x1e, C[:16], C[16], 0)))
    # GIME-X programs: any byte with bit 7 set is the second write, bit 6 does not matter; a write without it sets the colour as a GIME87 again
    T.append(('gimex_bit6', UNLOCK + [(a, v | (v & 0x80) >> 1) for a, v in W] + screen(0x80, 0x1e, [v | (v & 0x80) >> 1 for v in split(C[16])]), picture(0x80, 0x1e, C[:16], C[16], 0)))
    T.append(('gimex_cleared', UNLOCK + W + [(0xffb0 + i, split(c)[0]) for i, c in enumerate(C[:16])] + screen(0x80, 0x1e, split(C[16])), picture(0x80, 0x1e, [colour(split(c)[0]) for c in C[:16]], C[16], 0)))
    # the same writes with the lock on set the colour from the low 6 bits, bits 7-6 ignored, as on a GIME87
    g = [colour(split(c)[1] & 63) for c in C]; T.append(('12bit_locked', LOCK + W + screen(0x80, 0x1e, split(C[16])), picture(0x80, 0x1e, g[:16], g[16], 0)))
    # low bits set, then locked: the GIME's colours again
    g = [colour(split(c)[0]) for c in C]; T.append(('12bit_then_locked', UNLOCK + W + screen(0x80, 0x1e, split(C[16])) + LOCK, picture(0x80, 0x1e, g[:16], g[16], 0)))
    # 256 entries of any colour through $FFB0 and $FFE0. Last: the entries stay
    E = [tuple(int(x) for x in rng.integers(0, 16, 3)) for _ in range(256)]; pal = list(POWER_UP); L = []
    for k in range(0, 256, 32):                                            # 32 at a time: the test ROM's list is short
        w = list(UNLOCK) + screen(0x80, 0x1f); pal[k:k + 32] = E[k:k + 32]
        for i in range(k, k + 32): w += [(0xffb0, v) for v in split(E[i])] + [(0xffe0, i)]
        L.append(('load_to_%d' % (k + 31), w, picture(0x80, 0x1f, list(pal), bd, 1)))
    # locked, $FFE0 does nothing: entry 5 keeps its colour
    L.append(('locked_ffe0', LOCK + [(0xffb0, 0x3f), (0xffe0, 5)] + UNLOCK + screen(0x80, 0x1f), picture(0x80, 0x1f, E, bd, 1)))
    P1 = shots(T); P2 = shots(L, procs=1)
    P3 = shots([('busy_256_%d' % bytes_row(a), [(0xffd9, 0)] + UNLOCK + screen(0x80, a), picture(0x80, a, POWER_UP, bd, 1)) for a in (0x1f, 0x1b)], 'still_busy')
    # turbo, with a program that writes to RAM all the time and with one that doesn't; the low bits and the entries go through turbo writes too
    F = [(0xffd9, 0), (0xffd9, 0x5a)]; W1 = UNLOCK + screen(0x80, 0x1f)[1:]
    turbo = [('turbo_256_160', F + W1, picture(0x80, 0x1f, POWER_UP, bd, 1)), ('turbo_256_128', F + UNLOCK + screen(0x80, 0x1b)[1:], picture(0x80, 0x1b, POWER_UP, bd, 1)),
             ('turbo_load', F + W1 + [x for i in range(32) for x in [(0xffb0, v) for v in split(E[i])] + [(0xffe0, i)]], picture(0x80, 0x1f, E[:32] + POWER_UP[32:], bd, 1))]
    P3 += shots(turbo, procs=1) + shots(turbo, 'still_busy', 1)
    # rows of 256 and 320 bytes: heights, lines per row, scrolling, all speeds, with and without a program that writes all the time
    wide = [('%s_%d' % (t, bytes_row(v99, v98)) + x, sp + UNLOCK + screen(v98, v99, hoff=h)[1:], picture(v98, v99, POWER_UP, bd, 1, h))
            for t, sp in (('wide', [(0xffd9, 0)]), ('wide_turbo', F), ('wide_slow', [(0xffd8, 0)])) for v98, v99, h, x in
            [(0xc0, 0x03, 0, ''), (0xc0, 0x07, 0, ''), (0xc0, 0x67, 0, '_225'), (0xc0, 0x23, 0, '_199'), (0xc0, 0x0b, 0, ''), (0xc0, 0x6b, 0, '_225'), (0xc0, 0x0f, 0, ''), (0xc0, 0x6f, 0, '_225'), (0xc0, 0x0f, 0x7f, '_odd')]]
    wide += [('wide_320_lpr%d' % l, UNLOCK + screen(0xc0 | l, 0x07), picture(0xc0 | l, 0x07, POWER_UP, bd, 1)) for l in range(1, 7)]
    wide += [('wide_512_lpr%d' % l, UNLOCK + screen(0xc0 | l, 0x0b), picture(0xc0 | l, 0x0b, POWER_UP, bd, 1)) for l in range(1, 7)]
    wide += [('wide_640_lpr%d' % l, UNLOCK + screen(0xc0 | l, 0x0f), picture(0xc0 | l, 0x0f, POWER_UP, bd, 1)) for l in range(1, 7)]
    wide += [('wide_%d_x%02x' % (bytes_row(v, 0xc0), h), UNLOCK + screen(0xc0, v, hoff=h), picture(0xc0, v, POWER_UP, bd, 1, h)) for v in (3, 7, 0x0b, 0x0f) for h in (1, 6, 0x7f, 0x81, 0xd5)]
    wide += [('back_160', UNLOCK + screen(0x80, 0x1f), picture(0x80, 0x1f, POWER_UP, bd, 1)), ('640_from_320', UNLOCK + screen(0xc0, 0x07) + screen(0xc0, 0x0f), picture(0xc0, 0x0f, POWER_UP, bd, 1)), ('320_from_640', UNLOCK + screen(0xc0, 0x0f) + screen(0xc0, 0x07), picture(0xc0, 0x07, POWER_UP, bd, 1)),
             ('640_to_40', UNLOCK + screen(0xc0, 0x0f) + screen(0x80, 0x0f), picture(0x80, 0x0f, POWER_UP, bd, 1)), ('640_locked', LOCK + PAL16 + screen(0xc0, 0x0f), picture(0x80, 0x0f, [G16[0]] * 256, bd, 1)), ('512_from_320', UNLOCK + screen(0xc0, 0x07) + screen(0xc0, 0x0b), picture(0xc0, 0x0b, POWER_UP, bd, 1)),
             ('320_from_512', UNLOCK + screen(0xc0, 0x0b) + screen(0xc0, 0x07), picture(0xc0, 0x07, POWER_UP, bd, 1)), ('512_to_32', UNLOCK + screen(0xc0, 0x0b) + screen(0x80, 0x0b), picture(0x80, 0x0b, POWER_UP, bd, 1)), ('512_locked', LOCK + PAL16 + screen(0xc0, 0x0b), picture(0x80, 0x0b, [G16[0]] * 256, bd, 1)),
             
             ('16col_bit6', UNLOCK + PAL16 + screen(0xc0, 0x1e), picture(0x80, 0x1e, G16, bd, 0)), ('wide_locked', LOCK + PAL16 + screen(0xc0, 0x07), picture(0x80, 0x07, [G16[0]] * 256, bd, 1))]
    # the same rows in 16 colours: 512 and 640 dots
    w16 = [('%s_%d' % (t, 512 if v99 & 4 == 0 else 640) + x, sp + PAL16 + UNLOCK + screen(v98, v99, hoff=h)[1:], picture(v98, v99, G16, bd, 0, h))
           for t, sp in (('w16', [(0xffd9, 0)]), ('w16_turbo', F), ('w16_slow', [(0xffd8, 0)])) for v98, v99, h, x in
           [(0xc0, 0x02, 0, ''), (0xc0, 0x06, 0, ''), (0xc0, 0x66, 0, '_225'), (0xc0, 0x22, 0, '_199')]]
    w16 += [('w16_640_lpr%d' % l, PAL16 + UNLOCK + screen(0xc0 | l, 0x06), picture(0xc0 | l, 0x06, G16, bd, 0)) for l in range(1, 7)]
    w16 += [('w16_%d_x%02x' % (bytes_row(v, 0xc0) * 2, h), PAL16 + UNLOCK + screen(0xc0, v, hoff=h), picture(0xc0, v, G16, bd, 0, h)) for v in (2, 6) for h in (1, 6, 0x81, 0xd5)]
    w16 += [('w16_12bit', UNLOCK + W + screen(0xc0, 0x06, split(C[16])), picture(0xc0, 0x06, C[:16], C[16], 0)),
            ('w16_from_256', PAL16 + UNLOCK + screen(0xc0, 0x07) + screen(0xc0, 0x06), picture(0xc0, 0x06, G16, bd, 0)), ('w16_to_160', PAL16 + UNLOCK + screen(0xc0, 0x06) + screen(0x80, 0x1e), picture(0x80, 0x1e, G16, bd, 0))]
    # 450 lines, $FF99 bit 7: every row length and number of colours it is for, heights, lines per row, scrolling, speeds, and to and from other modes
    dv = [('%s_%02x%02x' % (t, v98, v99) + ('_x%02x' % h if h else ''), sp + PAL16 + UNLOCK + screen(v98, v99, hoff=h)[1:], picture(v98, v99, POWER_UP if v99 & 3 == 3 else G16, bd, v99 & 3 == 3, h))
          for t, sp in (('dv', [(0xffd9, 0)]), ('dv_turbo', F), ('dv_slow', [(0xffd8, 0)])) for v98, v99, h in
          [(0xc0, 0xe7, 0), (0xc0, 0xe6, 0), (0xc0, 0x87, 0x7f), (0xc0, 0xe3, 0), (0xc0, 0xa2, 0), (0x80, 0xfe, 0), (0x80, 0xfd, 1)]]
    dv += [('dv_80%02x' % v, PAL16 + UNLOCK + screen(0x80, v), picture(0x80, v, POWER_UP if v & 3 == 3 else G16, bd, v & 3 == 3)) for r in range(8) for c in range(4) for v in [0x80 | r << 2 | c] if not (r > 5 and c == 0)]
    dv += [('dv_lpr%d_%02x' % (l, v), PAL16 + UNLOCK + screen(b | l, v), picture(b | l, v, POWER_UP if v & 3 == 3 else G16, bd, v & 3 == 3)) for l in range(1, 7) for b, v in ((0xc0, 0x87), (0x80, 0x9e))]
    dv += [('dv_x%02x_%02x' % (h, v), PAL16 + UNLOCK + screen(b, v, hoff=h), picture(b, v, POWER_UP if v & 3 == 3 else G16, bd, v & 3 == 3, h)) for h in (1, 6, 0x7f, 0x81, 0xd5) for b, v in ((0xc0, 0x83), (0xc0, 0x86), (0x80, 0x9e), (0x80, 0x94), (0x80, 0x89))]
    dv += [('dv_vscroll%d' % n, PAL16 + UNLOCK + [(0xff9c, n)] + screen(0x83, 0x9e)[:-6] + [x for x in screen(0x83, 0x9e)[-6:] if x[0] != 0xff9c], picture(0x83, 0x9e, G16, bd, 0, 0, n)) for n in (1, 2, 5, 7)]
    dv += [('dv_12bit', UNLOCK + W + screen(0xc0, 0x86, split(C[16])), picture(0xc0, 0x86, C[:16], C[16], 0)), ('dv_from_wide', UNLOCK + screen(0xc0, 0x07) + screen(0xc0, 0x87), picture(0xc0, 0x87, POWER_UP, bd, 1)),
           ('wide_from_dv', UNLOCK + screen(0xc0, 0x87) + screen(0xc0, 0x07), picture(0xc0, 0x07, POWER_UP, bd, 1)), ('160_from_dv', PAL16 + UNLOCK + screen(0xc0, 0x87) + screen(0x80, 0x1e), picture(0x80, 0x1e, G16, bd, 0)),
           ('dv_locked', LOCK + PAL16 + screen(0x80, 0x9e), picture(0x80, 0x1e, G16, bd, 0)), ('dv_not_512', UNLOCK + screen(0xc0, 0x8b), picture(0xc0, 0x0b, POWER_UP, bd, 1)), ('dv_not_640', UNLOCK + screen(0xc0, 0x8f), picture(0xc0, 0x0f, POWER_UP, bd, 1))]
    P4 = shots(dv) + shots(dv[:21], 'still_busy')
    # 210 lines, $FF99 bits 6-5 = 10 (420 with bit 7): kinds of row, speeds, lines per row, to and from other heights. Locked it is a GIME87's: no line opens
    # or closes the picture (programs.py: h10_*, h192_10_*)
    l210 = [('%s_%02x%02x' % (t, v98, v99), sp + PAL16 + UNLOCK + screen(v98, v99)[1:], picture(v98, v99, POWER_UP if v99 & 3 == 3 else G16, bd, v99 & 3 == 3))
            for t, sp in (('l210', [(0xffd9, 0)]), ('l210_turbo', F), ('l210_slow', [(0xffd8, 0)])) for v98, v99 in
            [(0x80, 0x5e), (0x80, 0x5d), (0x80, 0x54), (0x80, 0x5f), (0xc0, 0x46), (0xc0, 0x47), (0xc0, 0x4b), (0xc0, 0x4f), (0xc0, 0xc7), (0xc0, 0xc6), (0x80, 0xde)]]
    l210 += [('l210_lpr%d' % l, PAL16 + UNLOCK + screen(0x80 | l, 0x5e), picture(0x80 | l, 0x5e, G16, bd, 0)) for l in range(1, 7)]
    l210 += [('l210_from_%02x' % v, PAL16 + UNLOCK + screen(0x80, v) + screen(0x80, 0x5e), picture(0x80, 0x5e, G16, bd, 0)) for v in (0x1e, 0x3e, 0x7e)]
    l210 += [('l210_to_%02x' % v, PAL16 + UNLOCK + screen(0x80, 0x5e) + screen(0x80, v), picture(0x80, v, G16, bd, 0)) for v in (0x1e, 0x3e, 0x7e)]
    P4 += shots(l210) + shots(l210[:22], 'still_busy')
    # text, and 50 Hz: the first 210 lines of the 225-line screen, 9 lines lower. Each twice: the bench catches the first one after a change to 50 Hz half way
    shots([(n + s, PAL16 + UNLOCK + screen(v98, v | h), np.zeros((240, 720, 3), np.uint8)) for n, v98, v in H for s, h in (('_a', 0x40), ('_b', 0x60)) for _ in (0, 1)], procs=1, quiet=True) if (H := [('l210_text80', 3, 0x15), ('l210_text40', 3, 0x05), ('l210_text80_9', 4, 0x14), ('l210_50hz', 0x88, 0x1e)]) else 0
    for n, v98, v in H:
        a, b = (np.concatenate([np.fromfile(OUT + '/enh/' + n + s + e, np.uint8) for e in (('.rgb', '.low') if v98 & 8 else ('.rgb',))]).reshape(-1, 720, 3) for s in ('_a', '_b')); t = np.flatnonzero((a != a[0, 0]).any((1, 2))); u = np.flatnonzero((b != b[0, 0]).any((1, 2)))
        ok = len(t) and 415 <= t[-1] - t[0] + 1 <= 420 and (a[t[0]:t[0] + 412] == b[u[0]:u[0] + 412]).all() and t[0] - u[0] == 18; P4 += not ok; print('%-22s %s, on HDMI lines %d-%d, 225: %d-%d' % (n, 'ok' if ok else 'WRONG', t[0], t[-1], u[0], u[-1]))
    # text. First as on a GIME87 (those are checked against gime-die in stills.py), so that text() above is right; then with 450 lines
    A = lambda v98, v99, n='', h=0, vs=0, pre=[(0xffd9, 0)]: ('%s_%02x%02x' % (n or 'text', v98, v99) + ('_x%02x' % h if h else '') + ('_v%d' % vs if vs else ''), pre + PAL16 + UNLOCK + [x if x[0] != 0xff9c else (0xff9c, vs) for x in screen(v98, v99, hoff=h)[1:]], text(v98, v99, G16, bd, h, vs))
    tx = [A(l, v) for l, v in ((3, 0x15), (3, 0x14), (3, 0x05), (3, 0x04), (3, 0x11), (3, 0x01), (3, 0x00), (4, 0x75), (5, 0x75), (6, 0x75), (2, 0x15))] + [A(3, 0x15, h=6)] + [A(l, 0x75, vs=n) for l, n in ((4, 3), (4, 9), (3, 12), (6, 14))]
    t4 = [A(4, 0xf5, n, pre=p) for n, p in (('t450', [(0xffd9, 0)]), ('t450_turbo', F), ('t450_slow', [(0xffd8, 0)]))] + [A(3, 0xf5, n, pre=p) for n, p in (('t450', [(0xffd9, 0)]), ('t450_turbo', F), ('t450_slow', [(0xffd8, 0)]))]
    t4 += [A(4, 0xe0 | v, 't450') for v in (0x14, 0x05, 0x04, 0x11, 0x10, 0x01, 0x00)] + [A(l, 0xf5, 't450') for l in (0, 2, 5, 6)] + [A(3, v, 't450') for v in (0x95, 0xb5, 0xd5, 0xfd)]
    t4 += [A(4, 0xf5, 't450', h=h) for h in (1, 6, 0x7f, 0x81, 0xd5)] + [A(4, 0xf4, 't450', h=5)] + [A(4, 0xf5, 't450', vs=n) for n in (1, 4, 7, 9)] + [A(l, 0xf5, 't450', vs=n) for l, n in ((3, 3), (3, 12), (6, 14))]
    def after(n, *s): return (n, PAL16 + UNLOCK + [x for a, b in s for x in screen(a, b)])
    t4 += [after('t450_from_gfx', (0xc0, 0xe6), (4, 0xf5)) + (text(4, 0xf5, G16, bd),), after('t450_from_text', (3, 0x15), (4, 0xf5)) + (text(4, 0xf5, G16, bd),), after('text_from_t450', (4, 0xf5), (3, 0x15)) + (text(3, 0x15, G16, bd),),
           after('gfx_from_t450', (4, 0xf5), (0xc0, 0xe6)) + (picture(0xc0, 0xe6, G16, bd, 0),), ('t450_locked', LOCK + PAL16 + screen(4, 0xf5), text(4, 0x75, G16, bd)),
           ('t450_12bit', UNLOCK + W + screen(4, 0xf5, split(C[16])), text(4, 0xf5, C[:16], C[16]))]
    P5 = shots(tx) + shots(t4) + shots(t4[:6], 'still_busy')
    # the enhanced font: bit 2 of $FF8A, with bit 0 (5) and alone (4). RAM holds every code many times over
    N_ = lambda k, v98, v99, n='', h=0, vs=0, pre=[(0xffd9, 0)]: ('font%d%s_%02x%02x' % (k, n, v98, v99) + ('_x%02x' % h if h else '') + ('_v%d' % vs if vs else ''), pre + PAL16 + KNOCK(k) + [x if x[0] != 0xff9c else (0xff9c, vs) for x in screen(v98, v99, hoff=h)[1:]], text(v98, v99 if k & 1 else v99 & 0x7f, G16, bd, h, vs, new=1))
    fo = [N_(4, 3, v) for v in (0x15, 0x14, 0x11, 0x10, 0x05, 0x04, 0x01, 0x00)] + [N_(4, l, v) for l in (4, 5, 6) for v in (0x75, 0x64)] + [N_(4, l, 0x75, vs=n) for l, n in ((3, 3), (4, 3), (6, 7), (3, 12), (6, 14))]
    fo += [N_(4, 3, 0x15, n, pre=p) for n, p in (('turbo', F), ('slow', [(0xffd8, 0)]))] + [N_(4, 3, 0x15, h=h) for h in (6, 0x81)] + [N_(4, 4, 0xf5)]
    fo += [N_(5, 4, 0xf5, n, pre=p) for n, p in (('', [(0xffd9, 0)]), ('turbo', F), ('slow', [(0xffd8, 0)]))] + [N_(5, l, v) for l in (3, 4, 5, 6) for v in (0xf4, 0xe5, 0xf1, 0xe0)] + [N_(5, 4, 0xf5, vs=4), N_(5, 6, 0xf5, vs=9), N_(5, 4, 0xf5, h=0xd5), N_(5, 3, 0x75)]
    fo += [('font_off_again', PAL16 + KNOCK(5) + screen(4, 0xf5) + KNOCK(1), text(4, 0xf5, G16, bd)), ('font_on_late', PAL16 + KNOCK(1) + screen(4, 0xf5) + KNOCK(5), text(4, 0xf5, G16, bd, new=1)),
           ('font_not_gfx', PAL16 + KNOCK(5) + screen(0x80, 0x1e), picture(0x80, 0x1e, G16, bd, 0)), ('font_not_450gfx', PAL16 + KNOCK(5) + screen(0xc0, 0xe6), picture(0xc0, 0xe6, G16, bd, 0))]
    P5 += shots(fo) + shots(fo[:2] + [x for x in fo if x[0].startswith('font5_04f5')][:1], 'still_busy')
    # the CoCo 1/2 text screen, semigraphics among it: the font must change nothing there. The two are compared
    cc = [('font_coco%d' % k, PAL16 + KNOCK(k) + screen(0, 0)[1:] + [(0xff90, 0x80), (0xff9c, 15), (0xff9a, 9)], np.zeros((240, 720, 3), np.uint8)) for k in (1, 5)]; shots(cc, procs=1, quiet=True)
    a, b = (np.fromfile(OUT + '/enh/font_coco%d.rgb' % k, np.uint8) for k in (1, 5)); P5 += not (a == b).all() or len(np.unique(a)) < 3; print('font: CoCo 1/2 text the same', bool((a == b).all()), 'values', len(np.unique(a)))
    # blink: the timer's end turns it over. Run a few times until both ways have been seen, with 450 lines and without
    bl = [('blink%d_%02x' % (k, v), PAL16 + UNLOCK + screen(4, v) + [(0xff91, 0x20)] + [(0xff95, 200), (0xff94, 15)] + [(0xffd9, 0)] * (3 + k) + [(0xff95, 0), (0xff94, 0)], None) for k in range(6) for v in (0x75, 0xf5)]
    shots([(n, w, np.zeros((240, 720, 3), np.uint8)) for n, w, _ in bl], procs=1, quiet=True); seen = {}
    for n, _, _ in bl:
        v = int(n[-2:], 16); f = np.fromfile(OUT + '/enh/%s.rgb' % n, np.uint8).reshape(480, 720, 3)
        m = [h for h in (0, 1) if (f == (lambda e: e if len(e) == 480 else np.repeat(e, 2, 0))(text(4, v, G16, bd, hide=h))).all()]; P5 += not m; seen.setdefault(v, set()).update(m); print('%-22s %s' % (n, ('ok, letters ' + ('shown', 'hidden')[m[0]]) if m else 'WRONG'))
    if any(len(s) < 2 for s in seen.values()): P5 += 1; print('blink: only one way seen', seen)
    P3 += shots(wide) + shots(wide[:27], 'still_busy') + shots(w16) + shots(w16[:12], 'still_busy')
    # settings where bit 6 must do nothing: the picture is the one without it (no expectation worked out here, the two are compared)
    out = OUT + '/enh/'; N = [('locked_%02x' % v, LOCK, v) for v in (0x02, 0x06)] + [('open_%02x' % v, UNLOCK, v) for v in (0x00, 0x01, 0x04, 0x05, 0x0a, 0x0e, 0x10, 0x1e, 0x1d, 0x14)] + [('text_%02x' % v, UNLOCK, v) for v in (0x04, 0x06, 0x15)]
    shots([(n + s, PAL16 + k + screen((b & 0x7f | 3) if n[0] == 't' else b, v), np.zeros((240, 720, 3), np.uint8)) for n, k, v in N for s, b in (('_a', 0x80), ('_b', 0xc0))], quiet=True)
    for n, _, _ in N:
        a, b = (np.fromfile(out + n + s + '.rgb', np.uint8) for s in ('_a', '_b')); P3 += not (a == b).all() or a.max() == 0; print('%-22s %s' % (n + ' bit 6', 'ok' if (a == b).all() and a.max() else 'WRONG'))
    sys.exit(int(P1 + P2 + P3 + P4 + P5 > 0))
