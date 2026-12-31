#!/usr/bin/env python3
# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Stand-in for the socket board, to print: tries the whole plug (68 pins, key block, screw) in a GIME socket before any
board is ordered (BRINGUP step 3). Same outline, 1.6 mm thickness, plug hole positions and screw hole as the socket board
(layout.py), no copper. For fit only: never power the computer with it fitted.

The strips are not soldered: the key block's ledge, pulled up by the screw, clamps them against the plate.
Coordinates as gen_key.py: +x right, +y to the REAR, z = 0 the board's underside. The STL lies top face down, as it prints.
Run: python3 gen_plate.py  (writes plug_plate.stl)
"""
import os, sys, numpy as np, trimesh
from shapely.geometry import Point, Polygon
from shapely.ops import unary_union
from matplotlib.textpath import TextPath
from matplotlib.font_manager import FontProperties
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.dirname(HERE))
from layout import plug, PLUG, KEY_PEG, KEY_PEG_HOLE
from gen_key import BUMP_AT, BUMP_HOLE, ROW, INS_W

T = 1.6                 # board thickness
HOLE = 0.90             # the board's are 0.70, drilled; printed holes come out smaller: at 0.75 the tails (0.57 corner to corner)
                        # did not go in (owner, 2026-12-23)
LEAD, LEAD_D = 1.02, 0.2   # wider mouth on both faces: where the tails go in, and where the first layer spreads on the bed
SCREW = 3.4
ENGRAVE = 0.4
PEG_D, PEG_L = 3.6, 2.5  # pegs into the key block's four 4 mm holes, to hold it square (owner's idea 2026-12-23). The
                        # socket's bumps come up 0.8 mm from the other end of the 9 mm holes: no contact

def prism(p, z0, z1):
    m = trimesh.creation.extrude_polygon(p, z1 - z0); m.apply_translation((0, 0, z0)); return m

def text(s, x, y, size):
    out = None
    for q in TextPath((0, 0), s, size=size, prop=FontProperties(family='DejaVu Sans', weight='bold')).to_polygons():
        q = Polygon(q).buffer(0); out = q if out is None else out.symmetric_difference(q)
    b = out.bounds
    from shapely.affinity import translate
    return translate(out, x - (b[0] + b[2]) / 2, y - (b[1] + b[3]) / 2)

if __name__ == '__main__':
    pos = {n: (plug(n)[0], -plug(n)[1]) for n in range(1, 69)}
    outline = Polygon([(x, -y) for x, y in PLUG])
    cuts = []
    for x, y in pos.values():
        cuts += [prism(Point(x, y).buffer(HOLE / 2, 12), -0.1, T + 0.1), prism(Point(x, y).buffer(LEAD / 2, 12), -0.1, LEAD_D),
                 prism(Point(x, y).buffer(LEAD / 2, 12), T - LEAD_D, T + 0.1)]
    cuts.append(prism(Point(0, 0).buffer(SCREW / 2, 48), -0.1, T + 0.1))
    cuts.append(prism(Point(KEY_PEG[0], -KEY_PEG[1]).buffer((KEY_PEG_HOLE + 0.2) / 2, 32), -0.1, T + 0.1))   # the key block's peg
    px, py = pos[1]
    marks = [text('REAR', -2.8, 16.6, 4), text('FIT TEST', 0, 6.5, 2.6), text('NO POWER', 0, -6.5, 2.6),
             Polygon([(px + 1.2, py), (px + 3.4, py + 1.3), (px + 3.4, py - 1.3)]), text('1', px + 4.8, py, 2.6)]
    for m in marks:
        for g in getattr(m, 'geoms', [m]): cuts.append(prism(g, T - ENGRAVE, T + 0.1))
    plate = trimesh.boolean.difference([prism(outline, 0, T), trimesh.boolean.union(cuts, engine='manifold')], engine='manifold')
    pegs = []
    for bx in (-BUMP_AT, BUMP_AT):
        for by in (-BUMP_AT, BUMP_AT):
            pegs.append(prism(Point(bx, by).buffer(PEG_D / 2, 32), -PEG_L + 0.4, 0.2))
            pegs += [prism(Point(bx, by).buffer(PEG_D / 2 - 0.1 * i, 32), -PEG_L + 0.4 - 0.1 * i, -PEG_L + 0.5 - 0.1 * i) for i in range(1, 5)]
    # A wall outside each strip holds the strips upright (on the real board solder does).
    W0, WT, WH, WL = ROW + INS_W / 2 + 0.02, 1.25, 2.0, 10.4    # inner face, thickness, height, half-length
    for a in range(4):
        for i in range(5):                                      # the last 0.4 mm eased outwards, so the strips slide in
            z0, z1, d = (-WH + 0.4, 0.2, 0) if i == 0 else (-WH + 0.4 - 0.1 * i, -WH + 0.5 - 0.1 * i, 0.1 * i)
            m = prism(Polygon([(W0 + d, -WL), (W0 + WT, -WL), (W0 + WT, WL), (W0 + d, WL)]), z0, z1)
            m.apply_transform(trimesh.transformations.rotation_matrix(np.pi / 2 * a, (0, 0, 1))); pegs.append(m)
    plate = trimesh.boolean.union([plate] + pegs, engine='manifold')
    out = plate.copy(); out.apply_transform(trimesh.transformations.rotation_matrix(np.pi, (0, 1, 0))); out.apply_translation((0, 0, T))
    out.export(os.path.join(HERE, 'plug_plate.stl')); plate.export(os.path.join(HERE, 'ctx_plate.stl'))
    print('plate', plate.extents.round(2), 'watertight', plate.is_watertight, 'bodies', plate.body_count, 'holes', (2 - plate.euler_number) // 2)
