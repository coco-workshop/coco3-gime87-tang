# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Builds gime_tang.kicad_pcb (placed, unrouted) from n.xml and place.json. Coordinates: mm from the GIME socket centre, +100."""
import pcbnew,json,os,sys,xml.etree.ElementTree as ET
MM=pcbnew.FromMM; V=lambda x,y: pcbnew.VECTOR2I(MM(100-y),MM(100+x+9))   # Tang frame -> board (turned 90 degrees)
WV=lambda x,y: pcbnew.VECTOR2I(MM(100+x),MM(100+y))
FP='/usr/share/kicad/footprints'
os.makedirs("build",exist_ok=True)
root=ET.parse('n.xml').getroot(); pl=json.load(open('place.json'))
b=pcbnew.CreateEmptyBoard(); b.SetCopperLayerCount(4)
for l in('In1.Cu','In2.Cu'): b.SetLayerType(b.GetLayerID(l),pcbnew.LT_POWER)
ds=b.GetDesignSettings(); ds.m_TrackMinWidth=MM(.15); ds.m_MinClearance=MM(.13); ds.m_ViasMinSize=MM(.5); ds.m_CopperEdgeClearance=MM(.3)
nc=ds.m_NetSettings.GetDefaultNetclass(); nc.SetClearance(MM(.2)); nc.SetTrackWidth(MM(.2)); nc.SetViaDiameter(MM(.6)); nc.SetViaDrill(MM(.3))
nets={}; pn={}
for n in root.find('nets'):
    ni=pcbnew.NETINFO_ITEM(b,n.get('name')); b.Add(ni); nets[n.get('name')]=ni
    for x in n: pn[(x.get('ref'),x.get('pin'))]=ni
P={'J1':(-9,0,0,'B'),'U1':(2.3,0,0,'F'),'Q1':(-7.6,-15.3,90,'F'),'Q2':(-3.8,-15.3,90,'F'),'Q3':(0,-15.3,90,'F'),
 'D1':(15.0,15.3,180,'F'),'C2':(21.4,15.3,0,'F'),'C1':(27.2,15.3,180,'F'),'J2':(28.9,-13.6,180,'F'),'C8':(14.5,10.5,0,'B'),'C6':(18.5,-8.4,0,'B')}
for u,(x,y,r) in pl['U'].items(): P[u]=(x,y,r,'B' if u=='U5' else 'F')
for r,(x,y,f) in pl['R'].items(): P[r]=(x,y,90 if f else 270,'F')   # 270: pad 1 up
# bypass capacitors beside pin 20 of each chip, in the gaps between the Tang-socket pads
inner=[x for n in range(1,41) for x,y in[((2.3+24.13-(n-1)*2.54),-1) if n<=20 else ((2.3-24.13+(n-21)*2.54),1)] if (n<=20 and n%2==0)]
for c,u in(('C3','U2'),('C4','U3'),('C5','U4'),('C7','U6')):
    x,y,r=pl['U'][u]; s=-1 if r==0 else 1; tx=x-s*4.65 if r==0 else x-4.65
    row=[2.3+24.13-(n-1)*2.54 for n in range(2,21,2)] if s<0 else [2.3-24.13+(n-1)*2.54 for n in range(2,21,2)]
    gaps=[(a+b_)/2 for a,b_ in zip(sorted(row),sorted(row)[1:])]
    P[c]=(min(gaps,key=lambda g:abs(g-tx)),s*7.64,0,'F')
