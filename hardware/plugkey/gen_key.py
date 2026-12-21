#!/usr/bin/env python3
"""Socket-board key block (independent review M1, 2026-12-20; draft 3: pin grooves and screw fixing).

A printed block under the socket board, inside the four pin strips, shaped like the GIME's own body: three corners cut
off, the back-right corner square. In the GIME socket (Athena: Assmann A-CCS 068-G-T; stock CoCo 3: ITT Cannon) the
back-right corner is square and the other three hold a filled corner or a diagonal bar at about rim height, so the
block, like the GIME, only sits down one way.

Coordinates: mm, origin at the plug's centre on the socket board's underside, +x to the right and +y to the rear of
the computer (seen from above), z up (the block hangs below z = 0). Pin 1 is at the middle of the left side.

Figures and where they come from (M = measured by the owner 2026-12-20, D = data sheet, A = ASSUMED):
  socket depth, rim to cavity floor       4.90  M (Athena)
  GIME-Z block body at a corner           24.3  M; across its pins 25.0 M; corner face 1.83 M (edges rounded)
  GIME-Z pins below its header plastic    4.15  M
  pin rows                                12.30 from the centre, A until the test print (GIME-Z 25.0 agrees)
  TMS pins                                0.46 square  D (Samtec)
  TMS insulator height                    2.54  D (A = B + 2.54 + C in Samtec's lead-style chart)
  TMS insulator width                     2.54  A (not read from a drawing yet)
  TMS-117-01 post below the insulator     5.84  D (Samtec lead-style chart)
  pin grooves: plastic between the pins out to the row centre line, each pin held about half its thickness, with its
                inner face on the groove's back (as the owner's GIME-Z close-up shows: photo estimate, not a measurement)
  socket corner slots (back-left, front-right; owner 2026-12-20): 1.83 wide M, 2.5 long from where they start to
                their back wall M, reach the floor (seen); taken to start on the GIME-Z's cut face line (A)
  M3 heat-set insert                      4.0 hole, 4.0 long  A (part not chosen yet), sunk 0.5 below the bottom face
  screw                                   M3 x 10 button head (BHCS) from the board's top, on a printed washer, through the board's 3.2 mm hole
Run: python3 gen_key.py  (writes plug_key.stl, the print; plug_key_fit.stl, a 3.43 mm slice (2.5 mm below the rim) to try in the socket
     without the board; and context STLs for the preview)
"""
import os, numpy as np, trimesh
from shapely.geometry import Point, Polygon, box

HERE = os.path.dirname(os.path.abspath(__file__))
ROW = 12.30            # pin row centre from the plug centre (A)
PIN = 0.46             # TMS pin, square (D)
INS_H = 2.54           # TMS insulator height (D)
INS_W = 2.54           # TMS insulator width (A)
POST = 5.84            # TMS-117-01 post below the insulator (D)
TAIL = 3.05            # TMS tail (D)
BOARD = 1.6
DEPTH = 4.90           # socket rim to floor (M)
BUMP = 1.0             # the four standoff bumps on the socket floor ("just under 1 mm", owner 2026-12-20; A until measured)
BUMP_AT, BUMP_D = 6.3, 1.7   # their positions (+/-) and size, read from the owner's photo by the pin pitch (A; preview only)
RIM_GAP = POST - (DEPTH - BUMP)   # strip plastic above the socket rim (1.94): the block, resting on the bumps, is the
                       # only stop and the pin tips end flush with its bottom, as on the GIME-Z (owner 2026-12-21)
CLEAR = 0.15           # block to pins and to the insulators, each side
CUT = 1.5              # upper tier corner cut (above the rim, clear of the socket's corner bars)
GZ_BODY, GZ_FACE = 24.3, 1.83   # GIME-Z block at a corner and its corner cut face (M, owner 2026-12-20)
BODY = 24.3 / 2        # square corner reaches the GIME-Z body's corner (M): past the pins' ends, no pins there
END = 8 * 1.27 + PIN / 2 + 0.4                # corner post starts this far out, clear of each row's end pin

