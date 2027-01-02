# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Builds the two sides of the beam tests into a scratch folder: our core (Verilator) and the GIME87 model of gime-die.
Needs: verilator, lwasm, yosys (YOSYS=), the cxxrtl headers (CXXRTL_INCLUDE=), COCOTANG= and MC6809I= as the other benches
in sim/, and GIME_DIE= a clone of https://github.com/brazilofmux/gime-die (tested with e186d36). OUT= is the scratch folder."""
import os, re, shutil, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__)); FPGA = os.path.dirname(os.path.dirname(HERE))
DIE = os.environ.get('GIME_DIE', '/tmp/gime-die'); OUT = os.environ.get('OUT', '/tmp/beam'); COCOTANG = os.environ.get('COCOTANG', '/home/claude/src/CoCoTANG/fpga/src')
SEAT = os.environ.get('SEAT', '').split()                                  # a command in front of every simulator process, e.g. one that waits for a free processor thread
CPU = os.environ.get('MC6809I', '/tmp/mc6809i.v'); FONT = DIE + '/rom/gimecharset.bin'

def rom(name):
    subprocess.run(['lwasm', '--raw', '-o', '%s/%s.bin' % (OUT, name), '%s/%s.asm' % (HERE, name)], check=True)
    b = open('%s/%s.bin' % (OUT, name), 'rb').read(); assert len(b) == 32768
    open('%s/%s.hex' % (OUT, name), 'w').write('\n'.join('%02x' % x for x in b) + '\n')

def ours(tag, romname, main, artifact=0, scan=0, more=()):
    """The picture bench sim/pic.sv, quiet, with another ROM and the beam module's output on its ports."""
    s = open(FPGA + '/sim/pic.sv').read()
    i = s.index(' // turbo statistics'); s = re.sub(r'\$(display|write)\(', r'if(0) $\1(', s[:i]) + 'endmodule\n'   # the checks after it look into the old renderer
    def r(a, b):
        nonlocal s
        assert a in s, a
        s = s.replace(a, b, 1)
    r('output gk);', 'output gk, output ben, output [9:0] bx, output [8:0] by, output [5:0] brgb, output bin, output [15:0] blate, output reg [31:0] nref, output reg [31:0] tcn, output reg [31:0] tcmax, output reg [31:0] tcover);')
    r('"/tmp/coco3.hex"', '"%s/%s.hex"' % (OUT, romname)); r('.RESET_HOLD_CYCLES(2000)', '.RESET_HOLD_CYCLES(2000),.ARTIFACT_MODE(ART),.SCANLINES(SCAN)')
    # a write to $FF60 sets the GIME's three interrupt inputs, for regs.py (the same in die())
    r(".il_n(3'b111)", '.il_n(ilp)'); r(' wire nhalt,nnmi;', " reg [2:0] ilp=7; always @(posedge clk) if(fall&&!RW&&A==16'hff60) ilp<=WD[2:0];\n wire nhalt,nnmi;")
    r('module pic(', 'module pic #(parameter [1:0] ART=0, parameter [1:0] SCAN=0) (')
    r(' integer ce=0,lastn=0;', ' assign ben=dut.machine.beam.out_en,bx=dut.machine.beam.out_x,by=dut.machine.beam.out_y,brgb={dut.machine.beam.out_rgb[11],dut.machine.beam.out_rgb[7],dut.machine.beam.out_rgb[3],dut.machine.beam.out_rgb[10],dut.machine.beam.out_rgb[6],dut.machine.beam.out_rgb[2]},bin=dut.machine.beam.out_inside,blate=dut.machine.beam.late;\n'
      ' initial nref=0; always @(posedge clk) if(dut.memory.arbiter.refresh) nref<=nref+1;\n integer tcl=0; initial begin tcn=0; tcmax=0; tcover=0; end always @(posedge clk) begin tcl<=tcl+1; if(Ed&!E) begin tcl<=1; if(nres&&dut.turbo_active&&sd==7&&A<16\'hff00) begin tcn<=tcn+1; if(tcl>tcmax) tcmax<=tcl; if(tcl>40) tcover<=tcover+1; end end end\n integer ce=0,lastn=0;')
    for a, b in more: r(a, b)                                   # a test's own additions (samples.py)
    open('%s/%s.sv' % (OUT, tag), 'w').write(s)
    sh = open(FPGA + '/sim/files.sh').read(); files = subprocess.run(['sh', '-c', sh + '\necho $FILES'], capture_output=True, text=True, env=dict(os.environ, COCOTANG=COCOTANG)).stdout.split(); f = []
    for x in files:
        if 'startup_test' in x or 'gime_tang_ide' in x or 'glenside' in x or 'sd_spi' in x: continue
        f += ['rtl/coco3_dvi.sv', 'rtl/hdmi_encoder.v', 'rtl/hdmi_packets.v'] if x.endswith('coco3_hdmi.sv') else [x]
    p = subprocess.run(['verilator', '--cc', '--exe', '--build', '-O3', '-CFLAGS', '-O3 -march=native', '--no-timing', '--top-module', 'pic', '-Wno-fatal', '-Wno-lint', '-Wno-style', '--x-initial', '0',
        '-GART=%d' % artifact, '-GSCAN=%d' % scan, '--Mdir', '%s/%s' % (OUT, tag), '-o', 'bench', '%s/%s.sv' % (OUT, tag), 'sim/pic_prims.v', 'sim/prims_nopll.sv', 'sim/fast_startup.v', CPU] + f + ['-Irtl', 'sim/ide_stub.v', HERE + '/' + main], cwd=FPGA, capture_output=True, text=True)
    if p.returncode: sys.exit(p.stdout[-2000:] + p.stderr[-3000:])

