# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""gen_pcb.py main|plug|plugdbg [routes]: places the board; with a routes file, also adds tracks, pours and silkscreen. KiCad 10."""
import pcbnew,json,os,sys,xml.etree.ElementTree as ET
from layout import *
B=sys.argv[1]; routes=sys.argv[2] if len(sys.argv)>2 else None
OX,OY=(180,150) if B=='main' else (100,100); MM=pcbnew.FromMM; W=lambda x,y: pcbnew.VECTOR2I(MM(round(OX+x,4)),MM(round(OY+y,4)))
FP='/usr/share/kicad/footprints'; root=ET.parse(f'{B}/n.xml').getroot(); pl=json.load(open('place.json')); OUT=MAIN if B=='main' else PLUGD if B=='plugdbg' else PLUG
b=pcbnew.CreateEmptyBoard(); b.SetCopperLayerCount(4 if B=='main' and not os.environ.get('TWO') or B=='plugdbg' else 2)   # plugdbg: 4 layers (owner 2026-12-21)
ds=b.GetDesignSettings(); ds.m_CopperEdgeClearance=MM(.4)
nc=ds.m_NetSettings.GetDefaultNetclass(); nc.SetClearance(MM(.15)); nc.SetTrackWidth(MM(.2)); nc.SetViaDiameter(MM(.6)); nc.SetViaDrill(MM(.3))
nets={}; pn={}
for n in root.find('nets'):
    ni=pcbnew.NETINFO_ITEM(b,n.get('name')); b.Add(ni); nets[n.get('name')]=ni
    for x in n: pn[(x.get('ref'),x.get('pin'))]=ni
# ref -> position of pad 1 (or the footprint origin), rotation
if B=='main':
    P={'U1':(*TANG,0),'J3':(*J3M,90),'J4':(*J4M,90),'J5':(*J5,90),'J6':(*J6,180),'J7':(*J7,180),'D1':(-100.5,-29.5,0),'C1':(-82,-24.6,0),'C2':(-76.5,-24.6,0),'C8':(-45.0,-53.2,0)}   # tall capacitors kept out of the Tang's USB plug path; C8 (3.3 V reservoir) beside U2 since 2026-12-19 (review m2: it stood under the USB-C cable)
    for u,(x,y,r) in pl['U'].items(): P[u]=(*dip((x,y),r,1),r)
    for k,(x,y,f) in pl['R'].items():
        h=1.27 if int(k[1:])<=8 else 5.08; P[k]=(x+h if f else x-h,y,180 if f else 0)
    for q,(x,y) in QPOS.items(): P[q]=(x-2.54,y,0) if q in QH else (x,y-2.54,270)
    P['U7']=(*U7PIN1,180)
    for k,(x,y) in SPOTL.items(): P[k]=(x,y,90)
    for k,x in SPOTS.items(): P[k]=(x,-25.06,90)
    P['R29']=(-100,-26.5,0); P['R30']=(-100,-24.0,0)   # HSYNC, VSYNC series; lying low under the Tang's USB plug path
    for c,u in(('C3','U2'),('C4','U3'),('C5','U4'),('C6','U5'),('C7','U6')):
        x,y,r=pl['U'][u]; px,py=dip((x,y),r,20); left=x<-95
        cx=x+5.75 if r==0 else x-5.75
        P[c]=(cx,py,270 if r==0 else 90)   # pad 1 (supply) level with pin 20
