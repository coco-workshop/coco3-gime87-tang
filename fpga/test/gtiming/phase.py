#!/usr/bin/env python3
"""Horizontal phase from a sigrok capture (24 or 16 MHz; D0 E, D2 R/W, D3 /IRQ, D4 /HS, D5 /FS, D6/D7 markers).
For GPHASE captures (markers present): per mode window, where E falls after /HS, /FS after /HS, and odd-length lines.
For GRASTER / GRASTER2 captures: per line class (by E phase), where the palette writes land after /HS.
usage: phase.py capture.sr [...]     GPL-3.0-or-later, (c) 2026 Daniel Spears"""
import collections, re, sys, zipfile
import numpy as np
DOT = 1 / 14.31818e6
NAMES = {**{n: f'graphics HRES {n-1}' for n in range(1, 9)}, **{n: f'text HRES {n-9}' for n in range(9, 17)},
         **{n: f'text+attributes HRES {n-17}' for n in range(17, 25)}, 25: 'CoCo mode text (HRES 7)',
         26: 'graphics HRES 2 after a stepped write', 27: '0.89 MHz graphics HRES 0', 28: '0.89 MHz graphics HRES 2',
         29: '0.89 MHz graphics HRES 4'}
fall = lambda x: np.flatnonzero((x[:-1] == 1) & (x[1:] == 0)) + 1
rise = lambda x: np.flatnonzero((x[:-1] == 0) & (x[1:] == 1)) + 1
for f in sys.argv[1:]:
    z = zipfile.ZipFile(f); md = z.read('metadata').decode()
    sr = float(re.search(r'samplerate=([\d.]+) MHz', md).group(1)) * 1e6
    parts = sorted([n for n in z.namelist() if n.startswith('logic-1-')], key=lambda s: int(s.split('-')[-1]))
    a = np.frombuffer(b''.join(z.read(n) for n in parts), dtype=np.uint8)
    bit = lambda i: (a >> i) & 1
    E, RW, HS, FS, MA, MB = bit(0), bit(2), bit(4), bit(5), bit(6), bit(7)
    ef, hs, fs = fall(E), fall(HS), fall(FS)
    dots = lambda n: n / sr / DOT
    print(f)
    L = dots(np.diff(hs))
    odd = [round(float(x)) for x in L if abs(x - 912) > 1.5]
    if 'MA' in md:   # GPHASE
        mar, maf, mbr = rise(MA), fall(MA), rise(MB); prev = maf[0] if len(maf) else 0
        for r in mar:
            if r < prev: continue
            later = maf[maf > r]
            if not len(later): break
            n = int(np.sum((mbr > prev) & (mbr < r))); end = later[0]
            h = hs[(hs > r) & (hs < end)][5:]
            i = np.searchsorted(ef, h); ok = i < len(ef)
            per = np.median(dots(np.diff(ef[(ef > r) & (ef < end)])))
            ph = dots(ef[i[ok]] - h[ok]); ph = (np.angle(np.mean(np.exp(2j * np.pi * ph / per))) * per / (2 * np.pi)) % per
            fsh = [dots(x - hs[hs < x][-1]) for x in fs[(fs > r) & (fs < end)]]
            print(f'  {n:2d} {NAMES.get(n, "?"):38s} E falls {ph:4.1f} dots after /HS'
                  + (f', /FS {np.median(fsh):5.1f} after /HS' if fsh else ''))
            prev = end
    else:            # GRASTER / GRASTER2
        wr = ef[RW[ef - 3] == 0]; cls = collections.defaultdict(list)
        for h0, h1 in zip(hs, hs[1:]):
            w = wr[(wr >= h0) & (wr < h1)]
            if len(w) != 4: continue
            ph = dots(ef[np.searchsorted(ef, h0)] - h0)
            cls[round(ph / 2) * 2].append((dots(w[0] - h0), dots(w[-1] - h0)))
        for k, v in sorted(cls.items()):
            v = np.array(v)
            print(f'  E ~{k} dots after /HS: {len(v)} lines, first write {np.mean(v[:,0]):.1f} dots after /HS, '
                  f'palette-white writes {v[:,1].min():.1f}-{v[:,1].max():.1f}')
    print('  odd line lengths (dots):', odd[:12])
