"""Palma, in metres. Design coordinates are east, south, elevation."""
from pathlib import Path
exec((Path(__file__).parent/'common.py').read_text())
# Street, raised island and inset pool
exec((Path(__file__).parent/'street.py').read_text())
box(1.5,2,-.10,7,6,.035,pool)
aqua=mat('Mosaic',0x20948f,.28,0,.94 if night else .65)
box(1.5,2,-.158,7,6,.026,aqua)
grout=mat('Turquoise grout',0x196c68,.26,0,.24)
for i in range(34):box(-1.8+.2*i,2,-.14,.009,5.85,.008,grout,0)
for i in range(29):box(1.5,-.8+.2*i,-.14,6.83,.009,.008,grout,0)
for j in range(2):
    for i in range(14):box(-1.75+i*.5,4.86 if j else -.86,.01,.496,.29,.09,iv)
    for i in range(11):box(-1.86 if j else 4.86,-.5+i*.5,.01,.29,.496,.09,iv)
for x in [.1,.76]:
    tube([(x,5,.01)]+[(x,4.64+.36*cos(i*pi/24),.38+.36*sin(i*pi/24)) for i in range(25)]+[(x,4.28,-.14)],.035,metal)
for x in [-1.2,1.5,4.2]:light(x,-.48,.045,0x7cfff7,12 if night else 0,.16)
# Rounded corner pavilion
def outline(r,z):
    return [(-6+cx+r*cos((j+i/32)*pi/2),cy+r*sin((j+i/32)*pi/2),z) for j,(cx,cy) in enumerate([(1.12,3.76),(-1.12,3.76),(-1.12,-3.76),(1.12,-3.76)]) for i in range(33)]
def band(z,h,r,m):
    loops('Pavilion', [outline(r,z),outline(r,z+h)],m,min(.023,h*.28))
pane=mat('Tinted glass',0xfce4c5,.105)
pane.node_tree.nodes['Principled BSDF'].inputs['Transmission Weight'].default_value=.94
for base in (0,3):
    low=base+(.48 if base==0 else .99)
    high=base+(2.58 if base==0 else 2.29)
    band(base,low-base,1.54,teal if not base else rose)
    band(high,base+3-high,1.54,rose)
    band(low-.07,.092,1.63,iv);band(high,.115,1.69,iv)
    # Hollow curved curtain wall
    rings=[outline(1.5,h) for h in (low,high)]
    N=len(rings[0])
    mesh('Bent glazing',sum(rings,[]),[(i,(i+1)%N,(i+1)%N+N,i+N) for i in range(N) if base or i!=98],pane)
    for s in [-1,1]:
        for j in range(9):
            a=j*pi/16;x=-6+s*(1.12+1.53*sin(a));y=3.76+1.53*cos(a)
            tube([(x,y,low),(x,y,high)],.018,brass)
    for i in range(1,6):
        pts=outline(1.53,low+i*(high-low)/6)
        tube([(x,-y,z) for x,y,z in (pts+[pts[0]] if base else pts[99:]+pts[:99])],.018,brass)
    for j in range(19):
        y=3.67-j*.38
        box(-3.34,y,(high+low)/2,.062,.036,high-low,brass)
    for y in (-2.8,-.4,2.1):box(-3.35,y,base+1.5,.26,.49,2.98,rose,.08)
    box(-6,-.3,base+1.45,4.7,.15,2.9,iv)
    box(-6,2,base+.81,2.94,.83,.77,teal,.06)
    box(-6,2,base+1.24,3.05,.91,.11,iv)
    for x in [-7.45,-4.55]:
        light(x,3.73,base+1.78,0xffbc78,36 if night else 3)
        cyl(x,2,base+1.58,.18,.35,lamp,.11)
for z,h,r,m in [(2.8,.42,1.95,iv),(2.84,.045,1.99,pink),(3.05,.043,1.99,pink),(5.8,.13,1.64,teal),(6,.43,1.58,teal),(6.42,.065,1.62,iv),(6.485,.015,1.39,roof)]:band(z,h,r,m)
for i in range(-2,3):
    h=5.02-abs(i)*.29
    box(-6+i*.39,5.31,3.16+h/2,.46,.7,h,teal,.22)
    if abs(i)<2:tube([(-6+i*.39,5.69,3.77),(-6+i*.39,5.69,3+h)],.028,pink)
