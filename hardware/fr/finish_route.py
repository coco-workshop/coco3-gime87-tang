#!/usr/bin/python3
# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""After routing: drop router duplicates of pre-routed pieces and dangling ends, then GND pours on
both outer layers and a fill. python3 finish_route.py routed.kicad_pcb out.kicad_pcb
Each clean-up pass runs in its own process: pcbnew's Python proxies go stale after removals."""
import sys, os
import pcbnew
mm = pcbnew.FromMM
src, dst = sys.argv[1], sys.argv[2]
phase = sys.argv[3] if len(sys.argv) > 3 else 'dup'
b = pcbnew.LoadBoard(src)

def again(next_phase):
    b.Save(dst)
    os.execv(sys.executable, [sys.executable, sys.argv[0], dst, dst, next_phase])

def on_line(o, q, tol=2000):
    """q lies on o's centre line (within tol nm), between its ends."""
    ax, ay, bx, by = o.GetStart().x, o.GetStart().y, o.GetEnd().x, o.GetEnd().y
    dx, dy = bx - ax, by - ay; L2 = dx * dx + dy * dy
    if L2 == 0:
        return False
    u = ((q.x - ax) * dx + (q.y - ay) * dy) / L2
    if u < -1e-6 or u > 1 + 1e-6:
        return False
    px, py = ax + u * dx, ay + u * dy
    return (q.x - px) ** 2 + (q.y - py) ** 2 <= tol * tol

if phase == 'dup':
    # pieces lying wholly on another track of the same net and layer (router copies of fixed stubs)
    segs = [t for t in b.GetTracks() if t.Type() != pcbnew.PCB_VIA_T]
    gone = []
    for i, t in enumerate(segs):
        for j, o in enumerate(segs):
            if i == j or j in gone or o.GetNetname() != t.GetNetname() or o.GetLayer() != t.GetLayer():
                continue
            if (o.GetLength() > t.GetLength() or (o.GetLength() == t.GetLength() and j < i)) \
                    and on_line(o, t.GetStart()) and on_line(o, t.GetEnd()):
                gone.append(i); break
    for i in gone:
        b.Remove(segs[i])
    print('removed duplicate pieces:', len(gone))
    again('dangle')

if phase == 'dangle':
    snap = list(b.GetTracks())
    pads = [(p, p.GetNetname()) for fp in b.GetFootprints() for p in fp.Pads()]
    def touches(k, t, q):
        n, lay = t.GetNetname(), t.GetLayer()
        if any(pn == n and p.IsOnLayer(lay) and p.HitTest(q) for p, pn in pads):
            return True
        for j, o in enumerate(snap):
            if j == k or o.GetNetname() != n:
                continue
            if o.Type() == pcbnew.PCB_VIA_T:
                if (o.GetPosition() - q).EuclideanNorm() <= o.GetWidth() // 2:
                    return True
            elif o.GetLayer() == lay and ((o.GetStart() - q).EuclideanNorm() <= 2000 or (o.GetEnd() - q).EuclideanNorm() <= 2000 or on_line(o, q)):
                return True
        return False
    dead = [t for k, t in enumerate(snap) if t.Type() != pcbnew.PCB_VIA_T
            and not (touches(k, t, t.GetStart()) and touches(k, t, t.GetEnd()))]
    print('removed dangling segments:', len(dead))
    for t in dead:
        b.Remove(t)
    again('dangle' if dead else 'pours')

# phase 'pours'
outline = [((d.GetStart().x, d.GetStart().y), (d.GetEnd().x, d.GetEnd().y)) for d in b.GetDrawings()
           if d.GetLayer() == pcbnew.Edge_Cuts and d.GetShape() == pcbnew.SHAPE_T_SEGMENT]   # outline only, not the socket boards' screw hole
pts = [outline[0][0], outline[0][1]]; rest = outline[1:]
while rest:
    n = next(e for e in rest if pts[-1] in e); rest.remove(n); pts.append(n[1] if n[0] == pts[-1] else n[0])
gnd = b.FindNet(os.environ.get('GND_NET', 'GND'))   # GIME-TANG: '/GND'
for layer in (pcbnew.F_Cu, pcbnew.B_Cu):
    z = pcbnew.ZONE(b); z.SetLayer(layer); z.SetNet(gnd)
    z.SetLocalClearance(mm(0.2)); z.SetMinThickness(mm(0.2))
    z.SetPadConnection(pcbnew.ZONE_CONNECTION_FULL)     # outer pours solid: thermals starve on the crowded header pins
    #                                                     (the inner planes, make_pcb.py, use thermal spokes on through-hole pads)
    z.SetIslandRemovalMode(pcbnew.ISLAND_REMOVAL_MODE_ALWAYS)
    ol = z.Outline(); ol.NewOutline()
    for x, y in pts[:-1]:
        ol.Append(x, y)
    b.Add(z)
pcbnew.ZONE_FILLER(b).Fill(b.Zones())
b.Save(dst)
os._exit(0)