else: P={'J1':(0,0,0),'J3':(*J3P,180),'J4':(*J4P,180),'J8':J8D}   # J8: debug socket board only
for c in root.find('components'):
    ref=c.get('ref'); lib,name=c.find('footprint').text.split(':')
    f=pcbnew.FootprintLoad('GT.pretty' if lib=='GT' else f'{FP}/{lib}.pretty',name); f.SetFPID(pcbnew.LIB_ID(lib,name)); f.SetReference(ref); f.SetValue(c.find('value').text); b.Add(f)
    f.SetPath(pcbnew.KIID_PATH('/'+c.find('tstamps').text)); x,y,r=P[ref]; f.SetPosition(W(x,y)); f.SetOrientationDegrees(r)
    for p in f.Pads():
        if (ref,p.GetNumber()) in pn: p.SetNet(pn[(ref,p.GetNumber())])
        if B=='plugdbg' and (ref,p.GetNumber())==('J1','35'): p.SetLocalClearance(MM(.25))   # +5V: 0.26 mm to the pads beside it; 0.30 (net class) everywhere else
    t=f.Reference(); t.SetTextSize(pcbnew.VECTOR2I(MM(.8),MM(.8))); t.SetTextThickness(MM(.15)); f.Value().SetVisible(False)
    k=ref[0]; n=int(ref[1:]); c=f.GetBoundingBox(False).GetCenter(); at=None
    if k=='R' and ref in SPOTS: at=(c.x,int(W(0,-28.95).y))
    elif k=='U' and n>1 or k=='R' and (8<n<31 or n in(32,33)) or ref=='D1': at=(c.x,c.y)
    elif k=='R': at=(min(p.GetPosition().x for p in f.Pads())-MM(1.9),c.y) if n<=8 else (int(W(-51.9,0).x),c.y)   # R1-R8: left of their pads
    elif k=='Q': p2=f.FindPadByNumber('2').GetPosition(); at=(p2.x,p2.y-MM(1.6)) if ref in QH else (p2.x,p2.y+MM(4.1))
    elif ref=='C8': at=(c.x,c.y+MM(3.5))   # below its circle: the pads are too close for a label between them
    elif ref=='C9': at=(c.x,c.y)
    elif k=='C' and n in(1,2): at=(c.x,int(W(0,-21.35).y))
    elif k=='C': p1,p2=[f.FindPadByNumber(q).GetPosition() for q in'12']; at=(p2.x,p2.y+(MM(1.7) if p2.y>p1.y else -MM(1.7)))
    else: t.SetVisible(False)
    if ref=='R28': at=(c.x,c.y+MM(2.1))   # clear of the two vias under it
    if ref=='R19': at=(c.x-MM(1.3),c.y)   # and one under its 9
    if at: t.SetPosition(pcbnew.VECTOR2I(*at)); t.SetTextAngleDegrees(90 if k=='U' else 0); t.SetKeepUpright(True)
    if ref=='D1':   # its 'K' marks sit on the Tang outline's USB-C end line (review M2): put them left of the cathode pad
        k1=f.FindPadByNumber('1').GetPosition()
        for gi in f.GraphicalItems():
            if gi.GetClass()=='PCB_TEXT' and gi.GetText()=='K': gi.SetPosition(pcbnew.VECTOR2I(k1.x-MM(2.0),k1.y))
    if ref in('J5','J6','J7','U1') or k=='R':   # R: bodies touch, the name alone is clearer
        for gi in list(f.GraphicalItems()):
            if gi.GetLayer()==pcbnew.F_SilkS: f.Delete(gi)
    if B=='main' and ref=='J3':   # its rear outline edge runs past the board edge beside the notch: stop it 0.4 mm inside
        for gi in f.GraphicalItems():
            if gi.GetLayer()==pcbnew.F_SilkS and gi.GetShape()==pcbnew.SHAPE_T_SEGMENT:
                for get,put in((gi.GetStart,gi.SetStart),(gi.GetEnd,gi.SetEnd)):
                    p=get()
                    if p.y<W(0,-46.1).y and p.x>W(-38.6,0).x: put(pcbnew.VECTOR2I(W(-38.6,0).x,p.y))
    if B!='main' and ref=='J3':   # its side lines run past the rear edge and the cut corner: stop them inside
        for gi in f.GraphicalItems():
            if gi.GetLayer()==pcbnew.F_SilkS and gi.GetShape()==pcbnew.SHAPE_T_SEGMENT:
                for get,put in((gi.GetStart,gi.SetStart),(gi.GetEnd,gi.SetEnd)):
                    p=get()
                    if p.y<W(0,-18.6).y: put(pcbnew.VECTOR2I(p.x,W(0,-18.6).y))
    if ref=='U5':   # its bottom outline edge would sit on the labels of R24-R27 (U3 and U4 moved up one pin 2026-12-19, review m1: full outlines)
        yb=max(gi.GetBoundingBox().GetBottom() for gi in f.GraphicalItems() if gi.GetLayer()==pcbnew.F_SilkS)
        for gi in list(f.GraphicalItems()):
            if gi.GetLayer()!=pcbnew.F_SilkS: continue
            if gi.GetBoundingBox().GetTop()>yb-MM(.2): f.Delete(gi)
            elif gi.GetBoundingBox().GetBottom()>yb-MM(.2) and gi.GetShape()==pcbnew.SHAPE_T_SEGMENT:   # sides stop short of it
                for get,put in((gi.GetStart,gi.SetStart),(gi.GetEnd,gi.SetEnd)):
                    p=get()
                    if p.y>yb-MM(.2): put(pcbnew.VECTOR2I(p.x,yb-MM(.3)))
