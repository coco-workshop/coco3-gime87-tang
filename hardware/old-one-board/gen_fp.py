# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Local footprints. W9327 pads: Winslow PLCC Plug Range Datasheet, 'large outline recommended pad layouts':
A=C=31.5, B=D=22.4, read as OUTER and INNER pad spans (the pin tips span 30.1). Pad width 0.8: ASSUMED (0.025 in square pins).
Tang rows 20.32 apart (CoCoTANG footprint); SMD socket pads as KiCad PinSocket_1x20_P2.54mm_Vertical_SMD."""
import os
os.makedirs('GT.pretty',exist_ok=True)
H='(footprint "%s" (version 20240108) (generator "gen_fp") (layer "F.Cu") (attr smd) (property "Reference" "REF**" (at 0 %s 0) (layer "F.SilkS") (effects (font (size 0.8 0.8) (thickness 0.12)))) (property "Value" "V" (at 0 0 0) (layer "F.Fab") (effects (font (size 1 1) (thickness 0.15))))'
def ln(x1,y1,x2,y2,l,w=.12): return f'(fp_line (start {x1} {y1}) (end {x2} {y2}) (stroke (width {w}) (type solid)) (layer "{l}"))'
def rc(x1,y1,x2,y2,l,w=.05): return f'(fp_rect (start {x1} {y1}) (end {x2} {y2}) (stroke (width {w}) (type solid)) (fill no) (layer "{l}"))'
# plug: top-view pin map of IC6 (pin 1 mid-left, counting down the left side), mirrored in x because the part is flipped to the underside
o=[H%('PLCC68_Plug_W9327',-17.0)]; c=(31.5+22.4)/4; L=(31.5-22.4)/2
for n in range(1,69):
    k=(n-1+8)%68; s,i=divmod(k,17); d=round((i-8)*1.27,3)
    x,y,w,h={0:(-c,d,L,.8),1:(d,c,.8,L),2:(c,-d,L,.8),3:(-d,-c,.8,L)}[s]
    o.append(f'(pad "{n}" smd {"roundrect" if n>1 else "rect"} (at {round(-x,4)} {round(y,4)}) (size {w} {h}) (layers "F.Cu" "F.Mask" "F.Paste") {"(roundrect_rratio 0.2)" if n>1 else ""})')
o+= [rc(-16,-16,16,16,'F.CrtYd'),rc(-11.95,-11.95,11.95,11.95,'F.Fab',.1)]
# key: the chamfered corner of a PLCC is between pins 9's side end... marked by pin-1 triangle
o.append('(fp_poly (pts (xy 16.3 0) (xy 17.1 -0.5) (xy 17.1 0.5)) (stroke (width 0.1) (type solid)) (fill yes) (layer "F.SilkS"))')
open('GT.pretty/PLCC68_Plug_W9327.kicad_mod','w').write('\n'.join(o)+')\n')
# Tang: component side up, HDMI end to the left (pins 20/21), pins 1-20 on the top row right to left
o=[H%('TangNano20K_SMD_Sockets',0)]
for n in range(1,41):
    if n<=20: x=24.13-(n-1)*2.54; y=-10.16; k=n
    else: x=-24.13+(n-21)*2.54; y=10.16; k=n-20
    # KiCad "Pin1Left" strip: odd pins one side, even the other
    off=-1.65 if k%2 else 1.65
    o.append(f'(pad "{n}" smd rect (at {round(x,3)} {round(y+(off if n<=20 else -off),3)}) (size 1 1.9) (layers "F.Cu" "F.Mask" "F.Paste"))')
for y in(-10.16,10.16): o+=[rc(-25.4,y-1.27,25.4,y+1.27,'F.Fab',.1),rc(-25.9,y-1.5,25.9,y+1.5,'F.CrtYd')]
o.append(rc(-27.02,-11.275,27.02,11.275,'F.Fab',.1))
open('GT.pretty/TangNano20K_SMD_Sockets.kicad_mod','w').write('\n'.join(o)+')\n')
