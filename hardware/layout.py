"""Fixed positions, mm from the GIME socket centre (x right, y toward the front). Used by place_opt.py and gen_pcb.py."""
MAIN=[(-110.2,-86),(-58,-86),(-58,-80.5),(-38.2,-80.5),(-38.2,-44),(-36.1,-44),(-36.1,-20.6),(-110.2,-20.6)]
PLUG=[(-16.5,-16.5),(-14.6,-16.5),(-14.6,-45),(1.2,-45),(1.2,-16.5),(16.5,-16.5),(16.5,16.5),(-16.5,16.5)]
PLUGPINS=[1,6,7,8,9]+list(range(12,35))+[36,37,38,40,41]+list(range(43,57))  # unused GIME pins are left out
TANG=(-70,-59.6)
USLOT=[(-101.6,-72),(-88.4,-72),(-101.6,-44),(-88.4,-44),(-45.6,-66.8)]
RSLOT=[(-70,round(-83.7+2.54*i,2)) for i in range(20)]      # under the Tang, 10.16 mm, lying left-right
DSLOT=[(-55.2,round(-78.6+2.54*i,2)) for i in range(8)]      # data resistors, standing, pads 2.54 apart left-right
QPOS={'Q1':(-55.6,-52.6),'Q2':(-55.6,-44.6),'Q3':(-55.6,-36.6)}  # centre (base) pin; pins run front-back
J4M=(-42.7,-49.4); J3M=(-50.7,-49.4); J4P=(-12.3,-42.4); J3P=(-4.4,-42.4)   # pin 1; the J4 ribbon is the short one, J3 passes over it
J5=(-65.4,-22.8); J6=(-108.65,-25.8); J7=(-108.65,-56.3)     # pin 1; J5 runs right, J6 and J7 run to the rear
def hdr20(p1,n): n-=1; return p1[0]+(n%2)*2.54,p1[1]+(n//2)*2.54
def tang(n): return (TANG[0]+10.16,TANG[1]+24.13-(n-1)*2.54) if n<=20 else (TANG[0]-10.16,TANG[1]-24.13+(n-21)*2.54)
def dip(c,rot,p):
    x,y=(-3.81,-11.43+(p-1)*2.54) if p<=10 else (3.81,11.43-(p-11)*2.54)
    return (c[0]-x,c[1]-y) if rot else (c[0]+x,c[1]+y)
def plug(n):
    s,i=divmod((n-1+8)%68,17); d=(i-8)*1.27; c=12.35
    return {0:(-c,d),1:(d,c),2:(c,-d),3:(-d,-c)}[s]
