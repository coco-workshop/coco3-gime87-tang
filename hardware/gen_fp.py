# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Local through-hole footprints.
PLCC68_Plug_THT: Samtec TMS pins (0.45 x 0.5 mm) in straight rows at 12.25 mm from the centre: outer faces 25.0 mm apart. Fitted on
the printed stand-in plate this plug measured 25.15 mm and went into both sockets (owner 2026-12-24; at 12.30 it was too firm). Drilled 0.70 (tails 0.45 x 0.5 mm,
0.57 corner to corner, owner 2026-12-23; 0.65 could come out at 0.59).
Every position has a hole, because the TMS strips carry all 17 pins per side; unused ones are unnumbered and unconnected. Pin 1 mid-left seen from above, counting down the left side (Athena IC6).
TangNano20K_Sockets: component side up, HDMI end up: pin 1 bottom right, pins 21-40 down the left. Board outline (F.Fab) from
Sipeed's v3921 drawing and STEP model, checked on a v3923 board (2026-12-18): 54.04 x 22.55 mm; first hole centre 2.61 mm from
the USB-C end, last 3.17 mm from the HDMI end (not centred along the length). Holes 0.8 mm for machined round-pin socket
strips (Mill-Max 310 series: 0.51 mm tails, 0.71 mm hole recommended; CoCoTANG uses 0.8 mm for its machined strips)."""
from layout import PLUGPINS
H='(footprint "%s" (version 20240108) (generator "gen_fp") (layer "F.Cu") (attr through_hole) (property "Reference" "REF**" (at 0 %s 0) (layer "F.SilkS") (effects (font (size 0.8 0.8) (thickness 0.12)))) (property "Value" "V" (at 0 0 0) (layer "F.Fab") (effects (font (size 1 1) (thickness 0.15))))'
def rc(x1,y1,x2,y2,l,w=.05): return f'(fp_rect (start {x1} {y1}) (end {x2} {y2}) (stroke (width {w}) (type solid)) (fill no) (layer "{l}"))'
c=12.25
# The key block's corners, drawn on the board (owner 2026-12-23): 45 degrees at three, square at the back right. The block has no
# corner tabs, so these marks and the printed warnings are what shows which way the plug goes in.
MARKS=[(-13.05,11.0,-11.0,13.05),(13.05,11.0,11.0,13.05),(-13.05,-11.0,-11.0,-13.05),(11.0,-13.05,13.05,-13.05),(13.05,-13.05,13.05,-11.0)]
for FPN,USED in(('PLCC68_Plug_THT',PLUGPINS),('PLCC68_Plug_THT_All',range(1,69))):   # _All: debug socket board, every pin numbered (2026-12-21)
 o=[H%(FPN,0)]
 for n in range(1,69):
    s,i=divmod((n-1+8)%68,17); d=round((i-8)*1.27,3); x,y={0:(-c,d),1:(d,c),2:(c,-d),3:(-d,-c)}[s]
    r=1.01 if FPN.endswith('_All') else 1.07   # ring 0.155 mm (4 layers) and 0.185 mm (2 layers) round the 0.70 mm hole: JLCPCB's minimums are 0.15 and 0.18 (2026-12-28; were 0.135)
    w,h=(1.6,r) if s in(0,2) else (r,1.6)
    o.append(f'(pad "{n if n in USED else ""}" thru_hole {"rect" if n==1 else "oval"} (at {x} {y}) (size {w} {h}) (drill 0.70) (layers "*.Cu" "*.Mask"))')
 o+=[rc(-13.4,-13.4,13.4,13.4,'F.CrtYd'),rc(-12.1,-12.1,12.1,12.1,'F.Fab',.1),'(fp_poly (pts (xy -13.4 0) (xy -14.1 -0.4) (xy -14.1 0.4)) (stroke (width 0.1) (type solid)) (fill yes) (layer "F.SilkS"))',*(f'(fp_line (start {a} {b}) (end {p} {q}) (stroke (width 0.25) (type solid)) (layer "F.SilkS"))' for a,b,p,q in MARKS)]
 open(f'GT.pretty/{FPN}.kicad_mod','w').write('\n'.join(o)+')\n')
o=[H%('TangNano20K_Sockets',0)]
for n in range(1,41):
    x,y=(10.16,24.13-(n-1)*2.54) if n<=20 else (-10.16,-24.13+(n-21)*2.54)
    o.append(f'(pad "{n}" thru_hole {"rect" if n in(1,) else "circle"} (at {x} {round(y,3)}) (size 1.7 1.7) (drill 0.8) (layers "*.Cu" "*.Mask"))')
for x in(-10.16,10.16): o+=[rc(x-1.27,-25.4,x+1.27,25.4,'F.Fab',.1),rc(x-1.5,-25.7,x+1.5,25.7,'F.CrtYd'),rc(x-1.4,-25.5,x+1.4,25.5,'F.SilkS',.12)]
o.append(rc(-11.275,-27.304,11.275,26.737,'F.Fab',.1))   # HDMI end (top) 24.13+3.174, USB-C end (bottom) 24.13+2.607
open('GT.pretty/TangNano20K_Sockets.kicad_mod','w').write('\n'.join(o)+')\n')
# Checked against FCI drawing JSA 96405.
# Amphenol HLW20R-2C7LF: 1.0 mm FFC, right angle, top contact, non-ZIF. Geometry from the HLW16R footprint in neo-wireless-kb, four
# contacts longer (body 22.6 mm, Arrow). Opening at +y 3.525.
o=[H%('HLW20R-2C7LF',0)]
for n in range(1,21): o.append(f'(pad "{n}" thru_hole {"rect" if n==1 else "circle"} (at {-9.5+n-1} {0 if n%2 else -2}) (size 1.2 1.2) (drill 0.7) (layers "*.Cu" "*.Mask"))')
o+=[rc(-11.55,-2.8,11.55,3.775,'F.CrtYd'),rc(-11.3,-2.375,11.3,3.525,'F.Fab',.1)]
for x in(-11.3,11.3): o.append(f'(fp_line (start {x} -2.375) (end {x} 3.525) (stroke (width 0.12) (type solid)) (layer "F.SilkS"))')
open('GT.pretty/HLW20R-2C7LF.kicad_mod','w').write('\n'.join(o)+')\n')
