# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Changes within a frame: runs programs on our core and on gime-die's GIME87 and compares whole frames, dot for dot, in the 720 dots
HDMI shows. `python3 programs.py [name ...]`: ours (GRASTER ...), or luc, pulses, border, turbo; without a name all of them."""
import os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from build import OUT, FPGA, FONT, SEAT, rundir
T = FPGA + '/test/gtiming'
OURS = 'GLATE GRASTER GRASTER2 GPALGAP GPALGAP3 GPALGAP5 GPALGAP6 GPALGAP7 GSCR1 GSCR2 GSCR3 GSCR4 GSCR6 GVPOS'.split()

def image(f):
    b = open(f, 'rb').read(); m = bytearray(1 << 19); i = 0
    while b[i] == 0: n = b[i+1] << 8 | b[i+2]; a = b[i+3] << 8 | b[i+4]; m[0x70000+a:0x70000+a+n] = b[i+5:i+5+n]; i += 5 + n
    assert b[i+3] << 8 | b[i+4] == 0x3000; m[0x77e00] = 0xa5; return bytes(m)
def run(jobs, frames, keep=3):                                      # jobs: name -> file
    js, ps = [], []
    for t, f in jobs.items():
        d = OUT + '/o_' + t; subprocess.run(['rm', '-rf', d]); os.makedirs(d); open(d + '/ram', 'wb').write(image(f))
        js.append('%s/ram %s %d %d -' % (d, d, frames, keep)); ps.append([OUT + '/die_program/sim', OUT + '/stub.bin', FONT, d + '/ram', d, str(frames), '-', str(keep)])
    n = min(len(js), int(os.environ.get('PROCS', 2)) if SEAT else 1)       # with SEAT: several of our simulators, and the model beside them
    ours = lambda k: subprocess.run(SEAT + [OUT + '/program/bench'], cwd=rundir(), input='\n'.join(js[k::n]) + '\n', capture_output=True, text=True, check=bool(SEAT)).stdout
    die = lambda a: subprocess.run(SEAT + a, check=True)
    with ThreadPoolExecutor(n + (8 if SEAT else 0)) as e:
        a = [e.submit(ours, k) for k in range(n)]; b = [e.submit(die, x) for x in ps] if SEAT else []
        late = dict(x for q in a for x in re.findall(r'o_(\S+) late=(\d+)', q.result())); [x.result() for x in b]
    if not SEAT:
        with ThreadPoolExecutor(2) as e: list(e.map(die, ps))
    return late
def load(f):                                                        # lines from one /HS to the next, 1024 wide
    b = np.fromfile(f, np.uint8)
    if os.path.basename(f)[0] == 'g': return b.reshape(-1, 1024)
    h = b >> 7; st = np.concatenate([[0], np.flatnonzero((h[1:] == 1) & (h[:-1] == 0)) + 1, [len(b)]]); o = np.zeros((len(st) - 1, 1024), np.uint8)
    for i in range(len(st) - 1): l = b[st[i]:st[i+1]][:1024]; o[i, :len(l)] = l & 127
    return o
def pair(t):                                                        # the die's last frame and the nearest of ours
    d = OUT + '/o_' + t; a = load(d + '/' + max(x for x in os.listdir(d) if x[0] == 'f')); r = []
    for g in sorted(x for x in os.listdir(d) if x[0] == 'g'):
        b = load(d + '/' + g); n = min(len(a), len(b)); r.append((int((a[:n, 136:856] != b[:n, 136:856]).sum()) + 720 * abs(len(a) - len(b)), g))
    n, g = min(r); return a, load(d + '/' + g), n
def hdmi(t):                                                        # wrong dots on HDMI against the die, both copies of each line
    d = OUT + '/o_' + t; a = load(d + '/' + max(x for x in os.listdir(d) if x[0] == 'f')) & 63; rows = 288 if len(a) > 300 else 240; r = []
    a = np.stack([(a >> 5 & 1) * 2 + (a >> 2 & 1), (a >> 4 & 1) * 2 + (a >> 1 & 1), (a >> 3 & 1) * 2 + (a & 1)], 2)[16:16 + rows, 136:856] * 85
    for h in sorted(x for x in os.listdir(d) if x[0] == 'h'):
        b = np.fromfile(d + '/' + h, np.uint8).reshape(576, 720, 3)[:2 * rows]; r.append(int((b != np.repeat(a, 2, 0)).any(2).sum()))
    return min(r)
def show(jobs, late):
    for t in jobs:
        a, g, n = pair(t); m = min(len(a), len(g)); y = np.flatnonzero((a[:m, 136:856] != g[:m, 136:856]).any(1)); on = [np.flatnonzero((z >> 6 & 1).any(1)) + 1 for z in (a, g)]
        print('%-18s dots different %5d in %3d lines   on HDMI %5d   late reads %s   picture lines %s' % (t, n, len(y), hdmi(t), late.get(t, '?'), ' / '.join('%d-%d' % (o[0], o[-1]) if len(o) else 'none' for o in on)), flush=True)

# ---- generated programs: register writes at given CPU cycles after the wake-up from SYNC on field sync, 1.79 MHz
label = [0]
def delay(n):
    o = ''; assert n >= 0 and n != 1, n
    if n > 40: k = (n - 6) // 8; k -= n - 4 - 8 * k == 1; o += ' ldy #%d\nD%d leay -1,y\n bne D%d\n' % (k, label[0], label[0]); label[0] += 1; n -= 4 + 8 * k
    if n & 1: o += ' brn *\n'; n -= 3
    return o + ' nop\n' * (n // 2)
def loop(ws):
    o = 'loop sync\n lda $ff02\n'; t = 5
    for n, r, v in ws: o += delay(n - t - 7) + ' lda #$%02x\n sta $%04x\n' % (v, r); t = n
    return o + ' lbra loop\n'
SETUP = open(os.path.dirname(os.path.abspath(__file__)) + '/generated.asm').read()
def make(name, ff99, ws, extra=''):
    f = OUT + '/' + name; init = ' lda #$80\n sta $ff98\n lda #$%02x\n sta $ff99\n lda #$e8\n sta $ff9d\n' % ff99 + extra
    open(f + '.asm', 'w').write(SETUP.replace('*INIT*', init).replace('*LOOP*', loop(ws))); subprocess.run(['lwasm', '--format=decb', '-o', f + '.BIN', f + '.asm'], check=True); return f + '.BIN'
L = lambda n: n * 114 + 20                                          # a cycle in line n after field sync
def luc():
    """gime-measurements (Luc Dion, CC BY 4.0), sections 4 and 13: what a real 1987 does."""
    C = {'h192': (0x08, [], '43-234'), 'h225': (0x68, [], '26-250'), 'h225_192at100': (0x68, [(100, 0x08)], '26-234'), 'h192_225at100': (0x08, [(100, 0x68)], '43-250'),
         'h192_10_225at245': (0x08, [(100, 0x48), (245, 0x68)], '43-250'), 'h192_10_192at245': (0x08, [(100, 0x48), (245, 0x08)], 'everywhere'), 'h10_192at120': (0x48, [(120, 0x08)], 'none'), 'h10_50hz': (0x48, [(59, 0x08), (60, '50'), (90, '60')], '70-234')}
    J = {k: make(k, v, [(120, 0xff99, v)] + [(L(n), 0xff98, 0x88 if x == '50' else 0x80) if isinstance(x, str) else (L(n), 0xff99, x) for n, x in w]) for k, (v, w, _) in C.items()}
    print('Measured, first and last picture line:', {k: v[2] for k, v in C.items()}); show(J, run(J, 14))
    J = {'d%d' % n: make('d%d' % n, 0x68, [(n, 0xff9d, 0xec), (L(150), 0xff9d, 0xe8)]) for n in (450, 451, 452, 453, 454)}
    first = ' lda #$83\n sta $ff98\n ldx #$4000\n lda #$ff\nq sta ,x+\n cmpx #$4020\n bne q\n'
    J.update({'s%d' % n: make('s%d' % n, 0x68, [(n, 0xff9c, 4), (L(150), 0xff9c, 0)], first) for n in (2959, 2960, 2961, 2962, 2963)}); late = run(J, 14)
    print('Measured, last write taken: $FF9D 452, $FF9C 2961 cycles after the wake-up'); show(J, late)
    for t in J:
        ok = [bool((z[25, 240:752] & 63).any()) if t[0] == 'd' else int(((z[:, 240:752] & 63) == 63).all(1).sum()) == 4 for z in pair(t)[:2]]; print(t, 'taken: die %s, ours %s' % tuple(ok))
def pulses():
    fill = ' ldx #$4000\nq tfr x,d\n eora #$5a\n stb ,x+\n cmpx #$7e00\n bne q\n'; J = {}
    for nm, a, b in (('160_80', 0x1e, 0x16), ('80_160', 0x16, 0x1e), ('128_160', 0x1a, 0x1e), ('80_40', 0x15, 0x0d), ('40_80', 0x0d, 0x15), ('32_64', 0x08, 0x11)):
        for s in (0, 55): J['p%s_%d' % (nm, s)] = make('p%s_%d' % (nm, s), a, [w for i in range(60) for n in [(50 + 3 * i) * 114 + s + i] for w in ((n, 0xff99, b), (n + 7, 0xff99, a))], fill)
    show(J, run(J, 26))                                             # 26 frames: filling the screen takes about 13
def pulses2():
    fill = ' ldx #$4000\nq tfr x,d\n eora #$5a\n stb ,x+\n cmpx #$7e00\n bne q\n'; J = {}
    for nm, a, b in (('160_128', 0x1e, 0x1a), ('80_64', 0x15, 0x11), ('128_160', 0x1a, 0x1e)):
        for s in (0, 55): J['q%s_%d' % (nm, s)] = make5('q%s_%d' % (nm, s), a, [((50 + 3 * i) * 114 + s + i, b, a) for i in range(56)], fill)
    show(J, run(J, 26))
def make5(name, ff99, ws, extra=''):                               # pulses 5 cycles long: both values ready in A and B
    f = OUT + '/' + name; init = ' lda #$80\n sta $ff98\n lda #$%02x\n sta $ff99\n lda #$e8\n sta $ff9d\n' % ff99 + extra; t = 5; o = 'loop sync\n lda $ff02\n'
    for n, x, y in ws: o += delay(n - t - 9) + ' lda #$%02x\n ldb #$%02x\n sta $ff99\n stb $ff99\n' % (x, y); t = n + 5
    open(f + '.asm', 'w').write(SETUP.replace('*INIT*', init).replace('*LOOP*', o + ' lbra loop\n')); subprocess.run(['lwasm', '--format=decb', '-o', f + '.BIN', f + '.asm'], check=True); return f + '.BIN'
def makel(name, ff99, first, p, n, b, extra='', w=5):             # one pulse of w cycles (5, 8) a line at cycle p, on n lines
    f = OUT + '/' + name; init = ' lda #$80\n sta $ff98\n lda #$%02x\n sta $ff99\n lda #$e8\n sta $ff9d\n' % ff99 + extra
    o = 'loop sync\n lda $ff02\n' + delay(first * 114 + p - 5 - 12) + ' lda #$%02x\n ldb #$%02x\n ldx #%d\n' % (b, ff99, n)
    o += 'LL sta $ff99\n' + (' brn *\n' if w == 8 else '') + ' stb $ff99\n' + delay(114 - 5 - w - 8) + ' leax -1,x\n bne LL\n lbra loop\n'
    open(f + '.asm', 'w').write(SETUP.replace('*INIT*', init).replace('*LOOP*', o)); subprocess.run(['lwasm', '--format=decb', '-o', f + '.BIN', f + '.asm'], check=True); return f + '.BIN'
def over():
    fill = ' ldx #$4000\nq tfr x,d\n eora #$5a\n stb ,x+\n cmpx #$7e00\n bne q\n lda #$80\n sta $ff9f\n'; J = {}
    for p in map(int, os.environ.get('POS', '78 80 82 84').split()): J['ov%d' % p] = makel('ov%d' % p, 0x1e, 42, p, 191, 0x1a, fill)
    show(J, run(J, 22))
def border():
    J = {'b%02x' % m: make('b%02x' % m, m, [w for i in range(70) for n in [(20 + 3 * i) * 114 + 3 + i] for w in ((n, 0xff9a, 0x24), (n + 9, 0xff9a, 0x1b))]) for m in (0x14, 0x08, 0x0a)}; show(J, run(J, 14))
def turbo():
    """RAM written in bursts and read back at 2.86 MHz (no GIME87 does this, so nothing to compare with): blocks done, bytes wrong,
    late picture reads, and turbo RAM cycles longer than 40 clocks. The same at 1.79 MHz beside it."""
    J = {}
    for n, v in (('turbo', '$5a'), ('fast', '0')):
        f = OUT + '/tm_' + n; open(f + '.asm', 'w').write(open(os.path.dirname(os.path.abspath(__file__)) + '/turbomem.asm').read().replace('SPEED', v, 2).replace('. ' + v, '. SPEED', 1)); subprocess.run(['lwasm', '--format=decb', '-o', f + '.BIN', f + '.asm'], check=True); J['tm_' + n] = f + '.BIN'
    js = []
    for t, f in J.items(): d = OUT + '/o_' + t; subprocess.run(['rm', '-rf', d]); os.makedirs(d); open(d + '/ram', 'wb').write(image(f)); js.append('%s/ram %s 40 1 -' % (d, d))
    print(subprocess.run([OUT + '/program/bench'], cwd=rundir(), input='\n'.join(js) + '\n', capture_output=True, text=True).stdout.replace(OUT + '/o_', ''), end='')
if __name__ == '__main__':
    G = {'luc': luc, 'pulses': pulses, 'pulses2': pulses2, 'over': over, 'border': border, 'turbo': turbo}; names = sys.argv[1:] or OURS + list(G); mine = {n: '%s/%s.BIN' % (T, n) for n in names if n not in G}
    if mine: show(mine, run(mine, 30))
    for n in names:
        if n in G: G[n]()