GROOVE = PIN + 0.10       # groove width: 0.05 mm each side of the pin (A, to tune at the test print)
# M3 insert: ruthex RX-M3x5x4 (5.0 mm knurl, 4 mm long), pocket as tested in coco-workshop/neo-keyboard-case
# (INSERT_HOLE_D 4.6, INSERT_LEADIN 0.5 x 45 deg, INSERT_LEN 4.0 + INSERT_EXTRA 0.3, SCREW_RELIEF_D 3.4). Here the insert
# is pressed 0.5 mm below the bottom face (RECESS): with the 1.0 mm washer, an M3 x 10 then gets 3.52 mm of thread and
# its tip stays inside the insert. (M3 x 12 would reach the socket floor.)
INSERT_D, INSERT_L, INSERT_LEADIN, INSERT_EXTRA, RECESS, SCREW_D = 4.6, 4.0, 0.5, 0.3, 0.5, 3.4
WASHER = (3.4, 7.0, 1.0, 0.2)  # printed ASA washer under the screw head: hole, outside, thickness, edge chamfer (as the
                               # keyboard case's Artemis washers); the socket board keeps top copper clear of it
SCREW_L = 10.0            # M3 x 10 button head (BHCS, ISO 7380: 5.7 head x 1.65; the default), from the board's top, on the washer
TOP = BOARD + WASHER[2]   # under the screw head
SCREW = (0.0, 0.0)        # screw at the plug centre, = gen_pcb.py KEY_SCREW
SLOT_W, SLOT_L = 1.83, 2.5                      # socket corner slot width and length (M)
CHAMFER = 0.2                                   # 45-degree chamfer round the edge that enters the socket first (owner 2026-12-20)
TAB_CLR = 0.15                                  # tab to slot, each side and at the back wall (A, tune at the fit test)
SPAN = 8 * 1.27 + 1.27 / 2                    # each pin row's half-length (17 pins, 1.27 mm pitch)
pin_inner = ROW - PIN / 2                     # 12.07
LOW = pin_inner - CLEAR                       # lower tier half-width: inside the pins
# Lower tier cut faces on the GIME-Z's line (x+y = 24.3 - 1.83/sqrt2), which sits against the socket's bars
CUT_LOW = 2 * LOW - (GZ_BODY - GZ_FACE / 2 ** 0.5)
UP = ROW - INS_W / 2 - CLEAR                  # upper tier half-width: inside the insulators
H_LOW = RIM_GAP + DEPTH - BUMP                # lower tier: from the insulators' bottom down to the bump tops (5.84 = POST)
TAB_H = H_LOW                                   # tabs run the full lower tier: the slots reach the floor (owner, seen 2026-12-20)


def keyed_square(h, c=CUT):
    """Square of half-width h, corners cut except the back-right (+x, +y) one."""
    return Polygon([(-h + c, -h), (h - c, -h), (h, -h + c),          # front edge, front-right cut
                    (h, h),                                          # back-right square
                    (-h + c, h), (-h, h - c), (-h, -h + c)])         # back-left cut, front-left cut


def prism(poly, z0, z1):
    m = trimesh.creation.extrude_polygon(poly, z1 - z0)
    m.apply_translation((0, 0, z0)); return m


def pins():
    out = []
    xs = (np.arange(17) - 8) * 1.27
    for side in range(4):
        for t in xs:
            x, y = [(-ROW, t), (ROW, t), (t, -ROW), (t, ROW)][side]
            out.append(prism(box(x - PIN / 2, y - PIN / 2, x + PIN / 2, y + PIN / 2), -INS_H - POST, BOARD + 0.5))
    return trimesh.util.concatenate(out)


def insulators():
    L = 17 * 1.27
    rows = [box(-ROW - INS_W / 2, -L / 2, -ROW + INS_W / 2, L / 2), box(ROW - INS_W / 2, -L / 2, ROW + INS_W / 2, L / 2),
            box(-L / 2, -ROW - INS_W / 2, L / 2, -ROW + INS_W / 2), box(-L / 2, ROW - INS_W / 2, L / 2, ROW + INS_W / 2)]
    return trimesh.util.concatenate([prism(r, -INS_H, 0) for r in rows])


