"""Marina • Coral Point. Site coordinates east, south, elevation in metres."""
from math import sqrt
from pathlib import Path
here=Path(__file__).parent
exec((here/'common.py').read_text())
exec((here/'garden.py').read_text())
plantsByType=shore_plants+(f,)
concrete=grain(mat('Shell aggregate',0xb09783,.61),28,.36,True)
rose=grain(mat('Coral render',0xee7965),29,.28)
for m,key,w in [(concrete,'concrete_tiles_02',3.3),(rose,'white_plaster_02',3),(bark,'palm_bark',1.5),(roof,'asphalt_02',2.3),(road,'asphalt_02',3)]:scan(m,key,w)
wood=[grain(mat('Teak',t,.41),18,.28) for t in [0x90593a,0xb58256,0x995b43,0xc3956d]]
cyan=mat('Ice blue',0x49eeff,.18,0,5 if night else .12)
warm=mat('Opaline',0xffb657,.25,0,6 if night else .6)
pane=mat('Bottle glass',0x608581,.11,.13)
pane.node_tree.nodes['Principled BSDF'].inputs['Transmission Weight'].default_value=.69
def outline(x,y,w,d,r):
    pts=[]
    for j,(dx,dy) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]):
        for k in range(17):
            t=(j+k/16)*pi/2
            pts.append((x+dx*(w/2-r)+r*cos(t),y+dy*(d/2-r)+r*sin(t)))
    return pts
def slab(x,y,z,w,d,h,r,m,bevel=.018):
    pts=outline(x,y,w,d,r)
    loops(m.name,[[(a,-b,k) for a,b in reversed(pts)] for k in [z-h/2,z+h/2]],m,bevel)
def border(x,y,z,w,d,r,m,thick):
    pts=outline(x,y,w,d,r)
    tube([(a,b,z) for a,b in pts+[pts[0]]],thick,m)
def text3(label,x,y,z,h,m):
    data=bpy.data.curves.new(label,'FONT')
    data.body=label;data.align_x='CENTER';data.align_y='CENTER';data.size=h;data.extrude=.009;data.bevel_depth=.002
    ob=obj(label,data);ob.rotation_euler.x=pi/2;ob.location=xyz(x,y,z);data.materials.append(m)
# The basin is below grade. Underwater stone and patches of sea grass show through.
sea=grain(mat('Lagoon',0x008e9a,.12,.12,.075),2.8,.23)
bs=sea.node_tree.nodes['Principled BSDF'];bs.inputs['Transmission Weight'].default_value=.57;bs.inputs['IOR'].default_value=1.333
box(6,0,-.55,60,60,.1,sea)
box(6,0,-1.7,60,60,.18,grain(mat('Sand',0x3baf93),3,.5))
for i in range(210):
    x,y=rnd()*15+7,17*rnd()-10
    cyl(x,y,-1.52,.12+.54*rnd(),.22+.32*rnd(),random.choice(greens),.12,n=7)
def paving(pts,z,m):
    loops('Pier edge',[[(x,-y,h) for x,y in pts] for h in [z-.64,z]],m,.015)
paving([(-21,-20),(-21,20),(-2,20),(7,2),(7,-20)],-.04,concrete)

# Flush driveway aprons meet a two-lane waterfront causeway.
paving([(-21,3.95),(10.5,3.95),(15.5,6.25),(19,7.78),(19,16),(-21,16)],-.035,concrete)
paving([(-23,7.78),(27,7.78),(27,14.4),(-23,14.4)],-.021,road)
stripe=mat('Faded stripe',0xf2c348)
for y in [10.98,11.12]:box(2,y,-.014,49,.064,.009,stripe)
for y in [7.97,14.19]:
    for i in range(-20,26,3):box(i,y,-.014,1.41,.076,.01,iv)
def bridge_rail(start,end,y):
    for i in range(start,end):
        box(i+.5,y,.11,.995,.32,.29,iv)
    for i in range(start,end+1):
        cyl(i,y,.49,.061,.88,metal)
        if i%3==1:
            cyl(i,y,.97,.079,.13,warm)
            light(i,y,1.15,0xffae68,23 if night else 0)
    for z in [.54,.89]:
        tube([(start,y,z),(end,y,z)],.052,metal)

bridge_rail(16,26,7.77)
# Follow the water's edge outside the tiled footpath, clear of passing cars.
bridge_rail(-20,19,15.84)
for x in [-1.41,2.28]:
    for y in [4.35,6.58]:box(x,y,-.021,.85,.064,.012,iv)
