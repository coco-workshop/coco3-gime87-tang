#!/usr/bin/env python3
# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Traces every FPGA pin through the buffers to the GIME socket and compares the signal with
the Athena netlist (IC6) and the constraint file. Independent of gen_sch.py's tables."""
import xml.etree.ElementTree as ET,re,sys,subprocess
net={};pins={}
for n in ET.parse('n.xml').getroot().find('nets'):
    for x in n: net[(x.get('ref'),x.get('pin'))]=n.get('name').strip('/'); pins.setdefault(n.get('name').strip('/'),[]).append((x.get('ref'),x.get('pin')))
import os
brd=os.environ.get('ATHENA','/home/claude/src/coco_motherboards/26-3334/coco3/coco3.kicad_pcb')
t=open(brd).read(); fp=[p for p in re.split(r'\n\s*\(footprint ',t) if re.search(r'reference "?IC6"?[\s")]|"Reference" "IC6"',p)][0]
ic6={}
for q in re.split(r'\(pad ',fp)[1:]:
    f=re.search(r'pinfunction "([^"]+)',q); ic6[q.split()[0].strip('"')]=f.group(1).replace('CPUD','D') if f else ''
# Tang header position -> FPGA pin, from CoCoTANG's own KiCad symbol
k=open(os.environ.get('COCOTANG_REPO','/home/claude/src/CoCoTANG')+'/kicad/CoCoTANG.kicad_sch').read(); m=re.search(r'\(symbol "Tang20K:Tang_Nano_20k_Audio"',k); s=k[m.start():m.start()+60000]
hdr={}
for nm,nu in re.findall(r'\(name "([^"]+)".*?\(number "([^"]+)"',s,re.S)[:40]: hdr[nu]=nm
cst={int(p):n for n,p in re.findall(r'IO_LOC "([^"]+)" (\d+);',open('../fpga/gime_tang.cst').read())}
bad=0;ok=0
def J(netname): return [p for r,p in pins.get(netname,[]) if r=='J1']
def thru(netname):
    """follow buffers / series resistors one hop from a Tang-side net; yields (how, far net)"""
    for r,p in pins[netname]:
        p=int(p)
        if r in('U2','U3','U4','U5','U6') and 2<=p<=9: yield r,net.get((r,str(20-p)))
        if r in('U2','U3','U4','U5','U6') and p==19: yield r+' /OE',None
        if r.startswith('R') and len(pins)>0:
            o=net.get((r,'2' if p==1 else '1'))
            if o and o.endswith('_B'): yield r,o
for pos,nm in sorted(hdr.items(),key=lambda a:int(a[0])):
    n=net.get(('U1',pos)); mm=re.match(r'(\d+)_',nm)
    if not mm:
        exp={'3V3':'+3V3','GND':'GND','5V':'TANG_5V'}[nm]; good=n==exp; 
        print(f'{"ok " if good else "BAD"} Tang {pos:>2} {nm:4} -> {n}'); bad+=not good; ok+=good; continue
    sig=cst[int(mm[1])]; res=[]
    for how,far in thru(n):
        if far is None: res.append((how,'')); continue
        if far.startswith('DX'): far=[net[(r,'2' if p=='1' else '1')] for r,p in pins[far] if r.startswith('R')][0]
        if far.endswith('_B'):
            q=[r for r,p in pins[far] if r.startswith('Q')][0]; c=net[(q,'3')]; assert net[(q,'2')]=='GND'; far=c; how+='/'+q
        for j in J(far): res.append((how,ic6[j]))
    got={x for _,x in res}
    b=re.match(r'(\w+?)\[(\d)\]',sig)
    want={'mp':lambda i:{f'A{i}',f'A{i+8}'},'cpu_data':lambda i:{f'D{i}'},'sam_s':lambda i:{f'S{i}'},'il_n':lambda i:{f'~{{IL{i}}}'}}.get(b and b[1])
    want=want(int(b[2])) if want else {'mp_lo_oe_n':{''},'mp_hi_oe_n':{''},'data_oe_n':{''},'rw_pin':{'R~{W}'},'reset_pin':{'~{RESET}'},'e_out':{'E'},'q_out':{'Q'},'hs_n':{'~{HSYNC}'},'fs_n':{'~{VSYNC}'},'irq_drive':{'~{IRQ}'},'firq_drive':{'~{FIRQ}'},'reset_drive':{'~{RESET}'}}[sig]
    good=got==want; bad+=not good; ok+=good
    print(f'{"ok " if good else "BAD"} Tang {pos:>2} FPGA {mm[1]:>2} {sig:12} -> {sorted(got)} via {[h for h,_ in res]}')
for u,d,o in(('U2','GND','~{MP_LO_OE}'),('U3','GND','~{MP_HI_OE}'),('U4','RW','~{DATA_OE}'),('U5','GND','GND'),('U6','+5V','GND')):
    v='+5V' if u=='U6' else '+3V3'; good=(net[(u,'1')],net[(u,'19')],net[(u,'20')],net[(u,'10')])==(d,o,v,'GND'); bad+=not good; ok+=good; print('ok ' if good else 'BAD',u,'DIR',net[(u,'1')],'/OE',net[(u,'19')],'VCC',net[(u,'20')])
for p,w in((1,'GND'),(35,'+5V')): good=net[('J1',str(p))]==w; bad+=not good; ok+=good
for p in(4,5,10,11):
    r=[x for x,_ in pins[net[('J1',str(p))]] if x.startswith('R')]; good=len(r)==1 and '+5V' in (net[(r[0],'1')],net[(r[0],'2')]); bad+=not good; ok+=good; print('ok ' if good else 'BAD',ic6[str(p)],'pulled up')
print(f'{ok} checks passed, {bad} failed'); sys.exit(bad>0)
