# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""/IRQ, /FIRQ and /RESET drivers on the carrier: Q1-Q3 (2N3904) against a CD74ACT05 open-drain inverter (ngspice).
Run: python3 od_drivers.py

The FPGA pin (LVCMOS33, 8 mA) drives the driver's input high to pull the line low, as now. Each case pulls the line low
at t = 50 ns and lets go at t = 1050 ns. Times are measured from the FPGA pin's edge (its 50 % point) to the line
crossing 1.4 V (the logic analyser's threshold, used for the GIME87 measurements) and the CPU's levels: falling to
0.8 V (VIL), rising to 2.0 V (VIH of /IRQ and /FIRQ) and, for /RESET, to 4.0 V (MC6809E VIHR).

Line loads, lumped. From z_slow_signals.py (same ASSUMED per-metre values): Z trace about 4 pF, four DRAM address
inputs 24 pF (6 pF each: UD61464 data sheet, a 41464-type part; the TMS4464's own figure not read), CN4 to carrier
5 pF, plug 4 pF, the signal's own motherboard trace 14 pF, CPU and PIA pins 30 pF, carrier trace and pad 8 pF.
Total about 89 pF ('typ'); 'worst' 120 pF. A stock CoCo 3 line (GIME87 pin, motherboard trace, CPU and PIA) is about
50 pF: shown for comparison with an ideal open-drain switch, which is what the GIME87's own measured release includes
plus its internal delay (not modelled).

2N3904: the classic SPICE model (Motorola/onsemi parameters, TR = 239.5 ns sets the storage time). Base network as
built: 4.7 k from the FPGA pin, 10 k to GND (Q1, Q2).
CD74ACT05 (TI data sheet): output modelled as a switch of about 18 ohm on (VOL 0.44 V at 24 mA, 4.5 V, -40 to 85 C),
delay from input to output tPZL 2.4-8.5 ns and tPLZ 2.8-9.8 ns (CL 50 pF, 500 ohm load): 'typ' uses 5 ns both ways,
'worst' 8.5 / 9.8 ns. The output's own capacitance is not given in the data sheet: 5 pF ASSUMED. 220 ohm in series
with each output (limits the current if a GIME87 is left in its socket).
Motherboard pull-ups (recreation netlist): /IRQ R2 4.7 k, /FIRQ R3 4.7 k, /RESET R1 100 k with C3 1 uF; the proposal
adds 4.7 k to +5 V on /RESET.
"""
import subprocess,re,tempfile,os

BJT='.model Q2N3904 NPN(IS=6.734f XTI=3 EG=1.11 VAF=74.03 BF=416.4 NE=1.259 ISE=6.734f IKF=66.78m XTB=1.5 BR=.7371 ' \
    'NC=2 ISC=0 IKR=0 RC=1 CJC=3.638p MJC=.3085 VJC=.75 FC=.5 CJE=4.493p MJE=.2593 VJE=.75 TR=239.5n TF=301.2p ' \
    'ITF=.4 VTF=4 XTF=2 RB=10)'

def deck(driver,line,corner):
    C={'typ':89e-12,'worst':120e-12,'stock':50e-12}[corner]
    o=['* od',BJT,'Vcc vcc 0 5','V33 v33 0 3.3']
    # FPGA pin: 0 -> 3.3 V at 50 ns, back at 1050 ns, 1 ns edges, about 40 ohm output
    o+=['Vf f0 0 PULSE(0 3.3 49.5n 1n 1n 999n 5u)','Rf f0 f 40']
    o+=[f'Cl l 0 {C} IC=5']
    if line=='reset':
        o+=['Rp1 l vcc 100k','Cr l 0 1u IC=5'] + (['Rp2 l vcc 4.7k'] if driver!='bjt' else [])
    else:
        o+=['Rp l vcc 4.7k']
    if driver=='bjt':
        if line=='reset':   # Q3: 4.7 k from the pin, no base pull-down (R28 pulls the pin up)
            o+=['Rb f b 4.7k','Q1 l b 0 Q2N3904']
        else:
            o+=['Rb f b 4.7k','Rbe b 0 10k','Q1 l b 0 Q2N3904']
    elif driver=='act05':
        dpzl,dplz=(5e-9,5e-9) if corner!='worst' else (8.5e-9,9.8e-9)
        # input threshold 1.5 V (ACT: TTL levels); output switch on when the input is high, after the data-sheet delay
        o+=[f'Bin g 0 V=v(f)>1.5?1:0',f'Ron d 0 R=v(gd)>0.5?18:1e9','Co d 0 5p','Rs d l 220']
        o+=[f'Ed gd 0 VALUE={{v(gdel)}}',f'Tdl g 0 gdel 0 Z0=50 TD={dplz}','Rdl gdel 0 50']   # input-to-output delay
        if dpzl!=dplz: pass
    elif driver=='ideal':   # stock: GIME87 output as an ideal open-drain switch, no internal delay
        o+=['Bin g 0 V=v(f)>1.65?1:0','Ron l 0 R=v(g)>0.5?15:1e9']
    o+=['.tran 0.1n 2u UIC','.control','run','wrdata out v(f) v(l)','.endc','.end']
    return '\n'.join(o)

def cross(t,v,lvl,rising,after):
    for i in range(1,len(t)):
        if t[i]<after: continue
        if rising and v[i-1]<lvl<=v[i] or (not rising) and v[i-1]>lvl>=v[i]:
            return t[i-1]+(lvl-v[i-1])*(t[i]-t[i-1])/(v[i]-v[i-1])
    return None

def sim(driver,line,corner):
    d=tempfile.mkdtemp(); p=os.path.join(d,'x.cir'); open(p,'w').write(deck(driver,line,corner))
    subprocess.run(['ngspice','-b','x.cir'],cwd=d,capture_output=True)
    t=[];v=[]
    for s in open(os.path.join(d,'out')):
        f=s.split();
        if len(f)>=4: t.append(float(f[0])); v.append(float(f[3]))
    t0,t1=50e-9,1050e-9
    r={'fall_1.4':cross(t,v,1.4,False,t0),'fall_0.8':cross(t,v,0.8,False,t0),
       'rise_1.4':cross(t,v,1.4,True,t1),'rise_2.0':cross(t,v,2.0,True,t1)}
    if line=='reset': r['rise_4.0']=cross(t,v,4.0,True,t1)
    low=min(v[i] for i in range(len(t)) if 900e-9<t[i]<1000e-9)
    out={k:(None if x is None else round((x-(t0 if 'fall' in k else t1))*1e9,1)) for k,x in r.items()}
    out['low_V']=round(low,3)
    return out

if __name__=='__main__':
    print('ns from the FPGA pin edge; None = not reached within 1 us (rise) or the sim window')
    for line in ('irq',):
        for driver,corner in (('ideal','stock'),('ideal','typ'),('bjt','typ'),('bjt','worst'),('act05','typ'),('act05','worst')):
            if line=='reset': continue
            print(f'{line:6s} {driver:6s} {corner:6s}',sim(driver,line,corner))
