"""Eighties liftback. Local coordinates run noseward, outboard and up."""
from math import sqrt,exp
x0,y0=-4.4,10.55
# Separate batches keep even the small fittings attached to one movable car.
site_boxes,site_paths=batches,paths
batches,paths={},{}
prior=set(sc.objects)
paint=mat('Sunburst yellow clearcoat',0xffbb28,.26,.26)
bs=paint.node_tree.nodes['Principled BSDF']
bs.inputs['Coat Weight'].default_value=.95
bs.inputs['Coat Roughness'].default_value=.085
seal=mat('Window gasket',0x11121a,.38)
rubber=mat('Radial tires',0x191720,.63)
alloy=mat('Diamond cut aluminium',0xebe4dc,.19,.85)
graphite=mat('Graphite',0x4b474a,.32,.58)
amber=mat('Amber marker',0xff670d,.19,.24,.25)
red=mat('Tail lens',0xad0a11,.18,.25,.25)
leather=mat('Oxblood leather',0xac6946,.45)
cloth=mat('Seat inserts',0x673a32,.68)
# Thin tinted glazing: Fresnel reflection over a transparent pane.
wind=mat('Solar bronze glazing',0xb4c8dd,.067,.94)
nt=wind.node_tree
mix=nt.nodes.new('ShaderNodeMixShader')
clear=nt.nodes.new('ShaderNodeBsdfTransparent')
clear.inputs[0].default_value=(.68,.73,.77,1)
mix.inputs[0].default_value=.135
nt.links.new(clear.outputs[0],mix.inputs[1])
nt.links.new(nt.nodes['Principled BSDF'].outputs[0],mix.inputs[2])
nt.links.new(mix.outputs[0],nt.nodes['Material Output'].inputs[0])
def carpoint(x,y,z):return xyz(x0+x,y0+y,z)
def part(x,y,z,w,d,h,m,b=.005,angle=0):
    box(x0+x,y0+y,z,w,d,h,m,b,angle)
def line(points,r,m):tube([(x+x0,y+y0,z) for x,y,z in points],r,m)
def patch(name,fn,nu,nv,m,smooth=True):
    verts=[carpoint(*fn(i/nu,j/nv)) for j in range(nv+1) for i in range(nu+1)]
    faces=[]
    for j in range(nv):
        for i in range(nu):
            k=j*(nu+1)+i
            faces.append((k,k+nu+1,k+nu+2,k+1))
    return mesh(name,verts,faces,m,smooth=smooth)
def curve(fn,r,m,n=36):line([fn(i/n) for i in range(n+1)],r,m)
axles=(-1.5,1.44)
hub=.194
def bulge(x):return sum(exp(-((x-a)/.5)**2) for a in axles)
def width(x):return .966+.056*bulge(x)-.097*max(0,abs(x)-2.08)**2*6
def deck(x):return .701-.14*max(0,x-.87)-.095*max(0,x-1.8)+.074*bulge(x)
def top(x,y):
    t=abs(y)/width(x)
    return deck(x)+.021*(1-t*t)+.074*bulge(x)*exp(-((t-.84)/.139)**2)-.048*t**12
def arch(x):
    d=min(abs(x-a) for a in axles)
    return hub+sqrt(max(0,.414**2-d*d)) if d<=.414 else .018
def skin(x,v,s):
    z=top(x,width(x))*(1-v)+arch(x)*v
    return (x,s*(width(x)+.015*sin(pi*v)-.013*v**6),z)
# Separate wings, cowl and cabin aperture. No upper surface crosses the seats.
for s in [-1,1]:
    patch('Flared shoulder',lambda u,v:(lambda x,y:(x,y,top(x,y)))(-2.36+4.72*u,s*(.82+v*(width(-2.36+4.72*u)-.82))),192,14,paint)
    patch('Quarter panel',lambda u,v:skin(-2.36+4.72*u,v,s),560,12,paint)
    for a in axles:
        def rim(t):
            x=a+.416*cos(t*pi)
            return x,s*(width(x)+.006),hub+.416*sin(t*pi)
        curve(rim,.016,paint,68)
        patch('Wheel well',lambda u,v:(rim(u)[0],rim(u)[1]-s*v*.32,rim(u)[2]-.009),68,2,seal)
    for left,right in [(-2.36,-1.92),(-1.08,1.02),(1.86,2.36)]:
        def strip(t):
            x=left+(right-left)*t
            return x,s*(width(x)+.016),.258
        curve(strip,.023,seal)
        curve(lambda t:(strip(t)[0],strip(t)[1],.224),.006,alloy)
    for x in [-.81,.85]:
        curve(lambda v:skin(x,v*.858,s),.004,seal)
    part(-.55,s*.992,.567,.19,.03,.045,seal)
    part(-.55,s*1.009,.578,.15,.01,.013,graphite)
    part(2.06,s*(width(2.06)+.018),.30,.17,.018,.054,amber)
    part(-2.13,s*(width(-2.13)+.013),.32,.18,.02,.057,red)
    part(.0,s*.966,.052,2.02,.08,.085,paint,.025)
