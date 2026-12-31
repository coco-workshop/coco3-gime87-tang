#!/usr/bin/env python3
# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Follows every FPGA pin: Tang -> buffer/resistor/transistor -> ribbon wire or memory trace -> GIME socket pin, and compares the
socket pin's function with the Athena netlist and the FPGA constraint file. Independent of gen_sch.py's tables."""
import xml.etree.ElementTree as ET,re,sys,os
def load(b):
    net,pins={},{}
    for n in ET.parse(f'{b}/n.xml').getroot().find('nets'):
        for x in n: k=(x.get('ref'),x.get('pin')); net[k]=n.get('name').strip('/'); pins.setdefault(net[k],[]).append(k)
    return net,pins
M,MP=load('main'); P,PP=load('plug')
t=open(os.environ.get('ATHENA','/home/claude/src/coco_motherboards/26-3334/coco3/coco3.kicad_pcb')).read(); A={}
for p in re.split(r'\n\s*\(footprint ',t)[1:]:
    r=re.search(r'(?:fp_text reference "?|"Reference" ")(\w+)',p)
    if r and r[1] in('IC6','CN4','CN5','CN6'):
        for q in re.split(r'\(pad ',p)[1:]:
            f=re.search(r'pinfunction "([^"]+)',q); n=re.search(r'\(net \d+ "([^"]+)"',q); A[(r[1],q.split()[0].strip('"'))]=((f[1] if f else '').replace('CPUD','D'),n[1] if n else '')
CN={'J5':'CN4','J6':'CN5','J7':'CN6'}
def sock(netname):
    """GIME socket functions reached from a main-board net"""
    o=set()
    for r,p in MP.get(netname,[]):
        pn=None
        if r in('J3','J4'): pn=P.get((r,p))
        elif r=='J5':
            tr=A[('CN4',p)][1]; j=[k[1] for k,v in A.items() if k[0]=='IC6' and v[1]==tr]
            if j and ('J1',j[0]) in P: pn=P[('J1',j[0])]
        if pn and 'unconn' not in pn:
            o|={A[('IC6',q)][0] for rr,q in PP[pn] if rr=='J1' and not A[('IC6',q)][0].startswith('Z')}
    return o
k=open(os.environ.get('COCOTANG_REPO','/home/claude/src/CoCoTANG')+'/kicad/CoCoTANG.kicad_sch').read(); m=re.search(r'\(symbol "Tang20K:Tang_Nano_20k_Audio"',k)
hdr={nu:nm for nm,nu in re.findall(r'\(name "([^"]+)".*?\(number "([^"]+)"',k[m.start():m.start()+60000],re.S)[:40]}
cst={int(p):n for n,p in re.findall(r'IO_LOC "([^"]+)" (\d+);',open('../fpga/gime_tang.cst').read())}
ok=bad=0
def chk(g,s):
    global ok,bad
    ok+=bool(g); bad+=not g
    if not g: print('BAD',s)
for pos,nm in hdr.items():
    n=M.get(('U1',pos)); mm=re.match(r'(\d+)_',nm)
    if not mm: chk(n=={'3V3':'+3V3','GND':'GND','5V':'TANG_5V'}[nm],(pos,nm,n)); continue
    s=cst[int(mm[1])]; got=set(); oe=set()
    for r,p in MP[n]:
        p=int(p)
        if r in('U2','U3','U4','U5','U6'):
            if p==19: oe.add(r)
            elif 2<=p<=9:
                far=M.get((r,str(20-p)))
                if far and (far.startswith('DX') or far in('HS_5V','VS_5V')): far=[M[(a,'3' if 0 else ('2' if b=='1' else '1'))] for a,b in MP[far] if a[0]=='R'][0]
                got|=sock(far)
        if r=='U7':   # open-drain inverter (2026-12-19): input -> output -> series resistor -> line
            o=M[('U7',str({1:2,3:4,5:6,9:8,11:10,13:12}[p]))]
            for a,b in MP[o]:
                if a[0]=='R': got|=sock(M[(a,'2' if b=='1' else '1')])
        if r[0]=='R':
            far=M[(r,'2' if p==1 else '1')]
            if far.endswith('_B'):
                q=[a for a,b in MP[far] if a[0]=='Q'][0]; chk(M[(q,'2')]==far and M[(q,'1')]=='GND',q); got|=sock(M[(q,'3')])
    b=re.match(r'(\w+?)\[(\d)\]',s); i=int(b[2]) if b else 0
    want={'mp':{f'A{i}',f'A{i+8}'},'cpu_data':{f'D{i}'},'sam_s':{f'S{i}'},'il_n':{f'~{{IL{i}}}'}}[b[1]] if b else {'mp_lo_oe_n':set(),'mp_hi_oe_n':set(),'data_oe_n':set(),'rw_pin':{'R~{W}'},'reset_pin':{'~{RESET}'},'e_out':{'E'},'q_out':{'Q'},'hs_n':{'~{HSYNC}'},'fs_n':{'~{VSYNC}'},'irq_drive':{'~{IRQ}'},'firq_drive':{'~{FIRQ}'},'reset_drive':{'~{RESET}'}}[s]
    chk(got==want,(pos,s,got,want))
    if s.endswith('oe_n'): chk(oe=={{'mp_lo_oe_n':'U2','mp_hi_oe_n':'U3','data_oe_n':'U4'}[s]},(s,oe))
chk((M[('U7','14')],M[('U7','7')])==('TANG_5V','GND'),'U7 supply')   # 2026-12-20 (m5): U6 and U7 on the Tang's 5 V
# U6 enable (m5): U7 gate 4 input from the CoCo's +5V through a resistor, output to U6 /OE with a pull-up to TANG_5V
cin,cout=M[('U7','9')],M[('U7','8')]
chk(cout==M[('U6','19')] and any(r[0]=='R' and {M[(r,'1')],M[(r,'2')]}=={cin,'+5V'} for r,_ in MP[cin]) and any(r[0]=='R' and {M[(r,'1')],M[(r,'2')]}=={cout,'TANG_5V'} for r,_ in MP[cout]),'U6 enable from U7 gate 4')
for u,d,v in(('U2','GND','+3V3'),('U3','GND','+3V3'),('U4','RW','+3V3'),('U5','GND','+3V3'),('U6','TANG_5V','TANG_5V')): chk((M[(u,'1')],M[(u,'20')],M[(u,'10')])==(d,v,'GND'),u)
for j in('J3','J4'):
    for i in range(1,21): chk(M[(j,str(i))]==P[(j,str(i))],(j,i)); chk((P[(j,str(i))]=='GND') or len(sock(M[(j,str(i))]))==1,(j,i,'socket'))
for j,c in CN.items():
    for i in range(1,13):
        n=M.get((j,str(i)),'unconn'); a=A[(c,str(i))][1].split('/')[-1]
        if a=='GNDS': chk(n=='GND',(j,i,n,a))
        elif a=='+5V': chk(n=='+5V',(j,i,n,a))
        elif a.startswith('~{'): # RAS CAS WE0 WE1: pulled up to +5V
            chk(n==a and any(r[0]=='R' and M[(r,'2' if p=='1' else '1')]=='+5V' for r,p in MP[n]),(j,i,n,a))
        elif a.startswith('D'): chk('unconn' in n,(j,i,n,a))
        else: chk(a.startswith('Z') and (n=='unconn' or 'unconn' in n or n in MP),(j,i,n,a))
chk(A[('IC6','1')][1]=='GNDS' and P[('J1','1')]=='GND','pin 1'); chk(('J1','35') not in P,'no 5 V on the plug')
# geometry: every plug pad on the same side and order as the Athena socket pad
import pcbnew
ab=pcbnew.LoadBoard(os.environ.get('ATHENA','/home/claude/src/coco_motherboards/26-3334/coco3/coco3.kicad_pcb')); mb=pcbnew.LoadBoard('main/main.kicad_pcb'); pb=pcbnew.LoadBoard('plug/plug.kicad_pcb')
g=lambda b,r,x,y:{p.GetNumber():(p.GetPosition().x/1e6-x,p.GetPosition().y/1e6-y) for p in b.FindFootprintByReference(r).Pads()}
s=g(ab,'IC6',222.105,127.475); q=g(pb,'J1',100,100)
import math
for n,(x,y) in q.items():
    if not n: continue
    d=abs((math.atan2(y,x)-math.atan2(s[n][1],s[n][0])+math.pi)%(2*math.pi)-math.pi); chk(d<0.25,('plug pin place',n,x,y,s[n]))
for j,c in CN.items():
    a=g(ab,c,222.105,127.475); m=g(mb,j,180,150)
    # the pin must enter the connector's opening, 2.13 mm from its solder hole (to the right on CN5 and CN6, to the front on CN4: 3D model
    # 022182121.step). Until 2026-12-27 this compared with the solder holes, and passed a carrier that could not be plugged in.
    dx,dy=(0,2.13) if c=='CN4' else (2.13,0)
    for n in m: chk(math.dist((a[n][0]+dx,a[n][1]+dy),m[n])<0.3,(j,n,'opening',a[n][0]+dx,a[n][1]+dy,'pin',m[n]))
u,v=g(mb,'J5',180,150)['1'],g(mb,'J6',180,150)['1']; chk(math.dist((u[0]-v[0],u[1]-v[1]),(40.64,5.08))<0.02,('J5 from J6, as on published RAM boards',u,v))
# flat cables: one 45-degree fold maps plug (x,y) to main (.., y=x-c). Contact n must meet contact n, every pair at the same offset.
for j in('J3','J4'):
    u=g(pb,j,100,100); v=g(mb,j,180,150); off={round(v[str(n)][1]-u[str(n)][0],2) for n in range(1,21)}; chk(len(off)==1,(j,'cable order',off))
# debug socket board (REQUIREMENTS "Debug socket board", 2026-12-21): every plug-board connection kept, and J8 carrying each
# of the 21 unused GIME pins once, as layout.J8PINS lists them; same plug and cable connector positions as the plug board
if os.path.exists('plugdbg/n.xml'):
    D,DP=load('plugdbg')
    from layout import J8PINS,PLUGPINS
    for k,v in P.items():
        if k[0] in('J1','J3','J4') and 'unconn' not in v: chk(D.get(k)==v,('debug board keeps',k,v,D.get(k)))
    for i,want in enumerate(J8PINS):
        n=D.get(('J8',str(i+1)))
        if want=='GND': chk(n=='GND',('J8',i+1,n)); continue
        js=[q for r,q in DP.get(n,[]) if r=='J1']
        chk(len(js)==1 and int(js[0]) not in PLUGPINS and A[('IC6',js[0])][0]=={'+5V':'VDD'}.get(want,want),('J8',i+1,want,n,js))
    got=sorted(int(q) for i,w in enumerate(J8PINS) if w!='GND' for r,q in DP[D[('J8',str(i+1))]] if r=='J1')
    chk(got==sorted(set(range(1,69))-set(PLUGPINS)),('J8 covers every unused pin',got))
    if os.path.exists('plugdbg/plugdbg.kicad_pcb'):
        db=pcbnew.LoadBoard('plugdbg/plugdbg.kicad_pcb'); qd=g(db,'J1',100,100)
        for n,(x,y) in q.items():
            if n: chk(math.dist(qd[n],(x,y))<0.01,('debug plug pin place',n))
        for j in('J3','J4'): chk(g(db,j,100,100)==g(pb,j,100,100),(j,'same place on both socket boards'))
print(f'{ok} checks passed, {bad} failed'); sys.stdout.flush(); os._exit(bad>0)
