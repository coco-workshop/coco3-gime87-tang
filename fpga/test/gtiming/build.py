#!/usr/bin/env python3
"""Build GTIMING (gtiming.asm) and GRASTER (graster.asm): .BIN files (Disk BASIC LOADM), one 35-track Disk BASIC disk
image with both, and gtiming.hex / graster.hex for the simulation (fpga/sim/boot_sync.sv, GTEST=1 / GTEST=2).

A small two-pass 6809 assembler for the subset gtiming.asm uses, so it builds without lwtools. lwasm gives the same
bytes (lwasm --format=decb -o GTIMING.BIN gtiming.asm); every address operand here is extended (no direct page).

usage: build.py [disk name]      e.g. build.py gtiming-virtual-carts-bd65f6a.dsk
Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.
"""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
INH = {'nop': [0x12], 'clra': [0x4F], 'inca': [0x4C], 'incb': [0x5C], 'decb': [0x5A], 'lsra': [0x44], 'lsla': [0x48], 'rts': [0x39], 'sync': [0x13]}
IMM8 = {'orcc': [0x1A], 'bitb': [0xC5], 'adda': [0x8B], 'lda': [0x86], 'ldb': [0xC6], 'cmpa': [0x81], 'cmpb': [0xC1], 'bita': [0x85], 'eora': [0x88],
        'anda': [0x84], 'adda': [0x8B]}
IMM16 = {'lds': [0x10, 0xCE], 'ldd': [0xCC], 'ldx': [0x8E], 'ldy': [0x10, 0x8E], 'ldu': [0xCE], 'cmpx': [0x8C]}
EXT = {'ldd': [0xFC], 'std': [0xFD], 'lda': [0xB6], 'ldb': [0xF6], 'ldx': [0xBE], 'clr': [0x7F], 'anda': [0xB4], 'dec': [0x7A], 'stb': [0xF7], 'sta': [0xB7], 'jsr': [0xBD], 'jmp': [0x7E], 'stx': [0xBF], 'sty': [0x10, 0xBF],
       'inc': [0x7C], 'stu': [0xFF], 'cmpx': [0xBC]}
IDX = {'jsr': [0xAD], 'lda': [0xA6], 'ldb': [0xE6], 'sta': [0xA7], 'stb': [0xE7], 'stx': [0xAF], 'leax': [0x30], 'leay': [0x31], 'leau': [0x33]}
BR = {'bpl': 0x2A, 'bmi': 0x2B, 'brn': 0x21, 'bra': 0x20, 'bne': 0x26, 'beq': 0x27, 'blo': 0x25, 'bhs': 0x24, 'bsr': 0x8D}
STACK = {'pshs': 0x34, 'puls': 0x35}
REGBIT = {'cc': 1, 'a': 2, 'b': 4, 'dp': 8, 'x': 16, 'y': 32, 'u': 64, 's': 64, 'pc': 128}
IREG = {'x': 0, 'y': 1, 'u': 2, 's': 3}


def parse(path):
    out = []
    for n, raw in enumerate(open(path), 1):
        line = raw.rstrip('\n')
        if not line.strip() or line.lstrip().startswith('*') or line.startswith(';'):
            continue
        label = None
        if not line[0].isspace():
            parts = line.split(None, 1)
            label, line = parts[0], (parts[1] if len(parts) > 1 else '')
        line = line.strip()
        if not line:
            out.append((n, label, None, None)); continue
        m = re.match(r'(\S+)\s*(.*)', line)
        op, rest = m.group(1).lower(), m.group(2)
        if op == 'fcc':
            q = rest[0]; operand = rest[1:rest.index(q, 1)]
        else:
            operand = rest.split(None, 1)[0] if rest else ''
        out.append((n, label, op, operand))
    return out


def value(expr, sym, n):
    total = 0
    for sign, term in re.findall(r'([+-]?)([^+-]+)', expr):
        t = term.strip()
        if t.startswith('$'): v = int(t[1:], 16)
        elif t.isdigit(): v = int(t)
        elif t in sym: v = sym[t]
        else: raise SystemExit(f'line {n}: unknown symbol {t}')
        total += -v if sign == '-' else v
    return total


