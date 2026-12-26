#!/usr/bin/env python3
"""Bring-up test T5: makes the files that are built from others, in the folder given. Used by build.sh and by t5_sim.py.
  t5rom.hex      t5rom.asm with the test programs of fpga/test/gtiming behind it (needs lwasm)
  mc6809i.v      Greg Miller's core (MC6809= its folder) clocked by the core's clock with enables, instead of by E and Q themselves
  gime_tang_top.v  the core's top with the data pins split into in and out (there are no pins here) and its clock brought out
  files.txt      all the Verilog files, the ones the picture prototype changes as copies with BEAM_VIDEO defined"""
import os, re, subprocess, sys
B = os.path.dirname(os.path.abspath(__file__)); G = os.path.dirname(os.path.dirname(B))
PROGRAMS = 'GPARITY GRASTER GRASTER2 GPALGAP3 GPALGAP6 GPALGAP7 GSCR1 GSCR2 GSCR6 GVPOS GTURBO'.split()   # GTURBO is ours for T5: gturbo.asm here

def sub(s, a, b, n=1):
    assert s.count(a) == n, (s.count(a), a); return s.replace(a, b)

def prep(out):
    out = os.path.abspath(out); os.makedirs(out, exist_ok=True); C = os.environ.get('COCOTANG', '/home/claude/src/CoCoTANG/fpga'); C = C[:-4] if C.endswith('/src') else C
    subprocess.run(['lwasm', '--format=decb', '-o', out + '/GTURBO.BIN', B + '/gturbo.asm'], check=True)
    s = open(B + '/t5rom.asm').read() + ''.join(' fdb p%d\n' % i for i in range(len(PROGRAMS)))
    s += ''.join('p%d includebin "%s/%s.BIN"\n' % (i, out if n == 'GTURBO' else G + '/test/gtiming', n) for i, n in enumerate(PROGRAMS))
    open(out + '/t5rom.asm', 'w').write(s + ' fill $ff,$fff0-*\n fdb start,$feee,$fef1,$fef4,$fef7,$fefa,$fefd,start\n')
    subprocess.run(['lwasm', '--raw', '-o', out + '/t5rom.bin', out + '/t5rom.asm'], check=True)
    b = open(out + '/t5rom.bin', 'rb').read(); assert len(b) == 32768 and b[0x7fe0] == 0xff
    open(out + '/t5rom.hex', 'w').write('\n'.join('%02x' % x for x in b) + '\n')
    s = open(os.environ.get('MC6809', '/home/claude/src/mc6809') + '/mc6809i.v').read()
    s = re.sub(r'input\s+E,\s*input\s+Q,', 'input clk, input ce_e, input ce_q,', s, count=1); assert 'ce_e' in s
    s = sub(s, 'always @(negedge E)', 'always @(posedge clk) if (ce_e)'); s = sub(s, 'always @(negedge Q)', 'always @(posedge clk) if (ce_q)')
    s, n = re.subn(r'always @\(negedge NMISample2 or posedge wNMIClear\)\s*begin.*?\nend\n', 'always @(posedge clk) NMILatched <= 1;   // /NMI is not used here\n', s, flags=re.S); assert n == 1
    open(out + '/mc6809i.v', 'w').write(s)
    fl = subprocess.run(['sh', '-c', open(G + '/sim/files.sh').read() + '\necho $FILES'], capture_output=True, text=True, env=dict(os.environ, COCOTANG=C + '/src')).stdout.split(); f = []
    for x in fl:
        if 'scanline_buffer.v' in x and 'gime' in x or 'coco3_char_rom' in x: continue
        n = os.path.basename(x)
        if n in ('coco3.v', 'gime_native_video.v', 'gime_tang_top.v', 'coco3_hdmi.sv'):
            if n == 'coco3_hdmi.sv': x = 'rtl/coco3_dvi.sv'; n = 'coco3_dvi.sv'; f += [G + '/rtl/hdmi_encoder.v', G + '/rtl/hdmi_packets.v']
            s = open(G + '/' + x).read()
            if n == 'gime_tang_top.v':
                s = sub(s, 'inout [7:0] cpu_data,', 'input [7:0] cpu_data, output [7:0] cpu_data_o, output clk_o, output [15:0] late_o, output turbo_o,'); s = sub(s, '.beam_rd_addr(beam_rd_addr)', '.late_o(late_o),.beam_rd_addr(beam_rd_addr)')
                s, k = re.subn(r'    genvar cpu_data_bit;.*?end endgenerate\n', '    assign cpu_data_in=cpu_data; assign cpu_data_o=cpu_pin_data; assign clk_o=clk108; assign turbo_o=turbo_active;\n', s, flags=re.S); assert k == 1
            if n == 'coco3.v': s = sub(s, '.out_css(b_css),.late()', '.out_css(b_css),.late(late_o)'); s, k = re.subn(r'(input \[10:0\] beam_rd_addr)', r'output [15:0] late_o, \1', s); assert k == 1, k
            open(out + '/' + n, 'w').write('`define BEAM_VIDEO\n' + s + '\n`undef BEAM_VIDEO\n'); f.append(out + '/' + n)
        else: f.append(x if x[0] == '/' else G + '/' + x)
    f += [G + '/rtl/gime_beam_video.v', G + '/rtl/gime_beam_output.v', out + '/mc6809i.v', B + '/t5_top.v']
    open(out + '/files.txt', 'w').write('\n'.join(f) + '\n'); return f

if __name__ == '__main__': prep(sys.argv[1]); print(len(PROGRAMS), 'programs:', ' '.join('%d %s' % (i + 1, n) for i, n in enumerate(PROGRAMS)))
