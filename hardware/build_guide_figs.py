#!/usr/bin/env python3
# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Pictures and meter tables for docs/BUILD.md, from the board files and netlists (nothing typed by hand).
Writes docs/img/build-carrier.png, build-plug-pins.png and prints the tables. Needs KiCad's pcbnew and rsvg-convert."""
import os,subprocess,sys,xml.etree.ElementTree as ET
import pcbnew
H=os.path.dirname(os.path.abspath(__file__)); IMG=H+'/../docs/img/'
def net(b):
    pin={}; n={}
    for q in ET.parse(f'{H}/{b}/n.xml').iter('net'):
        for z in q.iter('node'): pin[(z.get('ref'),z.get('pin'))]=q.get('name').strip('/'); n.setdefault(q.get('name').strip('/'),[]).append((z.get('ref'),z.get('pin')))
    return pin,n
def parts(b):
    o={}
    for f in pcbnew.LoadBoard(f'{H}/{b}/{b}.kicad_pcb').GetFootprints():
        o[f.GetReference()]=(f.GetValue(),f.GetFPIDAsString(),{p.GetNumber():(p.GetPosition().x/1e6,p.GetPosition().y/1e6) for p in f.Pads() if p.GetNumber()})
    return o
def svg(name,x0,y0,w,h,body,scale):
    s=f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{x0} {y0} {w} {h}" width="{w*scale:.0f}" height="{h*scale:.0f}" font-family="DejaVu Sans, sans-serif"><rect x="{x0}" y="{y0}" width="{w}" height="{h}" fill="#fff"/>{body}</svg>'
    open('/tmp/_g.svg','w').write(s); subprocess.run(['rsvg-convert','-o',IMG+name,'/tmp/_g.svg'],check=True)
T=lambda x,y,s,z=1.6,c='#111',a='middle',w='normal',r=0: f'<text x="{x:.2f}" y="{y:.2f}" font-size="{z}" fill="{c}" text-anchor="{a}" font-weight="{w}"'+(f' transform="rotate({r} {x:.2f} {y:.2f})"' if r else '')+f'>{s}</text>'
STEP={1:('#8ecae6','1  Flat resistors, D1, C9'),2:('#ffb703','2  Chips U2-U7'),3:('#c77dff','3  J5-J7, from below'),4:('#e63946','4  Tang strips'),5:('#80c783','5  Standing parts, J3, J4')}
def step(r,fp):
    if r in('J5','J6','J7'): return 3
    if r=='U1': return 4
    if r[0]=='U': return 2
    if r in('D1','C9') or (r[0]=='R' and 'Horizontal' in fp): return 1
    return 5