if pl['U']['U5'][2]: P['C6']=(18.5,8.4,0,'B'); P['C8']=(14.5,-10.5,0,'B')
for c in root.find('components'):
    ref=c.get('ref'); lib,name=c.find('footprint').text.split(':')
    f=pcbnew.FootprintLoad('GT.pretty' if lib=='GT' else f'{FP}/{lib}.pretty',name)
    f.SetFPID(pcbnew.LIB_ID(lib,name)); f.SetReference(ref); f.SetValue(c.find('value').text); b.Add(f)
    f.SetPath(pcbnew.KIID_PATH('/'+c.find('tstamps').text))
    x,y,r,s=P[ref]
    f.SetPosition(V(0,0))
    if s=='B': f.Flip(f.GetPosition(),pcbnew.FLIP_DIRECTION_LEFT_RIGHT)
    f.SetOrientationDegrees(f.GetOrientationDegrees()+r); f.SetPosition(V(x,y))
    if ref!='J1': f.SetOrientationDegrees(f.GetOrientationDegrees()-90)
    for p in f.Pads():
        k=(ref,p.GetNumber())
        if k in pn: p.SetNet(pn[k])
    sz=.7; f.Reference().SetTextSize(pcbnew.VECTOR2I(MM(sz),MM(sz))); f.Reference().SetTextThickness(MM(.11)); f.Value().SetVisible(False)
X1,Y1,X2,Y2=-17.6,-17.2,17.6,39.8; r=1.0
def seg(a,c):
    s=pcbnew.PCB_SHAPE(b,pcbnew.SHAPE_T_SEGMENT); s.SetStart(WV(*a)); s.SetEnd(WV(*c)); s.SetLayer(pcbnew.Edge_Cuts); s.SetWidth(MM(.1)); b.Add(s)
def arc(a,m,c):
    s=pcbnew.PCB_SHAPE(b,pcbnew.SHAPE_T_ARC); s.SetArcGeometry(WV(*a),WV(*m),WV(*c)); s.SetLayer(pcbnew.Edge_Cuts); s.SetWidth(MM(.1)); b.Add(s)
k=r*(1-.70710678)
seg((X1+r,Y1),(X2-r,Y1));seg((X2,Y1+r),(X2,Y2-r));seg((X2-r,Y2),(X1+r,Y2));seg((X1,Y2-r),(X1,Y1+r))
arc((X1,Y1+r),(X1+k,Y1+k),(X1+r,Y1));arc((X2-r,Y1),(X2-k,Y1+k),(X2,Y1+r));arc((X2,Y2-r),(X2-k,Y2-k),(X2-r,Y2));arc((X1+r,Y2),(X1+k,Y2-k),(X1,Y2-r))
h=pcbnew.FootprintLoad(FP+'/MountingHole.pretty','MountingHole_2.2mm_M2'); h.SetFPID(pcbnew.LIB_ID('MountingHole','MountingHole_2.2mm_M2')); h.SetReference('H1'); h.Reference().SetVisible(False); h.Value().SetVisible(False); h.SetAttributes(h.GetAttributes()|pcbnew.FP_BOARD_ONLY|pcbnew.FP_EXCLUDE_FROM_BOM); b.Add(h); h.SetPosition(V(28.8,0))
b.BuildConnectivity(); b.Save('gime_tang.kicad_pcb')
# dump for the router
L=[]; names=sorted(nets); nid={n:i for i,n in enumerate(names)}
pads=[]
for f in b.GetFootprints():
    for p in f.Pads():
        bb=p.GetBoundingBox(); n=p.GetNetname(); th=p.GetAttribute()==pcbnew.PAD_ATTRIB_PTH
        g=lambda v:v/1e6-100
        pads.append((nid.get(n,-9),2 if th else (0 if p.IsOnLayer(pcbnew.F_Cu) else 1),g(bb.GetLeft()),g(bb.GetTop()),g(bb.GetRight()),g(bb.GetBottom())))
        if f.GetReference()=='J1' and p.GetNumber() in('1','10','35','68'): print(p.GetNumber(),n,g(p.GetPosition().x),g(p.GetPosition().y),p.IsOnLayer(pcbnew.B_Cu))
W={'+5V','TANG_5V'}
with open('build/route.in','w') as o:
    o.write(f'{X1} {Y1} {X2} {Y2}\n{len(names)}\n')
    for n in names: s=n.strip('/'); o.write(f'{1 if s in W else 0} {1 if s in("GND","+3V3") else 0} {n.replace(" ","_")}\n')
    o.write(f'{len(pads)}\n'+''.join(' '.join(map(str,q))+'\n' for q in pads))
json.dump(names,open('build/route.names','w'))
os._exit(0)
