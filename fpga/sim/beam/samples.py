# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""The sample player (rtl/gime_samples.v) under every kind of screen, at three speeds, with a calm and a busy memory: eight voices at 32,000 a second at once, each another sound. The picture on HDMI must be the
same with and without the sound, none of its reads late; every word the player gets must be the memory's, every voice's samples the right ones in order, none late; as many refreshes within 1 % (a refresh
may wait for a sound's read), no turbo cycle over 40 clocks. samples.py [voices] [quick] [screen ...]: voices playing, 1 to 8 (default 8). quick: turbo only. Builds its own benches. The values of pitch,
volume and mixing: sim/samples_alone.sh."""
import os, subprocess, sys
import numpy as np
import enhanced as E
from build import FPGA, OUT, ours, rom, rundir
from pointer import S, FN, fast, slow, turbo
A = sys.argv[1:]; V = next((int(a) for a in A if a.isdigit()), 8); QUICK = 'quick' in A; ONLY = [a for a in A if not a.isdigit() and a != 'quick']
# the table at $60000, the sounds behind it: voice v starts at $61003 + v * $1235, so at another place in its block each, 60,000 samples or more: none ends here
AT = 0x60000; E.RAM[AT:AT + 65536] = np.random.default_rng(9).integers(0, 256, 65536, dtype=np.uint8).tobytes(); BEGIN = lambda v: 0x61003 + v * 0x1235
for v in range(8): a = BEGIN(v); E.RAM[AT + 16 * v:AT + 16 * v + 16] = bytes([0x80 | (v & 1) << 5, 0, 43691 >> 8, 43691 & 255, 255 - v, 200 + v, a >> 21, a >> 13 & 255, a >> 8 & 31, a & 255, 0, 0xe8, 0, 0, 0, 0])
DEV = lambda v: [(0xff8a, 0x47), (0xff8a, 0x54), (0xff89, v), (0xff8a, 1)]
ON = DEV(4) + FN(0x40, AT >> 16) + FN(0x41, AT >> 8 & 255) + FN(0x42, (1 << V) - 1); OFF = DEV(0)
P = 'dut.sample_player.'; M = P + 'samples.'
CHECK = ' integer ce=0,lastn=0;' + r'''
 integer s_words=0,s_bad=0,s_played=0,s_wrong=0,s_late=0,s_wait=0,s_waitmax=0,s_clk=0,s_k; integer s_pos[0:7]; reg signed [7:0] s_b; initial for(s_k=0;s_k<8;s_k=s_k+1) s_pos[s_k]=0;
 wire [22:0] s_at=23'h61003+MMv*23'h1235+s_pos[MMv]; wire [31:0] s_mem=ram.mem[s_at>>2];
 always @(posedge clk) begin s_clk<=s_clk+1;
  if(PPgot_lwe) begin s_words<=s_words+1; if(dut.sd_dout32!==ram.mem[{PPsa,MMw}]) s_bad<=s_bad+1; end
  s_wait<=PPwant?s_wait+1:0; if(s_wait>s_waitmax) s_waitmax<=s_wait;
  if(MMst==2&&MMc==23&&!MMupd) s_pos[MMv]<=0;
  if(MMst==3&&MMc==13&&MMtake) begin s_b=s_mem[8*s_at[1:0]+:8]^{MMv[0],7'd0}; if(MMcur!==s_b) s_wrong<=s_wrong+1; s_pos[MMv]<=s_pos[MMv]+1; s_played<=s_played+1; end
  if(MMst==3&&MMc==15&&MMstep&&MMlive&&MMsome&&!MMavail&&!MMv_stop) s_late<=s_late+1;
  if(s_clk%100000==0) begin $display("SMP %0d %0d %0d %0d %0d %0d %0d %0d",s_words,s_bad,s_played,s_wrong,s_late,s_waitmax,tcover,nref); s_waitmax<=0; end
 end
'''.replace('PP', P).replace('MM', M)
def build(name, romname):
    for x in ('bin', 'hex'):                                # links to another folder's, if check_all.py made this one: not to be written through
        if os.path.islink('%s/%s.%s' % (OUT, romname, x)): os.unlink('%s/%s.%s' % (OUT, romname, x))
    rom(romname); ours(name, romname, 'still_main.cpp', more=((' integer ce=0,lastn=0;', CHECK),))
def run(bench, J, procs):
    out = OUT + '/smp%d' % V; os.makedirs(out, exist_ok=True); open(out + '/ram', 'wb').write(E.RAM); ps = []; R = {}
    for k in range(procs):
        q = subprocess.Popen([OUT + '/%s/bench' % bench, out + '/ram', out], cwd=rundir(), stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
        q.stdin.write(''.join(n + ' ' + ' '.join('%x %x' % x for x in w) + '\n' for s in J[k::procs] for n, w in s)); q.stdin.close(); ps.append(q)
    for q in ps:
        last = [0] * 8; now = last; wmax = 0
        for l in q.stdout:
            if l.startswith('SMP '): now = [int(x) for x in l.split()[1:]]; wmax = max(wmax, now[5])
            elif 'late=' in l: R[l.split()[0]] = [int(l.split('late=')[1].split()[0]), int(l.split('refresh=')[1])] + [a - b for a, b in zip(now, last)] + [wmax]; last = now; wmax = 0
        assert q.wait() == 0
    shot = lambda n: np.fromfile(out + '/%s.rgb' % n, np.uint8); return R, shot
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True); rundir(); bad = 0; n = 0; worst = 0
    for bench, romname in (('smp_calm%d' % V, 'still'), ('smp_busy%d' % V, 'still_busy')):
        build(bench, romname); J = []
        for name, w, wd, top, h in S:
            if ONLY and name not in ONLY: continue
            for sp, sw in (('turbo', turbo),) if QUICK else (('fast', fast), ('slow', slow), ('turbo', turbo)): t = '%s_%s' % (name, sp); J.append([(t + '_off', sw + w + OFF), (t + '_on', sw + w + ON)])
        R, shot = run(bench, J, int(os.environ.get('PROCS', 2)))
        for (o, _), (t, _) in J:
            a, b = R[o], R[t]; d = int((shot(o) != shot(t)).sum()); n += 1; e = []
            if d: e.append('picture differs in %d' % d)
            if b[0] > 0 or a[0] > 0: e.append('late picture reads %d, without sound %d' % (b[0], a[0]))
            if b[2] == 0 or b[4] == 0: e.append('nothing played')
            if b[3] or b[5]: e.append('wrong words %d, samples %d' % (b[3], b[5]))
            if b[6]: e.append('samples too late %d of %d' % (b[6], b[4]))
            if b[8]: e.append('turbo cycles over 40 clocks %d' % b[8])
            if b[1] < a[1] * .99: e.append('refreshes a frame %d, without sound %d' % (b[1], a[1]))
            bad += bool(e); worst = max(worst, b[10]); print('%-10s %-22s longest wait %5d clocks  %s' % (bench[4:], t[:-3], b[10], '; '.join(e) or 'ok'), flush=True)
    print(n, 'screens with', V, 'voice(s),', bad, 'wrong; longest wait for a read', worst, 'clocks =', round(worst / 7296, 2), 'lines'); sys.exit(bad > 0)
