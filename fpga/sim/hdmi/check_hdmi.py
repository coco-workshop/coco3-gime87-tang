#!/usr/bin/python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Decode the TMDS dump from tb_hdmi_encoder.v like an HDMI sink would, and check it:
symbol classes, guard bands, packet ECC, clock regeneration (N, CTS), audio samples against the test tone,
InfoFrame checksums, and that the picture and sync symbols match the video-only (AUDIO=0) encoder exactly.
usage: check_hdmi.py hdmi_dump.txt"""
import sys, collections
CTRL = {0b1101010100: 0, 0b0010101011: 1, 0b0101010100: 2, 0b1010101011: 3}
TERC4 = [0b1010011100, 0b1001100011, 0b1011100100, 0b1011100010, 0b0101110001, 0b0100011110, 0b0110001110, 0b0100111100,
         0b1011001100, 0b0100111001, 0b0110011100, 0b1011000110, 0b1010001110, 0b1001110001, 0b0101100011, 0b1011000011]
T4 = {w: i for i, w in enumerate(TERC4)}
VGUARD = (0b1011001100, 0b0100110011, 0b1011001100)
DIGUARD12 = 0b0100110011
fail = []
def bad(msg):
    if len(fail) < 20: print('FAIL', msg)
    fail.append(msg)

W = []; D = []; S = []
for ln in open(sys.argv[1]):
    q = ln.split()
    if q[0] == 'W': W.append(tuple(map(int, q[1:])))
    elif q[0] == 'D': D.append(tuple(map(int, q[1:])))
    elif q[0] == 'S': S.append((int(q[1]), int(q[2])))
print(len(W), 'pixels,', len(S), 'tone samples logged')

# 1. Picture and sync: wherever the video-only encoder sends picture symbols, the HDMI one must send the same.
video = mism = 0
for (cx, cy, a, b, c), (d0, d1, d2) in zip(W, D):
    if d0 not in CTRL or d1 not in CTRL or d2 not in CTRL:
        video += 1
        if (a, b, c) != (d0, d1, d2): mism += 1
if mism: bad(f'{mism} of {video} picture symbols differ from the video-only encoder')
print('picture symbols compared:', video, 'differences:', mism)

# 2. Walk the stream: classify periods, collect data islands (TERC4 runs between guard bands).
def ecc(bits, n):
    e = 0
    for i in range(n): e = (e >> 1) ^ (0b10000011 if (e ^ bits[i]) & 1 else 0)
    return e
packets = []; islands = 0; vguards = 0
i = 0; N = len(W)
while i < N:
    a, b, c = W[i][2:5]
    if (a, b, c) == VGUARD:
        if not (i + 1 < N and W[i + 1][2:5] == VGUARD): bad(f'video guard band not 2 long at {W[i][:2]}')
        vguards += 1; i += 2; continue
    if b == DIGUARD12 and c == DIGUARD12 and a in T4 and (T4[a] & 0xC) == 0xC:   # data island leading guard
        if not (W[i + 1][3] == DIGUARD12): bad(f'island guard not 2 long at {W[i][:2]}')
        j = i + 2; syms = []
        while j < N and W[j][2] in T4 and W[j][3] in T4 and W[j][4] in T4 and not (W[j][3] == DIGUARD12 and W[j][4] == DIGUARD12):
            syms.append((T4[W[j][2]], T4[W[j][3]], T4[W[j][4]])); j += 1
        if len(syms) % 32: bad(f'island of {len(syms)} characters at {W[i][:2]}')
        if not (W[j][3] == DIGUARD12 and W[j + 1][3] == DIGUARD12): bad(f'island trailing guard missing at {W[j][:2]}')
        islands += 1
        for k in range(0, len(syms) - 31, 32):
            p = syms[k:k + 32]
            hb = [(x[0] >> 2) & 1 for x in p]
            sb = [[0] * 64 for _ in range(4)]
            for t, (c0, c1, c2) in enumerate(p):
                for s in range(4): sb[s][2 * t] = (c1 >> s) & 1; sb[s][2 * t + 1] = (c2 >> s) & 1
            if ecc(hb, 24) != sum(hb[24 + n] << n for n in range(8)): bad(f'header ECC at {W[i][:2]}')
            for s in range(4):
                if ecc(sb[s], 56) != sum(sb[s][56 + n] << n for n in range(8)): bad(f'subpacket {s} ECC at {W[i][:2]}')
            hdr = [sum(hb[8 * n + m] << m for m in range(8)) for n in range(3)]
            sub = [[sum(sb[s][8 * n + m] << m for m in range(8)) for n in range(7)] for s in range(4)]
            packets.append((W[i][1], hdr, sub))
        i = j + 2; continue
    i += 1
types = collections.Counter(h[0] for _, h, _ in packets)
print('video guard bands', vguards, '| data islands', islands, '| packets', len(packets), {hex(k): v for k, v in types.items()})

# 3. Packet contents.
ns, ctss, got = set(), [], []
for line, h, sub in packets:
    t = h[0]
    if t == 0x01:
        s = sub[0]
        cts = (s[1] & 15) << 16 | s[2] << 8 | s[3]; n = (s[4] & 15) << 16 | s[5] << 8 | s[6]   # HDMI 1.4b Table 5-11: MSB first
        ns.add(n); ctss.append(cts)
        if any(sub[k] != sub[0] for k in range(1, 4)): bad('clock regeneration subpackets differ')
    elif t == 0x02:
        present = h[1] & 15
        for k in range(4):
            if present >> k & 1:
                s = sub[k]; l = s[1] | s[2] << 8; r = s[4] | s[5] << 8
                if s[0] or s[3]: bad('sample low bits not zero (16-bit samples, left-justified)')
                got.append((l, r, (h[2] >> (4 + k)) & 1))
    elif t in (0x82, 0x83, 0x84):
        length = h[2] & 31
        body = [b for s in sub for b in s]
        if (sum(h) + sum(body[:length + 1])) & 255: bad(f'InfoFrame {hex(t)} checksum')
    elif t != 0:
        bad(f'unexpected packet type {hex(t)}')
print('N', sorted(ns), '| CTS min/max', min(ctss) if ctss else None, max(ctss) if ctss else None, '(ideal 28636.4)')
if ns != {6144}: bad('N is not 6144')
if ctss and (min(ctss[1:]) < 28636 or max(ctss[1:]) > 28637): bad('CTS outside 28636-28637')
# Samples: the sent sequence must be a run of the logged tone, in order, with nothing missing.
tone = [(l & 0xffff, r & 0xffff) for l, r in S]
sent = [(l, r) for l, r, _ in got]
if sent:
    try:
        k0 = tone.index(sent[0])
        if tone[k0:k0 + len(sent)] != sent: bad('audio samples differ from the tone, or are missing or repeated')
    except ValueError: bad('first sent sample is not in the tone')
    bflags = [k for k, (_, _, b) in enumerate(got) if b]
    gaps = {bflags[k + 1] - bflags[k] for k in range(len(bflags) - 1)}
    print('samples sent', len(sent), 'of', len(tone), '| block starts every', gaps)
    if gaps and gaps != {192}: bad('IEC 60958 block start not every 192 frames')
else: bad('no audio samples sent')
lag = len(tone) - len(sent)
print('samples not yet sent at the end (buffering):', lag)
if lag > 12: bad('more than a few samples left unsent: packets are falling behind')
print('RESULT:', 'PASS' if not fail else f'FAIL ({len(fail)})')
sys.exit(1 if fail else 0)