for start,end in [(-2.36,-1.94),(.87,2.36)]:
    patch('Deck lid',lambda u,v:(lambda x,y:(x,y,top(x,y)))(start+(end-start)*u,1.64*v-.82),60,56,paint)
for s in [-1,1]:
    def seam(x,y):return (x,s*y,top(x,y)+.002)
    curve(lambda u:seam(.87+1.39*u,.62-.09*u),.005,seal)
    # Retractable lamp doors follow the compound curvature of the nose.
    for x in (1.89,2.24):curve(lambda u:seam(x,.544+u*.31),.006,seal)
    for y in (.544,.854):curve(lambda u:seam(1.89+.35*u,y),.005,seal)
    for i in range(8):
        x=.984+i*.026
        curve(lambda t:seam(x,.145+.235*t),.006,seal,10)
    part(2.369,s*.695,.299,.036,.355,.069,seal)
    part(2.394,s*.79,.299,.018,.125,.047,amber)
    part(2.395,s*.615,.299,.019,.186,.046,alloy)
    part(-2.367,s*.588,.49,.044,.612,.166,red)
curve(lambda t:seam(2.24,.54*(2*t-1)),.005,seal)
part(2.36,0,.224,.123,1.885,.107,seal,.043)
part(2.318,0,.11,.128,1.82,.12,paint,.031)
part(2.39,0,.118,.04,1.08,.064,seal)
part(2.429,0,.238,.018,.35,.118,iv)
part(-2.365,0,.259,.17,1.89,.121,seal,.041)
part(-2.19,0,.803,.184,1.83,.048,paint,.019)
for s in [-1,1]:part(-2.19,.65*s,.754,.094,.042,.083,seal)
for x in [-2.36,2.36]:
    patch('Valance',lambda u,v:(x,(2*u-1)*width(x),.07+v*(top(x,(2*u-1)*width(x))-.07)),48,3,paint)
# Cabin, continuous curved windscreen and quarterlights.
def screen(u,v):
    return (.932-.81*v-.103*u*u,u*(.891-.161*v),.706+.51*v+.044*sin(v*pi)-.022*u*u)
def hatch(u,v):return (-1.993+v*1.046,u*(.854-.12*v),.745+.478*v-.021*u*u)
def roofline(u,v):return (-.958+1.08*v-.1*u*u*v,.74*u,1.224+.036*sin(pi*v)-.029*u*u)
for title,fn,m in [('Windscreen',screen,wind),('Backlight',hatch,wind),('Crown',roofline,paint)]:
    patch(title,lambda u,v:fn(2*u-1,v),48,36,m)
    for t in (0,1):curve(lambda u:fn(2*u-1,t),.018,seal)
for i in range(11):
    curve(lambda u:(lambda x,y,z:(x,y,z+.025))(*hatch(2*u-1,.05+i*.081)),.022,seal)
for s in [-1,1]:
    for fn in [screen,hatch,roofline]:
        curve(lambda v:fn(s,v),.041,paint)
    def side(u,v):
        left=hatch(s,v);right=screen(s,v)
        return tuple(l*(1-u)+r*u for l,r in zip(left,right))
    patch('Side glazing',side,40,16,wind)
    for t in (0,1):curve(lambda u:side(u,t),.022,seal)
    line([(-.813,s*.886,.712),(-.73,s*.743,1.21)],.038,seal)
    # Paint surrounds the recessed louvres beside the hatch glass.
    def pillar(u,v):
        x,y,z=side(.155*u,v)
        return x,y+s*.019,z
    patch('Sail panel',pillar,12,12,paint)
    for i in range(8):
        def slot(t):
            x,y,z=pillar(.17+.61*t,.1+i*.092)
            return x,y+s*.006,z
        curve(slot,.008,seal,8)
    line([(.658,s*.89,.735),(.6,s*1.044,.791)],.033,seal)
    part(.583,s*1.062,.816,.169,.207,.104,seal,.052,-s*.21)
    part(.503,s*1.063,.82,.018,.155,.071,metal,.009,-s*.21)
    part(-.4,.421*s,.508,.58,.56,.22,cloth,.093)
    part(-.6,.421*s,.739,.17,.531,.543,leather,.074)
    part(-.59,.421*s,1.063,.137,.294,.174,leather,.055)
    for dx in [-.2,.2]:part(-.51,.421*s+dx,.733,.095,.089,.489,leather,.044)
