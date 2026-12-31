# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
import csv,matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle as Rc
r=[d for d in csv.DictReader(open(__import__('os').environ.get('NEO_PRIVATE','/home/claude/neo-private')+'/reference/coco3-clearances/athena_parts.csv')) if not d['ref'].startswith('G*')]
fig,ax=plt.subplots(1,2,figsize=(14,7.4))
for A,B,T,t,h,u in((ax[0],(-26.2,-18.3,30.8,18.5),(-24.7,-11.3,54.04,22.55),'A. Sideways (what I drew)',(-25,0,-40,0),None),(ax[1],(-18.4,-17.2,18.4,39.8),(-11.3,-15.7,22.55,54.04),'B. Turned 90 degrees, shifted forward (yours)',(0,-15.7,0,-30),None)):
    cov=[]
    for d in r:
        x0,y0,x1,y1=[float(d[k])-(222.105 if k[0]=='x' else 127.475) for k in('x0','y0','x1','y1')]
        if x1<-46 or x0>54 or y1<-40 or y0>46: continue
        c={'C9':'#e8735a','CN2':'#f2c14e','IC2':'#f2c14e','IC9':'#f2c14e'}.get(d['ref'],'#dcdcdc')
        A.add_patch(Rc((x0,y0),x1-x0,y1-y0,fc=c,ec='#777',lw=.6)); A.text((x0+x1)/2,(y0+y1)/2,d['ref'],ha='center',va='center',fontsize=7,clip_on=True)
        if d['ref']!='IC6' and x0<B[2] and x1>B[0] and y0<B[3] and y1>B[1]: cov.append(d['ref'])
    A.add_patch(Rc(B[:2],B[2]-B[0],B[3]-B[1],fc='#2f7d4f',alpha=.25,ec='#1d5635',lw=2)); A.add_patch(Rc(T[:2],T[2],T[3],fill=False,ec='#1b4fa0',lw=1.8))
    A.annotate('HDMI',h[:2],h[2:],color='#1b4fa0',ha='center',va='center',fontsize=10,arrowprops=dict(arrowstyle='<-',color='#1b4fa0',lw=1.8)); A.axhline(44.1,color='k',lw=1.2); A.text(-44,43,'motherboard front edge',fontsize=8)
    A.set_xlim(-46,54); A.set_ylim(48,-40); A.set_aspect('equal'); A.set_title(t); A.set_xlabel('mm from GIME socket centre'); print(t,cov)
fig.suptitle('Athena from above: green = adapter board, blue = Tang',fontsize=12); fig.tight_layout(); fig.savefig('build/gime-tang-rotated.png',dpi=95)