for a,c in zip(OUT,OUT[1:]+OUT[:1]):
    s=pcbnew.PCB_SHAPE(b,pcbnew.SHAPE_T_SEGMENT); s.SetStart(W(*a)); s.SetEnd(W(*c)); s.SetLayer(pcbnew.Edge_Cuts); s.SetWidth(MM(.1)); b.Add(s)
names=sorted(nets); nid={n:i for i,n in enumerate(names)}; pads=[]
for f in b.GetFootprints():
    for p in f.Pads():
        q=p.GetBoundingBox(); pads.append((nid.get(p.GetNetname(),-9),2,*[round(v/1e6-o,4) for v,o in((q.GetLeft(),OX),(q.GetTop(),OY),(q.GetRight(),OX),(q.GetBottom(),OY))]))
xs=[p[0] for p in OUT]; ys=[p[1] for p in OUT]; X1,Y1,X2,Y2=min(xs),min(ys),max(xs),max(ys)
def inside(x,y):
    r=False
    for (a,c),(d,e) in zip(OUT,OUT[1:]+OUT[:1]):
        if (c>y)!=(e>y) and x<(d-a)*(y-c)/(e-c)+a: r=not r
    return r
ny=int((Y2-Y1)/.2); nx=int((X2-X1)/.2)   # everything outside the outline is a keep-out for the router
for k in range(ny):
    y=Y1+.1+k*.2; run=None
    for m in range(nx+1):
        x=X1+.1+m*.2; o=m<nx and not inside(x,y)
        if o and run is None: run=x
        if not o and run is not None: pads.append((-9,2,round(run-.4,3),round(y-.4,3),round(x-.2+.4,3),round(y+.4,3))); run=None
KEY_SCREW=(0.0,0.0)   # plug board: key block screw hole at the plug centre (review M1, 2026-12-20)
if B!='main': pads.append((-9,2,KEY_SCREW[0]-2.0,KEY_SCREW[1]-2.0,KEY_SCREW[0]+2.0,KEY_SCREW[1]+2.0))   # router keep-out round the hole
if B!='main': pads.append((-9,2,KEY_PEG[0]-1.5,KEY_PEG[1]-1.5,KEY_PEG[0]+1.5,KEY_PEG[1]+1.5))   # and the peg hole (added 2026-12-23, after the saved routes)
if B!='main':   # both copper layers kept clear of a circle round the hole the size of the 7.0 mm printed washer under the
    for hx,hy in ((3.6,1.5),(1.5,3.6),(3.0,2.5),(2.5,3.0)):   # screw head (boxes round a 3.6 mm radius; the router adds its own track clearance)
        pads.append((-9,2,KEY_SCREW[0]-hx,KEY_SCREW[1]-hy,KEY_SCREW[0]+hx,KEY_SCREW[1]+hy))
L2=B!='main' or bool(os.environ.get('TWO')); PLANE=set() if L2 else {'/GND','/+3V3'}; SKIP={'/GND'} if L2 and B=='main' else set(); WIDE={'/+5V','/TANG_5V'}|({'/+3V3'} if L2 else set())
os.makedirs('build',exist_ok=True)
with open(f'build/{B}.in','w') as o:
    o.write(f'{X1} {Y1} {X2} {Y2}\n{len(names)}\n'+''.join(f'{int(n in WIDE)} {int(n in PLANE or n in SKIP)} {n.replace(" ","_")}\n' for n in names)+f'{len(pads)}\n'+''.join(' '.join(map(str,q))+'\n' for q in pads))
def txt(s,x,y,l=pcbnew.F_SilkS,sz=1.0,rot=0):
    t=pcbnew.PCB_TEXT(b); t.SetText(s); t.SetPosition(W(x,y)); t.SetLayer(l); t.SetTextSize(pcbnew.VECTOR2I(MM(sz),MM(sz))); t.SetTextThickness(MM(max(.15,sz*.15))); t.SetTextAngleDegrees(rot); t.SetMirrored(l==pcbnew.B_SilkS); b.Add(t)
