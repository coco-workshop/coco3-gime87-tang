# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Text in the enhanced modes worked through the function registers ($10 on; docs/REGISTERS.md), on HDMI, every dot against text() of enhanced.py, which knows nothing of the core:
16 colours (function $10 bit 0), and letters from fonts that the program loads ($10 bits 3-2, $11-$13). `text_modes.py 16` or `fonts`: only that part. The fonts' part has benches of its own, which also
count writes to the font memories while letters are drawn and, with the sample player on, what that plays. RAM is random, so every attribute byte comes up many times on every screen; the last check makes sure of it."""
import os, sys
import enhanced as E
FN = lambda n, v: [(0xff8a, 0x47), (0xff8a, 0x46), (0xff89, n), (0xff8a, v)]
fast, turbo, slow = [(0xffd9, 0)], [(0xffd9, 0), (0xffd9, 0x5a)], [(0xffd8, 0)]
G16 = [E.colour(c) for c in E.S.F.PAL]; bd = E.colour(0x09); assert len(set(G16)) >= 15
C = [tuple(int(x) for x in E.rng.integers(0, 16, 3)) for _ in range(17)]; W = [(0xffb0 + i, v) for i, c in enumerate(C[:16]) for v in E.split(c)]
def regs(v98, v99, h=0, vs=0, b=(0x09,)): return [x if x[0] != 0xff9c else (0xff9c, vs) for x in E.screen(v98, v99, b, h)[1:]]
def T(n, v98, v99, h=0, vs=0, sp=fast, k=1, c=1, pre=()):
    return ('%s_%02x%02x' % (n, v98, v99) + ('_x%02x' % h if h else '') + ('_v%d' % vs if vs else ''), sp + E.PAL16 + E.KNOCK(k) + list(pre) + regs(v98, v99, h, vs) + FN(0x10, c), E.text(v98, v99, G16, bd, h, vs, new=k >> 2 & 1, c16=c & 1))
def main():
    s = [T('c16' + n, v98, v99, sp=sp, k=k) for n, sp in (('', fast), ('_turbo', turbo), ('_slow', slow)) for k in (1, 5) for v98, v99 in ((3, 0x15), (4, 0xf5), (0x43, 0xd1)) for n in [n + ('_font' if k == 5 else '')]]
    s += [T('c16', l, v) for l in (0, 2, 3, 4, 5, 6) for v in (0x75, 0xf5)] + [T('c16', 3, v) for v in (0x15, 0x05, 0x11, 0x01, 0x95, 0x85, 0x91, 0x81, 0x35, 0x55, 0x17, 0x1d)]
    s += [T('c16', b, v) for b in (0x43, 0x44, 0x46) for v in (0x51, 0x41, 0xd1, 0xc1, 0x71)] + [T('c16', 3, 0x15, h=h) for h in (1, 6, 0x7f, 0x81)] + [T('c16', 4, 0xf5, h=h) for h in (1, 0x81)] + [T('c16', l, v, vs=n) for l, v, n in ((4, 0x75, 3), (3, 0x75, 12), (4, 0xf5, 4))]
    # nothing in text without attributes, in graphics, and off: each the same as ever
    s += [T('c16_noattr', 3, v) for v in (0x14, 0x04, 0x94)] + [T('off', 3, 0x15, c=0), T('off', 4, 0xf5, c=0), ('on_off', fast + E.PAL16 + E.KNOCK(1) + regs(3, 0x15) + FN(0x10, 1) + FN(0x10, 0), E.text(3, 0x15, G16, bd))]
    s += [('gfx_%02x%02x' % (a, b), fast + E.PAL16 + E.KNOCK(1) + FN(0x10, 1) + regs(a, b), E.picture(a, b, E.POWER_UP if b & 3 == 3 else G16, bd, b & 3 == 3)) for a, b in ((0x80, 0x1e), (0x80, 0x1d), (0xc0, 0x1f), (0xc0, 0xe6), (0xc0, 0x56))]
    s += [('locked', fast + E.PAL16 + FN(0x10, 1) + E.LOCK + regs(3, 0x15), E.text(3, 0x15, G16, bd))]
    s += [('c16_12bit', fast + E.UNLOCK + W + FN(0x10, 1) + regs(3, 0x15, b=E.split(C[16])), E.text(3, 0x15, C[:16], C[16], c16=1))]
    bad = E.shots(s) + E.shots(s[:6], 'still_busy')
    at = {E.RAM[E.BASE + y * 160 + 2 * i + 1] for y in range(24) for i in range(80)}; print('attribute bytes on the first screen:', len(at)); bad += len(at) < 255
    # CoCo 1/2 text and semigraphics: the two are compared
    import numpy as np; cc = [('c16_coco%d' % k, fast + E.PAL16 + E.KNOCK(1) + FN(0x10, k) + E.screen(0, 0)[1:] + [(0xff90, 0x80), (0xff9c, 15), (0xff9a, 9)], np.zeros((240, 720, 3), np.uint8)) for k in (0, 1)]; E.shots(cc, procs=1, quiet=True)
    a, b = (np.fromfile(E.OUT + '/enh/c16_coco%d.rgb' % k, np.uint8) for k in (0, 1)); ok = (a == b).all() and len(np.unique(a)) > 2; print('CoCo 1/2 text the same:', ok); bad += not ok
    print('late memory reads', E.LATE, ' wrong', bad); return bad
# ---- loaded fonts: random dots, three of them, at two places; the middle one is the second of a pair
AT = 0x50000; Z = [bytes(E.RAM[AT + 2048 * k:AT + 2048 * k + 2048]) for k in range(3)]
def load(k, b): a = AT + 2048 * k; return FN(0x11, a >> 16) + FN(0x12, a >> 8 & 255) + FN(0x13, b)
def fonts():
    global Z; E.RAM[AT:AT + 6144] = E.rng.integers(0, 256, 6144, dtype=E.np.uint8).tobytes(); Z = [bytes(E.RAM[AT + 2048 * k:AT + 2048 * k + 2048]) for k in range(3)]
    import samples as P; from build import ours, rom
    CH = P.CHECK.replace("s_waitmax,tcover", "f_bad*1000000+f_n,tcover").replace(" end\n'", '').rstrip()
    CH = CH[:CH.rindex('end')] + "  if(dut.machine.beam.fl_we!=0) begin f_n<=f_n+1; if(dut.machine.beam.P_pic&&!dut.machine.beam.P_gfx&&!dut.machine.beam.P_vb) f_bad<=f_bad+1; end\n end\n integer f_n=0,f_bad=0;\n"
    for tag, r in (('fon_calm', 'still'), ('fon_busy', 'still_busy')):
        for x in ('bin', 'hex'):
            if os.path.islink('%s/%s.%s' % (E.OUT, r, x)): os.unlink('%s/%s.%s' % (E.OUT, r, x))
        rom(r); ours(tag, r, 'still_main.cpp', more=((' integer ce=0,lastn=0;', CH),))
    def F(n, v98, v99, m, pair=(0, 1), h=0, vs=0, sp=fast, k=5, c=0, both=True, pre=()):
        a, b = pair; w = load(a, 3) if both else load(a, 1) + [(0xffd9, 0)] * 0 + load(a, 1)
        return ('%s%d_%02x%02x' % (n, m, v98, v99) + ('_x%02x' % h if h else '') + ('_v%d' % vs if vs else ''), sp + E.PAL16 + E.KNOCK(k) + list(pre) + regs(v98, v99, h, vs) + w + FN(0x10, m << 2 | c),
                E.text(v98, v99, G16, bd, h, vs, new=k >> 2 & 1, c16=c, fonts=m, F=(Z[a], Z[b])))
    s = [F('f' + n, v98, v99, m, sp=sp) for n, sp in (('', fast), ('_turbo', turbo), ('_slow', slow)) for v98, v99 in ((3, 0x15), (4, 0xf5), (0x43, 0xd1)) for m in (1, 2, 3)]
    s += [F('f', l, v, 3) for l in (0, 2, 4, 5, 6) for v in (0x75, 0xf5)] + [F('f', 3, v, m) for m in (1, 3) for v in (0x14, 0x05, 0x04, 0x11, 0x10, 0x01, 0x00, 0x95, 0x84, 0x91, 0x81, 0x35, 0x55)]
    s += [F('f', b, v, 3) for b in (0x43, 0x46) for v in (0x51, 0x50, 0x41, 0xc1, 0x71)] + [F('f', 3, 0x15, 3, h=h) for h in (1, 6, 0x81)] + [F('f', 4, 0xf5, 3, h=0x81), F('f', 6, 0x75, 3, vs=9), F('f', 6, 0xf5, 3, vs=9), F('pair', 3, 0x15, 3, pair=(1, 2))]
    s += [F('c16_f', v98, v99, m, c=1) for v98, v99 in ((3, 0x15), (4, 0xf5)) for m in (1, 2, 3)]
    # $FF8A bit 2 off: the GIME87's letters; chosen but 0: the enhanced font; locked: a GIME87
    s += [F('nofont', 3, 0x15, 3, k=1), F('nofont', 4, 0xf5, 3, k=1), F('own', 3, 0x15, 0), F('own', 4, 0xf5, 0), ('f_locked', fast + E.PAL16 + FN(0x10, 12) + E.LOCK + regs(3, 0x15), E.text(3, 0x15, G16, bd))]
    # one font alone: the other stays as the screen before left it (one process, in this order)
    o = [F('first', 3, 0x15, 3, pair=(0, 1)), ('only1', fast + E.PAL16 + E.KNOCK(5) + regs(3, 0x15) + load(2, 1) + FN(0x10, 12), E.text(3, 0x15, G16, bd, new=1, fonts=3, F=(Z[2], Z[1]))),
         ('only2', fast + E.PAL16 + E.KNOCK(5) + regs(3, 0x15) + load(0, 2) + FN(0x10, 12), E.text(3, 0x15, G16, bd, new=1, fonts=3, F=(Z[2], Z[0]))), ('newest', fast + E.PAL16 + E.KNOCK(5) + regs(4, 0xf5) + load(0, 3) + load(1, 3) + FN(0x10, 12), E.text(4, 0xf5, G16, bd, new=1, fonts=3, F=(Z[1], Z[2])))]
    bad = E.shots(s, 'fon_calm') + E.shots(s[:9], 'fon_busy') + E.shots(o, 'fon_calm', 1)
    # with the sample player at full load, and the numbers the benches count
    DEV = lambda v: [(0xff8a, 0x47), (0xff8a, 0x54), (0xff89, v), (0xff8a, 5)]
    on = DEV(4) + FN(0x40, 6) + FN(0x41, 0) + FN(0x42, 255); J = [[(n + '_smp', [x for x in w[:-16] if x not in ((0xff8a, 0x54),)] and w[:len(sp) + 16] + on + w[len(sp) + 16:])] for (n, w, _), sp in zip([F('f', 3, 0x15, 3), F('f', 4, 0xf5, 3), F('f', 0x43, 0xd1, 3)], (fast,) * 3)]
    for b in ('fon_calm', 'fon_busy'):
        R, shot = P.run(b, J, 1)
        for x, (n, _, want) in zip(J, [F('f', 3, 0x15, 3), F('f', 4, 0xf5, 3), F('f', 0x43, 0xd1, 3)]):
            f = shot(x[0][0]).reshape(480, 720, 3); d = int((f != (want if len(want) == 480 else E.np.repeat(want, 2, 0))).any(2).sum()); q = R[x[0][0]]
            e = d or q[0] > 0 or q[3] or q[5] or q[6] or not q[4]; bad += bool(e); print('%-10s %-14s dots wrong %d, samples played %d, wrong %d, late %d, font words written %d, while letters were drawn %d  %s' % (b, x[0][0], d, q[4], q[5], q[6], q[7] % 1000000, q[7] // 1000000, 'WRONG' if e else 'ok'))
            bad += q[7] // 1000000 > 0 or q[7] % 1000000 not in (1024,)
    print('late memory reads', E.LATE, ' wrong', bad); return bad
if __name__ == '__main__':
    a = sys.argv[1:]; b = 0
    if 'fonts' in a or not a: b += fonts()
    if '16' in a or not a: b += main()
    print('%d wrong in all' % b); sys.exit(int(b > 0))
