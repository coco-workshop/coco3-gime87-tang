#!/usr/bin/env python3
# SPDX-License-Identifier: CERN-OHL-S-2.0
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Generates main/ and plug/ schematics (GIME-TANG Rev A, two boards, through-hole). Edit here, not in KiCad.
alloc.json (from place_opt.py) says which signal uses which ribbon wire, memory-address trace and buffer channel."""
import uuid,sys,re
NS=uuid.UUID('6f0f7c1e-1d2b-4e8e-9b3a-0c0c03741014'); seq=[0]
def U():
    seq[0]+=1; return str(uuid.uuid5(NS,str(seq[0])))
ROOT=U(); PROJ='main'; G=2.54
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
    o+=f' (instances (project "{PROJ}" (path "/{ROOT}" (reference "{ref}") (unit 1)))))'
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
box('X05','U',[('1','1A','input'),('3','2A','input'),('5','3A','input'),('9','4A','input'),('11','5A','input'),('13','6A','input'),None,('14','VCC','power_in')],[('2','1Y','open_collector'),('4','2Y','open_collector'),('6','3Y','open_collector'),('8','4Y','open_collector'),('10','5Y','open_collector'),('12','6Y','open_collector'),None,('7','GND','power_in')],12.7)
box('X245','U',[('1','DIR','input'),('19','~{OE}','input'),None]+[(str(2+i),f'A{i}','passive') for i in range(8)],[('20','VCC','power_in'),('10','GND','power_in'),None]+[(str(18-i),f'B{i}','passive') for i in range(8)],15.24)
box('CONN2','J',[('1','1'),('2','2')],[],7.62)
# Tang Nano 20K: header position -> FPGA pin (CoCoTANG symbol, Sipeed pinout)
HL=[73,74,75,85,77,15,16,27,28,25,26,29,30,31,17,20,19,18,'3V3','GND']
HR=[52,53,71,72,'3V3','GND',79,86,49,55,48,51,54,56,41,42,80,76,'GND','5V']  # positions 21..40
def tp(pos,v): return (str(pos),('IO'+str(v)) if isinstance(v,int) else v,'power_out' if (v=='3V3' and pos==19) or (v=='5V' and pos==40) else 'passive')   # 40: the Tang's 5 V (USB, or the CoCo through D1) feeds U6 and U7 since 2026-12-20
box('TANG','U',[tp(i+1,v) for i,v in enumerate(HL)],[tp(40-i,v) for i,v in enumerate(reversed(HR))],25.4)
GIME={1:'GND',2:None,3:None,4:'~{RAS}',5:'~{CAS}',6:'E',7:'Q',8:'RW',9:'~{RESET}',10:'~{WE0}',11:'~{WE1}',20:'~{FIRQ}',21:'~{IRQ}',22:'~{IL0}',23:'~{IL1}',24:'~{IL2}',29:'S2',30:'S1',31:'S0',35:'+5V',39:None,55:'~{VSYNC}',56:'~{HSYNC}',65:None,66:None,67:None,68:None,42:None}
for i in range(8): GIME[12+i]=f'D{i}'
for i in range(4): GIME[25+i]=f'A{i}'
for i in range(12): GIME[43+i]=f'A{4+i}'
for p in (32,33,34,36,37,38,40,41)+tuple(range(57,65)): GIME[p]=None
NM={2:'EXTAL',3:'XTAL',32:'Z0',33:'Z1',34:'Z2',36:'Z3',37:'Z4',38:'Z5',39:'TEST',40:'Z6',41:'Z7',42:'Z8',65:'CVIDEO',66:'B',67:'G',68:'R'}
for i in range(8): NM[57+i]=f'RAMD{7-i}'
def gp(n):
    nm=GIME[n] or NM[n]; nm={'GND':'VSS','+5V':'VDD'}.get(nm,nm); return (str(n),nm,'power_out' if n==1 else 'passive')
box('GIME_PLUG','J',[gp(n) for n in range(1,35)],[gp(n) for n in range(68,34,-1)],22.86)
from layout import PLUGPINS
box('GIME_PLUG','J',[gp(n) for n in PLUGPINS if n<35],[gp(n) for n in reversed(PLUGPINS) if n>34],22.86)
box('CONN12','J',[(str(i),str(i)) for i in range(1,13)],[],10.16)
box('CONN12P','J',[(str(i),str(i),'power_out' if i in(11,12) else 'passive') for i in range(1,13)],[],10.16)
box('CONN20','J',[(str(i),str(i)) for i in range(1,21,2)],[(str(i),str(i)) for i in range(2,21,2)],12.7)
import json,os
ALLOC=json.load(open('alloc.json')) if os.path.exists('alloc.json') else {}
J3=ALLOC.get('J3') or ['GND']+[f'A{i}' for i in range(5)]+['GND']+[f'A{i}' for i in range(5,11)]+['GND']+[f'A{i}' for i in range(11,16)]+['GND']
J4=ALLOC.get('J4') or ['GND','E','GND','Q','GND','S0','S1','S2','RW','GND']+[f'D{i}' for i in range(4)]+['GND']+[f'D{i}' for i in range(4,8)]+['GND']
Z=ALLOC.get('Z') or dict(zip(['~{HSYNC}','~{VSYNC}','~{IRQ}','~{FIRQ}','~{RESET}','~{IL0}','~{IL1}','~{IL2}'],range(8)))  # signal -> Zn
CN4Z={0:3,1:4,2:5,3:6,6:7,5:8,4:9,7:10,8:11}; IC6Z={0:32,1:33,2:34,3:36,4:37,5:38,6:40,7:41,8:42}  # Athena netlist
PERM=ALLOC.get('perm',{})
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

def finish(proj,title):
    global out,parts
    os.makedirs(proj,exist_ok=True)
    doc=f'(kicad_sch (version 20231120) (generator "gen_sch") (generator_version "8.0") (uuid "{ROOT}") (paper "A3") (title_block (title "{title}") (date "2026-12-09") (rev "A draft") (company "coco-workshop")) (lib_symbols '+'\n'.join(s for s,_ in syms.values())+')\n'+'\n'.join(out)+f'\n(sheet_instances (path "/" (page "1"))))\n'
    open(f'{proj}/{proj}.kicad_sch','w').write(doc)
    if not os.path.exists(f'{proj}/{proj}.kicad_pro'): open(f'{proj}/{proj}.kicad_pro','w').write('{"meta":{"filename":"%s.kicad_pro","version":1}}'%proj)
    open('GT.kicad_sym','w').write('(kicad_symbol_lib (version 20231120) (generator "gen_sch") '+'\n'.join(s.replace('(symbol "GT:','(symbol "') for s,_ in syms.values())+')\n')
    open(f'{proj}/sym-lib-table','w').write('(sym_lib_table (version 7) (lib (name "GT")(type "KiCad")(uri "${KIPRJMOD}/../GT.kicad_sym")(options "")(descr "")))\n')
    fl=sorted({f.split(':')[0] for _,_,f,_ in parts if f}-{'GT'})
    open(f'{proj}/fp-lib-table','w').write('(fp_lib_table (version 7) (lib (name "GT")(type "KiCad")(uri "${KIPRJMOD}/../GT.pretty")(options "")(descr "")) '+' '.join(f'(lib (name "{n}")(type "KiCad")(uri "${{KICAD10_FOOTPRINT_DIR}}/{n}.pretty")(options "")(descr ""))' for n in fl)+')\n')
    open(f'{proj}/bom.csv','w').write('Reference,Value,Footprint\n'+''.join(f'{r},"{v}",{f}\n' for r,v,f,_ in parts))
    out=[];parts=[]
HDR='Connector_PinHeader_2.54mm:PinHeader_'
# ================= main board
DIP='Package_DIP:DIP-20_W7.62mm'; RH='Resistor_THT:R_Axial_DIN0207_L6.3mm_D2.5mm_P10.16mm_Horizontal'; RV='Resistor_THT:R_Axial_DIN0207_L6.3mm_D2.5mm_P2.54mm_Vertical'
place('TANG','U1','Tang Nano 20K on 2 x 1x20 machined socket strips Mill-Max 310-43-120-41-001000',355,66,tn,'GT:TangNano20K_Sockets')
def c20(ref,l,x,y): place('CONN20',ref,'HLW20R-2C7LF 20-way FFC',x,y,{str(i+1):l[i] for i in range(20)},'GT:HLW20R-2C7LF')
c20('J3',J3,60,45); c20('J4',J4,60,90)
n4={str(i):None for i in range(1,13)}; n4['1']=n4['12']='GND'; n4['2']='~{RAS}'
for sig,z in Z.items(): n4[str(CN4Z[z])]=sig
place('CONN12','J5','1x12 pins to CN4 (underside), double-plastic header, 6 mm spacing, 3/6 mm ends: see BOARDS',60,145,n4,HDR+'1x12_P2.54mm_Vertical')
n5={str(i):None for i in range(1,13)}; n5['1']=n5['12']='GND'; n5['6']='~{CAS}'; n5['8']='~{WE0}'
place('CONN12','J6','1x12 pins to CN5 (underside), double-plastic header, 6 mm spacing, 3/6 mm ends: see BOARDS',60,195,n5,HDR+'1x12_P2.54mm_Vertical')
n6={str(i):None for i in range(1,13)}; n6['1']=n6['12']='GND'; n6['2']='~{WE1}'; n6['11']='+5V'
place('CONN12P','J7','1x12 pins to CN6 (underside), double-plastic header, 6 mm spacing, 3/6 mm ends: see BOARDS',60,245,n6,HDR+'1x12_P2.54mm_Vertical')
text('Flat cables to the plug board',35,24,1.6,True); text('Memory connectors: power, grounds, RAM held off,\\nand eight slow signals on the memory-address traces',30,112,1.5,True)
def x245(ref,val,x,y,dirn,oe,a,b,vcc):
    n={'1':dirn,'19':oe,'20':vcc,'10':'GND'}
    for i in range(8): k=PERM.get(ref,list(range(8)))[i]; n[str(2+i)]=a[k]; n[str(18-i)]=b[k]
    place('X245',ref,val,x,y,n,DIP)
LV='SN74LVC245AN'
x245('U2',LV,150,50,'GND','~{MP_LO_OE}',[f'MP{i}' for i in range(8)],[f'A{i}' for i in range(8)],'+3V3')
x245('U3',LV,150,95,'GND','~{MP_HI_OE}',[f'MP{i}' for i in range(8)],[f'A{8+i}' for i in range(8)],'+3V3')
x245('U4',LV,150,140,'RW','~{DATA_OE}',[f'FD{i}' for i in range(8)],[f'DX{i}' for i in range(8)],'+3V3')
x245('U5',LV,150,185,'GND','GND',['RW_3V','RESET_3V','IL0_3V','IL1_3V','IL2_3V',None,None,None],['RW','~{RESET}','~{IL0}','~{IL1}','~{IL2}','GND','GND','GND'],'+3V3')
x245('U6','SN74AHCT245N',150,230,'TANG_5V','~{U6_OE}',['E_3V','Q_3V','S0_3V','S1_3V','S2_3V','HS_3V','VS_3V','GND'],['E','Q','S0','S1','S2','HS_5V','VS_5V',None],'TANG_5V')
text('Address, low half (read at rest)',132,28); text('Address, high half',132,73); text('CPU data; direction is the CPU R/W line',132,118); text('Inputs, 5 V to 3.3 V',132,163); text('Outputs, 3.3 V to 5 V',132,208)
rn=[1]
RL='Resistor_THT:R_Axial_DIN0204_L3.6mm_D1.6mm_P7.62mm_Horizontal'   # small, lying: fits beside U7 under the Tang
FPO={'R18':RV,'R23':RL,'R25':RL,'R28':RL,'R24':RV,'R26':RV,'R27':RV,'R31':RV}   # 2026-12-19 U7 placement
def R(val,a,b,x,y,fp=None):
    place('R',f'R{rn[0]}',val,x,y,{'1':a,'2':b},FPO.get(f'R{rn[0]}') or fp or (RV if rn[0]<=8 else RH),rv=(0,-3.4) if 0 else (-0.0,-4.6)); rn[0]+=1
text('Data-bus series resistors',215,30,1.6,True)
for i in range(8): R('33',f'DX{i}',f'D{i}',230,40+i*9)
text('Power-up defaults while the FPGA loads',215,117,1.6,True)
y=127
for val,a,b in(('10k','+3V3','~{MP_LO_OE}'),('10k','+3V3','~{MP_HI_OE}'),('10k','+3V3','~{DATA_OE}'),('4.7k','E_3V','GND'),('4.7k','Q_3V','GND'),('10k','+3V3','S0_3V'),('10k','+3V3','S1_3V'),('10k','+3V3','S2_3V'),('10k','+3V3','HS_3V'),('10k','+3V3','VS_3V')): R(val,a,b,230,y); y+=9
text('Motherboard RAM held off',215,220,1.6,True)
y=230
for n in('~{RAS}','~{CAS}','~{WE0}','~{WE1}'): R('4.7k','+5V',n,230,y); y+=9
text('Open-drain drivers (2026-12-19, replace Q1-Q3): an inverter, so pin high = line low. The 10 k input pull-ups\\nhold all three lines low (CPU in reset) until the FPGA drives its pins. Series resistors limit the current if a GIME\\nis left in its socket; R31 is the /RESET pull-up (the motherboard has only 100 k).',290,114,1.5)
place('X05','U7','CD74ACT05E',345,140,{'1':'IRQ_DRV','2':'IRQ_OD','3':'FIRQ_DRV','4':'FIRQ_OD','5':'RESET_DRV','6':'RESET_OD','9':'COCO_ON','8':'~{U6_OE}','11':'GND','10':None,'13':'GND','12':None,'14':'TANG_5V','7':'GND'},'Package_DIP:DIP-14_W7.62mm')
for val,a,b,x,y in(('10k','+3V3','IRQ_DRV',300,134),('100','IRQ_OD','~{IRQ}',390,134),('10k','+3V3','FIRQ_DRV',300,143),('100','FIRQ_OD','~{FIRQ}',390,143),('220','RESET_OD','~{RESET}',390,152),('10k','+3V3','RESET_DRV',300,152)): R(val,a,b,x,y)
text('Sync series resistors (ringing on the memory-address traces)',290,166,1.5)
R('220','HS_5V','~{HSYNC}',300,175,'Resistor_THT:R_Axial_DIN0204_L3.6mm_D1.6mm_P7.62mm_Horizontal'); R('220','VS_5V','~{VSYNC}',345,175,'Resistor_THT:R_Axial_DIN0204_L3.6mm_D1.6mm_P7.62mm_Horizontal')
R('4.7k','+5V','~{RESET}',390,175,RV)
text('U6 and U7 run from the Tang 5 V (D1 side), so the FPGA never drives an unpowered chip (USB on, CoCo off).\\nU7 gate 4 enables U6 only while the CoCo 5 V is up (2026-12-20, review m5).',290,232,1.4)
R('10k','+5V','COCO_ON',300,242,RL); R('10k','TANG_5V','~{U6_OE}',345,242,RL)
text('Power',290,186,1.6,True)
place('D','D1','1N5817',305,198,{'2':'+5V','1':'TANG_5V'},'Diode_THT:D_DO-41_SOD81_P10.16mm_Horizontal',rv=(0,-5))
cn=1
for i,(val,a) in enumerate((('47uF 10V','+5V'),('22uF 10V','TANG_5V'),('100nF','+3V3'),('100nF','+3V3'),('100nF','+3V3'),('100nF','+3V3'),('100nF','TANG_5V'),('10uF 10V','+3V3'),('100nF','TANG_5V'))):
    place('C',f'C{cn}',val,305+(i%2)*55,215+(i//2)*11,{'1':a,'2':'GND'},'Capacitor_THT:CP_Radial_D5.0mm_P2.00mm' if 'uF' in val else 'Capacitor_THT:C_Axial_L3.8mm_D2.6mm_P7.50mm_Horizontal' if cn==9 else 'Capacitor_THT:C_Disc_D3.0mm_W1.6mm_P2.50mm',rv=(0,-5)); cn+=1   # C9 lies flat under the Tang
text('GIME-TANG main board, Rev A',20,12,3,True)
text('Remove the GIME and any RAM board first. HDMI only: R, G, B and CVIDEO are not driven.\\nNo card in the Tang TF slot in the base build (IO80 and IO85 are shared with it).',20,19,1.6)

finish('main','GIME-TANG main board')
# ================= plug board
ROOT=U(); PROJ='plug'
G2={str(n):None for n in PLUGPINS}
for n,v in GIME.items():
    if n in PLUGPINS and v and v not in('+5V','~{RAS}','~{CAS}','~{WE0}','~{WE1}'): G2[str(n)]=v
for sig,z in Z.items(): G2[str(IC6Z[z])]=sig
place('GIME_PLUG','J1','68-pin PLCC plug: 4 x Samtec TMS-117-01-L-S strips, all 68 positions, 1.27 mm',100,120,G2,'GT:PLCC68_Plug_THT')
for ref,l,y in(('J3',J3,60),('J4',J4,120)): place('CONN20',ref,'HLW20R-2C7LF 20-way FFC',220,y,{str(i+1):l[i] for i in range(20)},'GT:HLW20R-2C7LF')
text('GIME-TANG plug board, Rev A',20,12,3,True)
text('The eight slow signals go out on Z0-Z7, the memory-address traces to CN4: the RAM must be held off by the main board.\\nNever fit a RAM board with this plug in place.',20,19,1.6)
finish('plug','GIME-TANG plug board')
# ================= debug socket board (REQUIREMENTS "Debug socket board", 2026-12-21): the plug board plus J8, a 2x14
# (holes only) carrying the 21 GIME pins the plug board leaves unconnected, and 7 grounds. +5V on J8 is the CoCo's supply, unprotected.
ROOT=U(); PROJ='plugdbg'
from layout import J8PINS
box('GIME_PLUG68','J',[gp(n) for n in range(1,35)],[gp(n) for n in range(68,34,-1)],22.86)
box('CONN28','J',[(str(i),str(i)) for i in range(1,29,2)],[(str(i),str(i)) for i in range(2,29,2)],10.16)
FN={n:(GIME[n] or NM[n]) for n in range(1,69)}
G3=dict(G2)
for n in range(1,69):
    if G3.get(str(n)) is None and FN[n] in J8PINS: G3[str(n)]=FN[n]
place('GIME_PLUG68','J1','68-pin PLCC plug: 4 x Samtec TMS-117-01-L-S strips, all 68 positions, 1.27 mm',100,120,G3,'GT:PLCC68_Plug_THT_All')
for ref,l,y in(('J3',J3,60),('J4',J4,120)): place('CONN20',ref,'HLW20R-2C7LF 20-way FFC',220,y,{str(i+1):l[i] for i in range(20)},'GT:HLW20R-2C7LF')
place('CONN28','J8','DNP: 2x14 header holes 2.54 mm, not fitted: the unused GIME pins',220,190,{str(i+1):v for i,v in enumerate(J8PINS)},HDR+'2x14_P2.54mm_Vertical')
text('GIME-TANG debug socket board, Rev A',20,12,3,True)
text('The plug board plus J8: the 21 GIME pins the plug board leaves unconnected. Bench use: +5V on J8 is the CoCo supply, unprotected.\\nNever fit a RAM board with this plug in place.',20,19,1.6)
finish('plugdbg','GIME-TANG debug socket board')