for i in range(-20,2):
    box(6.88,i+.5,.007,.24,.996,.135,tile)
    box(7.72,i+.5,-.28,1.38,.99,.17,wood[0])
for i in range(84):
    box(7.69,i*.238-18,-.154,1.44,.227,.10,random.choice(wood),.009)
for y in [-12,-5,1.4]:
    for i in range(20):box(8.53+i*.22,y,-.154,.211,1.36,.1,random.choice(wood),.011)
    for x in [8.4,10.32,12.65]:
        for side in [-1,1]:
            v=y+side*.635
            cyl(x,v,-.28,.126,1.97,wood[0],.112)
            cyl(x,v,.705,.137,.164,iv,.106)
            for z in [.46,.51,.56]:cyl(x,v,z,.132,.033,metal)
        if x>12:
            cyl(x,y-.635,.83,.084,.135,warm)
            light(x,y-.635,.96,0xffaa55,44 if night else 0)
    for x in [11.36,11.93]:
        tube([(x,y+.55+.252*cos(i*pi/20),.01+.42*sin(i*pi/20)) for i in range(21)],.036,metal)
        tube([(x,y+.802,.02),(x,y+.802,-1.24)],.032,metal)
    for i in range(4):box(11.65,y+.8,-.22*i,.61,.076,.044,metal)
for j in range(-7,1):
    cyl(8.28,j*2.4,-.27,.114,1.72,wood[1]);cyl(8.28,j*2.4,.58,.124,.132,iv)
for i in range(14):
    x,y=9.9+.45*i,4.05+.207*i
    box(x,y,0,.53,.17,.18,tile,angle=-.431)
    if i%3==0:
        cyl(x,y,.27,.113,.67,wood[1])
        cyl(x,y,.64,.121,.109,iv)
        cyl(x,y,.75,.082,.113,warm)
        light(x,y,.83,0xffb856,42 if night else 0)
for i in range(-20,19):
    box(i+.5,14.54,.048,.989,.24,.17,iv)
    box(i+.5,15.31,.021,.99,1.3,.14,tile)
for x,y,z,c,w in [(-4,1.4,4.1,0xffb55e,390),(-6.3,-1.1,2.1,0xff5838,155),(4.5,2.4,2.2,0x26cfff,156),(8.9,-2,-.12,0x14caff,84),(6,6,-.16,0x10cfff,105)]:
    light(x,y,z,c,w if night else 22,1.22)
enamel=mat('Petrol blue vitreous enamel',0x094854,.21,.36)
sea=mat('Seafoam ceramic',0x48ada6,.24,.18)
cream=mat('Porcelain lettering',0xffe4b0,.27,.12,2.4 if night else .18)
zinc=grain(mat('Seamed zinc',0x456065,.38,.55),34,.11)
# Streamlined station with a glass-block rotunda and an open shop behind the glazing.
slab(-1.4,-5.57,2.3,12.6,6.5,4.72,1.66,rose)
slab(-1.4,-5.57,4.71,12.77,6.67,.27,1.73,rose)
slab(-1.4,-5.57,4.86,12.36,6.27,.061,1.52,roof)
for z,m in [(.19,enamel),(.31,sea),(3.57,metal),(4.56,brass),(4.72,iv)]:
    border(-1.4,-5.57,z,12.77,6.67,1.73,m,.06)
for z in [3.82,4.06,4.3]:border(-1.4,-5.57,z,12.67,6.57,1.7,iv,.066)
border(-1.4,-5.57,4.93,12.55,6.46,1.61,rose,.094)
for z in [.38,3.34]:cyl(-6.02,-3.98,z,1.762,.24,rose)
for j in range(13):
    for i in range(9):
        t=(j+.5)*pi/26
        box(-6.02-1.712*cos(t),-3.98+1.712*sin(t),.656+i*.302,.154,.198,.285,pane,.032,t)
for i in range(3):
    slab(-4.41+i*.19,-2.31,2.75,.173,.42,5.55-i*.09,.07,rose)
    tube([(-4.41+i*.19,-2.08,.13),(-4.41+i*.19,-2.08,5.47-i*.045)],.026,hot if i==1 else iv)
# Curved corner with reeded chrome reveals and aqua glass-block joints.
for z in [.52,1.43,2.34,3.24]:
    tube([(-6.02-1.793*cos(j*pi/64),-3.98+1.793*sin(j*pi/64),z) for j in range(33)],.018,sea)
for j in range(3):
    light(-7.16+j*.39,-2.1,2.95,0x39ede8,36 if night else 0)
