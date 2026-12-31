# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Chooses buffer channels, chip rotation and which slot each resistor takes, for short wiring. Writes perm.json, place.json."""
import json,math,random,xml.etree.ElementTree as ET,subprocess,os,sys
random.seed(int(sys.argv[1]) if len(sys.argv)>1 else 1)
if os.path.exists('perm.json'): os.remove('perm.json')
subprocess.run(['python3','gen_sch.py'],check=True); subprocess.run('kicad-cli sch export netlist --format kicadxml -o n.xml gime_tang.kicad_sch',shell=True,check=True,capture_output=True)
net={}
for n in ET.parse('n.xml').getroot().find('nets'):
    for x in n: net[(x.get('ref'),x.get('pin'))]=n.get('name')
PL={'GND','+3V3','/GND','/+3V3'}
U={'U6':(-15.6,0),'U4':(-3.6,0),'U3':(8.4,0),'U2':(20.4,0),'U5':(18.5,0)}
# "Tang frame": x along the Tang (HDMI end = -x), board = world turned 90 degrees: wx=-y, wy=x+9
slots=[(round(-24.6+i*2.2,2),-15.3) for i in range(7)]+[(round(3.0+i*2.2,2),-15.3) for i in range(11)]+[(round(-24.6+i*2.2,2),15.3) for i in range(16)]
Rs=[f'R{i}' for i in range(1,29)]
slot=Rs+[None]*(len(slots)-28); random.shuffle(slot)
rot={u:0 for u in U}; rr={r:0 for r in Rs}
perm={u:list(range(8)) for u in('U2','U3','U4','U5','U6')}
Q={'Q1':(-7.6,-15.3),'Q2':(-3.8,-15.3),'Q3':(0,-15.3)}
fix={}
import re
def plug(n):
    c=13.475; k=(n-1+8)%68; s,i=divmod(k,17); d=(i-8)*1.27
    wx,wy={0:(-c,d),1:(d,c),2:(c,-d),3:(-d,-c)}[s]; return wy-9,-wx
for (r,p) in net:
    if r=='J1': fix[(r,p)]=plug(int(p))
    if r=='U1':
        n=int(p); fix[(r,p)]=(2.3+24.13-(n-1)*2.54,-10.16) if n<=20 else (2.3-24.13+(n-21)*2.54,10.16)
    if r in Q: fix[(r,p)]=Q[r]
fix[('D1','1')]=(17,15.8); fix[('D1','2')]=(13,15.8)
def upos(u,p):
    x0,y0=U[u]
    x,y=(-4.65,-5.715+(p-1)*1.27) if p<=10 else (4.65,5.715-(p-11)*1.27)
    if u=='U5': x=-x
    if rot[u]: x,y=-x,-y
    return x0+x,y0+y
base={u:{p:net.get((u,str(p))) for p in range(1,21)} for u in U}
def unet(u,p):
    if 2<=p<=9: return base[u][2+perm[u][p-2]]
    if 11<=p<=18: return base[u][18-perm[u][18-p]]
    return base[u][p]
def cost():
    g={}
    for k,v in fix.items(): g.setdefault(net[k],[]).append(v)
    for u in U:
        for p in range(1,21):
            n=unet(u,p)
            if n: g.setdefault(n,[]).append(upos(u,p))
    for i,r in enumerate(slot):
        if r:
            x,y=slots[i]; s=-1 if rr[r] else 1
            for p,dy in(('1',-0.95),('2',.95)): g.setdefault(net[(r,p)],[]).append((x,y+s*dy))
    c=0
    for n,ps in g.items():
        if n in PL or 'unconnected' in n or len(ps)<2: continue
        rest=ps[1:]; d=[abs(a[0]-ps[0][0])+abs(a[1]-ps[0][1]) for a in rest]
        while rest:
            i=min(range(len(d)),key=d.__getitem__); c+=d[i]; q=rest.pop(i); d.pop(i)
            for j,a in enumerate(rest): d[j]=min(d[j],abs(a[0]-q[0])+abs(a[1]-q[1]))
    return c
cur=cost(); print('start',cur); T=25.; N=500000
for it in range(N):
    T=25*(0.002**(it/N)); m=random.random()
    if m<.45:
        i,j=random.sample(range(len(slot)),2)
        def f(): slot[i],slot[j]=slot[j],slot[i]
        g=f
    elif m<.6:
        r=random.choice(Rs)
        def f(): rr[r]^=1
        g=f
    elif m<.61:
        u,v=random.sample(['U2','U3','U4','U6'],2)
        def f(): U[u],U[v]=U[v],U[u]
        g=f
    elif m<.64:
        u=random.choice(list(U))
        def f(): rot[u]^=1
        g=f
    else:
        u=random.choice(list(perm)); i,j=random.sample(range(8),2)
        def f(): perm[u][i],perm[u][j]=perm[u][j],perm[u][i]
        g=f
    f(); n=cost()
    if n<cur or random.random()<math.exp((cur-n)/T): cur=n
    else: g()
print('end',cur)
json.dump(perm,open('perm.json','w'))
json.dump({'U':{u:[*U[u],180 if rot[u] else 0] for u in U},'R':{r:[*slots[i],rr[r]] for i,r in enumerate(slot) if r}},open('place.json','w'),indent=0)
