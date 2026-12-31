# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""route.out -> tracks, vias, pours, silkscreen; writes gime_tang.kicad_pcb in place."""
import pcbnew,json,sys,os
MM=pcbnew.FromMM; W=lambda x,y: pcbnew.VECTOR2I(MM(100+x),MM(100+y))
b=pcbnew.LoadBoard('gime_tang.kicad_pcb'); names=json.load(open('build/route.names')); N=b.GetNetsByName(); LY=[pcbnew.F_Cu,pcbnew.B_Cu,b.GetLayerID('In2.Cu')]
b.SetLayerType(LY[2],pcbnew.LT_MIXED)
ds=b.GetDesignSettings(); nc=ds.m_NetSettings.GetDefaultNetclass(); nc.SetClearance(MM(.2)); nc.SetTrackWidth(MM(.2)); nc.SetViaDiameter(MM(.6)); nc.SetViaDrill(MM(.3))
seen=set()
for l in open(sys.argv[1]):
    q=l.split(); net=N[names[int(q[1])]]
    if tuple(q) in seen: continue
    seen.add(tuple(q))
    if q[0]=='T':
        t=pcbnew.PCB_TRACK(b); t.SetLayer(LY[int(q[2])]); t.SetStart(W(float(q[3]),float(q[4]))); t.SetEnd(W(float(q[5]),float(q[6]))); t.SetWidth(MM(float(q[7]))); t.SetNet(net); b.Add(t)
    else:
        v=pcbnew.PCB_VIA(b); v.SetPosition(W(float(q[2]),float(q[3]))); v.SetWidth(MM(.6)); v.SetDrill(MM(.3)); v.SetNet(net); b.Add(v)
def zone(layer,net,pr):
    z=pcbnew.ZONE(b); z.SetLayer(layer); z.SetNet(N[net]); z.SetLocalClearance(MM(.2)); z.SetMinThickness(MM(.2)); z.SetAssignedPriority(pr); z.SetThermalReliefGap(MM(.2)); z.SetThermalReliefSpokeWidth(MM(.25)); z.SetIslandRemovalMode(pcbnew.ISLAND_REMOVAL_MODE_ALWAYS)
    o=z.Outline(); o.NewOutline()
    for x,y in((-17.1,-16.7),(17.1,-16.7),(17.1,39.3),(-17.1,39.3)): o.Append(MM(100+x),MM(100+y))
    b.Add(z)
g=[n for n in names if n.strip('/')=='GND'][0]; p=[n for n in names if n.strip('/')=='+3V3'][0]
zone(b.GetLayerID('In1.Cu'),g,0); zone(LY[2],p,0); zone(pcbnew.F_Cu,g,0); zone(pcbnew.B_Cu,g,0)
def txt(s,x,y,l,sz=1.0,rot=0):
    t=pcbnew.PCB_TEXT(b); t.SetText(s); t.SetPosition(W(x,y)); t.SetLayer(l); t.SetTextSize(pcbnew.VECTOR2I(MM(sz),MM(sz))); t.SetTextThickness(MM(sz*.15)); t.SetTextAngleDegrees(rot)
    if l==pcbnew.B_SilkS: t.SetMirrored(True)
    b.Add(t)
txt('GIME-TANG Rev A DRAFT',0,-2,pcbnew.B_SilkS,1.0); txt('coco-workshop 2026-12-08',0,0,pcbnew.B_SilkS,.9); txt('pin 1',-8.8,0.0 if 0 else 2.2,pcbnew.B_SilkS,.8)
txt('HDMI',0,-15.5,pcbnew.F_SilkS,1.0); txt('USB',4.5,37.5,pcbnew.F_SilkS,1.0)
for f in b.GetFootprints():
    f.Reference().SetVisible(False)
    for g_ in list(f.GraphicalItems()):
        pass
txt('5V',11.6,38.0 if 0 else 37.9,pcbnew.F_SilkS,.8)
pcbnew.ZONE_FILLER(b).Fill(b.Zones()); b.Save('gime_tang.kicad_pcb'); os._exit(0)
