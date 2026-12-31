# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Chooses ribbon wires, memory-trace wires, buffer channels, chip and resistor places for short wiring on both boards.
Writes alloc.json (read by gen_sch.py) and place.json (read by gen_pcb.py)."""
import json,math,random,os,subprocess,sys,xml.etree.ElementTree as ET
from layout import *
KEEPZ=json.load(open(os.environ['KEEPZ']))['Z'] if os.environ.get('KEEPZ') else None   # keep a memory-trace map that has been simulated
random.seed(int(sys.argv[1]) if len(sys.argv)>1 else 1); N=int(sys.argv[2]) if len(sys.argv)>2 else 200000
if os.path.exists('alloc.json'): os.remove('alloc.json')
subprocess.run('python3 gen_sch.py; for p in main plug; do kicad-cli sch export netlist --format kicadxml -o $p/n.xml $p/$p.kicad_sch; done',shell=True,capture_output=True)
def load(p):
    d={}
    for n in ET.parse(f'{p}/n.xml').getroot().find('nets'):
        for x in n: d[(x.get('ref'),int(x.get('pin')))]=n.get('name').strip('/')
    return d
M,P=load('main'),load('plug')
ASL=[i for i in range(20) if i not in(0,6,13,19)]; J3=[M[('J3',i+1)] for i in range(20)]; J4=[M[('J4',i+1)] for i in range(20)]
DS=[10,11,12,13,15,16,17,18]; SS=[5,6,7,8]
CN4Z={0:3,1:4,2:5,3:6,6:7,5:8,4:9,7:10,8:11}; IC6Z={0:32,1:33,2:34,3:36,4:37,5:38,6:40,7:41,8:42}
sig=['~{HSYNC}','~{VSYNC}','~{IRQ}','~{FIRQ}','~{RESET}','~{IL0}','~{IL1}','~{IL2}']; Z=sig+[None]
if KEEPZ: Z=[None]*9; [Z.__setitem__(z,s) for s,z in KEEPZ.items()]
perm={u:list(range(8)) for u in('U2','U3','U4','U5','U6')}
us=['U2','U3','U5','U6','U4']; rot={u:0 for u in us}
Rb=[f'R{i}' for i in range(9,29)]; Rd=[f'R{i}' for i in range(1,9)]; rb=Rb[:]; rd=Rd[:]; rr={r:0 for r in Rb+Rd}
base={u:{p:M.get((u,p)) for p in range(1,21)} for u in us}
fix=[]
for n in range(1,41): fix.append((M[('U1',n)],tang(n)))
for q,c in QPOS.items():
    for p in(1,2,3): fix.append((M[(q,p)],qpin(q,p)))
fix+=[('~{RAS}',(J5[0]+2.54,J5[1])),('~{CAS}',(J6[0],J6[1]-12.7)),('~{WE0}',(J6[0],J6[1]-17.78)),('~{WE1}',(J7[0],J7[1]-2.54)),('+5V',(J7[0],J7[1]-25.4)),('+5V',(-72,-29.3))]
pfix=[(P[('J1',n)],plug(n)) for n in PLUGPINS if P.get(('J1',n)) and P[('J1',n)] not in sig+['GND'] and 'unconn' not in P[('J1',n)]]
gm={s:plug(n) for n in range(1,69) for s in[P.get(('J1',n))] if s in sig and n not in IC6Z.values()}
def mst(g):
    c=0
    for n,ps in g.items():
        if n in('GND','+3V3') or not n or 'unconn' in n or len(ps)<2: continue
        if len(ps)==2: c+=abs(ps[0][0]-ps[1][0])+abs(ps[0][1]-ps[1][1]); continue
        rest=ps[1:]; d=[abs(a[0]-ps[0][0])+abs(a[1]-ps[0][1]) for a in rest]
        while rest:
            i=min(range(len(d)),key=d.__getitem__); c+=d[i]; q=rest.pop(i); d.pop(i)
            for j,a in enumerate(rest): d[j]=min(d[j],abs(a[0]-q[0])+abs(a[1]-q[1]))
    return c
def cost():
    g={}
    for n,p in fix: g.setdefault(n,[]).append(p)
    for k,u in enumerate(us):
        c=USLOT[k]; pu=perm[u]
        for p in range(1,21):
            n=base[u][2+pu[p-2]] if 2<=p<=9 else base[u][18-pu[18-p]] if 11<=p<=18 else base[u][p]
            if n: g.setdefault(n,[]).append(dip(c,rot[u],p))
    for k,r in enumerate(rb):
        x,y=RSLOT[k]; s=-1 if rr[r] else 1
        g.setdefault(M[(r,1)],[]).append((x-5.08*s,y)); g.setdefault(M[(r,2)],[]).append((x+5.08*s,y))
    for k,r in enumerate(rd):
        x,y=DSLOT[k]; s=-1 if rr[r] else 1
        g.setdefault(M[(r,1)],[]).append((x-1.27*s,y)); g.setdefault(M[(r,2)],[]).append((x+1.27*s,y))
    h={}
    for n,p in pfix: h.setdefault(n,[]).append(p)
    for i in range(20):
        for l,a,b in((J3,J3M,J3P),(J4,J4M,J4P)): g.setdefault(l[i],[]).append(ffcM(a,i+1)); h.setdefault(l[i],[]).append(ffcP(b,i+1))
    for z,s in enumerate(Z):
        if s: g.setdefault(s,[]).append((J5[0]+2.54*(CN4Z[z]-1),J5[1])); h[s]=[gm[s],plug(IC6Z[z])]
    return mst(g)+1.3*mst(h)
def sw(l,i,j):
    def f(): l[i],l[j]=l[j],l[i]
    return f
cur=cost(); print('start',cur)
for it in range(N):
    T=40*(0.002**(it/N)); m=random.random()
    if m<.15: f=sw(J3,*random.sample(ASL,2))
    elif m<.27: f=sw(J4,*random.sample(DS,2))
    elif m<.31: f=sw(J4,*random.sample(SS,2))
    elif m<.37 and not KEEPZ: f=sw(Z,*random.sample(range(8),2))
    elif m<.6: f=sw(perm[random.choice(list(perm))],*random.sample(range(8),2))
    elif m<.78: f=sw(rb,*random.sample(range(20),2))
    elif m<.86: f=sw(rd,*random.sample(range(8),2))
    elif m<.88: f=sw(us,*random.sample(range(5),2))
    elif m<.91:
        u=random.choice(us)
        def f(): rot[u]^=1
    else:
        r=random.choice(Rb+Rd)
        def f(): rr[r]^=1
    f(); n=cost()
    if n<cur or random.random()<math.exp((cur-n)/T): cur=n
    else: f()
print('end',cur)
json.dump({'J3':J3,'J4':J4,'Z':{s:z for z,s in enumerate(Z) if s},'perm':perm},open('alloc.json','w'))
json.dump({'U':{u:[*USLOT[k],180*rot[u]] for k,u in enumerate(us)},'R':{**{r:[*RSLOT[k],rr[r]] for k,r in enumerate(rb)},**{r:[*DSLOT[k],rr[r]] for k,r in enumerate(rd)}}},open('place.json','w'))