if __name__ == '__main__':
    gz_line = GZ_BODY - GZ_FACE / 2 ** 0.5                       # the GIME-Z's cut faces: x + y = 23.01
    upper = prism(keyed_square(UP), -INS_H, 0)
    z0 = -INS_H - H_LOW
    body = keyed_square(BODY, 2 * BODY - gz_line)                 # GIME-Z body: 24.3 mm, its cut corners, back-right square
    span = gz_line - ROW                         # side faces run on until they meet the cut faces: no step or sliver there
    sides = [box(-span, -ROW, span, ROW), box(-ROW, -span, ROW, span)]   # between the pins: out to the row centre line
    lower = body.union(sides[0].intersection(keyed_square(ROW, 2 * ROW - gz_line))).union(
        sides[1].intersection(keyed_square(ROW, 2 * ROW - gz_line)))
    lower = lower.union(box(ROW - 2.5, ROW - 2.5, ROW, ROW))   # back-right: square, sides run straight out to it (owner)
    for cx, cy in ((-1, 1), (1, -1), (-1, -1)):   # the three cut corners: one straight cut face from the side faces to the
        (x0, x1), (y0, y1) = sorted((cx * (ROW - 2.5), cx * ROW)), sorted((cy * (ROW - 2.5), cy * ROW))
        corner = box(x0, y0, x1, y1)                                   # tab, no steps (owner, 2026-12-20)
        lower = lower.union(corner.intersection(keyed_square(ROW, 2 * ROW - gz_line)))
    grooves = []
    for t in (np.arange(17) - 8) * 1.27:
        g = GROOVE / 2
        grooves += [box(-ROW - 1, t - g, -pin_inner, t + g), box(pin_inner, t - g, ROW + 1, t + g),
                    box(t - g, -ROW - 1, t + g, -pin_inner), box(t - g, pin_inner, t + g, ROW + 1)]
    for gr in grooves:
        lower = lower.difference(gr)
    tabs = []                                    # keys into the socket's corner slots, back-left (-x,+y) and front-right (+x,-y)
    for sx, sy in ((-1, 1), (1, -1)):
        d0 = gz_line / 2 ** 0.5 - 0.2           # start just inside the cut face so the tab joins the block
        d1 = gz_line / 2 ** 0.5 + SLOT_L - TAB_CLR
        w = SLOT_W / 2 - TAB_CLR
        u = np.array([sx, sy]) / 2 ** 0.5; v = np.array([-sy, sx]) / 2 ** 0.5
        tabs.append(Polygon([tuple(d0 * u + w * v), tuple(d1 * u + w * v), tuple(d1 * u - w * v), tuple(d0 * u - w * v)]))
    outline = lower.union(tabs[0]).union(tabs[1])   # the part that goes into the socket, tabs included (TAB_H = H_LOW)

    def socket_part(zb, zt):
        # prism from zb to zt with a CHAMFER on its bottom edge, built as 4 steps (finer than a 0.1 mm print layer)
        n = 4; parts = [prism(outline, zb + CHAMFER, zt)]
        for i in range(n):
            ins = CHAMFER * (n - i) / n
            parts.append(prism(outline.buffer(-ins, join_style=2), zb + CHAMFER * i / n, zb + CHAMFER * (i + 1) / n))
        return trimesh.boolean.union(parts, engine='manifold')
    key = trimesh.boolean.union([upper, socket_part(z0, -INS_H)], engine='manifold')
    dot = trimesh.creation.cylinder(radius=0.6, height=1.2)            # orientation mark at the square corner, underside
    dot.apply_translation((BODY - 2.5, BODY - 2.5, z0))
    depth = RECESS + INSERT_L + INSERT_EXTRA                           # 4.8 mm pocket from the bottom face
    pocket = trimesh.creation.cylinder(radius=INSERT_D / 2, height=2 * depth, sections=64)
    pocket.apply_translation((*SCREW, z0))                             # insert hole from the bottom face
    lead = [prism(Point(*SCREW).buffer(INSERT_D / 2 + INSERT_LEADIN * (4 - i) / 4, 64), z0 - 0.1, z0 + INSERT_LEADIN * (i + 1) / 4)
            for i in range(4)]                                         # 0.5 mm x 45 deg lead-in, in 4 steps
    pocket = trimesh.boolean.union([pocket] + lead, engine='manifold')
    bore = trimesh.creation.cylinder(radius=SCREW_D / 2, height=20, sections=64); bore.apply_translation((*SCREW, 0))
    key = trimesh.boolean.difference([key, dot, pocket, bore], engine='manifold')
    key.export(os.path.join(HERE, 'plug_key.stl'))
    FIT_H = RIM_GAP + 2.5                                              # fit slice: the 2.5 mm below the rim, plus the part above it
    fit = trimesh.boolean.difference([socket_part(-INS_H - FIT_H, -INS_H), pocket, bore], engine='manifold')   # chamfered too
    fit.apply_translation((0, 0, INS_H + FIT_H)); fit.export(os.path.join(HERE, 'plug_key_fit.stl'))   # fit-test slice, rim side
    prism(box(-14.85, -19.95, 14.85, 19.95), 0, BOARD).export(os.path.join(HERE, 'ctx_board.stl'))
    insulators().export(os.path.join(HERE, 'ctx_strips.stl'))
    pins().export(os.path.join(HERE, 'ctx_pins.stl'))
    ins = trimesh.creation.cylinder(radius=INSERT_D / 2, height=INSERT_L, sections=48)
    ins.apply_translation((*SCREW, z0 + RECESS + INSERT_L / 2)); ins.export(os.path.join(HERE, 'ctx_insert.stl'))
    scr = trimesh.creation.cylinder(radius=1.5, height=SCREW_L, sections=48); scr.apply_translation((*SCREW, TOP - SCREW_L / 2))
    head = trimesh.creation.cylinder(radius=2.85, height=1.65, sections=48); head.apply_translation((*SCREW, TOP + 0.825))   # ISO 7380 button head
    trimesh.util.concatenate([scr, head]).export(os.path.join(HERE, 'ctx_screw.stl'))
    wh, wo, wt, wc = WASHER                                            # the washer, to print (chamfered both faces, 2 steps)
    ring = lambda r_out, r_in, z0_, z1_: prism(Point(0, 0).buffer(r_out, 96).difference(Point(0, 0).buffer(r_in, 96)), z0_, z1_)
    washer = trimesh.boolean.union([ring(wo / 2 - wc, wh / 2 + wc, 0, wt), ring(wo / 2 - wc / 2, wh / 2 + wc / 2, wc / 2, wt - wc / 2),
                                    ring(wo / 2, wh / 2, wc, wt - wc)], engine='manifold')
    washer.export(os.path.join(HERE, 'plug_washer.stl'))
    w2 = washer.copy(); w2.apply_translation((*SCREW, BOARD)); w2.export(os.path.join(HERE, 'ctx_washer.stl'))
    print(f'screw tip {TOP - SCREW_L:.2f} (block bottom {z0:.2f} on the bumps, floor {z0 - BUMP:.2f}, pin tips {-INS_H - POST:.2f}), insert {z0 + RECESS:.2f} to {z0 + RECESS + INSERT_L:.2f}, thread engaged '
          f'{min(z0 + RECESS + INSERT_L, 0) - max(TOP - SCREW_L, z0 + RECESS):.2f} mm; wall beside the insert '
          f'{UP - (abs(SCREW[0]) + INSERT_D / 2):.2f} mm')
    fl = -INS_H - RIM_GAP - DEPTH                                      # socket floor, with its four bumps
    bumps = [trimesh.creation.cylinder(radius=BUMP_D / 2, height=BUMP, sections=32) for _ in range(4)]
    for b_, (bx, by) in zip(bumps, ((1, 1), (-1, 1), (1, -1), (-1, -1))): b_.apply_translation((bx * BUMP_AT, by * BUMP_AT, fl + BUMP / 2))
    trimesh.util.concatenate([prism(box(-15.4, -15.4, 15.4, 15.4), fl - 0.4, fl)] + bumps).export(os.path.join(HERE, 'ctx_floor.stl'))
    print(f'lower tier {2*BODY:.2f} mm body, {2*ROW:.2f} between the pins, {len(grooves)} grooves {GROOVE:.2f} wide, {H_LOW:.2f} mm tall; upper tier {2*UP:.2f} mm, cut {CUT} mm, {INS_H} mm;'
          f' watertight {key.is_watertight}, volume {key.volume:.0f} mm3')
