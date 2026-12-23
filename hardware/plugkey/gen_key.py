#!/usr/bin/env python3
"""Socket-board key block (independent review M1, 2026-12-20; draft 3: pin grooves and screw fixing).

A printed block under the socket board, inside the four pin strips, shaped like the GIME's own body: three corners cut
off, the back-right corner square. In the GIME socket (Athena: Assmann A-CCS 068-G-T; stock CoCo 3: ITT Cannon) the
back-right corner is square and the other three hold a filled corner or a diagonal bar at about rim height, so the
block, like the GIME, only sits down one way.

Coordinates: mm, origin at the plug's centre on the socket board's underside, +x to the right and +y to the rear of
the computer (seen from above), z up (the block hangs below z = 0). Pin 1 is at the middle of the left side.

Figures and where they come from (M = measured by the owner 2026-12-20, D = data sheet, A = ASSUMED):
  socket depth, rim to cavity floor       4.90  M (Athena, four bumps on the floor); 5.00 M (stock CoCo 3, flat floor), 2026-12-22
  GIME-Z block body at a corner           24.3  M; across its pins 25.0 M; corner face 1.83 M (edges rounded)
  GIME-Z pins below its header plastic    4.15  M
  pin rows                                12.30 from the centre, A until the test print (GIME-Z 25.0 agrees)
  TMS pins                                0.46 square  D (Samtec); 0.45 x 0.5 M (0.5 across the strip)
  TMS insulator height                    2.54  D (A = B + 2.54 + C in Samtec's lead-style chart)
  TMS insulator width                     2.54 here; 2.4 M (2026-12-23), so a little more clearance
  TMS-117-01 post below the insulator     5.84  D (Samtec lead-style chart)
  pin grooves: plastic between the pins out to the row centre line, each pin held about half its thickness, with its
                inner face on the groove's back (as the owner's GIME-Z close-up shows: photo estimate, not a measurement)
  socket corner slots (back-left, front-right; owner 2026-12-20): 1.83 wide M, 2.5 long from where they start to
                their back wall M, reach the floor (seen); taken to start on the GIME-Z's cut face line (A)
  M3 heat-set insert                      4.0 hole, 4.0 long  A (part not chosen yet), sunk 0.5 below the bottom face
  screw                                   M3 x 10 button head (BHCS) from the board's top, on a printed washer, through the board's 3.2 mm hole
Run: python3 gen_key.py  (writes plug_key.stl, the print; plug_key_fit.stl, its bottom 6.0 mm, to try in the socket without the board: standing on
     the floor it shows 1.1 mm above the rim in the Athena, 1.0 mm in a stock CoCo 3; and context STLs for the preview)
"""
import os, sys, numpy as np, trimesh
from shapely.geometry import Point, Polygon, box
from shapely.ops import unary_union

HERE = os.path.dirname(os.path.abspath(__file__))
ROW = 12.30            # pin row centre from the plug centre (A)
PIN = 0.46             # TMS pin, square (D)
INS_H = 2.54           # TMS insulator height (D)
INS_W = 2.54           # TMS insulator width (A)
POST = 5.84            # TMS-117-01 post below the insulator (D)
TAIL = 3.05            # TMS tail (D)
BOARD = 1.6
DEPTH = 4.90           # socket rim to floor, Athena (M)
DEPTH_STOCK = 5.00     # the same, stock CoCo 3 (M 2026-12-22): flat floor, no bumps
BUMP = 0.80            # the four standoff bumps on the socket floor (owner, measured floor to bump top, Athena 2026-12-21)
BUMP_AT, BUMP_D = 6.25, 1.75   # their positions (+/-: 12.5 between centres) and size (M, owner 2026-12-22)
FOOT = 0.66            # lower tier 6.5 mm, a whole number of 0.1 mm layers: 6.64 printed 6.75 (owner's block, 2026-12-23)
                       # the block stands on the floor in both sockets, this much below the pin tips: the grooves run on
                       # past the tips, so no pin hangs below its groove (one block for both machines, owner 2026-12-22)
BUMP_HOLE = 4.0        # holes over the bumps, right through the block: no roofs to bridge, and the bumps can be seen
                       # through the fit slice (owner 2026-12-22)