def die():
    """gime-die's joined 1987 chip twice: with its register script (still screens) and with its CoCo board and 6809 (programs).
    Its files are read from the clone, never written to; the changes are made in copies in the scratch folder."""
    sys.path.insert(0, DIE + '/verilog'); import check_frame86 as F, check_chip87 as K
    for d in ('die', 'die_program'): shutil.rmtree(OUT + '/' + d, ignore_errors=True)
    K.make(OUT, 'die')
    s = open(DIE + '/verilog/sim86_coco.cc').read(); a = 'cycles++; piadone(a & 0xffff, rd, d);'; assert a in s
    s = s.replace(a, a + ' if ((a & 0xffff) == 0xff60 && !rd) set(b.m.p_il, d & 7);').replace('"sim86_chip.cc"', '"%s/chip.cc"' % OUT); open(OUT + '/coco.cc', 'w').write(s)
    c = open(DIE + '/verilog/sim86_chip.cc').read()
    a, b = 'if (v && !vs) { if (state == 2)', 'while (pic.size() % 912) pic.push_back(0);'; assert a in c and b in c
    c = c.replace(b, ';').replace(a, 'if (v && !vs) { if (state == 2) { char n[400]; snprintf(n, 400, "%s/f%03d.bin", out.c_str(), seq); std::ofstream(n, std::ios::binary).write((char *)pic.data(), pic.size()); '
        'if (seq >= keep) { snprintf(n, 400, "%s/f%03d.bin", out.c_str(), seq - keep); remove(n); } seq++; pic.clear(); } else if (state == 1) { state = 2; pic.clear(); } } if (0) { if (state == 2)').replace('int state = 0;', 'int state = 0, seq = 0, keep = 4;')
    open(OUT + '/chip.cc', 'w').write(c)
    open(OUT + '/die_main.cc', 'w').write(open(HERE + '/die_main.cc').read().replace('COCO_CC', OUT + '/coco.cc'))
    # $FF94 written while /HS is low: the timer's clock gets one more edge as the write ends, and the load must still be on then. In the
    # joined model it is off. Measured on a real 1987 (gime-measurements, M5_V0.6_1987 Z001-Z012: no shift), and gime-die's notes say so too.
    a = 'gime87_timer_next tm (.wr94(wr9[4]),'
    c = ('gime87_chip.v', a, 'reg wr94_held; always @(posedge ck) wr94_held <= wr9[4]; ' + a.replace('wr9[4]', 'wr9[4] | wr94_held'))
    F.build(OUT, 'die_program', '', c, 'gime87_chip', K.FILES, OUT + '/die_main.cc')

def rundir():
    d = OUT + '/w/a/b'; os.makedirs(d, exist_ok=True)               # where the character ROMs' relative paths resolve
    if not os.path.islink(OUT + '/w/src'): os.symlink(COCOTANG, OUT + '/w/src')
    return d

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for n in ('stub', 'still', 'still_busy'): rom(n)
    ours('program', 'stub', 'program_main.cpp'); ours('artifact', 'still', 'still_main.cpp', 1); ours('still_calm', 'still', 'still_main.cpp'); ours('still_busy', 'still_busy', 'still_main.cpp'); die(); rundir(); print('built in', OUT)