def carrier():
    P=parts('main'); b=pcbnew.LoadBoard(f'{H}/main/main.kicad_pcb'); o=''
    for d in b.GetDrawings():
        if d.GetLayerName()=='Edge.Cuts': o+=f'<line x1="{d.GetStart().x/1e6}" y1="{d.GetStart().y/1e6}" x2="{d.GetEnd().x/1e6}" y2="{d.GetEnd().y/1e6}" stroke="#333" stroke-width=".35"/>'
    top=''
    for r,(v,fp,p) in sorted(P.items(),key=lambda q:q[0]=='U1'):
        if r[0] not in 'UJRCD': continue
        xs=[q[0] for q in p.values()]; ys=[q[1] for q in p.values()]; x0,x1,y0,y1=min(xs),max(xs),min(ys),max(ys); cx,cy=(x0+x1)/2,(y0+y1)/2; c=STEP[step(r,fp)][0]
        R=lambda a,b_,w,h,**k: f'<rect x="{a:.2f}" y="{b_:.2f}" width="{w:.2f}" height="{h:.2f}" rx=".4" fill="{c}" stroke="#333" stroke-width=".15"/>'
        dots=''.join(f'<circle cx="{q[0]}" cy="{q[1]}" r=".45" fill="#fff" stroke="#555" stroke-width=".15"/>' for q in p.values())
        if r=='U1':
            for x in (x0,x1): o+=R(x-1.2,y0-1.2,2.4,y1-y0+2.4)
            o+=dots; continue
        if r[0]=='U':
            o+=R(x0+.9,y0-1.2,x1-x0-1.8,y1-y0+2.4); up=p['1'][1]<cy; ny=y0-1.2 if up else y1+1.2
            o+=f'<path d="M{cx-1.3} {ny} A1.3 1.3 0 0 {0 if up else 1} {cx+1.3} {ny}" fill="#fff" stroke="#333" stroke-width=".2"/>'+dots
            q=p['1']; o+=f'<circle cx="{q[0]}" cy="{q[1]}" r=".95" fill="#d00"/>'
            top+=T(cx,cy+.7,r,2.4,w='bold'); continue
        if r in('J5','J6','J7'): o+=R(x0-1.2,y0-1.2,x1-x0+2.4,y1-y0+2.4)+dots
        elif r in('J3','J4'): o+=R(x0-1.2,y0-1.2,x1-x0+2.4,y1-y0+2.4)+dots; top+=T(cx+.7,cy,r,2.2,w='bold',r=-90); continue
        elif r in('C1','C2','C8'):
            o+=f'<circle cx="{cx}" cy="{cy}" r="2.5" fill="{c}" stroke="#333" stroke-width=".15"/>'+dots; top+=T(p['1'][0]-.1,p['1'][1]-1,'+',2.6,'#d00',w='bold')
        elif 'Horizontal' in fp or r=='C9':
            hz=x1-x0>y1-y0; L=3.1 if '0207' in fp else 1.9; W=1.15 if '0207' in fp else 1
            if r=='D1': L,W=2.6,1.35
            o+=f'<line x1="{x0}" y1="{y0}" x2="{x1}" y2="{y1}" stroke="#777" stroke-width=".3"/>'+(R(cx-L,cy-W,2*L,2*W) if hz else R(cx-W,cy-L,2*W,2*L))+dots
            if r=='D1': o+=f'<rect x="{cx-L+.5}" y="{cy-W}" width=".7" height="{2*W}" fill="#111"/>'
        else: o+=R(x0-1,y0-1,x1-x0+2,y1-y0+2)+dots
        rot=-90 if (y1-y0>x1-x0 and (r in('C9','J6','J7') or r[0]=='R')) else 0
        if 'Vertical' in fp and r[0]=='R' and y1-y0>x1-x0: top+=T(cx,y1+2.7,r,1.35)
        elif 'Vertical' in fp and r[0]=='R': top+=T(x1+1.5,cy+.5,r,1.4,a='start')
        elif r in('C1','C2','C8'): top+=T(cx,cy+4.3,r,1.8,w='bold')
        elif r in('C3','C4','C5','C6','C7'): top+=T(cx,y1+2.6,r,1.4)
        else: top+=T(cx+(.55 if rot else 0),cy+(0 if rot else .55),r,1.5 if r[0]!='J' else 1.9,w='bold' if r[0] in 'JD' else 'normal',r=rot)
    x=147; leg=T(x,68,'Solder in this order',2.3,a='start',w='bold')
    for i,(k,(c,t)) in enumerate(STEP.items()): leg+=f'<rect x="{x}" y="{71+i*4.2}" width="3" height="3" fill="{c}" stroke="#333" stroke-width=".15"/>'+T(x+4.2,73.4+i*4.2,t,2,a='start')
    y=97; leg+=f'<circle cx="{x+1.5}" cy="{y}" r="1" fill="#d00"/>'+T(x+4.2,y+.7,'pin 1 of each chip',2,a='start')+T(x+1.5,y+5.6,'+',3,'#d00',w='bold')+T(x+4.2,y+5.2,'long lead of C1, C2, C8',2,a='start')
    leg+=T(x,y+11,'U7 faces the other way:',2,a='start',w='bold')+T(x,y+14,'its notch points to the front',2,a='start')
    svg('build-carrier.png',66,60,124,75,o+top+leg+T(107,63,'rear of computer (Tang HDMI end)',2,'#555')+T(107,134.2,'front of computer',2,'#555'),11)