def assemble(lines, sym, final):
    pc, code, start, exec_ = 0, {}, None, None
    for n, label, op, arg in lines:
        if label and op != 'equ': sym[label] = pc
        if op is None: continue
        def V(e): return value(e, sym, n) if final else (value(e, sym, n) if all(
            (t.strip().startswith('$') or t.strip().isdigit() or t.strip() in sym)
            for _, t in re.findall(r'([+-]?)([^+-]+)', e)) else 0)
        b = []
        if op == 'equ': sym[label] = V(arg); continue
        elif op == 'org': pc = V(arg); start = pc if start is None else start; continue
        elif op == 'end': exec_ = V(arg) if arg else start; continue
        elif op == 'fcc': b = [ord(c) for c in arg]
        elif op == 'fcb': b = [V(x) & 255 for x in arg.split(',')]
        elif op == 'fdb': b = [z for x in arg.split(',') for z in ((V(x) >> 8) & 255, V(x) & 255)]
        elif op in INH: b = INH[op]
        elif op in BR:
            off = V(arg) - (pc + 2)
            if final and not -128 <= off < 128: raise SystemExit(f'line {n}: branch out of range')
            b = [BR[op], off & 255]
        elif op in STACK:
            b = [STACK[op], sum(REGBIT[r.lower()] for r in arg.split(','))]
        elif arg.startswith('#'):
            v = V(arg[1:])
            if op in IMM8: b = IMM8[op] + [v & 255]
            elif op in IMM16: b = IMM16[op] + [(v >> 8) & 255, v & 255]
            else: raise SystemExit(f'line {n}: {op} immediate not supported')
        elif arg == '[,u++]':
            b = IDX[op] + [0xD1]                       # indirect, auto-increment by 2
        elif ',' in arg:
            o, r = arg.split(',')
            if r.endswith('+'):
                post = 0x80 | (IREG[r[0].lower()] << 5)
            elif o == '':
                post = 0x84 | (IREG[r.lower()] << 5)     # ,R with no offset, as lwasm encodes it
            else:
                v = V(o) if o else 0
                assert -16 <= v < 16, f'line {n}: offset'
                post = (IREG[r.lower()] << 5) | (v & 31)
            b = IDX[op] + [post]
        else:
            v = V(arg); b = EXT[op] + [(v >> 8) & 255, v & 255]
        for i, x in enumerate(b): code[pc + i] = x
        pc += len(b)
    return code, start, exec_


def assemble_file(src):
    lines = parse(os.path.join(HERE, src))
    sym = {}
    assemble(lines, sym, False)
    code, start, exec_ = assemble(lines, sym, True)
    lo, hi = min(code), max(code) + 1
    data = bytes(code.get(a, 0) for a in range(lo, hi))
    binf = bytes([0, len(data) >> 8, len(data) & 255, lo >> 8, lo & 255]) + data + \
        bytes([0xFF, 0, 0, exec_ >> 8, exec_ & 255])
    return data, binf, lo, hi, exec_


PROGRAMS = [('gtiming.asm', 'GTIMING'), ('graster.asm', 'GRASTER'), ('gphase.asm', 'GPHASE'), ('graster2.asm', 'GRASTER2'), ('gscr1.asm', 'GSCR1'), ('gscr2.asm', 'GSCR2'), ('gscr3.asm', 'GSCR3'), ('gscr4.asm', 'GSCR4'), ('gscr5.asm', 'GSCR5'), ('gscr6.asm', 'GSCR6'), ('gzio.asm', 'GZIO'), ('gscr6a.asm', 'GSCR6A'), ('gscr6b.asm', 'GSCR6B'), ('gscr6c.asm', 'GSCR6C'), ('gscr6d.asm', 'GSCR6D'), ('gwide.asm', 'GWIDE'), ('grace.asm', 'GRACE'), ('graceb.asm', 'GRACEB'), ('gcoco.asm', 'GCOCO'), ('gcocos.asm', 'GCOCOS'), ('gwides.asm', 'GWIDES'), ('gracex.asm', 'GRACEX'), ('gkey.asm', 'GKEY'), ('gtimw.asm', 'GTIMW'), ('glpr.asm', 'GLPR'), ('gvpos.asm', 'GVPOS')]


def build(name):
    # Disk BASIC disk: 35 tracks x 18 sectors x 256 bytes; directory track 17 (FAT sector 2, entries from 3)
    disk = bytearray(b'\xff' * 35 * 18 * 256)
    def sec(t, s): return (t * 18 + s - 1) * 256
    def gran(g): t = g // 2; return (t + 1 if t >= 17 else t), (g % 2) * 9 + 1
    fat = bytearray(b'\xff' * 68)
    nextg = 0
    for i, (src, fname) in enumerate(PROGRAMS):
        data, binf, lo, hi, exec_ = assemble_file(src)
        open(os.path.join(HERE, fname + '.BIN'), 'wb').write(binf)
        open(os.path.join(HERE, fname.lower() + '.hex'), 'w').write('\n'.join('%02x' % x for x in data) + '\n')
        grans = (len(binf) + 2303) // 2304
        first = nextg
        for j in range(grans):
            g = first + j; t, s = gran(g); chunk = binf[j * 2304:(j + 1) * 2304]
            disk[sec(t, s):sec(t, s) + len(chunk)] = chunk
            fat[g] = g + 1 if j < grans - 1 else 0xC0 + (len(binf) - j * 2304 + 255) // 256
        nextg += grans
        lastbytes = len(binf) % 256 or 256
        entry = fname.ljust(8).encode() + b'BIN' + bytes([2, 0, first, lastbytes >> 8, lastbytes & 255]) + bytes(16)
        disk[sec(17, 3) + 32 * i:sec(17, 3) + 32 * i + 32] = entry
        print(f'{fname}.BIN {len(binf)} bytes, ${lo:04X}-${hi - 1:04X}, exec ${exec_:04X}')
    disk[sec(17, 2):sec(17, 2) + 256] = bytes(fat) + bytes(256 - 68)
    open(os.path.join(HERE, name), 'wb').write(disk)
    print('disk', name)


if __name__ == '__main__':
    build(sys.argv[1] if len(sys.argv) > 1 else 'gtiming.dsk')
