#!/usr/bin/env python3
"""Generate gwides.asm and gcocos.asm: GWIDE and GCOCO run at 0.89 MHz instead of 1.79 MHz.
At 0.89 MHz the E cycle is twice as long, so the same video modes put HBORD at other points against E: more points on
the $FF92 read-loss window (GRACEB) and a check of the phases at 0.89 MHz. Only the speed, the names and the title
change; gwide.asm and gcoco.asm stay the source of record.
usage: slowgen.py        Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.
"""
import os
HERE = os.path.dirname(os.path.abspath(__file__))


def derive(src, dst, name, slow):
    s = open(os.path.join(HERE, src)).read()
    def rep(a, b):
        nonlocal s
        assert s.count(a) == 1, (src, a)
        s = s.replace(a, b)
    rep(f'* {name}: ', f'* {slow}: {name} at 0.89 MHz (slowgen.py). ')
    rep(f'LOADM"{name}":EXEC', f'LOADM"{slow}":EXEC')
    rep('* Each round, at 1.79 MHz,', '* Each round, at 0.89 MHz,')
    rep('round   sta     $FFD9           1.79 MHz', 'round   sta     $FFD8           0.89 MHz')
    rep(f'title   fcc     "{name} (HEX COUNTS)   ROUND"', f'title   fcc     "{slow} (HEX COUNTS)  ROUND"')
    open(os.path.join(HERE, dst), 'w').write(s)


derive('gwide.asm', 'gwides.asm', 'GWIDE', 'GWIDES')
derive('gcoco.asm', 'gcocos.asm', 'GCOCO', 'GCOCOS')