FOOT_RECESS_D = 6.0    # recess round the insert, FOOT deep, so the insert stays where M3 x 10 reaches it
RIM_GAP = POST - (DEPTH - FOOT)   # strip plastic above the socket rim (1.74; stock 1.64): the block, standing on the floor,
                       # is the only stop; the pins reach 4.10 mm below the rim (stock 4.20)
CLEAR = 0.15           # block to pins and to the insulators, each side
CUT = 1.5              # upper tier corner cut (above the rim, clear of the socket's corner bars)
GZ_BODY, GZ_FACE = 24.3, 1.83   # GIME-Z block at a corner and its corner cut face (M, owner 2026-12-20)
BODY = 24.3 / 2        # square corner reaches the GIME-Z body's corner (M): past the pins' ends, no pins there
END = 8 * 1.27 + PIN / 2 + 0.4                # corner post starts this far out, clear of each row's end pin

GROOVE = PIN + 0.20       # groove width: 0.10 mm each side of the pin, so the square pin clears the inside corners a 0.2 mm
                          # nozzle rounds (at 0.05 a side the owner's TMS pins rode on them, off the back; 2026-12-23)
GROOVE_BACK = 0.05        # groove back this far behind the pin's inner face: room for print spread
# M3 insert: ruthex RX-M3x5x4 (5.0 mm knurl, 4 mm long), pocket as tested in coco-workshop/neo-keyboard-case
# (INSERT_HOLE_D 4.6, INSERT_LEADIN 0.5 x 45 deg, INSERT_LEN 4.0 + INSERT_EXTRA 0.3, SCREW_RELIEF_D 3.4). Here the insert
# is pressed 0.5 mm below the bottom face (RECESS): with the 1.0 mm washer, an M3 x 10 then gets 3.52 mm of thread and
# its tip stays inside the insert. (M3 x 12 would reach the socket floor.)
INSERT_D, INSERT_L, INSERT_LEADIN, INSERT_EXTRA, RECESS, SCREW_D = 4.6, 4.0, 0.5, 0.3, 0.5, 3.4
WASHER = (3.4, 7.0, 1.0, 0.2)  # printed ASA washer under the screw head: hole, outside, thickness, edge chamfer (as the
                               # keyboard case's Artemis washers); the socket board keeps top copper clear of it
SCREW_L = 10.0            # M3 x 10 button head (BHCS, ISO 7380: 5.7 head x 1.65; the default), from the board's top, on the washer
TOP = BOARD + WASHER[2]   # under the screw head
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from layout import KEY_PEG
PEG = (KEY_PEG[0], -KEY_PEG[1])    # peg on the block's top into the socket board's hole: it goes on one way only (owner
PEG_D, PEG_H = 2.5, 1.3            # 2026-12-23); hole 2.8, board 1.6, so its top stays 0.3 mm below the board's
SCREW = (0.0, 0.0)        # screw at the plug centre, = gen_pcb.py KEY_SCREW
SLOT_W, SLOT_L = 1.83, 2.5                      # socket corner slot width and length (M)
CHAMFER = 0.4                                   # 45-degree chamfer round the edge that enters the socket first (owner 2026-12-22; was 0.2)
FIT_H = 6.0                                     # fit slice height: 1.1 mm shows above the Athena's rim, 1.0 on a stock CoCo 3
TAB_CLR, TAB_END = 0.20, 0.40                   # tab to slot, each side and at the back wall (were 0.15: a little tight on a
                                                # stock CoCo 3, owner 2026-12-23)