def plug():
    f=pcbnew.LoadBoard(f'{H}/plug/plug.kicad_pcb').FindFootprintByReference('J1'); pin,_=net('plug'); o=''
    Q=[(p.GetNumber(),p.GetPosition().x/1e6,p.GetPosition().y/1e6) for p in f.Pads()]; assert len(Q)==68
    cx=(min(q[1] for q in Q)+max(q[1] for q in Q))/2; cy=(min(q[2] for q in Q)+max(q[2] for q in Q))/2
    # unused pads carry no number in the footprint: number all 68 by place, counter-clockwise from the middle of the left side, and check the rest
    L=sorted([q for q in Q if abs(q[1]-cx)>abs(q[2]-cy) and q[1]<cx],key=lambda q:q[2]); R=sorted([q for q in Q if abs(q[1]-cx)>abs(q[2]-cy) and q[1]>cx],key=lambda q:-q[2])
    F=sorted([q for q in Q if abs(q[1]-cx)<abs(q[2]-cy) and q[2]>cy],key=lambda q:q[1]); B=sorted([q for q in Q if abs(q[1]-cx)<abs(q[2]-cy) and q[2]<cy],key=lambda q:-q[1])
    ring=L[8:]+F+R+B+L[:8]; P={str(i+1):(q[1],q[2]) for i,q in enumerate(ring)}
    assert all(q[0] in('',str(i+1)) for i,q in enumerate(ring)),'pin numbering'
    o+=f'<rect x="{cx-9.6}" y="{cy-9.6}" width="19.2" height="19.2" fill="#f4f4f4" stroke="#999" stroke-width=".15"/>'
    for n,(x,y) in P.items():
        k=int(n); s=pin.get(('J1',n),''); un=not s or s.startswith('unconnected'); c='#e63946' if k==35 else '#333' if s=='GND' else '#ddd' if un else '#8ecae6'
        o+=f'<circle cx="{x}" cy="{y}" r=".5" fill="{c}" stroke="#333" stroke-width=".1"/>'
        dx,dy=x-cx,y-cy; lab='CoCo +5 V' if k==35 else '' if un else s.replace('RW','R/W').replace('~{','/').replace('}','')
        if abs(dx)>abs(dy): e=1 if dx>0 else -1; o+=T(x+e*1.1,y+.33,f'{n} {lab}' if e>0 else f'{lab} {n}',.95,'#c00' if k==35 else '#111','start' if e>0 else 'end')
        else: e=1 if dy>0 else -1; o+=T(x+.33,y+e*1.1+(0 if e<0 else 0),f'{n} {lab}' if e<0 else f'{lab} {n}',.95,a='start' if e<0 else 'end',r=-90)
    o+=T(cx,cy-3,'Socket board, seen from ABOVE',1.0,w='bold')+T(cx,cy-1.2,'number = GIME pin',.95)+T(cx,cy+3,'blue: signal   black: ground   grey: unused',.72)+T(cx,cy+4.6,'red: the socket has the CoCo\'s +5 V here',.72)+T(cx,cy+8.4,'front of computer',1.2,'#555')+T(cx,cy-7.6,'rear',1.2,'#555')
    svg('build-plug-pins.png',cx-19,cy-19,40,38,o,28)
def tables():
    pm,nm=net('main'); pp,np_=net('plug')
    J={q:n for (r,q),n in pp.items() if r=='J1'}
    print('| GIME pin | Signal | Carrier point |\n|---|---|---|')
    for q in sorted(J,key=int):
        s=J[q]
        if s.startswith('unconnected') or s=='GND': continue
        w=[f'{r} pin {n}' for r,n in nm.get(s,[]) if r[0]=='U']
        if s.startswith('D') and not w: w=[f'{r} (33 ohm to U4 pin {nm["DX"+s[1:]][1][1] if nm["DX"+s[1:]][1][0]=="U4" else nm["DX"+s[1:]][0][1]})' for r,n in nm[s] if r[0]=='R']
        zs=[z for z in J if J[z]==s and z!=q]
        print(f'| {q} | {s.replace("RW","R/W").replace("~{","/").replace("}","")} | '+(', '.join(w) if not zs else f'joined to pin {zs[0]} on the board; no cable')+' |')
if __name__=='__main__':
    carrier(); plug(); tables(); sys.stdout.flush(); os._exit(0)