part(-.4,0,.295,2.95,1.72,.19,seal)
part(.623,0,.618,.469,1.69,.202,cloth,.075)
part(.475,-.414,.733,.258,.426,.125,seal,.052)
line([(.42,-.412,.65),(.289,-.412,.769)],.048,graphite)
for a in (0,pi,1.5*pi):
    line([(.289,-.412,.769),(.289+.06*cos(a),-.412+.18*sin(a),.769+.157*cos(a))],.016,seal)
for i in range(2):
    for s in [-1,1]:
        part(2.402,s*.387,.101+.023*i,.011,.263,.007,graphite,.003)
part(2.434,0,.236,.007,.285,.009,graphite,.002)
# Inlaid hood medallion.
for r,finish in [(.047,alloy),(.034,seal)]:
    curve(lambda t:(2.124+r*cos(t*2*pi),r*sin(t*2*pi),top(2.124+r*cos(t*2*pi),r*sin(t*2*pi))+.004),.008,finish)

part(-1.31,0,.69,1.108,1.69,.072,seal)
curve(lambda t:(.289+.06*cos(t*2*pi),-.412+.18*sin(t*2*pi),.769+.157*cos(t*2*pi)),.019,seal)
for u in [-.87,.01]:
    curve(lambda t:(lambda x,y,z:(x,y,z+.018))(*screen(u+.77*t,.063+.038*t)),.012,seal)
part(.151,0,1.128,.055,.268,.082,seal,.026)
# Turn each tire and rim from radial profiles. The contact patch sits at -0.18 m.
for s in [-1,1]:
    for x in axles:
        def polar(r,d,a):return (x+r*cos(a),s*d,hub+r*sin(a))
        def turn(name,section,m):
            verts=[];faces=[]
            for j,(r,d) in enumerate(section):
                for k in range(88):
                    verts.append(carpoint(*polar(r,d,2*pi*k/88)))
                    if j:
                        i=j*88+k;q=j*88+(k+1)%88
                        faces.append((i-88,q-88,q,i))
            mesh(name,verts,faces,m,smooth=True)
        turn('Rounded sidewall',[(.235,.782),(.315,.765),(.354,.779),(.374,.807),(.374,.973),(.36,.992),(.333,1.003),(.276,1.003),(.238,.993),(.235,.782)],rubber)
        turn('Rim lip',[(.193,.94),(.24,.94),(.251,.999),(.245,1.01),(.23,1.01),(.222,.999),(.213,.975),(.193,.973)],alloy)
        turn('Disc',[(0,.932),(.204,.932),(.204,.945),(0,.945)],graphite)
        turn('Hub',[(0,.969),(.081,.969),(.074,1.004),(0,1.004)],alloy)
        turn('Centre cap',[(0,1.005),(.04,1.005),(.04,1.011),(0,1.011)],seal)
        for k in range(16):
            a=k*pi/8
            for sign in [-1,1]:
                line([polar(.064,.989,a),polar(.14,.977,a+sign*.239),polar(.221,.983,a+sign*.313)],.009,alloy)
        for k in range(5):
            a=k*2*pi/5
            line([polar(.055,1.004,a),polar(.055,1.015,a)],.011,graphite)
        for r in [.284,.337]:curve(lambda t:polar(r,1.003,2*pi*t),.002,rubber,88)
        for d in [.815,.867,.919,.964]:curve(lambda t:polar(.374,d,2*pi*t),.002,seal,88)
for (m,b),(v,f) in batches.items():mesh(m.name,v,f,m,b)
batches,paths=site_boxes,site_paths
coupe=obj('Palma | 1986 liftback',None)
coupe.location=carpoint(0,0,0)
bpy.context.view_layer.update()
for o in set(sc.objects)-prior-{coupe}:
    o.parent=coupe
    o.matrix_parent_inverse=coupe.matrix_world.inverted()
# Off-camera street lamp keeps the shadow side legible after dark.
if night:
    light(x0+1.55,y0+3.9,4.35,0xffcca0,148,1.36)
