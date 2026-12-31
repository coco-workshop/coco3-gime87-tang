# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Every text source in the repository has to name its copyright and its licence near the top (LICENSING.md). Lists the files that don't; run before each
commit: python3 tools/check_notices.py. Also: the notices of the people whose work we use have to be there."""
import os, re, subprocess, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
KINDS = ('v', 'sv', 'vh', 'py', 'sh', 'asm', 'cpp', 'cc', 'h', 'cst', 'sdc', 'cir')
OTHERS = {'LICENSES/GPL-3.0.txt': 'GNU', 'LICENSES/CERN-OHL-S-2.0.txt': 'CERN', 'LICENSES/CC-BY-SA-4.0.txt': 'Attribution', 'fpga/COCO3FPGA_VIDEO_LICENSE.txt': 'Becker',
          'fpga/HDMI_CORE_LICENSE.txt': 'Puri', 'fpga/GIME_DIE_LICENSE.txt': 'Dennis', 'fpga/test/bringup/MC6809_LICENSE.txt': 'Miller', 'LICENSING.md': 'Daniel Spears', 'CITATION.cff': 'Spears'}
bad = []
for f in subprocess.run(['git', 'ls-files', '--cached'], capture_output=True, text=True, check=True).stdout.split('\n'):
    if f.rsplit('.', 1)[-1] in KINDS and os.path.isfile(f):
        h = '\n'.join(open(f, encoding='utf8', errors='replace').read().split('\n')[:40])
        if re.search(r'part of JT(49|89)', h) and 'Tejada' in h: continue        # his notices name the author and the GPL
        if not re.search(r'copyright|\(c\)', h, re.I) or not re.search(r'SPDX|GPL|GNU General|licen[cs]e', h, re.I): bad.append(f)
bad += ['%s (missing, or without %s)' % (f, w) for f, w in OTHERS.items() if not os.path.isfile(f) or w not in open(f, encoding='utf8', errors='replace').read()]
print('\n'.join(bad) if bad else 'notices: all there'); sys.exit(bool(bad))
