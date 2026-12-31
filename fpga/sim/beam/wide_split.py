# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Changes partway down the picture in the 320-, 512- and 640-byte rows (docs/ENHANCED-MODES.md), beside the same changes in a 160-byte mode. Ours only: there is
no chip with these rows to compare with. A still screen with the old value and one with the new say, line by line, which value was shown."""
import os, subprocess
import numpy as np
import programs as P
from build import OUT, rundir
FILL = ' ldx #$4000\nq tfr x,d\n eora #$5a\n stb ,x+\n cmpx #$7e00\n bne q\n'
KNOCK = ''.join(' lda #$%02x\n sta $ff8a\n' % v for v in (0x47, 0x54, 0x01)); MODE = {160: (0x83, 0x1f), 320: (0xc3, 0x07), 512: (0xc3, 0x0b), 640: (0xc3, 0x0f)}    # 8 lines a row: the filled memory lasts for the whole picture
def prog(n, m, ws, hoff=0): a, b = MODE[m]; return P.make(n, b, ws, FILL + KNOCK + ' lda #$%02x\n sta $ff98\n lda #$%02x\n sta $ff9f\n' % (a, hoff))
def frames(J):
    js = []
    for t, f in J.items(): d = OUT + '/o_' + t; subprocess.run(['rm', '-rf', d]); os.makedirs(d); open(d + '/ram', 'wb').write(P.image(f)); js.append('%s/ram %s 26 2 -' % (d, d))
    p = subprocess.run([OUT + '/program/bench'], cwd=rundir(), input='\n'.join(js) + '\n', capture_output=True, text=True); assert p.returncode == 0
    r = {}
    for t in J: d = OUT + '/o_' + t; r[t] = P.load(d + '/' + max(x for x in os.listdir(d) if x[0] == 'g'))[:, 136:856]
    print('late reads:', sorted({l.split('late=')[1].split()[0] for l in p.stdout.splitlines()})); return r
if __name__ == '__main__':
    L = P.L; J = {}
    for m in (160, 320, 512, 640):
        J['a%d' % m] = prog('a%d' % m, m, [(L(0), 0xff9a, 9)]); J['b%d' % m] = prog('b%d' % m, m, [(L(0), 0xff9a, 9)], 0x05)
        for c in (3, 40, 60, 100): J['h%d_%d' % (m, c)] = prog('h%d_%d' % (m, c), m, [(L(5), 0xff9f, 0), (100 * 114 + c, 0xff9f, 5)])
        J['s%d' % m] = prog('s%d' % m, m, [(L(100), 0xff9d, 0xe9), (L(245), 0xff9d, 0xe8)])
    J['into'] = prog('into', 160, [(L(5), 0xff99, 0x1f), (L(5) + 40, 0xff98, 0x83), (100 * 114 + 3, 0xff99, 7), (100 * 114 + 12, 0xff98, 0xc3)])
    J['up'] = prog('up', 320, [(L(5), 0xff99, 7), (100 * 114 + 3, 0xff99, 0x0b)]); J['down'] = prog('down', 512, [(L(5), 0xff99, 0x0b), (100 * 114 + 3, 0xff99, 7)])
    J['dv'] = prog('dv', 320, [(L(5), 0xff99, 7), (100 * 114 + 3, 0xff99, 0x87), (140 * 114 + 3, 0xff99, 7)])          # 450 lines for 40 lines of the picture
    # picture dots only, the border is left out
    F = frames(J); pic = lambda f: np.where(f & 64, f, 0); same = lambda x, y: [bool((p == q).all()) for p, q in zip(pic(x), pic(y))]; on = lambda f: (f >> 6 & 1).any(1)
    for m in (160, 320, 512, 640):
        a, b = F['a%d' % m], F['b%d' % m]
        for c in (3, 40, 60, 100):
            f = F['h%d_%d' % (m, c)]; A, B = same(f, a), same(f, b); first = next(i for i in range(60, len(f)) if on(f)[i] and not A[i])
            print('%d: scroll written at cycle %3d of line 100: shown from line %d, whole lines only: %s' % (m, c, first, all(A[44:first]) and all(B[first + 1:230]) and bool(B[first])))
        print('%d: start address written at line 100, back at 245: picture as without: %s' % (m, all(same(F['s%d' % m], a))))
    o = on(F['into']); print('160 to 320 at line 100: lines without picture between the first and the last:', [i for i in range(42, 234) if not o[i]])
    for t, n in (('up', '320 to 512'), ('down', '512 to 320')): o = on(F[t]); print(n + ' at line 100: lines without picture between the first and the last:', [i for i in range(42, 234) if not o[i]])
    f, a = pic(F['dv']), pic(F['a320']); print('450 lines from line 100 to 140: lines without picture:', [i for i in range(42, 234) if not on(F['dv'])[i]], '- above as without:', bool((f[42:99] == a[42:99]).all()),
        '- below, the picture is this many lines further on:', [d for d in range(0, 60) if (f[150:180] == a[150 + d:180 + d]).all()])
