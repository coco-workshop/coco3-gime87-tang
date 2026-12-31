#!/usr/bin/python3
# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Copied from neo-mem-cpld board/route_best.py (cpubuf, 2026-12-02); GIME-TANG: unchanged except this note.
Route a pre-routed board several times and keep the best run (pipeline step 1: Freerouting results vary run to
run; optimiser off, -mt 0). Each run: route.py -> ses_import (keeping the locked pre-route) -> finish_route.py ->
sch2pcb_nets.py -> polish.py (canonical tidy/smooth/match_schematic) -> tools/pcb_review.py. Best = review with
0 unconnected and 0 DRC errors, then the smallest worst-net detour, then fewest vias. Two runs at a time.
usage: route_best.py pre.kicad_pcb pre.kicad_pro board.kicad_sch out.kicad_pcb [runs] [clearance_mm]"""
import os, re, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.environ.get('PCB_TOOLS', os.path.normpath(os.path.join(HERE, '..', 'tools')))
pre, pro, sch, out = [os.path.abspath(a) for a in sys.argv[1:5]]
runs = int(sys.argv[5]) if len(sys.argv) > 5 else 3
clr = sys.argv[6] if len(sys.argv) > 6 else '0.15'
root = tempfile.mkdtemp(prefix='route_best_')
net = os.path.join(root, 'net.xml')
HAS_SCH = os.path.basename(sch) != '-'      # '-': no schematic yet (net names and parity skipped)
if HAS_SCH:
    subprocess.run(['kicad-cli', 'sch', 'export', 'netlist', '--format', 'kicadxml', '-o', net, sch], check=True, capture_output=True)

def sh(cmd, env=None, log=None):
    r = subprocess.run(cmd, capture_output=True, text=True, env=env)
    if log:
        open(log, 'a').write(' '.join(cmd) + '\n' + r.stdout + r.stderr + '\n')
    return r

def one(k):
    d = os.path.join(root, 'run%d' % k); os.makedirs(d)
    p = os.path.join(d, 'pre.kicad_pcb'); shutil.copy(pre, p); shutil.copy(pro, os.path.join(d, 'pre.kicad_pro'))
    r = os.path.join(d, 'r.kicad_pcb'); lg = os.path.join(d, 'log.txt')
    env = dict(os.environ, FR_EXTRA=os.environ.get('FR_EXTRA', '--router.job_timeout=00:09:00'),
               FR_TIMEOUT=os.environ.get('FR_TIMEOUT', '580'), ROUTE_NO_POST='1')
    sh([sys.executable, os.path.join(HERE, 'route.py'), p, r, os.environ.get('ROUTE_PASSES', '60'), os.environ.get('FR_MT', '0')], env, lg)   # -mt 0: optimiser off
    if not os.path.exists(os.path.join(d, 'route_work', 'b.ses')):   # Freerouting failed (e.g. jar not found):
        print('run %d: NO ROUTE (see %s)' % (k, lg), flush=True)       # don't score the bare pre-route (2026-11-28)
        return (999, (999, 99), 99, 9999, k, None, 'no route')
    shutil.copy(p, r)
    sh([sys.executable, os.path.join(HERE, 'ses_import.py'), r, os.path.join(d, 'route_work', 'b.ses'), r],
       dict(os.environ, SES_KEEP_FIXED='1'), lg)
    f = os.path.join(d, 'final.kicad_pcb'); shutil.copy(pro, os.path.join(d, 'final.kicad_pro'))
    sh([sys.executable, os.path.join(HERE, 'finish_route.py'), r, f], None, lg)
    if HAS_SCH:
        sh([sys.executable, os.path.join(HERE, 'sch2pcb_nets.py'), sch, f, os.path.join(d, 'final.kicad_pro')], None, lg)
    pol = sh([sys.executable, os.path.join(HERE, 'polish.py'), f, net if HAS_SCH else '-', clr], dict(os.environ, PCB_TOOLS=TOOLS), lg)
    if pol.returncode:                          # a failed tidy/smooth step must not pass unnoticed (2026-11-28)
        print('run %d: POLISH FAILED (see %s)' % (k, lg), flush=True)
        return (999, (999, 99), 99, 9999, k, f, 'polish failed')
    rv = sh(['/usr/bin/python3', os.path.join(TOOLS, 'pcb_review.py'), f] + ([net] if HAS_SCH else []), None, lg).stdout
    unc = int(re.search(r'connectivity\s+(\d+) unconnected', rv).group(1)) if re.search(r'connectivity\s+(\d+)', rv) else 999
    err = int(re.search(r'drc\s+(\d+) errors', rv).group(1)) if re.search(r'drc\s+(\d+) errors', rv) else 999
    m = re.search(r'worst \S+ ([\d.]+)x', rv); worst = float(m.group(1)) if m else 99
    m = re.search(r'(\d+) vias', rv); vias = int(m.group(1)) if m else 9999
    fails = len(re.findall(r'^FAIL ', rv, re.M))   # other review FAILs (angles, corners, stubs...) rank a run down (2026-11-28)
    print('run %d: unconnected %d, drc errors %d, review fails %d, worst detour %.2fx, vias %d' % (k, unc, err, fails, worst, vias), flush=True)
    return (unc, (err, fails), worst, vias, k, f, rv)

with ThreadPoolExecutor(2) as ex:
    res = list(ex.map(one, range(1, runs + 1)))
best = min(res)
if best[5] is None:
    sys.exit('no run produced a route (see the logs in %s)' % root)
shutil.copy(best[5], out)
shutil.copy(os.path.join(os.path.dirname(best[5]), 'final.kicad_pro'), out[:-len('.kicad_pcb')] + '.kicad_pro')
print('kept run %d (work in %s)\n%s' % (best[4], root, best[6]))
