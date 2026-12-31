#!/usr/bin/env python3
# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Generates gime_tang.kicad_sch (GIME-TANG Rev A adapter). Edit here, not in KiCad."""
import uuid,sys,re
NS=uuid.UUID('6f0f7c1e-1d2b-4e8e-9b3a-0c0c03741014'); seq=[0]
def U():
    seq[0]+=1; return str(uuid.uuid5(NS,str(seq[0])))
ROOT=U(); G=2.54
F='(effects (font (size 1.27 1.27))%s)'
syms={}; out=[]; parts=[]
def pin(num,name,x,y,ang,typ='passive',ln=2.54,hide=False):
    return f'(pin {typ} line (at {x} {y} {ang}) (length {ln}) (name "{name}" (effects (font (size 1.0 1.0)))) (number "{num}" (effects (font (size 0.9 0.9)))))'
def defsym(name,ref,body,pins,hidepn=False):
    """pins: list of (num,name,x,y,ang,type)"""
    hp='(pin_numbers (hide yes)) (pin_names (offset 0) (hide yes))' if hidepn else '(pin_names (offset 0.6))'
    s=f'(symbol "GT:{name}" {hp} (exclude_from_sim no) (in_bom yes) (on_board yes) (property "Reference" "{ref}" (at 0 0 0) {F%""}) (property "Value" "{name}" (at 0 0 0) {F%""}) (property "Footprint" "" (at 0 0 0) (effects (font (size 1.27 1.27)) (hide yes))) (property "Datasheet" "" (at 0 0 0) (effects (font (size 1.27 1.27)) (hide yes))) (property "Description" "" (at 0 0 0) (effects (font (size 1.27 1.27)) (hide yes))) (symbol "{name}_0_1" {body}) (symbol "{name}_1_1" '+' '.join(pin(*p[:6],ln=(p[6] if len(p)>6 else 2.54)) for p in pins)+'))'
    syms[name]=(s,{p[0]:p for p in pins})
def rect(x1,y1,x2,y2): return f'(rectangle (start {x1} {y1}) (end {x2} {y2}) (stroke (width 0.2) (type default)) (fill (type background)))'
def line(*pts): return '(polyline (pts '+' '.join(f'(xy {x} {y})' for x,y in pts)+') (stroke (width 0.2) (type default)) (fill (type none)))'
def box(name,ref,left,right,w):
    n=max(len(left),len(right)); h=(n+1)*G/2; h=round(h/1.27)*1.27; top=round(((n-1)*G/2)/1.27)*1.27; ps=[]
    for side,lst,x,a in(('l',left,-w/2-2.54,0),('r',right,w/2+2.54,180)):
        for i,p in enumerate(lst):
            if p: ps.append((p[0],p[1],x,round(top-i*G,3),a,p[2] if len(p)>2 else 'passive'))
    defsym(name,ref,rect(-w/2,top+G,w/2,top-(n)*G),ps)
def place(name,ref,value,x,y,nets,fp='',props={},rv=None):
    """nets: pin->net (None = no-connect)"""
    x=round(round(x/1.27)*1.27,3); y=round(round(y/1.27)*1.27,3)
    s,ps=syms[name]; rx,ry=rv or (0,-3.0)
    ys=[p[3] for p in ps.values()]; t=max(ys)
    if rv is None: rx,ry=0,-(t+5.5)
    o=f'(symbol (lib_id "GT:{name}") (at {x} {y} 0) (unit 1) (exclude_from_sim no) (in_bom yes) (on_board yes) (dnp no) (uuid "{U()}") (property "Reference" "{ref}" (at {x+rx} {round(y+ry,2)} 0) {F%""}) (property "Value" "{value}" (at {x+rx} {round(y+ry+2,2)} 0) {F%""}) (property "Footprint" "{fp}" (at {x} {y} 0) (effects (font (size 1.27 1.27)) (hide yes)))'
    for k,v in props.items(): o+=f' (property "{k}" "{v}" (at {x} {y} 0) (effects (font (size 1.27 1.27)) (hide yes)))'
    o+=f' (instances (project "gime_tang" (path "/{ROOT}" (reference "{ref}") (unit 1)))))'
    out.append(o); parts.append((ref,value,fp,props))
    for n,p in ps.items():
        assert n in nets,(ref,n,p[1]); net=nets[n]; px,py=round(x+p[2],3),round(y-p[3],3)
        if net is None: out.append(f'(no_connect (at {px} {py}) (uuid "{U()}"))'); continue
        d={0:-1,180:1}[p[4]]; ex=round(px+d*2.54,3)
        out.append(f'(wire (pts (xy {px} {py}) (xy {ex} {py})) (stroke (width 0) (type default)) (uuid "{U()}"))')
        j='right' if d<0 else 'left'
        out.append(f'(label "{net}" (at {ex} {py} {180 if d<0 else 0}) (effects (font (size 1.1 1.1)) (justify {j} bottom)) (uuid "{U()}"))')
