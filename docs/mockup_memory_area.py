# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""SUPERSEDED (first mock-up, 2026-12-08: CN4-CN6 pins at the solder holes, not the openings; see hardware/layout.py).
Placement mock-up: Tang board on CN4-CN6, plug board in the GIME socket. mm from the GIME socket centre, seen from above."""
import csv,os,matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle as Rc, Polygon as Pg
parts=[d for d in csv.DictReader(open(os.environ.get('NEO_PRIVATE','/home/claude/neo-private')+'/reference/coco3-clearances/athena_parts.csv')) if not d['ref'].startswith('G*')]
M=[(-110.2,-86),(-58,-86),(-58,-80.5),(-38.2,-80.5),(-38.2,-44),(-36.1,-44),(-36.1,-20.6),(-110.2,-20.6)]
S=[(-17,-17),(-14.2,-17),(-14.2,-45),(2,-45),(2,-17),(17,-17),(17,17),(-17,17)]
it=[]  # name,cx,cy,w,h,colour,board,layer('top' or 'tang')
def a(n,x,y,w,h,c,b='M'): it.append((n,x-w/2,y-h/2,w,h,c,b))
a('CN6+CN5 pins',-108.65,-55,2.5,61,'#bbb'); a('CN4 pins',-51.4,-22.8,30.5,2.5,'#bbb')
for n,x,y,c in(('U2\naddr\nlow',-101,-72,'#a9d18e'),('U3\naddr\nhigh',-89,-72,'#a9d18e'),('U5\ninputs',-101,-44,'#f4b183'),('U6\noutputs',-89,-44,'#f4b183'),('U4\ndata',-45.6,-66.8,'#9dc3e6')): a(n,x,y,10.2,26,c)
for x in(-80.16,-59.84): a('',x,-59.6,2.6,51,'#888')
a('20 resistors\n(under the Tang)',-70,-59.6,13,52,'#fff2cc')
a('8 resistors, 3 transistors',-93,-25.8,26,8,'#fff2cc'); a('D1, C1, C2',-73.2,-26,11,8.5,'#fde9a9')
for x,y in((-95,-72),(-95,-44),(-82.6,-44),(-82.6,-72),(-53,-66.8)): a('',x,y,1.6,6,'#fde9a9')
a('J3',-41.4,-38,6,27,'#c9a0dc'); a('J4',-49.4,-38,6,27,'#c9a0dc')
a('J3',-11,-31,6,27,'#c9a0dc','S'); a('J4',-3.2,-31,6,27,'#c9a0dc','S'); a('68-pin\nplug',0,0,28,28,'#d9d9d9','S')
def ov(p,q): return p[1]<q[1]+q[3]-.01 and q[1]<p[1]+p[3]-.01 and p[2]<q[2]+q[4]-.01 and q[2]<p[2]+p[4]-.01
from matplotlib.path import Path
bad=[(p[0],q[0]) for i,p in enumerate(it) for q in it[i+1:] if p[6]==q[6] and ov(p,q)]
for p in it:
    P=Path(M if p[6]=='M' else S)
    if not all(P.contains_point(c) for c in((p[1],p[2]),(p[1]+p[3],p[2]),(p[1],p[2]+p[4]),(p[1]+p[3],p[2]+p[4]))): bad.append((p[0],'off board',p[6]))
print('problems',bad)
fig,ax=plt.subplots(figsize=(14,10.6)); hl={'C9':'#e8735a','CN2':'#f2c14e','RF1':'#f2c14e','C63':'#e8735a','RY1':'#f2c14e'}; cov={'M':[],'S':[]}
for d in parts:
    x0,y0,x1,y1=[float(d[k])-(222.105 if k[0]=='x' else 127.475) for k in('x0','y0','x1','y1')]
    if x1<-124 or x0>32 or y1<-112 or y0>26: continue
    ax.add_patch(Rc((x0,y0),x1-x0,y1-y0,fc=hl.get(d['ref'],'#ececec'),ec='#aaa',lw=.5)); 
    for k,B in(('M',M),('S',S)):
        if d['ref'] not in('IC6','CN4','CN5','CN6') and Path(B).intersects_bbox(matplotlib.transforms.Bbox([[x0,y0],[x1,y1]]),filled=True): cov[k].append(d['ref'])
    if not any(d['ref'] in v for v in cov.values()): ax.text((x0+x1)/2,(y0+y1)/2,d['ref'],ha='center',va='center',fontsize=7,color='#555',clip_on=True)
print('under main board',cov['M'],'under plug board',cov['S'])
for B in(M,S): ax.add_patch(Pg(B,fc='#cfe8d6',ec='#1d5635',lw=2,alpha=.93))
for n,x,y,w,h,c,b in it: ax.add_patch(Rc((x,y),w,h,fc=c,ec='#555',lw=.7)); ax.text(x+w/2,y+h/2,n,ha='center',va='center',fontsize=8,rotation=90 if h>3*w else 0)
ax.add_patch(Rc((-81.28,-86.6),22.55,54.04,fill=False,ec='#1b4fa0',lw=2.2)); ax.text(-70,-30.9,'Tang (blue outline)',color='#1b4fa0',ha='center',fontsize=9)
ax.annotate('HDMI to the rear',(-70,-86.6),(-70,-101),color='#1b4fa0',ha='center',fontsize=11,bbox=dict(fc='white',ec='none',pad=2),arrowprops=dict(arrowstyle='<-',color='#1b4fa0',lw=2))
ax.add_patch(Pg([(-41.4,-50.7),(-11,-43.7),(-11,-18.3),(-41.4,-25.3)],fc='#8064a2',alpha=.2,ec='none')); ax.add_patch(Pg([(-49.4,-50.7),(-3.2,-43.7),(-3.2,-18.3),(-49.4,-25.3)],fc='#8064a2',alpha=.15,ec='none'))
ax.text(-25.5,-34,'two 20-wire\nribbons',ha='center',fontsize=10,color='#5b3f8c')
ax.set_xlim(-124,32); ax.set_ylim(26,-112); ax.set_aspect('equal'); ax.set_xlabel('mm from the GIME socket centre (rear of the computer is up)'); ax.set_title('GIME-TANG mock-up: main board on the memory connectors, thin board in the GIME socket (Athena, from above)')
fig.tight_layout(); fig.savefig('img/mockup-memory-area.png',dpi=110)