def npth(ref,c,d):   # a drilled, unplated hole (2026-12-28; until then a cut-out in the outline, which a board house mills, +-0.2 mm)
    f=pcbnew.FOOTPRINT(b); f.SetReference(ref); f.Reference().SetVisible(False); f.Value().SetVisible(False); f.SetAttributes(pcbnew.FP_BOARD_ONLY|pcbnew.FP_EXCLUDE_FROM_BOM|pcbnew.FP_EXCLUDE_FROM_POS_FILES)
    p=pcbnew.PAD(f); p.SetAttribute(pcbnew.PAD_ATTRIB_NPTH); p.SetShape(pcbnew.PAD_SHAPE_CIRCLE); p.SetSize(pcbnew.VECTOR2I(MM(d),MM(d))); p.SetDrillSize(pcbnew.VECTOR2I(MM(d),MM(d))); p.SetLayerSet(pcbnew.PAD.UnplatedHoleMask()); p.SetLocalClearance(MM(.4)); f.Add(p); f.SetPosition(W(*c)); b.Add(f)
if routes:
    LY=[pcbnew.F_Cu,pcbnew.B_Cu,pcbnew.In2_Cu]   # 2 = In2: the debug socket board's inner signal layer
    for l in open(routes):
        q=l.split(); net=nets[q[1]]
        if q[0]=='T':
            t=pcbnew.PCB_TRACK(b); t.SetLayer(LY[int(q[2])]); t.SetStart(W(float(q[3]),float(q[4]))); t.SetEnd(W(float(q[5]),float(q[6]))); t.SetWidth(MM(float(q[7])))
        else: t=pcbnew.PCB_VIA(b); t.SetPosition(W(float(q[2]),float(q[3]))); t.SetWidth(MM(.6)); t.SetDrill(MM(.3))
        t.SetNet(net); b.Add(t)
    def zone(layer,net):
        z=pcbnew.ZONE(b); z.SetLayer(layer); z.SetNet(nets[net]); z.SetLocalClearance(MM(.25)); z.SetMinThickness(MM(.25)); z.SetThermalReliefGap(MM(.25)); z.SetThermalReliefSpokeWidth(MM(.4)); z.SetIslandRemovalMode(pcbnew.ISLAND_REMOVAL_MODE_ALWAYS)
        o=z.Outline(); o.NewOutline(); [o.Append(MM(OX+x),MM(OY+y)) for x,y in OUT]; b.Add(z)
    if not os.environ.get('PRE'): [zone(l,'/GND') for l in LY[:2]]   # outer pours only   # PRE: board for Freerouting (outer pours added after routing)
    if B=='main' and not os.environ.get('TWO'): zone(b.GetLayerID('In1.Cu'),'/GND'); zone(b.GetLayerID('In2.Cu'),'/+3V3')
    if B=='plugdbg': zone(b.GetLayerID('In1.Cu'),'/GND')   # solid ground plane; In2 carries tracks
    if B=='main':
        txt('GIME-TANG main  Rev A  2026-12-28',TANG[0]+1.5,-65.5,pcbnew.B_SilkS,1.0,90); txt('coco-workshop',-59.4,-41,pcbnew.B_SilkS,1.0,90)   # in the strips free of pads
        tx,ty=TANG   # flow layout (2026-12-09): the Tang's long axis is front-to-back, HDMI at the rear edge
        txt('^ TANG HDMI END ^',tx+2.0,-85.15,sz=.8); txt('TANG USB-C END',tx,-31.55,sz=.8); txt('TANG NANO 20K (U1)',-85.07,ty-10,sz=.8,rot=90); txt('1',tx+10.16,-32.9,sz=.8)
        txt('J4',-47.8,-36.3,sz=.9,rot=90); txt('J3',-37.2,-36.3,sz=.9,rot=90); txt('REMOVE THE GIME FIRST',-59.4,-39.2,sz=1.0,rot=90)
        txt('J5 to CN4',-50.0,-22.9,pcbnew.B_SilkS,1.0); txt('J6 to CN5',-108.6,-27.8,sz=.8,rot=90); txt('J7 to CN6',-101.6,-70.5,pcbnew.B_SilkS,1.0,90); txt('J5 J6 J7: fit pins from below',-75.5,-22.6,pcbnew.B_SilkS,1.0)
        # Tang outline, full (review M2, 2026-12-19): both long edges and the USB-C end (Sipeed v3921 drawing: 22.55 mm wide,
        # USB-C end 2.61 mm past pin 1's row). The HDMI end overhangs the board's rear edge: the lines stop 0.5 mm inside it.
        # The left long edge is 0.27 mm inside the board's own left edge (2026-12-27), which marks it: not drawn.
        hw=11.275; ue=ty+24.13+2.61
        for a,c in(((tx+hw,-85.5),(tx+hw,ue)),((tx-hw,ue),(tx+hw,ue))):
            s=pcbnew.PCB_SHAPE(b,pcbnew.SHAPE_T_SEGMENT); s.SetStart(W(*a)); s.SetEnd(W(*c)); s.SetLayer(pcbnew.F_SilkS); s.SetWidth(MM(.2)); b.Add(s)
        d=pcbnew.PCB_SHAPE(b,pcbnew.SHAPE_T_CIRCLE); d.SetCenter(W(tx+8.5,-32.9)); d.SetEnd(W(tx+8.5+.4,-32.9)); d.SetFilled(True); d.SetLayer(pcbnew.F_SilkS); d.SetWidth(MM(.1)); b.Add(d)   # pin-1 dot: match a dot on the Tang
    elif B=='plugdbg':   # debug socket board: lettering placed as on the plug board, J8 by its header
        txt('GIME-TANG debug',0,-7.4,sz=1.2); txt('Rev A 2026-12-28',0,-5.6,sz=1.0); txt('coco-workshop',0,-4.3,sz=1.0)
        txt('pin1',-9.75,0,sz=.8); txt('pins on the underside',0,4.4,sz=1.0); txt('REMOVE THE GIME FIRST',0,6.1,sz=1.0); txt('v front of computer v',0,9.4,sz=1.0); txt('J3',10.4,-15,sz=1.0); txt('J4',10.0,16,sz=1.0)
        txt('J8',-17.77,19.07,sz=1.0)   # name only, at the header's pin 1 end; the pin table is in docs/BOARDS.md (owner 2026-12-23)
        npth('H1',KEY_SCREW,3.2); npth('H2',KEY_PEG,KEY_PEG_HOLE)   # screw hole, key block peg hole
    else:
        txt('GIME-TANG plug',0,-7.4,sz=1.2); txt('Rev A 2026-12-28',0,-5.6,sz=1.0); txt('coco-workshop',0,-4.3,sz=1.0)   # above and below the key block screw (2026-12-20), clear of its 7.0 mm washer
        txt('pin1',-9.75,0,sz=.8); txt('pins on the underside',0,4.4,sz=1.0); txt('REMOVE THE GIME FIRST',0,6.1,sz=1.0); txt('v front of computer v',0,9.4,sz=1.0); txt('J3',10.4,-15,sz=1.0); txt('J4',10.0,16,sz=1.0)
        # Key block screw (review M1, 2026-12-20): 3.2 mm hole for an M3 screw from the top into a heat-set insert in the
        # printed key block under the board, at the plug centre; the router keeps both layers clear of a washer-sized circle.
        npth('H1',KEY_SCREW,3.2); npth('H2',KEY_PEG,KEY_PEG_HOLE)   # screw hole, key block peg hole