def text(s,x,y,sz=1.5,bold=False): out.append(f'(text "{s}" (exclude_from_sim no) (at {x} {y} 0) (effects (font (size {sz} {sz}){" (bold yes)" if bold else ""}) (justify left top)) (uuid "{U()}"))')
# ---- symbols
defsym('R','R',rect(-2.54,1,2.54,-1),[('1','~',-5.08,0,0,'passive'),('2','~',5.08,0,180,'passive')],True)
defsym('C','C',line((-0.5,2),(-0.5,-2))+line((0.5,2),(0.5,-2)),[('1','~',-5.08,0,0,'passive',4.58),('2','~',5.08,0,180,'passive',4.58)],True)
defsym('D','D',line((-1.5,1.5),(-1.5,-1.5),(1.5,0),(-1.5,1.5))+line((1.5,1.5),(1.5,-1.5)),[('2','A',-5.08,0,0,'passive',3.58),('1','K',5.08,0,180,'passive',3.58)],True)
box('NPN','Q',[('1','B')],[('3','C'),('2','E')],7.62)
box('X245','U',[('1','DIR','input'),('19','~{OE}','input'),None]+[(str(2+i),f'A{i}','passive') for i in range(8)],[('20','VCC','power_in'),('10','GND','power_in'),None]+[(str(18-i),f'B{i}','passive') for i in range(8)],15.24)
box('CONN2','J',[('1','1'),('2','2')],[],7.62)
# Tang Nano 20K: header position -> FPGA pin (CoCoTANG symbol, Sipeed pinout)
HL=[73,74,75,85,77,15,16,27,28,25,26,29,30,31,17,20,19,18,'3V3','GND']
HR=[52,53,71,72,'3V3','GND',79,86,49,55,48,51,54,56,41,42,80,76,'GND','5V']  # positions 21..40
def tp(pos,v): return (str(pos),('IO'+str(v)) if isinstance(v,int) else v,'power_out' if (v=='3V3' and pos==19) else 'passive')
box('TANG','U',[tp(i+1,v) for i,v in enumerate(HL)],[tp(40-i,v) for i,v in enumerate(reversed(HR))],25.4)
GIME={1:'GND',2:None,3:None,4:'~{RAS}',5:'~{CAS}',6:'E',7:'Q',8:'RW',9:'~{RESET}',10:'~{WE0}',11:'~{WE1}',20:'~{FIRQ}',21:'~{IRQ}',22:'~{IL0}',23:'~{IL1}',24:'~{IL2}',29:'S2',30:'S1',31:'S0',35:'+5V',39:None,55:'~{VSYNC}',56:'~{HSYNC}',65:None,66:None,67:None,68:None,42:None}
for i in range(8): GIME[12+i]=f'D{i}'
for i in range(4): GIME[25+i]=f'A{i}'
for i in range(12): GIME[43+i]=f'A{4+i}'
for p in (32,33,34,36,37,38,40,41)+tuple(range(57,65)): GIME[p]=None
NM={2:'EXTAL',3:'XTAL',32:'Z0',33:'Z1',34:'Z2',36:'Z3',37:'Z4',38:'Z5',39:'TEST',40:'Z6',41:'Z7',42:'Z8',65:'CVIDEO',66:'B',67:'G',68:'R'}
for i in range(8): NM[57+i]=f'RAMD{7-i}'
def gp(n):
    nm=GIME[n] or NM[n]; nm={'GND':'VSS','+5V':'VDD'}.get(nm,nm); return (str(n),nm,'power_out' if n in(1,35) else 'passive')