exec((Path(__file__).parent/'lobby.py').read_text())
for s in [-1,1]:
    box(-6+s*1.07,5.34,1.36,.13,.28,2.72,iv)
    box(-6+s*.52,5.37,1.35,1,.04,2.6,entry)
    box(-6+s*.12,5.48,1.3,.04,.055,.67,brass)
    light(-6+s*1.7,5.69,2.19,0xffb367,15 if night else 0)
    cyl(-6+s*1.7,5.49,2.2,.112,.27,lamp)
for i in range(-5,6):
    for j in range(5):box(-6+i*.25,5.56+j*.25,.026,.245,.245,.049,iv if (i+j)%2 else black)
# Rooms, corridor, staircase
box(0,-6,3,16,4,6,teal,.105)
for h in [3,6]:
    box(0,-5.24,h,16.32,6,.21,iv,.086)
    for j in range(4):
        x=-2+j*2.76
        box(x,-3.76,h-1.03,.24,.035,.14,brass)
        box(x+.33,-3.76,h-1.79,.123,.032,.265,brass)
        box(x,-3.93,h-1.71,1.07,.17,2.4,iv)
        box(x,-3.82,h-1.72,.94,.09,2.32,mat('Enamel',0x388781,.32))
        box(x+.33,-3.73,h-1.79,.09,.12,.14,brass)
        box(x+1.42,-3.94,h-1.44,1.55,.15,1.45,iv)
        box(x+1.42,-3.84,h-1.44,1.43,.06,1.34,glass)
        for k in range(-5,6):box(x+1.42,-3.79,h-1.44+k*.113,1.45,.105,.035,iv)
        cyl(x-.63,-3.68,h-1.08,.095,.27,lamp)
        light(x-.63,-3.41,h-1.08,0xffbb7d,24 if night else 0)
    box(0,-5.33,6.15,16.12,5.86,.09,roof)
for i in range(25):box(-3+i*.375,-2.37,3.59,.028,.028,1,iv)
for i in range(5):box(1.51,-2.37,3.25+i*.21,9.04,.04,.036,iv)
for x in [-2.95,.04,3.06,5.95]:cyl(x,-2.38,1.5,.077,3,iv)
for i in range(16):
    h=(i+1)*.19;y=3.62-i*.38
    box(6.71,y,h/2,1.68,.39,h,tile)
    box(6.71,y,h,1.75,.395,.043,iv)
    for x in [5.92,7.5]:box(x,y,h+.49,.037,.037,1,iv)
for x in [5.92,7.5]:
    for h in [.4,.7,1]:tube([(x,3.62,h+.19),(x,-2.25,h+3.13)],.028,iv)
for x,y,h in [(-6,1,6.5),(-1,-5,6.2),(1,-5,6.2),(5.6,-5,6.2)]:
    box(x,y,h+.39,1.57,1.44,.78,mat('HVAC',0xaa9e97),.055)
    cyl(x,y,h+.79,.58,.032,black)
    for i in range(-6,7):
        box(x,y+i*.08,h+.82,1.12,.016,.019,metal)
        box(x,y+.73,h+.38+i*.044,1.35,.025,.021,black)
for i in range(33):
    x=-2.24+i*.3
    for j in range(3):
        box(x,6.59,.24+j*.29,.055,.18,.3,iv)
        for a in [-1,1]:tube([(x,6.58,.23+j*.29),(x+.15,6.58,.23+j*.29+.14*a),(x+.3,6.58,.23+j*.29)],.021,iv)
for i in range(4):box(2.7,6.59,.09+i*.29,10,.21,.057,iv)
for j in range(6):
    x=-2.3+j*2
    box(x,6.57,.58,.27,.32,1.17,teal)
    box(x,6.57,1.17,.32,.41,.095,iv)
    light(x,6.91,.23,0xffc172,17 if night else 0,.1)
for part in ['environment','coupe','render']:
    exec((Path(__file__).parent/(part+'.py')).read_text())
