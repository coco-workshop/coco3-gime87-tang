#!/usr/bin/env python3
"""Measure GIME interrupt timing from GTIMING logic-analyser captures (sigrok .sr, 24 MHz).
Channels: D0 E, D1 Q, D2 R/W, D3 /IRQ, D4 /HS, D5 /FS, D6 marker A, D7 marker B.
usage: analyse.py capture.sr [...]          (needs numpy; any sample rate)
Native-mode captures (marker B pulses with marker A low name the $FF99 LPF mode) are split by mode.
Prints speed, line and frame period, /HS and /FS low time, HBORD and VBORD position (/IRQ fall before the next /HS or
/FS fall), the timer interval in the 279 ns phase, and the line-clock timer tick against /HS.
Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.
"""
import sys, zipfile, collections
import numpy as np

def edges(x, d): return np.flatnonzero(np.diff(x.astype(np.int8)) == d) + 1
def common(v, n=3): return collections.Counter(np.round(v, 2)).most_common(n)

for fn in sys.argv[1:]:
    z = zipfile.ZipFile(fn)
    parts = sorted((n for n in z.namelist() if n.startswith('logic-1')), key=lambda s: int(s.split('-')[-1]))
    d = np.frombuffer(b''.join(z.read(n) for n in parts), dtype=np.uint8)
    import re
    us = 1 / float(re.search(r'samplerate=([\d.]+) MHz', z.read('metadata').decode()).group(1))
    E, Q, RW, I, H, F, MA, MB = [(d >> i) & 1 for i in range(8)]
    per = np.median(np.diff(edges(E, -1))) * us
    fI, fH, rH, fF, rF = edges(I, -1), edges(H, -1), edges(H, 1), edges(F, -1), edges(F, 1)
    print(f'{fn}: {len(d) * us / 1000:.0f} ms, E period {per * 1000:.0f} ns ({"1.79" if per < 0.8 else "0.89"} MHz)')
    if len(fH) > 2:
        print(f'  line (/HS period) {np.median(np.diff(fH)) * us:.2f} us; /HS low',
              common([(rH[np.searchsorted(rH, x)] - x) * us for x in fH if np.searchsorted(rH, x) < len(rH)], 2))
    if len(fF) > 1: print(f'  frame (/FS period) {np.median(np.diff(fF)) * us:.1f} us')
    lows = [(rF[np.searchsorted(rF, x)] - x) * us for x in fF if np.searchsorted(rF, x) < len(rF)]
    if lows: print(f'  /FS low {np.median(lows):.1f} us')
    lead_hs = []; vb = []
    for x in fI:
        k = np.searchsorted(fH, x)
        if k < len(fH): lead_hs.append((fH[k] - x) * us)
        k = np.searchsorted(fF, x)
        if k < len(fF): vb.append((fF[k] - x) * us)
    lead_hs = np.array(lead_hs)
    print('  /IRQ fall before the next /HS fall (11.17 = HBORD, 0 = line-clock timer tick):', common(lead_hs, 4))
    rMA, fMA, rMB = edges(MA, 1), edges(MA, -1), edges(MB, 1)
    ids = [x for x in rMB if MA[x] == 0]
    bursts = []
    for x in ids:
        if bursts and (x - bursts[-1][-1]) * us < 100: bursts[-1].append(x)
        else: bursts.append([x])
    for i, b in enumerate(bursts):
        mode = len(b) - 1 + (1 if b[0] * us < 50 else 0)    # a trigger on the first pulse swallows its rising edge
        a = rMA[rMA > b[-1]]
        if not len(a): continue
        a = a[0]; e = fMA[fMA > a]; e = e[0] if len(e) else len(d)
        end = bursts[i + 1][0] if i + 1 < len(bursts) else len(d)
        f = fI[(fI > a) & (fI < e)]
        vbs = [round((fF[np.searchsorted(fF, x)] - x) * us, 1) for x in f[65:67] if np.searchsorted(fF, x) < len(fF)]
        ff = fF[(fF > a) & (fF < end)]
        print(f'  native LPF {mode}: marker-phase IRQs {len(f)} (64 HBORD, 1 extra, then VBORD), VBORD before /FS {vbs},'
              f' /FS period {np.median(np.diff(ff)) * us:.1f} us' if len(ff) > 1 else f'  native LPF {mode}: marker-phase IRQs {len(f)}')
    # VBORD: /IRQ falls that are neither HBORD nor a line-clock timer tick, before an /FS fall
    odd = [v for v, l in zip(vb, lead_hs) if not (abs(l - 11.17) < 0.2 or l < 0.1 or abs(l - 63.7) < 0.2) and v < 3000]
    if odd: print('  VBORD: /IRQ fall before the next /FS fall:', common(odd, 2))
    # 279 ns timer phase: marker A high, after the 64 HBORD and 2 VBORD
    if MA[0] == 1:
        end = edges(MA, -1); end = end[0] if len(end) else len(d)
        f = fI[fI < end]
        if len(f) > 97: print('  279 ns timer, reload 99: interval', common(np.diff(f[66:98]) * us, 3))
