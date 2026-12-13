#!/usr/bin/env python3
"""Measure a GWIDE capture (sigrok .sr, 24 MHz; channels as GTIMING): per setting (marker B burst), line and frame
length, /HS and /FS low, /FS after /HS, HBORD before /HS, VBORD before /FS, and where each HBORD /IRQ fall sits
against the nearest E fall (the phase that decides whether a $FF92 read can lose it; GRACE, GRACEB).
usage: gwide_analyse.py captures/gwide.sr          (also GCOCO captures; needs numpy)
Copyright (c) 2026 Daniel Spears. GPL-3.0-or-later.
"""
import zipfile, re, collections, numpy as np, sys
z=zipfile.ZipFile(sys.argv[1]); parts=sorted((n for n in z.namelist() if n.startswith('logic-1')),key=lambda s:int(s.split('-')[-1]))
d=np.frombuffer(b''.join(z.read(n) for n in parts),dtype=np.uint8)
import re as _re; us=1/float(_re.search(r'samplerate=([0-9.]+) MHz',z.read('metadata').decode()).group(1)); DOT=1e6/14318180*1e-6*1e6  # us per dot ~0.06984
dot_us=1/14.31818
E,Q,RW,I,H,F,MA,MB=[(d>>i)&1 for i in range(8)]
def ed(x,v): return np.flatnonzero(np.diff(x.astype(np.int8))==v)+1
fI,fH,rH,fF,rF,rMA,fMA,rMB=ed(I,-1),ed(H,-1),ed(H,1),ed(F,-1),ed(F,1),ed(MA,1),ed(MA,-1),ed(MB,1)
print(f'{len(d)*us/1e6:.2f} s; E period {np.median(np.diff(ed(E,-1)))*us*1000:.0f} ns; MA windows {len(rMA)}')
# bursts: MB rising edges with MA low, grouped by gaps > 200 us
mb=[x for x in rMB if not MA[x]]
bursts=[]; 
for x in mb:
    if bursts and (x-bursts[-1][-1])*us<200: bursts[-1].append(x)
    else: bursts.append([x])
def com(v,n=3): return collections.Counter(np.round(v,1)).most_common(n)
for b in bursts:
    n=len(b); k=np.searchsorted(rMA,b[-1]);
    if k>=len(rMA): continue
    a0=rMA[k]; a1=fMA[np.searchsorted(fMA,a0)] if np.searchsorted(fMA,a0)<len(fMA) else len(d)-1
    # next burst start bounds this setting
    nb=[bb[0] for bb in bursts if bb[0]>a0]; end=nb[0] if nb else len(d)-1
    irq=fI[(fI>a0)&(fI<a1)]
    hb=[];vb=[]
    for x in irq:
        j=np.searchsorted(fH,x); jf=np.searchsorted(fF,x)
        if j<len(fH): hb.append((fH[j]-x)*us)
        if jf<len(fF): vb.append((fF[jf]-x)*us)
    hs=fH[(fH>a0)&(fH<end)]; fs=fF[(fF>a0)&(fF<end)]
    lp=np.median(np.diff(hs))*us if len(hs)>2 else 0
    fp=np.diff(fs)*us if len(fs)>1 else np.array([])
    hsl=[(rH[np.searchsorted(rH,x)]-x)*us for x in hs[:200] if np.searchsorted(rH,x)<len(rH)]
    fsl=[(rF[np.searchsorted(rF,x)]-x)*us for x in fs if np.searchsorted(rF,x)<len(rF)]
    # /FS fall relative to the /HS fall before it
    fsh=[(x-fH[np.searchsorted(fH,x)-1])*us for x in fs if np.searchsorted(fH,x)>0]
    hbv=np.array(hb); 
    hbm=com(hbv[(hbv<40)],2)   # HBORD candidates (less than a line)
    vbm=com(np.array(vb)[np.array(vb)>100],2) if vb else []
    print(f'P{n:02d}: line {lp:.2f} us, frames {[round(f/lp,1) if lp else 0 for f in fp[:3]]} lines, '
          f'/HS low {np.median(hsl):.2f} us, /FS low {np.median(fsl)/lp if lp and fsl else 0:.2f} lines, /FS after /HS {np.median(fsh) if fsh else 0:.2f} us | '
          f'HBORD before /HS {hbm} us | VBORD before /FS {[(round(v,1),c) for v,c in vbm]} us = {[round(v/lp,2) for v,c in vbm] if lp else ""} lines | irq {len(irq)}')
print('--- VBORD (last IRQ of each marker-A window) and frame length')
for b in bursts:
    n=len(b); k=np.searchsorted(rMA,b[-1])
    if k>=len(rMA): continue
    a0=rMA[k]; a1=fMA[np.searchsorted(fMA,a0)]
    irq=fI[(fI>a0)&(fI<a1)]
    nb=[bb[0] for bb in bursts if bb[0]>a0]; end=nb[0] if nb else len(d)-1
    hs=fH[(fH>a0)&(fH<end)]; lp=np.median(np.diff(hs))*us
    for x in irq[-2:]:
        jf=np.searchsorted(fF,x); t=(fF[jf]-x)*us
        print(f'  P{n:02d}: VBORD {t:.1f} us = {t/lp:.3f} lines before the next /FS fall')

print('--- HBORD /IRQ fall relative to the nearest E fall (ns; negative = before E falls), all HBORDs while counting')
fE=ed(E,-1); T=1e3*us
for b in bursts:
    n=len(b); k=np.searchsorted(rMA,b[-1])
    if k>=len(rMA): continue
    a1=fMA[np.searchsorted(fMA,rMA[k])]
    nb=[bb[0] for bb in bursts if bb[0]>a1]; end=nb[0] if nb else len(d)-1
    irq=fI[(fI>a1)&(fI<end)]; hs=fH[(fH>a1)&(fH<end)]
    sel=np.array([x for x in irq if 0<=np.searchsorted(hs,x)-1 and 0.75<(x-hs[np.searchsorted(hs,x)-1])*T/63710<0.97])
    if not len(sel): continue
    j=np.searchsorted(fE,sel); prev=fE[j-1]; nxt=fE[np.minimum(j,len(fE)-1)]
    rel=np.where(sel-prev<nxt-sel,(sel-prev),-(nxt-sel))*T
    print(f'P{n:02d}: {rel.mean():6.1f} ns (n={len(sel)})')