SPAN = 8 * 1.27 + 1.27 / 2                    # each pin row's half-length (17 pins, 1.27 mm pitch)
pin_inner = ROW - PIN / 2                     # 12.07
LOW = pin_inner - CLEAR                       # lower tier half-width: inside the pins
# Lower tier cut faces on the GIME-Z's line (x+y = 24.3 - 1.83/sqrt2), which sits against the socket's bars
CUT_LOW = 2 * LOW - (GZ_BODY - GZ_FACE / 2 ** 0.5)
UP = ROW - INS_W / 2 - CLEAR                  # upper tier half-width: inside the insulators
H_LOW = POST + FOOT                           # lower tier: from the insulators' bottom down to the socket floor (6.64)
# The tabs are needed: without them the owner's block dropped part way in when turned (2026-12-23).
# The tabs run the full lower tier: the slots reach the floor (owner, seen 2026-12-20)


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
    z0 = -INS_H - H_LOW                                          # the block's bottom, on the socket floor
    zi = z0 + FOOT                                               # pin tip level, and the insert pocket's mouth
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
        grooves += [box(-ROW - 1, t - g, -(pin_inner - GROOVE_BACK), t + g), box(pin_inner - GROOVE_BACK, t - g, ROW + 1, t + g),
                    box(t - g, -ROW - 1, t + g, -(pin_inner - GROOVE_BACK)), box(t - g, pin_inner - GROOVE_BACK, t + g, ROW + 1)]
    tabs = []                                    # keys into the socket's corner slots, back-left (-x,+y) and front-right (+x,-y)
    for sx, sy in ((-1, 1), (1, -1)):
        d0 = gz_line / 2 ** 0.5 - 1.5           # start inside the cut face, past the bottom slope, so the tab joins the block
        d1 = gz_line / 2 ** 0.5 + SLOT_L - TAB_END
        w = SLOT_W / 2 - TAB_CLR
        u = np.array([sx, sy]) / 2 ** 0.5; v = np.array([-sy, sx]) / 2 ** 0.5
        tabs.append(Polygon([tuple(d0 * u + w * v), tuple(d1 * u + w * v), tuple(d1 * u - w * v), tuple(d0 * u - w * v)]))
    grooved = unary_union(grooves)

    def sloped(shape, zb, zt, c, n):
        # prism from zb to zt, its bottom edge sloped in at 45 degrees over c, in n steps (0.05 mm: finer than a print layer)
        return [prism(shape(0), zb + c, zt)] + [prism(shape(c * (n - i) / n), zb + c * i / n, zb + c * (i + 1) / n) for i in range(n)]

    def socket_part(zb, zt):
        # The grooves are cut straight through the chamfer: the ribs between the pins keep their full width. (Chamfering
        # the grooved outline shrank each rib to a point in mid-air.)
        parts = sloped(lambda d: lower.buffer(-d, join_style=2).difference(grooved), zb, zt, CHAMFER, 8)
        for t in tabs:
            parts += sloped(lambda d: t.buffer(-d, join_style=2), zb, zt, CHAMFER, 8)
        return trimesh.boolean.union(parts, engine='manifold')
    key = trimesh.boolean.union([upper, socket_part(z0, -INS_H)], engine='manifold')
    dot = trimesh.creation.cylinder(radius=0.6, height=1.2)            # orientation mark at the square corner, underside
    dot.apply_translation((BODY - 2.5, BODY - 2.5, z0))
    depth = RECESS + INSERT_L + INSERT_EXTRA                           # 4.8 mm pocket from the bottom face
    pocket = trimesh.creation.cylinder(radius=INSERT_D / 2, height=2 * depth, sections=64)
    pocket.apply_translation((*SCREW, zi))                             # insert hole from the bottom face
    lead = [prism(Point(*SCREW).buffer(INSERT_D / 2 + INSERT_LEADIN * (4 - i) / 4, 64), zi - 0.1, zi + INSERT_LEADIN * (i + 1) / 4)
            for i in range(4)]                                         # 0.5 mm x 45 deg lead-in, in 4 steps
    recess = prism(Point(*SCREW).buffer(FOOT_RECESS_D / 2, 64), z0 - 0.1, zi)
    over = [prism(Point(bx * BUMP_AT, by * BUMP_AT).buffer(BUMP_HOLE / 2, 32), z0 - 0.1, 0.1)
            for bx in (-1, 1) for by in (-1, 1)]                       # holes over the Athena socket's bumps
    pocket = trimesh.boolean.union([pocket, recess] + lead + over, engine='manifold')
    bore = trimesh.creation.cylinder(radius=SCREW_D / 2, height=20, sections=64); bore.apply_translation((*SCREW, 0))
    key = trimesh.boolean.difference([key, dot, pocket, bore], engine='manifold')
    peg = [prism(Point(*PEG).buffer(PEG_D / 2, 32), -0.2, PEG_H - 0.2)] + \
          [prism(Point(*PEG).buffer(PEG_D / 2 - 0.1 * i, 32), PEG_H - 0.3 + 0.1 * i, PEG_H - 0.2 + 0.1 * i) for i in (1, 2)]
    key = trimesh.boolean.union([key] + peg, engine='manifold')        # keying peg, 0.2 mm chamfer at its tip
    key.export(os.path.join(HERE, 'plug_key.stl'))
    fit = trimesh.boolean.intersection([key, prism(box(-20, -20, 20, 20), z0 - 1, z0 + FIT_H)], engine='manifold')
    fit.apply_translation((0, 0, -z0)); fit.export(os.path.join(HERE, 'plug_key_fit.stl'))   # fit-test slice: the block's bottom
    prism(box(-14.85, -19.95, 14.85, 19.95), 0, BOARD).export(os.path.join(HERE, 'ctx_board.stl'))
    insulators().export(os.path.join(HERE, 'ctx_strips.stl'))
    pins().export(os.path.join(HERE, 'ctx_pins.stl'))
    ins = trimesh.creation.cylinder(radius=INSERT_D / 2, height=INSERT_L, sections=48)
    ins.apply_translation((*SCREW, zi + RECESS + INSERT_L / 2)); ins.export(os.path.join(HERE, 'ctx_insert.stl'))
    scr = trimesh.creation.cylinder(radius=1.5, height=SCREW_L, sections=48); scr.apply_translation((*SCREW, TOP - SCREW_L / 2))
    head = trimesh.creation.cylinder(radius=2.85, height=1.65, sections=48); head.apply_translation((*SCREW, TOP + 0.825))   # ISO 7380 button head
    trimesh.util.concatenate([scr, head]).export(os.path.join(HERE, 'ctx_screw.stl'))
    wh, wo, wt, wc = WASHER                                            # the washer, to print (chamfered both faces, 2 steps)
    ring = lambda r_out, r_in, z0_, z1_: prism(Point(0, 0).buffer(r_out, 96).difference(Point(0, 0).buffer(r_in, 96)), z0_, z1_)
    washer = trimesh.boolean.union([ring(wo / 2 - wc, wh / 2 + wc, 0, wt), ring(wo / 2 - wc / 2, wh / 2 + wc / 2, wc / 2, wt - wc / 2),
                                    ring(wo / 2, wh / 2, wc, wt - wc)], engine='manifold')
    washer.export(os.path.join(HERE, 'plug_washer.stl'))
    w2 = washer.copy(); w2.apply_translation((*SCREW, BOARD)); w2.export(os.path.join(HERE, 'ctx_washer.stl'))
    print(f'screw tip {TOP - SCREW_L:.2f} (block bottom {z0:.2f} on the floor, pin tips {-INS_H - POST:.2f}), insert {zi + RECESS:.2f} to {zi + RECESS + INSERT_L:.2f}, thread engaged '
          f'{min(zi + RECESS + INSERT_L, 0) - max(TOP - SCREW_L, zi + RECESS):.2f} mm; wall beside the insert '
          f'{UP - (abs(SCREW[0]) + INSERT_D / 2):.2f} mm')
    fl = z0                                      # socket floor, with its four bumps
    bumps = [trimesh.creation.cylinder(radius=BUMP_D / 2, height=BUMP, sections=32) for _ in range(4)]
    for b_, (bx, by) in zip(bumps, ((1, 1), (-1, 1), (1, -1), (-1, -1))): b_.apply_translation((bx * BUMP_AT, by * BUMP_AT, fl + BUMP / 2))
    trimesh.util.concatenate([prism(box(-15.4, -15.4, 15.4, 15.4), fl - 0.4, fl)] + bumps).export(os.path.join(HERE, 'ctx_floor.stl'))
    print(f'lower tier {2*BODY:.2f} mm body, {2*ROW:.2f} between the pins, {len(grooves)} grooves {GROOVE:.2f} wide, {H_LOW:.2f} mm tall; upper tier {2*UP:.2f} mm, cut {CUT} mm, {INS_H} mm;'
          f' watertight {key.is_watertight}, volume {key.volume:.0f} mm3')
