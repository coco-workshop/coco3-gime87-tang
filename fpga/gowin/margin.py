#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Least margins of a build at the real core clock (8.730 ns), whatever clock CLK_NS asked for. Usage: margin.py <out dir of build.sh> ...
Setup: core clock to core clock, over the longest delay (slow chip, hot). Hold: as reported (fast chip, cold). Files for a CoCo: setup 1.0 ns or more
for the base variant, 0.75 ns for the full one, and no failing path."""
import re, sys, glob
REAL = 8.730
def rows(t, kind):
    for m in re.finditer(kind + r' Paths Table(\[\d+\])?\n(<[^\n]*\n)?\s*Path Number', t):
        for l in t[m.end():].splitlines()[2:]:
            q = re.match(r'\s*\d+\s+(-?[\d.]+)\s+(\S+)\s+(\S+)\s+(\S+?):\[(.)\]\s+(\S+?):\[(.)\]', l)
            if not q: break
            yield float(q[1]), q[2], q[3], q[4], q[5], q[6], q[7]
for d in sys.argv[1:]:
    t = open(glob.glob(d + '/**/*.tr', recursive=True)[0]).read()
    p = float(re.search(r'^\s*\d+\s+clk108\s+Base\s+([\d.]+)', t, re.M)[1]); more = REAL - p
    s = min((r[0] + (more if r[4] == r[6] else more / 2),) + r[1:3] for r in rows(t, 'Setup') if r[3] == r[5] == 'clk108')
    h = min(rows(t, 'Hold'))
    bad = re.findall(r'<Numbers of (\w+) Violated Endpoints>:(\d+)', t)
    print(f'{d}: setup {s[0]:.3f} ns ({s[1]} -> {s[2]}), hold {h[0]:.3f} ns, asked for {p:.3f} ns, failing there: ' + ', '.join(f'{k} {n}' for k, n in bad))
