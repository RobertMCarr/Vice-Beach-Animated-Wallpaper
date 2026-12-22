"""A swept curb return, continuous wet sidewalk and rain-darkened street."""
curb=grain(mat('Cast kerb',0xab9e91),29,.26,True)
iron=grain(mat('Cast iron',0x473e40,.38,.65),65,.33)
gold=grain(mat('Warning porcelain',0xe6a84b),22,.11,True)
concrete=grain(mat('Salt worn concrete',0xbba896),33,.27,True)
asphalt=mat('Expansion joint',0x39343a,.47)
box(0,0,-.32,100,100,.28,road)
for i in range(-14,11):
    for j in range(-13,9):
        if -2<=i<5 and -1<=j<5:continue
        if i>=9 and j>=7:continue
        if (i,j) in [(-1,8),(9,3)]:continue
        box(i+.5,j+.5,-.12,.992,.992,.24,concrete if j>=7 or i>=9 else tile,.009)
for x in (14,14.18):box(x,0,-.174,.078,60,.01,mat('Ochre',0xe6aa45))
for x in [-13,-7.3,-1.4,4.5]:box(x,10.5,-.173,.074,2.93,.01,iv)
box(-4.25,11.96,-.173,17.57,.078,.01,iv)
for i in range(-14,9):box(i+.5,9,-.09,.99,.18,.18,curb)
for j in range(-12,7):box(11,j+.5,-.09,.18,.99,.18,curb)
# Quarter circle cut into radial slabs with a lowered crossing.
def sector(lo,hi,r1,r2,m,drop,thick=.12):
    def point(r,a):
        d=drop*max(0,1-abs(a-pi/4)*2.9)*max(0,(r-.55)/1.52)
        return (9+r*cos(a),-7-r*sin(a),-.001-d)
    angles=[lo+(hi-lo)*k/10 for k in range(11)]
    v=[point(r1,t) for t in angles]+[point(r2,t) for t in angles[::-1]]
    return loops('Kerb return',[[(x,y,z-thick) for x,y,z in v],v],m,.004)
for j in range(12):
    lo=j*pi/24;hi=lo+pi/24-.002
    sector(lo,hi,1.91,2.09,curb,.157,.19)
    sector(lo,hi,.008,1.905,concrete,.157)
    if j in (5,6):
        sector(lo,hi,1.25,1.84,gold,.157,.035).location.z=.011
for j in range(-5,6):
    t=pi/4+j*.041
    for k in range(7):
        r=1.3+.08*k
        cyl(9+r*cos(t),7+r*sin(t),.016-.157*(1-abs(t-pi/4)*2.9)*(r-.55)/1.52,.017,.012,gold,n=8)
for x,y in [(-.5,8.5),(9.5,3.5)]:
    box(x,y,-.06,1,1,.09,asphalt)
    for sign in (-1,1):
        box(x+sign*.49,y,0,.036,1,.019,iron)
        box(x,y+sign*.49,0,1,.036,.019,iron)
for x in [-9,3.15]:
    box(x,9.34,-.169,.99,.47,.024,iron)
    for i in range(15):box(x-.44+.063*i,9.34,-.15,.035,.37,.016,black)
for r,h,m in [(.52,-.169,iron),(.466,-.153,black),(.445,-.145,iron)]:
    cyl(12.26,8.27,h,r,.022,m,n=60)
for k in range(-6,7):
    box(12.26,8.27+k*.058,-.13,.8*math.sqrt(1-(k/7)**2),.018,.008,black)
for x,y,h in [(-6.1,7.8,2.2),(1.8,8.8,1.6),(7.8,7.2,1.8),(9.2,1.5,1.6)]:
    light(x,y,h,0xff3979 if x<0 else 0x8aceff,33 if night else 0,.85)
# Distant illuminated shopfronts visible in glossy rays across the corner.
def spill(x,y,z,w,d,c,e):
    m=mat('Reflected shop sign',c,.4,0,e)
    o=mesh('Neighbouring light box',[(x,-y,z),(x+w,-y-d,z),(x+w,-y-d,z+.36),(x,-y,z+.36)],[(0,1,2,3)],m)
    o.visible_camera=False;o.visible_shadow=False;o.visible_diffuse=False
if night:
    for y in [-9,-5.6,-1.4,2.35]:
        spill(9.79,y,2.37,0,2.5,0xff0151,16)
        spill(9.79,y,2.81,0,2.5,0xff1061,7)
    spill(-2,6.2,2.9,3.6,0,0x31baff,11)
    spill(-10,5.7,2.65,2,0,0xff115e,8)
    spill(-4,-7,9,4,0,0xff1165,18)

    spill(-6.4,5.54,3.21,3.3,0,0xff006c,9)
    for y in [-7.4,-1.3,2.8]:
        light(9.8,y,2.7,0xff1575,69,1)
