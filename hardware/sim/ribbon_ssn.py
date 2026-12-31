# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Eight data lines switching together through the ribbon; E as the victim. ngspice. Every value ASSUMED except R9 47, C10 39 pF.
len 60 mm: line 33 nH / 2.7 pF, neighbour coupling 0.35; E has a ground wire either side (coupling 0.1). lg = whole ground return."""
import subprocess
def mk(lg,vic,edge,ke=.1,rs=33):
    o=['* ssn']; a,b=(0,3.3) if edge=='up' else (3.3,0)
    for i in range(8):
        o+=[f'V{i} s{i} gm PULSE({a} {b} 10n 1.5n 1.5n 200n 500n)',f'Rd{i} s{i} p{i} 15',f'Rs{i} p{i} q{i} {rs}',f'Cq{i} q{i} gm 6p',f'L{i} q{i} r{i} 45n',f'Cr{i} r{i} 0 6p',f'Lb{i} r{i} u{i} 60n',f'Rb{i} r{i} u{i} 400',f'Cb{i} u{i} 0 120p']
    o+=[f'VE e0 gm {vic}','RE e0 e1 25','CE e1 gm 8p','LE e1 e2 45n','CE2 e2 0 8p','R9 e2 e3 47','C10 e3 0 39p','Cl e3 0 45p']
    o+=[x for i in range(7) for x in(f'K{i} L{i} L{i+1} 0.35',f'Cm{i} r{i} r{i+1} 1p')]
    o+=[f'KE L7 LE {ke}','CmE r7 e2 0.3p',f'LG gm 0 {lg}n','RG gm 0 200','.tran 0.1n 100n','.control','run']+[f'meas tran {n} {f} {v} FROM=9n TO=95n' for n,f,v in(('emax','MAX','v(e3)'),('emin','MIN','v(e3)'),('gmax','MAX','v(gm)'),('gmin','MIN','v(gm)'),('dmax','MAX','v(u0)'),('dmin','MIN','v(u0)'))]
    o+=[f'meas tran tset WHEN v(u0)={2.0 if edge=="up" else 0.8} {"RISE" if edge=="up" else "FALL"}=LAST','.endc','.end']
    open('/tmp/x.cir','w').write('\n'.join(o)); t=subprocess.run('timeout 30 ngspice -b /tmp/x.cir',shell=True,capture_output=True,text=True).stdout
    return {l.split()[0]:float(l.split()[2]) for l in t.split('\n') if len(l.split())>2 and l.split()[0] in('emax','emin','gmax','gmin','tset','dmax','dmin')}
for lg in (2,6,15):
    for vic,edge in((0,'up'),(0,'dn'),(4.8,'up'),(4.8,'dn')):
        r=mk(lg,vic,edge); print(f"ground {lg} nH, E {'low' if vic==0 else 'high'}, data {edge}: E {r['emin']:.2f}..{r['emax']:.2f} V, ground shift {r['gmin']:.2f}..{r['gmax']:.2f}, data {r['dmin']:.2f}..{r['dmax']:.2f}, settled {(r['tset']-10.75e-9)*1e9:.1f} ns")