# Cabinet, shop windows, transoms, illuminated shelves and bottles
box(.68,-2.25,1.56,5.51,.18,3.06,wood[0])
# Recessed entry, ribbed kick plate, brass pull and striped terrazzo threshold
for x in [-3.7,3.58]:
    box(x,-1.99,1.54,.086,.7,3.12,enamel)
    for j in range(5):box(x,-2.24+.121*j,1.54,.11,.031,3.09,brass)
box(-2.96,-2.28,1.5,1.53,.12,3,enamel)
slab(-2.96,-1.55,.015,1.88,1.71,.116,.18,iv)
box(-2.96,-1.21,.083,1.24,.69,.02,black)
for i in range(12):box(-2.96,-1.52+i*.056,.096,1.17,.012,.009,metal)
for x in [-3.61,-2.32]:box(x,-1.69,1.32,.068,.135,2.43,metal)
for z in [.28,2.36]:box(-2.96,-1.65,z,1.32,.1,.14,brass)
for j in range(17):box(-3.56+j*.074,-1.64,.24,.042,.056,.29,metal)
tube([(-2.5,-1.63,.87),(-2.5,-1.49,.9),(-2.5,-1.49,1.52),(-2.5,-1.63,1.55)],.026,brass)
box(-2.96,-1.61,1.85,.91,.05,.39,black)
text3('OPEN',-2.96,-1.57,1.85,.265,cyan)
for j in range(5):
    x=-2.96+j*1.455
    box(x,-1.685,2.79,1.36,.06,.45,enamel)
    for k in range(11):box(x-.61+.122*k,-1.64,2.79,.055,.034,.408,sea)
    box(x,-1.59,2.57,1.31,.036,.026,warm)
box(-.06,-1.98,3.17,7.55,.96,.16,iv)
box(-.06,-1.49,3.17,7.57,.06,.083,enamel)
for j in range(5):
    z=.65+.46*j
    box(.43,-2,z,5.47,.42,.051,wood[1])
    for i in range(28):
        x=-2.1+.18*i
        cyl(x,-1.88,z+.154,.054,.26,random.choice([brass,teal,rose,glass,iv]),.049,10)
        cyl(x,-1.88,z+.302,.024,.075,brass,n=10)
for x in [-3.7,-2.23,-.78,.67,2.12,3.58]:
    box(x,-1.65,1.6,.092,.17,3.18,brass)
for z in [.16,2.51,3.05]:box(-.06,-1.65,z,7.45,.13,.073,brass)
thin=mat('Thin glazing',0x529198,.11,.4)
nt=thin.node_tree
mix=nt.nodes.new('ShaderNodeMixShader')
mix.inputs[0].default_value=.13
nt.links.new(nt.nodes.new('ShaderNodeBsdfTransparent').outputs[0],mix.inputs[1])
nt.links.new(nt.nodes['Principled BSDF'].outputs[0],mix.inputs[2])
nt.links.new(mix.outputs[0],nt.nodes['Material Output'].inputs[0])
box(-.06,-1.68,1.6,7.3,.022,2.96,thin)
for x in [-3.48,3.24]:
    tube([(x,-1.65,2.86),(x,-1.11,2.86),(x,-1.11,2.69)],.036,brass)
    cyl(x,-1.11,2.64,.181,.14,metal,.088)
    cyl(x,-1.11,2.54,.091,.111,warm)
    light(x,-1.11,2.45,0xffb356,86 if night else 15)
for x in [-3.13,-.4,2.28]:
    cyl(x,-1.91,2.81,.144,.17,warm,.08)
    light(x,-1.87,2.53,0xff9337,78 if night else 25)
slab(.58,-1.5,.37,5.87,.72,.81,.34,rose)
# Stepped enamel sign on steel brackets. Raised letters stand clear of the cornice.
for x in [-2.57,-.32,1.93]:
    box(x,-2.64,5.27,.105,.12,.91,metal)
    tube([(x,-2.72,5.63),(x,-3.49,4.92)],.042,metal)
for w,h,d,m in [(6.12,1.04,-2.48,brass),(6.02,.951,-2.405,enamel)]:
    box(-.34,d,5.49,w,.134,h,m,.052)
for z in [5.083,5.897]:box(-.34,-2.33,z,5.88,.04,.031,cyan)
for j in range(3):
    for side in [-1,1]:
        box(-.34+side*2.53,-2.312,5.49+(j-1)*.146,.61-.13*abs(j-1),.055,.048,hot)
text3('M A R I N A',-.34,-2.3,5.46,.781,cream)
for x in [-2.6,-1.15,.3,1.75]:
    light(x,-2.02,5.18,0xff5878,18 if night else 0)
