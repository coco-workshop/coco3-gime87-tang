# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Fixed positions, mm from the GIME socket centre (x right, y toward the front). Used by place_opt.py and gen_pcb.py."""
# 45-degree steps: the rear one clears RY1 by 0.8 mm, the small right one clears RF1 by 2.4 mm
MAIN=[(-109,-86),(-60.8,-86),(-55.3,-80.5),(-40.2,-80.5),(-38.2,-78.5),(-38.2,-46.1),(-36.1,-44),(-36.1,-19.72),(-37.3,-18.52),(-109,-18.52),(-110.2,-19.72),(-110.2,-84.8)]   # front edge 2.08 mm further out since 2026-12-27, with J5
PLUG=[(-13.6,-19.6),(8,-19.6),(14.8,-12.8),(14.8,14.8),(9.4,20.2),(-13.6,20.2),(-14.8,19),(-14.8,-18.4)]   # rear right corner cut away for C9
# Socket boards: hole for the key block's off-centre peg, so the block can't be screwed on turned (owner 2026-12-23)
KEY_PEG=(-6.55,0.0); KEY_PEG_HOLE=2.8   # centre (mm, y to the front) and hole diameter; the peg is 2.5
# Debug socket board (REQUIREMENTS "Debug socket board", 2026-12-21): the production outline with its whole left edge moved
# out 5.8 mm, same 1.2 mm chamfers; J8, a 2x14 (holes only) carrying the 21 unused GIME pins and 7 grounds.
PLUGD=[(-19.4,-19.6),(8,-19.6),(14.8,-12.8),(14.8,14.8),(9.4,20.2),(-19.4,20.2),(-20.6,19),(-20.6,-18.4)]
J8D=(-16.5,16.51,180)   # J8 pin 1 (front, inner row); odd pins inner, even outer, rows 2.54 mm toward the rear
J8PINS=['~{WE0}','~{WE1}','~{CAS}','~{RAS}','GND','GND','EXTAL','XTAL','GND','GND','R','G','B','CVIDEO','GND','GND',
        'RAMD0','RAMD1','RAMD2','RAMD3','RAMD4','RAMD5','RAMD6','RAMD7','GND','TEST','Z8','+5V']
PLUGPINS=[1,6,7,8,9]+list(range(12,35))+[36,37,38,40,41]+list(range(43,57))  # unused GIME pins are left out
TANG=(-98.66,-59)   # moved 3.46 left 2026-12-27: J6 and J7 pass just inside its left pin row; on machined round-pin socket strips (4.19 mm above the board): Tang underside about 8.1 mm above the board
USLOT=[(-78,-67.6),(-66,-67.6),(-54,-67.6),(-78,-42.1),(-66,-42.1)]   # TRIAL: buffers between the Tang and the cable connectors
RSLOT=[(-98.66,round(-83.7+2.54*i,2)) for i in range(20)]      # under the Tang, 10.16 mm, lying left-right
DSLOT=[(-43,round(-78.0+2.54*i,2)) for i in range(8)]      # data resistors, standing, pads 2.54 apart left-right
QPOS={}   # Q1-Q3 replaced by U7 (2026-12-19); kept empty for place_opt.py
# 2026-12-19: U7 (DIP-14) under the Tang's USB-C end, between the strips, in place of the bottom seven resistor slots.
# Under the Tang there is 7.2-8.2 mm to its underside; Sipeed's v3921 STEP model has parts down to 1.0 mm below it there
# (the TF slot 0.89 mm): about 6.2 mm, against a PDIP's 5.08-5.33 mm maximum height. Lying parts beside it, 1.6-2.6 mm tall.
U7PIN1=(-93.21,-34.17)   # rotated 180: pins 1-7 run to the rear along x -93.21, pins 8-14 along x -100.83
SPOTL={'R23':(-91.0,-46.88),'R25':(-91.0,-36.68),'R28':(-85.07,-46.88),'C9':(-103.52,-36.68),'R32':(-91.26,-57.08),'R33':(-91.26,-67.28)}   # R32, R33 (2026-12-20, m5): under the Tang, right of R9-R22   # pad 1; pad 2 7.62 (C9 7.5) mm to the rear
SPOTS={'R24':-68.7,'R26':-65.9,'R27':-63.1,'R31':-71.5,'R18':-60.3}   # standing, pad 1 at (x,-25.06), pad 2 2.54 to the rear
QH={'Q1','Q2','Q3'}   # pins run left-right (rounded side to the rear); Q1's run front-back
def qpin(q,p): c=QPOS[q]; return (c[0]+(p-2)*2.54,c[1]) if q in QH else (c[0],c[1]+(p-2)*2.54)
J4M=(-54.6,-36); J3M=(-41.6,-36); J3P=(-3,-16.3); J4P=(-3,16.95)   # centre of each FFC connector's front (odd) pin row
# Pins to CN4-CN6: where a board plugs in, not over the connectors' solder holes, which are 2.1 mm to one side (Molex 22-18-2121; found
# 2026-12-24, neo-private reference/coco3-clearances). J5 from J6: 40.64 across, 5.08 to the front, as on published RAM boards; centred on the openings.
J5=(-65.64,-20.72); J6=(-106.28,-25.8); J7=(-106.28,-56.3)     # pin 1; J5 runs right, J6 and J7 run to the rear
def hdr20(p1,n): n-=1; return p1[0]+(n%2)*2.54,p1[1]+(n//2)*2.54
def tang(n): return (TANG[0]+10.16,TANG[1]+24.13-(n-1)*2.54) if n<=20 else (TANG[0]-10.16,TANG[1]-24.13+(n-21)*2.54)
def dip(c,rot,p):
    x,y=(-3.81,-11.43+(p-1)*2.54) if p<=10 else (3.81,11.43-(p-11)*2.54)
    return (c[0]-x,c[1]-y) if rot else (c[0]+x,c[1]+y)
def plug(n):
    s,i=divmod((n-1+8)%68,17); d=(i-8)*1.27; c=12.25
    return {0:(-c,d),1:(d,c),2:(c,-d),3:(-d,-c)}[s]
# Amphenol HLW20R: odd contacts in the row nearer the opening, even 2.0 mm behind. Plug: opens to the rear. Main: opens to the right.
# One 45-degree fold (and opposite-side-contact cable) joins contact n to contact n.
def ffcP(c,n): return c[0]+9.5-(n-1),c[1]+(0 if n%2 else 2.0)
def ffcM(c,n): return c[0]-(0 if n%2 else 2.0),c[1]+9.5-(n-1)
