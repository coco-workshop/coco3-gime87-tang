# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Slow signals on the motherboard's Z traces (ngspice). Run: python3 z_slow_signals.py
Trace lengths, loads and pull-ups are from the Athena board file. Per-metre trace values, coupling, input capacitance and driver
resistance are ASSUMED; 'worst' doubles the coupling and uses a faster, stronger driver. RAM chips fitted (5 pF each; worst 8).
HSYNC is on Z4, beside Z3 (IRQ, 93 mm) and Z5 (RESET, 85 mm). FIRQ (Z2) runs beside Z4 for 52 mm, so IRQ stands for both."""
import subprocess,re,os,tempfile
def run(worst,agg,ram=True,rs=0):
    cm,k,rd,tr,cd=(60e-12,.6,15,1.5,8e-12) if worst else (30e-12,.4,25,2.5,5e-12)
    rd+=rs
    if not ram: cd=.5e-12
    n=10; dl=.0093; L=.9e-6*dl; Cg=40e-12*dl; Cm=cm*dl; o=['* z']
    # aggressor (a), IRQ (v), RESET (r): node 0 = CN4 end, node n = GIME socket end
    for c in 'avr':
        for i in range(n): o.append(f'L{c}{i} {c}{i} {c}{i+1} {L}')
        for i in range(n+1): o.append(f'C{c}{i} {c}{i} 0 {Cg}')
        for j,i in enumerate((2,4,6,8)): o.append(f'Cr{c}{j} {c}{i} 0 {cd}')
    for i in range(n):
        o+=[f'Kav{i} La{i} Lv{i} {k}',f'Kar{i} La{i} Lr{i} {k}',f'Kvr{i} Lv{i} Lr{i} {k*.6}']
    for i in range(n+1): o+=[f'Cav{i} a{i} v{i} {Cm}',f'Car{i} a{i} r{i} {Cm}']
    # main board to CN4 (60 mm), rest of the Z net + plug board (70 mm), then each signal's own motherboard trace
    for c,mm in(('a',127),('v',277),('r',408)):
        o+=[f'Tm{c} m{c} 0 {c}0 0 Z0=80 TD=0.4n',f'Cm{c} m{c} 0 8p',f'Tp{c} {c}{n} 0 p{c} 0 Z0=110 TD=0.4n',f'Ts{c} p{c} 0 e{c} 0 Z0=110 TD={mm*5.5e-12}']
    o+=['Cea ea 0 15p','Cev ev 0 30p','Rv ev vcc 4.7k','Cer ew 0 1u','Rw er ew 0.2','Rr er vcc 100k','Cer2 er 0 35p','Vcc vcc 0 5']
    if agg=='hsync':
        o+=[f'Vs s 0 PULSE(5 0 50n {tr}n {tr}n 300n 2u)',f'Rd s ma {rd}']; meas=['v(ea)','v(mr)','v(ev)','v(mv)']
    else:   # IRQ pulled low by Q1 and released; HSYNC held high by its driver
        o+=['Vs s 0 PULSE(0 1 50n 5n 5n 1u 10u)','Bq mv 0 I=v(mv)*v(s)/10','Vh sh 0 5',f'Rd sh ma {rd}']; meas=['v(ea)','v(mr)']
    T='2.5u' if agg!='hsync' else '700n'
    f=tempfile.mktemp()
    o+=['.ic v(ew)=5',f'.tran .2n {T}','.control','run',f'wrdata {f} v(ea) v(ev) v(mv) v(mr) v(er)','quit','.endc','.end']
    open(f+'.cir','w').write('\n'.join(o)); r=subprocess.run(['timeout','100','ngspice','-b',f+'.cir'],capture_output=True,text=True)
    D=[[float(x) for x in l.split()] for l in open(f if os.path.exists(f) else f+'.data')]
    return [d[0] for d in D],[[d[1+2*j] for d in D] for j in range(5)]
def cross(t,v,lo=.8,hi=2.0):   # number of full logic changes at a TTL input
    s=v[0]>hi; c=0
    for x in v:
        if s and x<lo: s=False;c+=1
        elif not s and x>hi: s=True;c+=1
    return c
for rs in(0,100,220,330):
  print('--- series resistor at U6:',rs,'ohm')
  for worst in(0,1):
    for ram in(True,False):
      t,(ea,ev,mv,mr,er)=run(worst,'hsync',ram,rs)
      print('WORST' if worst else 'typ  ','RAM in ' if ram else 'RAM out','HSYNC edges: PIA sees %d changes (2 expected), %.2f to %.2f V | lowest IRQ at CPU %.2f, at main board %.2f | RESET lowest at main board %.2f'%(cross(t,ea),min(ea),max(ea),min(ev),min(mv),min(mr)))
    t,(ea,ev,mv,mr,er)=run(worst,'irq',True,rs)
    i=next(i for i,x in enumerate(t) if x>1.055e-6); rise=next((t[j] for j in range(i,len(t)) if ev[j]>2.0),9)-1.055e-6; r4=next((t[j] for j in range(i,len(t)) if ev[j]>4.0),9)-1.055e-6
    print('WORST' if worst else 'typ  ','IRQ asserted/released: lowest HSYNC %.2f, lowest RESET %.2f | IRQ rises to 2.0 V in %.0f ns, 4.0 V in %.0f ns'%(min(ea),min(mr),rise*1e9,r4*1e9))