# Raised tower fins and wraparound footings
for j in range(3):
    x=-4.41+j*.19
    slab(x,-2.31,5.64-j*.13,.174,.42,.97-j*.17,.07,rose)
    tube([(x,-2.08,5.32-j*.08),(x,-2.08,6.09-j*.21)],.026,hot if j==1 else iv)
    slab(x,-2.31,6.13-j*.215,.19,.44,.055,.078,brass)
# Cantilevered canopy with layered chrome and light bands.
slab(.46,1.42,3.48,3.92,7.93,.46,1.67,rose)
slab(.46,1.42,3.73,3.73,7.73,.07,1.56,zinc)
# Standing seams stop at the curved raised flashing.
for i in range(-5,6):
    dx=i*.318
    length=2.305+sqrt(1.43**2-max(abs(dx)-.305,0)**2)
    box(.46+dx,1.42,3.786,.024,length*2,.045,metal,.008)
border(.46,1.42,3.792,3.61,7.61,1.5,metal,.036)
slab(.46,1.42,3.534,3.965,7.975,.215,1.69,enamel)
slab(.46,1.42,3.245,3.81,7.81,.088,1.62,iv)
border(.46,1.42,3.197,3.58,7.58,1.53,warm,.022)
for z,r,h,m in [(.42,.34,.28,metal),(2.94,.33,.075,brass),(3.05,.42,.16,enamel),(3.16,.56,.096,metal)]:
    cyl(.46,3.36,z,r,h,m)
for j in range(16):
    a=j*pi/8
    cyl(.46+.289*cos(a),3.36+.289*sin(a),2.17,.015,1.42,brass,n=8)
for z in [3.37,3.55,3.69]:border(.46,1.42,z,3.94,7.95,1.68,iv if z!=3.55 else hot,.041)
slab(.46,3.36,.117,4.4,1.02,.226,.49,rose)
slab(.46,3.36,.239,4.35,.99,.041,.48,iv)
cyl(.46,3.36,1.76,.289,3.04,rose)
for z in [1,1.2,1.4]:cyl(.46,3.36,z,.302,.076,iv)
for x in [-.82,1.74]:
    slab(x,3.36,1.14,.692,.568,1.78,.103,rose,.05)
    slab(x,3.36,1.68,.709,.585,.705,.109,iv,.04)
    slab(x,3.36,2.04,.65,.53,.064,.106,enamel)
    slab(x,3.36,1.29,.704,.58,.074,.11,brass)
    box(x,3.651,.875,.49,.047,.62,enamel)
    for j in range(6):box(x,3.682,.695+.051*j,.35,.022,.018,metal)
    text3('FUEL',x,3.683,1.077,.124,cream)
    box(x,3.66,1.74,.52,.039,.3,black)
    text3('98.9',x,3.687,1.75,.17,cyan)
    box(x,3.666,1.41,.43,.048,.082,brass)
    for j in range(3):cyl(x,3.36,.4+j*.053,.37,.036,metal)
    # Metal animates the east hose between its holster and the fuel door.
    if x<0:
        tube([(x-.36,3.36,1.62),(x-.55,3.36,1.18),(x-.65,3.36,.39),(x-.59,3.37,.25),(x-.48,3.37,.24),(x-.42,3.37,.47),(x-.39,3.37,1.25)],.035,black)
        box(x-.39,3.37,1.33,.118,.12,.29,metal)
    cyl(x,3.36,3.245,.24,.05,warm)
    light(x,3.36,3.1,0xffbf6a,125 if night else 14)
for x in [-3.91,.9]:
    box(x,-5.36,5.31,1.55,1.36,.83,metal,.074)
    for j in range(12):box(x,-4.67,4.99+j*.056,1.36,.038,.03,black)
    cyl(x,-5.36,5.753,.49,.064,black)
    for j in range(12):box(x,-5.36,5.79,.93,.014,.016,metal,angle=j*pi/12)
    tube([(x,-5.91,5.19),(x,-6.32,5.1),(x,-6.32,4.94),(x-3,-6.32,4.94)],.051,metal)
# Lush planted margins frame the forecourt.
flowers=[mat('Bougainvillea',v,.42,0,.105) for v in (0xd60946,0xff3867,0xff8121)]
for x,y,h in [(-10.12,-2.6,9.53),(-6,-9,8.1),(5.62,-2.9,7.35),(6.39,-9,7.52),(5.32,1.54,3.2),(-13.6,1.1,9.45),(5.4,-15,8.4)]:
    palm(x,y,h)
    light(x+.61,y+.43,.58,0xff9656,47 if night else 0)
    for i in range(16):
        t=6.28*rnd()
        plant(random.choice(plantsByType),x+.94*cos(t),y+.95*sin(t),.8+.96*rnd())