if os.environ.get('PRE') and B!='main':   # Freerouting input only: the washer keep-out as a rule area on both copper layers
    import math                             # (our own router gets it as keep-out pads above; 2026-12-21)
    z=pcbnew.ZONE(b); z.SetIsRuleArea(True); z.SetDoNotAllowTracks(True); z.SetDoNotAllowVias(True); z.SetDoNotAllowPads(False); z.SetDoNotAllowZoneFills(False)
    ls=pcbnew.LSET(); ls.AddLayer(pcbnew.F_Cu); ls.AddLayer(pcbnew.B_Cu)
    if B=='plugdbg': ls.AddLayer(pcbnew.In2_Cu)
    z.SetLayerSet(ls)
    o=z.Outline(); o.NewOutline(); r=3.8/math.cos(math.pi/16)
    for k in range(16): o.Append(MM(OX+KEY_SCREW[0]+r*math.cos(2*math.pi*k/16)),MM(OY+KEY_SCREW[1]+r*math.sin(2*math.pi*k/16)))
    o.NewOutline(); r=(KEY_PEG_HOLE/2+.25)/math.cos(math.pi/16)   # and the peg hole
    for k in range(16): o.Append(MM(OX+KEY_PEG[0]+r*math.cos(2*math.pi*k/16)),MM(OY+KEY_PEG[1]+r*math.sin(2*math.pi*k/16)))
    b.Add(z)
json.dump(names,open(f'build/{B}.names','w')); b.BuildConnectivity(); b.Save(f'{B}/{B}.kicad_pcb')
if routes: b=pcbnew.LoadBoard(f'{B}/{B}.kicad_pcb'); pcbnew.ZONE_FILLER(b).Fill(b.Zones()); b.Save(f'{B}/{B}.kicad_pcb')
os._exit(0)