box('GIME_PLUG','J',[gp(n) for n in range(1,35)],[gp(n) for n in range(68,34,-1)],22.86)
# ---- FPGA pin -> net, read from the constraint file so the two cannot drift apart
cst={}
for m in re.finditer(r'IO_LOC "([^"]+)" (\d+);',open('../fpga/gime_tang.cst').read()): cst[m[1]]=int(m[2])
NET={'mp_lo_oe_n':'~{MP_LO_OE}','mp_hi_oe_n':'~{MP_HI_OE}','data_oe_n':'~{DATA_OE}','rw_pin':'RW_3V','reset_pin':'RESET_3V','e_out':'E_3V','q_out':'Q_3V','hs_n':'HS_3V','fs_n':'VS_3V','irq_drive':'IRQ_DRV','firq_drive':'FIRQ_DRV','reset_drive':'RESET_DRV'}
for i in range(8): NET[f'mp[{i}]']=f'MP{i}'; NET[f'cpu_data[{i}]']=f'FD{i}'
for i in range(3): NET[f'sam_s[{i}]']=f'S{i}_3V'; NET[f'il_n[{i}]']=f'IL{i}_3V'
f2n={cst[k]:v for k,v in NET.items()}
tn={}
for i,v in enumerate(HL): tn[str(i+1)]=f2n[v] if isinstance(v,int) else {'3V3':'+3V3','GND':'GND'}[v]
for i,v in enumerate(HR): tn[str(21+i)]=f2n[v] if isinstance(v,int) else {'3V3':'+3V3','GND':'GND','5V':'TANG_5V'}[v]
S20='Package_SO:SOIC-20W_7.5x12.8mm_P1.27mm'; R8='Resistor_SMD:R_0805_2012Metric'; C8='Capacitor_SMD:C_0805_2012Metric'
place('GIME_PLUG','J1','Winslow W9327 68-pin PLCC plug',58,120,{str(n):v for n,v in GIME.items()},'GT:PLCC68_Plug_W9327')
place('TANG','U1','Tang Nano 20K on 2 x 1x20 SMD sockets',355,66,tn,'GT:TangNano20K_SMD_Sockets')
def x245(ref,val,x,y,dirn,oe,a,b,vcc):
    n={'1':dirn,'19':oe,'20':vcc,'10':'GND'}
    for i in range(8): k=PERM.get(ref,list(range(8)))[i]; n[str(2+i)]=a[k]; n[str(18-i)]=b[k]
    place('X245',ref,val,x,y,n,S20)
import json,os
PERM=json.load(open('perm.json')) if os.path.exists('perm.json') else {}  # which signal uses which buffer channel (set by place_opt.py)
LV='SN74LVC245A'
x245('U2',LV,150,50,'GND','~{MP_LO_OE}',[f'MP{i}' for i in range(8)],[f'A{i}' for i in range(8)],'+3V3')
x245('U3',LV,150,95,'GND','~{MP_HI_OE}',[f'MP{i}' for i in range(8)],[f'A{8+i}' for i in range(8)],'+3V3')
x245('U4',LV,150,140,'RW','~{DATA_OE}',[f'FD{i}' for i in range(8)],[f'DX{i}' for i in range(8)],'+3V3')
x245('U5',LV,150,185,'GND','GND',['RW_3V','RESET_3V','IL0_3V','IL1_3V','IL2_3V',None,None,None],['RW','~{RESET}','~{IL0}','~{IL1}','~{IL2}','GND','GND','GND'],'+3V3')
x245('U6','SN74AHCT245',150,230,'+5V','GND',['E_3V','Q_3V','S0_3V','S1_3V','S2_3V','HS_3V','VS_3V','GND'],['E','Q','S0','S1','S2','~{HSYNC}','~{VSYNC}',None],'+5V')
text('Address, low half (read at rest)',132,28); text('Address, high half',132,73); text('CPU data; direction is the CPU R/W line',132,118); text('Inputs, 5 V to 3.3 V',132,163); text('Outputs, 3.3 V to 5 V',132,208)
rn=[1]
def R(val,a,b,x,y):
    place('R',f'R{rn[0]}',val,x,y,{'1':a,'2':b},R8,rv=(0,-3.4) if 0 else (-0.0,-4.6)); rn[0]+=1
