# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Placement mock-up (top and bottom), mm from the GIME socket centre, Athena view from above."""
import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle as Rc
B=(-26.2,-18.3,30.8,18.5); TX=2.3
top=[];bot=[]
def add(l,n,cx,cy,w,h,c): l.append((n,cx-w/2,cy-h/2,w,h,c))
SW,SH=11.9,13.4  # SOIC-20W courtyard, pin 1 edge up
for n,x,c in(('U6\noutputs\n(E, Q, S0-2)',-15.6,'#f4b183'),('U4\ndata bus',-3.6,'#9dc3e6'),('U3\naddress\nhigh',8.4,'#a9d18e'),('U2\naddress\nlow',20.4,'#a9d18e')): add(top,n,x,0,SW,SH,c)
for n,y in(('Tang socket, pins 1-20 (surface mount)',-10.16),('Tang socket, pins 21-40 (surface mount)',10.16)): add(top,n,TX,y,51.2,4.6 if 0 else 5.0,'#cfcfcf')
k=1
for i in range(8): add(top,f'R{k}',-10.5+i*2.6,15.8,2.0,3.6,'#fff2cc'); k+=1
for i in range(10): add(top,f'R{k}',12.2+i*1.0*2.2 if i<8 else -15.5-(i-8)*2.4,-15.6 if i<8 else 15.8,1.9 if i<8 else 2.0,3.6,'#fff2cc'); k+=1
for i in range(4): add(top,f'R{k}',13.0+i*2.6,15.8,2.0,3.6,'#fff2cc'); k+=1
for i in range(6): add(top,f'R{k}',-23.6+i*2.5,-15.6,2.0,3.6,'#fff2cc'); k+=1
for i in range(3): add(top,f'Q{i+1}',-7.6+i*3.8,-15.6,3.4,3.6,'#e2cfea')
add(top,'D1',5.6,-15.6,5.6,3.4,'#e2cfea')
add(top,'J2',-23.5,15.6,2.8,5.2,'#f8cbad'); add(top,'C1',25.6,15.8,4.6,3.6,'#fde9a9')
add(bot,'68-pin plug\n(24.5 mm, footprint from\nWinslow drawing: to get)',0,0,29.6,29.6,'#d0cece'); add(bot,'U5\ninputs',23.6,0,SW,SH,'#f4b183')
for i,(x,y) in enumerate(((-20,-13),(-20,-9.5),(-20,-6),(23.6,-11),(23.6,11),(-20,6),(-20,9.5))): add(bot,f'C{i+2}',x,y,4.2,2.4,'#fde9a9')
def ov(a,b): return a[1]<b[1]+b[3]-1e-6 and b[1]<a[1]+a[3]-1e-6 and a[2]<b[2]+b[4]-1e-6 and b[2]<a[2]+a[4]-1e-6
bad=[]
for s,l in(('top',top),('bottom',bot)):
    for i,a in enumerate(l):
        if a[1]<B[0]+.3 or a[2]<B[1]+.3 or a[1]+a[3]>B[2]-.3 or a[2]+a[4]>B[3]-.3: bad.append((s,a[0],'edge'))
        for b in l[i+1:]:
            if ov(a,b): bad.append((s,a[0],b[0]))
print('problems:',bad)
fig,ax=plt.subplots(1,2,figsize=(15,6.6))
for A,l,t in((ax[0],top,'Top: chips sit under the Tang'),(ax[1],bot,'Underside, seen through from above')):
    A.add_patch(Rc((B[0],B[1]),B[2]-B[0],B[3]-B[1],fc='#2f7d4f',alpha=.18,ec='#1d5635',lw=2))
    for n,x,y,w,h,c in l:
        A.add_patch(Rc((x,y),w,h,fc=c,ec='#555',lw=.8)); A.text(x+w/2,y+h/2,n,ha='center',va='center',fontsize=6 if w<4 else 8,rotation=90 if w<2.2 else 0)
    A.set_xlim(-46,40); A.set_ylim(24,-26); A.set_aspect('equal'); A.set_title(t); A.set_xlabel('mm')
A=ax[0]; A.add_patch(Rc((TX-27.02,-11.27),54.04,22.55,fill=False,ec='#1b4fa0',lw=1.8)); A.text(TX,-21.5,'blue = Tang Nano 20K',color='#1b4fa0',ha='center',fontsize=9)
A.annotate('HDMI\n(keyboard side)',(TX-27,-1.5),(-39,-1.5),ha='center',va='center',fontsize=9,arrowprops=dict(arrowstyle='<-')); A.annotate('USB-C\n(ROM side)',(TX+27,5),(36,5),ha='center',va='center',fontsize=8,arrowprops=dict(arrowstyle='<-'))
fig.suptitle('GIME-TANG placement mock-up, 57 x 37 mm',fontsize=13); fig.tight_layout(); fig.savefig('build/gime-tang-placement.png',dpi=95)
