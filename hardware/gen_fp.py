"""Local through-hole footprints.
PLCC68_Plug_THT: pins in straight rows. Outer pin faces at 12.57 mm from centre = PLCC-68 lead span 25.15 mm (JEDEC MS-018 nominal,
ASSUMED until a test print is tried); 0.45 mm pins, so rows at 12.35. Pin 1 mid-left seen from above, counting down the left side (Athena IC6).
TangNano20K_Sockets: component side up, HDMI end up: pin 1 bottom right, pins 21-40 down the left."""
from layout import PLUGPINS
H='(footprint "%s" (version 20240108) (generator "gen_fp") (layer "F.Cu") (attr through_hole) (property "Reference" "REF**" (at 0 %s 0) (layer "F.SilkS") (effects (font (size 0.8 0.8) (thickness 0.12)))) (property "Value" "V" (at 0 0 0) (layer "F.Fab") (effects (font (size 1 1) (thickness 0.15))))'
def rc(x1,y1,x2,y2,l,w=.05): return f'(fp_rect (start {x1} {y1}) (end {x2} {y2}) (stroke (width {w}) (type solid)) (fill no) (layer "{l}"))'
o=[H%('PLCC68_Plug_THT',0)]; c=12.35
for n in PLUGPINS:
    s,i=divmod((n-1+8)%68,17); d=round((i-8)*1.27,3); x,y={0:(-c,d),1:(d,c),2:(c,-d),3:(-d,-c)}[s]
    w,h=(1.5,.9) if s in(0,2) else (.9,1.5)
    o.append(f'(pad "{n}" thru_hole {"rect" if n==1 else "oval"} (at {x} {y}) (size {w} {h}) (drill 0.6) (layers "*.Cu" "*.Mask"))')
o+=[rc(-13.4,-13.4,13.4,13.4,'F.CrtYd'),rc(-12.1,-12.1,12.1,12.1,'F.Fab',.1),'(fp_poly (pts (xy -13.4 0) (xy -14.1 -0.4) (xy -14.1 0.4)) (stroke (width 0.1) (type solid)) (fill yes) (layer "F.SilkS"))']
open('GT.pretty/PLCC68_Plug_THT.kicad_mod','w').write('\n'.join(o)+')\n')
o=[H%('TangNano20K_Sockets',0)]
for n in range(1,41):
    x,y=(10.16,24.13-(n-1)*2.54) if n<=20 else (-10.16,-24.13+(n-21)*2.54)
    o.append(f'(pad "{n}" thru_hole {"rect" if n in(1,) else "circle"} (at {x} {round(y,3)}) (size 1.7 1.7) (drill 1) (layers "*.Cu" "*.Mask"))')
for x in(-10.16,10.16): o+=[rc(x-1.27,-25.4,x+1.27,25.4,'F.Fab',.1),rc(x-1.5,-25.7,x+1.5,25.7,'F.CrtYd'),rc(x-1.4,-25.5,x+1.4,25.5,'F.SilkS',.12)]
o.append(rc(-11.275,-27.02,11.275,27.02,'F.Fab',.1))
open('GT.pretty/TangNano20K_Sockets.kicad_mod','w').write('\n'.join(o)+')\n')
# Checked against FCI drawing JSA 96405.
# Amphenol HLW20R-2C7LF: 1.0 mm FFC, right angle, top contact, non-ZIF. Geometry from the HLW16R footprint in neo-wireless-kb, four
# contacts longer (body 22.6 mm, Arrow). Opening at +y 3.525.
o=[H%('HLW20R-2C7LF',0)]
for n in range(1,21): o.append(f'(pad "{n}" thru_hole {"rect" if n==1 else "circle"} (at {-9.5+n-1} {0 if n%2 else -2}) (size 1.2 1.2) (drill 0.7) (layers "*.Cu" "*.Mask"))')
o+=[rc(-11.55,-2.8,11.55,3.775,'F.CrtYd'),rc(-11.3,-2.375,11.3,3.525,'F.Fab',.1)]
for x in(-11.3,11.3): o.append(f'(fp_line (start {x} -2.375) (end {x} 3.525) (stroke (width 0.12) (type solid)) (layer "F.SilkS"))')
open('GT.pretty/HLW20R-2C7LF.kicad_mod','w').write('\n'.join(o)+')\n')