for i in range(27):plant(random.choice(plantsByType),-2.08+i*.207,-1.39,.52+.55*rnd(),.58)
for x,y,high in [(-7.73,-2.47,3.8),(-8.66,1.66,1.2),(-10.14,2.4,1.09),(5.23,1.19,1.12),(5.75,-5,1.19)]:
    for j in range(8):plant(random.choice(plantsByType),x+rnd()-.5,y+rnd()-.5,1.1+rnd())
    for j in range(3):
        verts=[];faces=[]
        for i in range(170):
            t=rnd()*6.28;d=rnd()**.6;z=high*(.42+.64*rnd()-.32*d*d)
            if high>2:z+=1.2
            u=x+d*cos(t);v=-y+d*sin(t);k=len(verts)
            verts.extend([(u,v,z),(u+.07,v+.046,z+.054),(u-.051,v+.04,z+.11),(u,v-.06,z+.042)])
            faces.extend([(k,k+1,k+2),(k,k+2,k+3),(k,k+3,k+1)])
        mesh('Flowers',verts,faces,flowers[j])
for x in [-6.18,-3.58]:box(x,3.46,-.028,.064,5.32,.008,iv)
# Sawcuts, wheel stops and drain grilles break up the apron.
for x in [-6.28,-3.24,-.2,2.84]:
    box(x,3.12,-.036,.013,8.64,.007,roof,0)
for y in [.20,3.14,6.08]:
    box(-2.41,y,-.036,12.51,.014,.007,roof,0)
for x in [-5.21,-4.19]:box(x,-.38,.044,.78,.18,.164,iv,.027)
for x in [3.67,-1.2]:
    box(x,6.61,-.03,.7,.38,.022,black)
    for i in range(13):box(x-.31+i*.051,6.61,-.013,.022,.32,.018,metal)
for (m,b),(v,faces) in batches.items():mesh(m.name,v,faces,m,b)
exec((here/'coupe.py').read_text())
coupe.location=xyz(-4.66,1.66,-.04);coupe.rotation_euler.z=-pi/2
paint.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=rgb(0xe31d24)
world=bpy.data.worlds.new('Marina');sc.world=world;world.use_nodes=True
bg=world.node_tree.nodes['Background']
sun=bpy.data.lights.new('Sun','SUN');sun.angle=.085
key=obj('Sun',sun)
exec((here/'camera.py').read_text())
cam=obj('Pier',bpy.data.cameras.new('Pier'));sc.camera=cam
configure_camera(cam,29,108,(1,-3.55,1.45),26.5,-42)
cam.data.dof.aperture_fstop=.45
sc.use_nodes=True
nodes=sc.node_tree.nodes;links=sc.node_tree.links
g=nodes.new('CompositorNodeGlare');g.glare_type='FOG_GLOW';g.quality='HIGH'
links.new(nodes['Render Layers'].outputs['Image'],g.inputs[0]);links.new(g.outputs[0],nodes['Composite'].inputs[0])
sc.render.image_settings.color_mode='RGB'
sc.render.use_persistent_data=True
sc.cycles.samples=6 if draft else 26
sc.render.resolution_percentage=100 if draft else 75
if not night and not draft:
    marina=True
    bpy.context.view_layer.update()
    exec((here/"depth.py").read_text(), dict(globals()))
phases=[('night',0x899bee,.56,0x839afa,.38,(-.55,-.38,-.89)),('blue',0x6574d7,.83,0xff926c,1.18,(-1,.5,-.42)),('lightning',0xd4ddff,2.6,0xbad9ff,11,(.45,-.78,-.54))] if night else [('day',0xc4e6ff,.72,0xffbd7c,5.1,(-.86,.68,-.68)),('sunset',0xc68ec4,.64,0xff762e,4.9,(-1,.55,-.29)),('morning',0xa7d6ff,.79,0xffddae,4,(.73,.25,-.82))]
for label,sky,strength,color,energy,direction in phases:
    bg.inputs[0].default_value=rgb(sky);bg.inputs[1].default_value=strength
    sun.color=rgb(color)[:3];sun.energy=energy
    key.rotation_euler=Vector(direction).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=str((root/'build' if draft else root/'Scene/Marina')/(label+'.png'))
    bpy.ops.render.render(write_still=True)
    if draft:break