text('Data-bus series resistors',215,30,1.6,True)
for i in range(8): R('33',f'DX{i}',f'D{i}',230,40+i*9)
text('Power-up defaults while the FPGA loads',215,117,1.6,True)
y=127
for val,a,b in(('10k','+3V3','~{MP_LO_OE}'),('10k','+3V3','~{MP_HI_OE}'),('10k','+3V3','~{DATA_OE}'),('4.7k','E_3V','GND'),('4.7k','Q_3V','GND'),('10k','+3V3','S0_3V'),('10k','+3V3','S1_3V'),('10k','+3V3','S2_3V'),('10k','+3V3','HS_3V'),('10k','+3V3','VS_3V')): R(val,a,b,230,y); y+=9
text('Motherboard RAM held off',215,220,1.6,True)
y=230
for n in('~{RAS}','~{CAS}','~{WE0}','~{WE1}'): R('4.7k','+5V',n,230,y); y+=9
text('Open-collector drivers (pin high = line low). RESET_DRV is pulled up,\\nso the CPU stays in reset until the FPGA is running.',290,117,1.5)
y=134
for k,(q,drv,ln) in enumerate((('Q1','IRQ_DRV','~{IRQ}'),('Q2','FIRQ_DRV','~{FIRQ}'),('Q3','RESET_DRV','~{RESET}'))):
    R('4.7k',drv,f'{q}_B',300,y); place('NPN',q,'MMBT3904',345,y,{'1':f'{q}_B','3':ln,'2':'GND'},'Package_TO_SOT_SMD:SOT-23'); y+=16
    if k<2: R('10k',f'{q}_B','GND',390,y-16)
    else: R('4.7k','+3V3','RESET_DRV',390,y-16)
text('Power',290,186,1.6,True)
place('D','D1','SS14',305,198,{'2':'+5V','1':'TANG_5V'},'Diode_SMD:D_SMA',rv=(0,-5))
place('CONN2','J2','Extra 5 V / GND lead',360,200,{'1':'+5V','2':'GND'},'Connector_PinHeader_2.54mm:PinHeader_1x02_P2.54mm_Vertical')
text('J2: the socket has ONE ground pin. Wire J2 to the\\nmotherboard 5 V and GND for a solid return.',330,206,1.3)
cn=1
for i,(val,a) in enumerate((('47uF 10V','+5V'),('22uF 10V','TANG_5V'),('100nF','+3V3'),('100nF','+3V3'),('100nF','+3V3'),('100nF','+3V3'),('100nF','+5V'),('10uF 10V','+3V3'))):
    place('C',f'C{cn}',val,305+(i%2)*55,215+(i//2)*11,{'1':a,'2':'GND'},'Capacitor_SMD:C_1210_3225Metric' if 'uF' in val else C8,rv=(0,-5)); cn+=1
text('GIME-TANG Rev A DRAFT: not reviewed, not built',20,12,3,True)
text('Remove the GIME and the RAM board (Triad) before fitting. HDMI only: R, G, B and CVIDEO are not driven.\\nNo card in the Tang TF slot (IO80 and IO85 are shared with it).',20,19,1.6)
doc=f'(kicad_sch (version 20231120) (generator "gen_sch") (generator_version "8.0") (uuid "{ROOT}") (paper "A3") (title_block (title "GIME-TANG adapter") (date "2026-12-08") (rev "A draft") (company "coco-workshop")) (lib_symbols '+'\n'.join(s for s,_ in syms.values())+')\n'+'\n'.join(out)+f'\n(sheet_instances (path "/" (page "1"))))\n'
open('gime_tang.kicad_sch','w').write(doc)
json_pro='{"meta":{"filename":"gime_tang.kicad_pro","version":1}}'
if not os.path.exists('gime_tang.kicad_pro'): open('gime_tang.kicad_pro','w').write(json_pro)
lib='(kicad_symbol_lib (version 20231120) (generator "gen_sch") '+'\n'.join(s.replace('(symbol "GT:','(symbol "') for s,_ in syms.values())+')\n'
open('GT.kicad_sym','w').write(lib)
open('sym-lib-table','w').write('(sym_lib_table (version 7) (lib (name "GT")(type "KiCad")(uri "${KIPRJMOD}/GT.kicad_sym")(options "")(descr "")))\n')
fl=sorted({"MountingHole"}|{f.split(':')[0] for _,_,f,_ in parts if f})
open('fp-lib-table','w').write('(fp_lib_table (version 7) (lib (name "GT")(type "KiCad")(uri "${KIPRJMOD}/GT.pretty")(options "")(descr "")) '+' '.join(f'(lib (name "{n}")(type "KiCad")(uri "${{KICAD10_FOOTPRINT_DIR}}/{n}.pretty")(options "")(descr ""))' for n in fl if n!='GT')+')\n')
open('bom.csv','w').write('Reference,Value,Footprint\n'+''.join(f'{r},"{v}",{f}\n' for r,v,f,_ in parts))
