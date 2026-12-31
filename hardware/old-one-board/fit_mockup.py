# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
import csv,matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle as Rc
r=[d for d in csv.DictReader(open(__import__('os').environ.get('NEO_PRIVATE','/home/claude/neo-private')+'/reference/coco3-clearances/athena_parts.csv')) if not d['ref'].startswith('G*')]
for d in r:
    for k in('x0','y0','x1','y1'): d[k]=float(d[k])-(222.105 if k[0]=='x' else 127.475)
fig,ax=plt.subplots(figsize=(11,8))
def over(a,b): return a[0]<b[2] and a[2]>b[0] and a[1]<b[3] and a[3]>b[1]
B=(-26.2,-18.3,30.8,18.5); Z=(-21.88,-21.88,21.88,21.88)
new=[]
for d in r:
    bx=(d['x0'],d['y0'],d['x1'],d['y1'])
    if bx[2]<-48 or bx[0]>56 or bx[3]<-42 or bx[1]>38: continue
    c='#d9d9d9'
    if d['ref']=='C9': c='#e8735a'
    elif d['ref'] in('CN2','IC2'): c='#f2c14e'
    ax.add_patch(Rc(bx[:2],bx[2]-bx[0],bx[3]-bx[1],fc=c,ec='#777',lw=.6))
    ax.text((bx[0]+bx[2])/2,(bx[1]+bx[3])/2,d['ref'],ha='center',va='center',fontsize=7)
    if over(bx,B) and not over(bx,Z) and d['ref']!='IC6': new.append(d['ref'])
ax.add_patch(Rc((B[0],B[1]),B[2]-B[0],B[3]-B[1],fc='#2f7d4f',alpha=.25,ec='#1d5635',lw=2.2,label='GIME-TANG, about 57 x 37 mm'))
tx=(B[0]+B[2])/2; ty=0.1
ax.add_patch(Rc((tx-27.02,ty-11.27),54.04,22.55,fill=False,ec='#1b4fa0',lw=1.8,label='Tang Nano 20K, 54 x 22.6 mm'))
ax.add_patch(Rc(Z[:2],43.76,43.76,fill=False,ec='#7a3fa0',ls='--',lw=1.8,label='GIME-Z, 43.8 mm square'))
ax.set_xlim(-50,58); ax.set_ylim(36,-42); ax.set_aspect('equal'); ax.set_xlabel('mm from the centre of the GIME socket (Athena, from above)'); ax.legend(loc='lower right',fontsize=9)
ax.set_title('GIME-TANG outline over the Athena: sits beside C9, between the keyboard connector (CN2) and ROM (IC2)',fontsize=11)
fig.tight_layout(); fig.savefig('build/gime-tang-fit.png',dpi=110); print('newly covered vs GIME-Z:',new,'| clash:',[d['ref'] for d in r if over((d['x0'],d['y0'],d['x1'],d['y1']),B) and d['ref'] in('C9','CN2','IC2')])
