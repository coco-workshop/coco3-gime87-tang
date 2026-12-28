#!/usr/bin/env python3
"""Build the GIME timing test programs: .BIN files (Disk BASIC LOADM) assembled with lwasm (lwtools), one 35-track
Disk BASIC disk image with all of them made with ToolShed's decb, and <name>.hex files for the simulation
(fpga/sim/boot_sync.sv, GTEST=n).

Needs lwasm (lwtools 4.26) and decb (ToolShed 2.7.0) on the PATH, or set LWASM / DECB; the CoCo dev environment
(coco-workshop/neo-private tools/devenv) installs both. Until 2026-12-17 this script carried its own small assembler;
lwasm gives the same bytes for every program here (checked, all 27).

usage: build.py [disk name]      e.g. build.py gtiming-tests-dev-1234567.dsk
Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.
"""
import os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
LWASM = os.environ.get('LWASM', 'lwasm')
DECB = os.environ.get('DECB', 'decb')


def assemble_file(src, name):
    """Assemble src with lwasm into <name>.BIN; return (data, binf, lo, hi, exec) with data the bytes lo..hi-1."""
    out = os.path.join(HERE, name + '.BIN')
    subprocess.run([LWASM, '--6809', '--format=decb', '-o', out, os.path.join(HERE, src)], check=True)
    binf = open(out, 'rb').read()
    code, p, exec_ = {}, 0, None
    while p < len(binf):
        kind, n, a = binf[p], (binf[p + 1] << 8) | binf[p + 2], (binf[p + 3] << 8) | binf[p + 4]
        if kind == 0xFF:
            exec_ = a; break
        for i in range(n): code[a + i] = binf[p + 5 + i]
        p += 5 + n
    lo, hi = min(code), max(code) + 1
    data = bytes(code.get(a, 0) for a in range(lo, hi))
    return data, binf, lo, hi, exec_


PROGRAMS = [('gtiming.asm', 'GTIMING'), ('graster.asm', 'GRASTER'), ('gphase.asm', 'GPHASE'), ('graster2.asm', 'GRASTER2'), ('gscr1.asm', 'GSCR1'), ('gscr2.asm', 'GSCR2'), ('gscr3.asm', 'GSCR3'), ('gscr4.asm', 'GSCR4'), ('gscr5.asm', 'GSCR5'), ('gscr6.asm', 'GSCR6'), ('gzio.asm', 'GZIO'), ('gscr6a.asm', 'GSCR6A'), ('gscr6b.asm', 'GSCR6B'), ('gscr6c.asm', 'GSCR6C'), ('gscr6d.asm', 'GSCR6D'), ('gwide.asm', 'GWIDE'), ('grace.asm', 'GRACE'), ('graceb.asm', 'GRACEB'), ('gcoco.asm', 'GCOCO'), ('gcocos.asm', 'GCOCOS'), ('gwides.asm', 'GWIDES'), ('gracex.asm', 'GRACEX'), ('gkey.asm', 'GKEY'), ('gtimw.asm', 'GTIMW'), ('glpr.asm', 'GLPR'), ('gvpos.asm', 'GVPOS'), ('gundef.asm', 'GUNDEF'), ('gundef2.asm', 'GUNDEF2'), ('gnarrow.asm', 'GNARROW'), ('gnarrow2.asm', 'GNARROW2'), ('gnarrow3.asm', 'GNARROW3'), ('gpalgap.asm', 'GPALGAP'), ('gpalgap2.asm', 'GPALGAP2'), ('gpalgap3.asm', 'GPALGAP3'), ('gpalgap4.asm', 'GPALGAP4'), ('gpalgap5.asm', 'GPALGAP5'), ('gpalgap6.asm', 'GPALGAP6'), ('gpalgap7.asm', 'GPALGAP7'), ('gblink.asm', 'GBLINK'), ('gparity.asm', 'GPARITY'), ('glate.asm', 'GLATE'), ('greads.asm', 'GREADS')]


def build(name):
    disk = os.path.join(HERE, name)
    if os.path.exists(disk): os.remove(disk)
    subprocess.run([DECB, 'dskini', disk], check=True)
    for src, fname in PROGRAMS:
        data, binf, lo, hi, exec_ = assemble_file(src, fname)
        open(os.path.join(HERE, fname.lower() + '.hex'), 'w').write('\n'.join('%02x' % x for x in data) + '\n')
        subprocess.run([DECB, 'copy', '-2', '-b', os.path.join(HERE, fname + '.BIN'), disk + ',' + fname + '.BIN'], check=True)
        print(f'{fname}.BIN {len(binf)} bytes, ${lo:04X}-${hi - 1:04X}, exec ${exec_:04X}')
    print('disk', name)


if __name__ == '__main__':
    build(sys.argv[1] if len(sys.argv) > 1 else 'gtiming.dsk')
