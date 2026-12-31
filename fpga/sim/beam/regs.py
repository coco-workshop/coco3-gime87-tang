# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Timer, interrupts, border levels: runs the same program on our core and on gime-die's 1987 model and compares every value the CPU read.
`python3 regs.py [cases | sweeps | heights | height210 | borders | empty]`; without a name all of them. Runs need build.py first.

A write to $FF60 sets the three interrupt inputs in both benches (build.py)."""
import subprocess, sys
import numpy as np
from build import OUT
from programs import SETUP, delay as D, run
R = 0x4000                                                          # results
w = lambda r, v: ' lda #$%02x\n sta $%04x\n' % (v, r)
def prog(k, body, init='', tail=''):
    f = OUT + '/' + k; s = SETUP.replace('*INIT*', init).replace('*LOOP*', body + 'halt lda #$a5\n sta $3fff\nh1 lbra h1\n' + tail)
    open(f + '.asm', 'w').write(s); subprocess.run(['lwasm', '--format=decb', '-o', f + '.BIN', f + '.asm'], check=True)
    b = open(f + '.BIN', 'rb').read(); assert (b[1] << 8 | b[2]) < 0xfe0, 'program too long'; return f + '.BIN'
def results(k):
    r = [np.fromfile('%s/o_%s/ram_%s' % (OUT, k, n), np.uint8) for n in ('die', 'ours')]
    for n, x in zip(('model', 'ours'), r): assert x[0x3fff] == 0xa5, k + ': not finished in the ' + n
    return r[0][R:], r[1][R:]
def runs(v):                                                        # value*count, the first ten
    c = np.flatnonzero(np.diff(v)) + 1; c = np.concatenate([[0], c, [len(v)]]); o = ['%02x*%d' % (v[a], b - a) for a, b in zip(c, c[1:])]; return ' '.join(o[:10]) + (' ..' if len(o) > 10 else '')
def late(m, o):
    """The same flags, some of them one read later: set in the last 70 ns before E falls. Ours keeps it for the next read (hardware/REQUIREMENTS.md, 8)."""
    if len(m) != len(o): return False
    m, o = m.copy(), o.copy()
    for i in np.flatnonzero(m != o):
        if m[i] == o[i]: continue
        if i + 1 < len(m) and m[i] & ~o[i] and not o[i] & ~m[i] and o[i+1] & ~m[i+1] == m[i] & ~o[i]: o[i+1] ^= m[i] & ~o[i]; o[i] = m[i]
        elif i + 1 == len(m) and m[i] & ~o[i]: o[i] = m[i]          # the last read: the next is not on record
        else: return False
    return True
bad = 0
def tell(ok, what, m=None, o=None):
    global bad
    if not ok and m is not None and late(m, o): print('same (*)  ' + what, flush=True); return
    bad += not ok; print(('same      ' if ok else 'DIFFERS   ') + what, flush=True)
    if not ok and m is not None: print('           model', runs(m)); print('           ours ', runs(o))

# ---- single cases: after an action, 128 reads of $FF92 (or $FF93), 11 cycles apart
T = lambda n: w(0xff95, n & 255) + w(0xff94, n >> 8)
def cases():
    ck, en, vb, hb = w(0xff91, 0x20), w(0xff92, 0x20), w(0xff92, 8), w(0xff92, 16)
    C = [('timer N=2, $FF95 then $FF94', en + T(2)), ('timer N=2, $FF94 then $FF95', en + w(0xff94, 0) + w(0xff95, 2)), ('$FF95 alone, stopped at 0', en + w(0xff95, 2)),
        ('STD $FF94', en + ' ldd #2\n std $ff94\n'), ('N=5 running, $FF94 again', en + T(5) + D(200) + w(0xff94, 0)), ('N=5 running, $FF95 alone', en + T(5) + D(200) + w(0xff95, 2)),
        ('0 to a running timer, $FF95 first', en + T(5) + D(200) + T(0)), ('0 to a running timer, $FF94 first', en + T(5) + D(200) + w(0xff94, 0) + w(0xff95, 0)),
        ('279 ns clock N=300', ck + en + T(300)), ('279 ns, 0 written, $FF95 first', ck + en + T(300) + D(100) + T(0)), ('279 ns, 0 written, $FF94 first', ck + en + T(44) + D(100) + w(0xff94, 0) + w(0xff95, 0)),
        ('279 ns, $FF95 alone, stopped at 0', ck + en + w(0xff95, 200)), ('N=3 on lines, clock to 279 ns', en + T(3) + D(200) + ck), ('N=900 on 279 ns, clock to lines', ck + en + T(900) + D(200) + T(3) + D(20) + w(0xff91, 0)),
        ('stopped at 0, enabled', en), ('0 written again, stopped', en + D(30) + ' lda $ff92\n' + w(0xff94, 0)), ('N=1', en + T(1)), ('279 ns, N=1', ck + en + T(1)), ('279 ns, N=0 to 1 and back', ck + en + T(1) + D(60) + T(0)),
        ('VBORD flag, then $FF92 = 0', vb + D(20) + w(0xff92, 0)), ('VBORD flag, then $FF92 = $20', vb + D(20) + en), ('VBORD enabled twice, no read', vb + D(20) + w(0xff92, 0) + vb), ('HBORD flag, then $FF92 = 0', hb + D(150) + w(0xff92, 0)),
        ('timer flag, then $FF92 = 0', en + T(1) + D(400) + w(0xff92, 0)), ('HBORD left on', hb), ('VBORD left on, after a read', vb + ' lda $ff92\n'), ('$FF92 written again with VBORD on', vb + ' lda $ff92\n' + vb),
        ('VBORD off and on again', vb + ' lda $ff92\n' + w(0xff92, 0) + vb), ('$FF93 enables do not show in $FF92', w(0xff93, 8)), ('master enable off keeps a flag', vb + w(0xff90, 0x4c) + D(50) + w(0xff90, 0x4c))]
    for b, n in ((1, 'cartridge'), (2, 'keyboard'), (4, 'serial')):
        on, off = w(0xff60, 7 ^ b), w(0xff60, 7)
        C += [(n + ': falls while enabled', w(0xff92, b) + D(20) + on), (n + ': enabled while low', on + D(20) + w(0xff92, b)), (n + ': low, read, stays low', w(0xff92, b) + on + ' lda $ff92\n'), (n + ': rises', on + D(20) + w(0xff92, b) + ' lda $ff92\n' + off),
              (n + ': falls while off, high again, then enabled', on + D(20) + off + w(0xff92, b)), (n + ': $FF92 = 0 keeps the flag', w(0xff92, b) + on + w(0xff92, 0)), (n + ': enabled for FIRQ while low, read $FF93', on + w(0xff93, b) + ' lda $ff93\n sta >%d\n' % (R + 0x3c00 + b))]
    J = {}
    for q in range(0, len(C), 24):
        b = ''
        for i, (n, a) in enumerate(C[q:q+24]):
            b += (' ' if b else 'loop ') + 'ldd #$7\n stb $ff60\n sta $ff92\n sta $ff93\n sta $ff91\n sta $ff95\n sta $ff94\n' + D(300) + ' lda $ff92\n lda $ff93\n lda $ff92\n lda $ff02\n sync\n lda $ff02\n' + D(60) + a + ' ldx #$%04x\n jsr >samp\n' % (R + 128 * i)
        J['rc%d' % q] = prog('rc%d' % q, b + ' lbra halt\nsamp ldb #32\ns1' + ' lda $ff92\n sta ,x+\n' * 4 + ' decb\n bne s1\n rts\n')          # JSR: the model's 6809 takes 10 cycles for LBSR, a real one 9
    run(J, 32)
    for q in range(0, len(C), 24):
        m, o = results('rc%d' % q)
        for i, (n, _) in enumerate(C[q:q+24]): tell((m[128*i:128*i+128] == o[128*i:128*i+128]).all(), n, m[128*i:128*i+128], o[128*i:128*i+128])
        if q: tell((m[0x3c00:0x3c08] == o[0x3c00:0x3c08]).all(), '$FF93 reads', m[0x3c00:0x3c08], o[0x3c00:0x3c08])

# ---- the same write at every place in the line: each trial is one cycle longer than whole lines, so 114 (or 57) trials cover it
def sweeps():
    A = [('0 to a running timer, $FF95 first', T(0)), ('N=2, $FF94 alone', w(0xff94, 0)), ('N=2, STD', ' ldd #2\n std $ff94\n'), ('clock to 279 ns and back', w(0xff91, 0x20) + w(0xff91, 0)), ('N=900 on 279 ns, clock to lines', w(0xff91, 0x20) + ' ldd #900\n std $ff94\n lda #3\n sta $ff95\n' + w(0xff91, 0)), ('0, $FF94 first', w(0xff94, 0) + w(0xff95, 0)),
        ('N=2, clock to 279 ns, 50 cycles, and back', w(0xff91, 0x20) + D(50) + w(0xff91, 0))]
    J = {}; N = 24
    for sp in ('fast', 'slow'):
        for i, (n, a) in enumerate(A):
            line, tr = (114, 114) if sp == 'fast' else (57, 57)
            t = ' clra\n sta $ff95\n sta $ff94\n ldb $ff92\n lda #%d\n sta $ff95\n clra\n sta $ff94\n' % (2 if 'N=2' in n else 5) + ' ldb $ff92\n' * 2 + D(90) + a + ' lda $ff92\n sta ,x+\n' * N
            cyc = 2+5+5+5+2+5+2+5+5+5+90 + {0: 14, 1: 7, 2: 9, 3: 14, 4: 14, 5: 14 + 9 + 7, 6: 64}[i] + 11 * N + 4 + 6
            pad = (1 - cyc) % line; pad += line * (pad < 2)
            J['rs%s%d' % (sp, i)] = prog('rs%s%d' % (sp, i), 'loop ' + ('' if sp == 'fast' else 'sta $ffd8\n ') + 'lda #$20\n sta $ff92\n ldx #$%04x\n sync\n lda $ff02\nLL%s' % (R, t) + D(pad) + ' cmpx #$%04x\n lbne LL\n lbra halt\n' % (R + N * tr))
    run(J, 26)
    for sp in ('fast', 'slow'):
        for i, (n, a) in enumerate(A):
            m, o = results('rs%s%d' % (sp, i)); tr = 114 if sp == 'fast' else 57; m, o = m[:N*tr].reshape(tr, N), o[:N*tr].reshape(tr, N); d = [k for k in range(tr) if (m[k] != o[k]).any()]; l = [k for k in d if late(m[k], o[k])]; d = [k for k in d if k not in l]
            tell(len(d) == 0, '%s MHz, %d places in the line: %s%s' % ('1.79' if sp == 'fast' else '0.89', tr, n, ', one read later (*) at %d' % len(l) if l and not d else '' if len(d) == 0 else ', %d places' % len(d)), *( (m[d[0]], o[d[0]]) if len(d) else ()))

# ---- the VBORD level on every line while the picture height ($FF99, $FF98 bit 3) changes: Luc Dion's eight cases
def heights():
    V = [('192', 8, {}, '43 / 235'), ('225', 0x68, {}, '26 / 251'), ('225, 192 from line 100', 0x68, {100: (8, 0x80)}, '26 / 235'), ('192, 225 from 100', 8, {100: (0x68, 0x80)}, '43 / 251'),
        ('192, 10 from 100, 225 from 245', 8, {100: (0x48, 0x80), 245: (0x68, 0x80)}, '43 / 251'), ('192, 10 from 100, 192 from 245', 8, {100: (0x48, 0x80), 245: (8, 0x80)}, 'picture everywhere'),
        ('10, 192 from 120', 0x48, {120: (8, 0x80)}, 'border everywhere'), ('10, 192 with 50 Hz from 60 to 90', 0x48, {60: (8, 0x88), 90: (8, 0x80)}, '70 / 235')]
    J = {}
    for i, (n, f, ch, _) in enumerate(V):
        a, b, t9, t8 = f, 0x80, [], []
        for l in range(261):
            a, b = ch.get(l, (a, b)); t9.append(a); t8.append(b)
        ln = ' lda ,y+\n sta $ff99\n lda ,u+\n sta $ff98\n clr $ff92\n lda $ff92\n lda #8\n sta $ff92\n lda $ff92\n sta ,x+\n'
        body = 'loop sync\n lda $ff02\n' + D(30) + ' ldx #$%04x\n ldy #t99\n ldu #t98\nLL' % R + ln + ' pshs y\n' + D(114 - 52 - 7 - 7 - 4 - 3 - 2) + ' puls y\n nop\n cmpx #$%04x\n bne LL\n dec >cnt\n lbne loop\n lbra halt\n' % (R + 261)
        J['rh%d' % i] = prog('rh%d' % i, body, ' lda #$80\n sta $ff98\n lda #$%02x\n sta $ff99\n lda #9\n sta >cnt\n' % f, 'cnt fcb 0\nt99 fcb ' + '\n fcb '.join(map(str, t9)) + '\nt98 fcb ' + '\n fcb '.join(map(str, t8)) + '\n')
    run(J, 26)
    for i, v in enumerate(V): m, o = results('rh%d' % i); tell((m[:261] == o[:261]).all(), 'VBORD, height %s (real 1987, picture / border from line: %s)' % (v[0], v[3]), m[:261], o[:261])

# ---- 210 lines ($FF99 bits 6-5 = 10, unlocked): not on a GIME87, so ours alone. Where VBORD is off and on again, against 192 lines
def height210():
    J = {}; got = {}
    for n, f, v98, k in (('u192', 0x08, 0x80, 1), ('u210', 0x48, 0x80, 1), ('v192', 0x08, 0x88, 1), ('v210', 0x48, 0x88, 1), ('l210', 0x48, 0x80, 0), ('u240', 0x52, 0xc0, 1), ('v240', 0x52, 0xc8, 1)):
        N = 312 if v98 & 8 else 261
        ln = ' lda ,y+\n sta $ff99\n lda ,u+\n sta $ff98\n clr $ff92\n lda $ff92\n lda #8\n sta $ff92\n lda $ff92\n sta ,x+\n'
        body = 'loop sync\n lda $ff02\n' + D(30) + ' ldx #$%04x\n ldy #t99\n ldu #t98\nLL' % R + ln + ' pshs y\n' + D(114 - 52 - 7 - 7 - 4 - 3 - 2) + ' puls y\n nop\n cmpx #$%04x\n bne LL\n dec >cnt\n lbne loop\n lbra halt\n' % (R + N)
        J['r' + n] = prog('r' + n, body, w(0xff8a, 0x47) + w(0xff8a, 0x54) + w(0xff8a, k) + w(0xff98, v98) + w(0xff99, f) + ' lda #9\n sta >cnt\n',
                          'cnt fcb 0\nt99 fill $%02x,%d\nt98 fill $%02x,%d\n' % (f, N, v98, N))
    run(J, 26)
    for n in J:
        o = results(n)[1][:261 if n[1] != 'v' else 312] & 8; c = np.flatnonzero(np.diff(o.astype(int))) + 1; got[n[1:]] = (int(o[0]), [int(x) for x in c]); print('          VBORD in', n[1:], 'at the start', int(o[0]), 'changes at lines', got[n[1:]][1])
    for a, b, t, u, d in (('u210', 'u192', '60 Hz', -8, 10), ('v210', 'v192', '50 Hz', -8, 10), ('u240', 'u192', '60 Hz', -26, 22), ('v240', 'v192', '50 Hz', -26, 22)):
        p, q = got[a], got[b]; tell(p[0] == q[0] and len(p[1]) == 2 and len(q[1]) == 2 and (p[1][0] - q[1][0], p[1][1] - q[1][1]) == (u, d), 'VBORD with %s lines, %s: %d lines before and %d after that of 192' % (a[1:], t, -u, d))
    tell(got['l210'][1] == [], 'VBORD with $FF99 bits 6-5 = 10, locked: no change, as on a GIME87')

# ---- the HBORD level in every mode, and with the borders held open by a width pulse on every line
def borders():
    M = [(0x80, 0x1e), (0x80, 0x1a), (0x80, 0x14), (0x80, 0x11), (0x80, 0x08), (0x80, 0x00), (0x80, 0x0d), (0x80, 0x15), (0, 0x14), (0, 5), (0, 0), (0, 0x10)]; J = {}
    # every mode: the flag, read 15 cycles after HBORD is enabled, at every place in the line
    for i in range(0, len(M), 4):
        b = 'loop '
        for q, (f8, f9) in enumerate(M[i:i+4]):
            cyc = 5+5+5+2+5+15+6; b += ' lda #$%02x\n sta $ff98\n lda #$%02x\n sta $ff99\n lda #2\n sta >cnt\nQ%d ldx #$%04x\n sync\n lda $ff02\nL%d clr $ff92\n lda $ff92\n lda #$10\n sta $ff92\n' % (f8, f9, q, R + 128 * q, q) + D(10) + ' lda $ff92\n sta ,x+\n' + D(114 * 1 + 1 - (7+5+2+5+10+5+6+4+3)) + ' cmpx #$%04x\n bne L%d\n dec >cnt\n bne Q%d\n' % (R + 128 * q + 114, q, q)
        J['rm%d' % i] = prog('rm%d' % i, b.replace('loop  lda', 'loop lda') + ' lbra halt\n', '', 'cnt fcb 0\n')
    for p in (40, 60, 70, 78, 80, 90):
        a = p - 10; b = 'loop sync\n lda $ff02\n' + D(60 * 114 + a - 14) + ' lda #$1a\n ldb #$1e\n ldx #$%04x\n lda $ff92\n lda #$1a\nLL sta $ff99\n stb $ff99\n' % R + D(30) + ' ldb $ff92\n stb ,x+\n ldb #$1e\n' + D(114 - 60) + ' cmpx #$%04x\n bne LL\n dec >cnt\n lbne loop\n lbra halt\n' % (R + 64)
        J['ro%d' % p] = prog('ro%d' % p, b, ' lda #$80\n sta $ff98\n lda #$1e\n sta $ff99\n lda #$10\n sta $ff92\n lda #5\n sta >cnt\n', 'cnt fcb 0\n')
    run(J, 28)
    for i in range(0, len(M), 4):
        m, o = results('rm%d' % i)
        for q, (f8, f9) in enumerate(M[i:i+4]):
            a, b = m[128*q:128*q+114], o[128*q:128*q+114]; d = np.flatnonzero(a != b); n = 'HBORD at 114 places, $FF98 %02x $FF99 %02x' % (f8, f9)
            # one read a place: where the flag first shows, it arrives within that very read (one cycle earlier it is not there yet): rule (*)
            if len(d) == 1 and a[d[0]] and not a[d[0]-1]: print('same (*)  ' + n)
            else: tell(len(d) == 0, n, a, b)
    for p in (40, 60, 70, 78, 80, 90): m, o = results('ro%d' % p); tell((m[:64] == o[:64]).all(), 'HBORD flag a line, width 320 to 256 and back at cycle %d%s' % (p, ', borders open' if not m[1:64].any() else ''), m[:64], o[:64])

# ---- reads of $FF90-$FF9F: only the two flag registers answer, the others give the byte of the cycle before
def empty():
    A = [a for a in range(0xff90, 0xffa0) if a not in (0xff92, 0xff93)]
    W = [('LDA >', ' lda >$%04x\n', 1), ('LDA ,U then STA', ' lda ,u\n', 1), ('LDA ,U then NOP', ' lda ,u\n nop\n', 1), ('LDA ,U then LDB #', ' lda ,u\n ldb #$c3\n', 1), ('LDD >', ' ldd >$%04x\n', 2), ('LDD ,U', ' ldd ,u\n', 2),
         ('LDA <', ' ldb #$ff\n tfr b,dp\n lda <$%02x\n clrb\n tfr b,dp\n', 1), ('LDA ,U+', ' lda ,u+\n', 1), ('LDA 0,U (8 bit)', ' fcb $a6,$c8,0\n', 1), ('LDA [ ]', ' stu >ptr\n lda [ptr]\n', 1), ('PULU A', ' pulu a\n', 1), ('PULU D', ' pulu d\n', 2)]
    B = lambda s, a: s % (a if '%04x' in s else a & 255) if '%' in s else s
    J = {'re%d_%d' % (f, i): prog('re%d_%d' % (f, i), 'loop ldx #$%04x\n' % R + ''.join(' ldu #$%04x\n' % a + B(s, a) + (' std ,x++\n' if n == 2 else ' sta ,x+\n') for a in A) + ' lbra halt\n',
         w(0xff91, 0x20) + w(0xff94, 5) + w(0xff95, 0x67) + w(0xff98, 0x83) + w(0xff99, 0x35) + w(0xff9a, 0x2a) + w(0xff9c, 5) + w(0xff9d, 0xe4) + w(0xff9e, 0x21) + w(0xff9f, 0x11) + w(0xffd8 + f, 0), 'ptr fdb 0\n') for f in (0, 1) for i, (_, s, n) in enumerate(W)}
    # the six-bit registers: bits 7-6 are left from the cycle before
    S = [0xff92, 0xff93] + list(range(0xffb0, 0xffc0)); O = [i for i, w_ in enumerate(W) if w_[2] == 1]
    J.update({'rs%d_%d' % (f, i): prog('rs%d_%d' % (f, i), 'loop ldx #$%04x\n' % R + ''.join(' ldu #$%04x\n' % a + B(W[i][1], a) + ' sta ,x+\n' for a in S) + ' lbra halt\n',
         w(0xff92, 0) + w(0xff93, 0) + ''.join(w(0xffb0 + c, c * 23 & 63) for c in range(16)) + w(0xffd8 + f, 0), 'ptr fdb 0\n') for f in (0, 1) for i in O})
    run(J, 26)
    for f in (0, 1):
        for i in O:
            m, o = results('rs%d_%d' % (f, i)); m, o = m[:18], o[:18]; tell((m == o).all(), '%s MHz, $FF92, $FF93 and the palette, %s: %s' % (('0.89', '1.79')[f], W[i][0], runs(m)), m, o)
    for f in (0, 1):
        for i, (t, _, n) in enumerate(W):
            m, o = results('re%d_%d' % (f, i)); m, o = m[:n*len(A)].copy(), o[:n*len(A)].copy()
            # LDD at $FF9F also reads $FFA0: ours gives its 2 MB page bits in bits 7-6, the model the leftover byte's
            if n == 2: m[-1] &= 63; o[-1] &= 63
            tell((m == o).all(), '%s MHz, 14 empty registers, %s: %s' % (('0.89', '1.79')[f], t, runs(m)), m, o)

if __name__ == '__main__':
    for n in sys.argv[1:] or ('cases', 'sweeps', 'heights', 'height210', 'borders', 'empty'): globals()[n]()
    print(bad, 'different. (*) a flag set in the last 70 ns before E falls: ours shows it in the next read'); sys.exit(bad != 0)
