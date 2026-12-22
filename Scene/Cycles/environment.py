exec((Path(__file__).parent/'garden.py').read_text())
for i in range(13):
    plant(a if i%3 else b,-2.8,-2+i*.62,.7+rnd()*.8)
    plant(a if i%2 else b,8.35,-5+i*.91,1+rnd()*.8)
for i in range(24):
    plant(f,-2.45+i*.44,6.81,.23+rnd()*.35)
    plant(a,-2.45+i*.44,5.88,.66+rnd()*.74)
for x in [-8,-4]:
    cyl(x,5.79,.33,.25,.66,iv,.46)
    plant(b,x,5.79,1.19,.65)
for x in [-2.6,1.21,5]:plant(b,x,-3.21,1.42)
for p in [(-10,4,8.5),(-.5,8.5,8.31),(9.5,3.5,8.4),(7,-3.8,8.8),(-9,-9,11),(3,-11,11),(20,15,4),(-9.5,18,3.6),(18.51,-4,9)]:palm(*p)
# Bougainvillea sprays
for c in [0xe41962,0xfb4675,0xb3104d]:
    v=[];fs=[]
    for x,y in [(-2,5.9),(1,6.1),(5.9,6),(7.6,5.8),(8.35,2),(8.3,-2.1),(-2.6,4)]:
        for i in range(180):
            a=rnd()*6.28;d=rnd()**.5*.99;z=1.36-d*d+rnd()*.55+.28*sin(3*a+x)+.2*cos(x*5)
            u=x+1.19*d*cos(a);w=-y+d*sin(a);k=len(v)
            v.extend([(u,w,z),(u+.058,w+.04,z+.054),(u-.04,w+.03,z+.09),(u,w-.061,z+.044)])
            fs.extend([(k,k+1,k+2),(k,k+2,k+3),(k,k+3,k+1)])
    mesh('Flowers',v,fs,mat('Bracts',c,.46,0,.05))
# Striped canopy, deck chairs
yellow=mat('Marigold',0xffae29,.38)
cyl(1.45,-1.92,1.32,.035,2.64,iv)
for i in range(16):
    v=[];fs=[]
    for j in range(9):
        t=j/8
        for k in range(6):
            angle=(i+k/5)*pi/8
            v.append((1.45+1.33*t*cos(angle),1.92+1.33*t*sin(angle),2.74-.54*t*t-.07*t*sin(k*pi/5)))
            n=len(v)-1
            if j and k:fs.append((n-7,n-6,n,n-1))
    mesh('Parasol',v,fs,iv if i%2 else yellow,smooth=True)
for x in [3.17,4.4]:
    for s in [-.43,.43]:
        tube([(x+s,-.42,.03),(x+s,-.48,.31),(x+s,-1.64,.31),(x+s,-2.52,.89)],.038,iv)
        tube([(x+s,-1.54,.31),(x+s,-2.1,.03)],.035,iv)
    for i in range(20):
        y=-.47-.1*i
        box(x,y,.31+max(0,-y-1.64)*.68,.86,.085,.047,iv)
cyl(-.74,-1.85,.72,.53,.055,iv)
cyl(-.74,-1.85,.38,.05,.73,metal)
for x in [-1.62,.14]:
    cyl(x,-1.85,.44,.32,.07,iv)
    for i in range(4):
        u=x+.21*cos(i*pi/2);w=-1.85+.21*sin(i*pi/2)
        tube([(u,w,0),(u,w,.45)],.022,iv)
exec((Path(__file__).parent/'waterfront.py').read_text())
for v,key,w in [(concrete,'concrete_tiles_02',2.4),(roof,'asphalt_02',2.3),(road,'asphalt_02',3),(tile,'concrete_tiles_02',3),(bark,'palm_bark',1.45),(teal,'white_plaster_02',2),(rose,'white_plaster_02',2)]:scan(v,key,w)
# Parapet, roof conduits and side wall
for x in [-8.03,8.03]:box(x,-5.27,6.29,.15,5.94,.36,iv)
for y in [-8.15,-2.32]:box(0,y,6.29,16.2,.15,.36,iv)
for x in [-6,-1,1,5.6]:
    tube([(x,1 if x==-6 else -5,6.55),(x,-6.81,6.55),(-7,-6.81,6.55)],.048,metal)
box(7.98,-.12,.48,.18,12.7,.98,iv)
for j in range(5):
    box(7.98,6.45-j*3,.56,.32,.32,1.16,teal)
    light(8.45,6.45-j*3,.42,0xffb86e,18 if night else 0)
for x in [-7.9,-4.1]:light(x,6.26,2.16,0xffb077,11 if night else 0)
# A thin film collects in uneven patches above the rough asphalt.
film=grain(mat('Puddle film',0x201c2b,.21,.18),32,.065)
film.node_tree.nodes['Principled BSDF'].inputs['Coat Weight'].default_value=.92
film.node_tree.nodes['Principled BSDF'].inputs['Coat Roughness'].default_value=.071
for cx,cy,rx,ry in [] if not night else [(-2.94,12.45,4.93,1.86),(-6.65,9.37,2.44,.36),(3.5,9.78,2.96,.62),(11.98,1.71,.91,4.12),(11.84,6.7,.77,2.02),(2.42,12.26,.98,.59)]:
    pts=[]
    for i in range(256):
        t=i*pi/128
        r=1+.15*sin(7*t)+.078*sin(12*t)+.048*sin(33*t)+.05*rnd()
        pts.append((cx+rx*r*cos(t),-cy+ry*r*sin(t),-.178))
    mesh('Standing water',pts,[list(range(len(pts)))],film)
# Layer the planting beds with grass tufts, low ferns and scattered leaves.
fernMeshes=f
for x,y in [(-.5,8.5),(9.5,3.5)]:
    for j in range(8):
        plant(fernMeshes,x+.32*cos(j*pi/4),y+.32*sin(j*pi/4),.21+rnd()*.14)
for j in range(22):
    plant(fernMeshes,8.78,-5+j*.54,.23+.46*rnd())
for j in range(18):
    plant(fernMeshes,-2.3+j*.59,6.93,.34+.47*rnd())
for j in range(7):
    plant(fernMeshes,-9.45,2+j*.75,.56+.48*rnd())
for i in range(74):
    x=-12+21*rnd(); y=9.1+.32*rnd()
    box(x,y,-.159,.035+.075*rnd(),.026,.008,wood if rnd()<.65 else greens[3],.002,rnd()*pi)
# Cafe seating with a woven backrest and a tubular frame.
for x in [-1.62,.14]:
    for h in [.49,.57,.66,.75,.84]:
        tube([(x+.314*cos(t*pi/18),-1.85-.31*sin(t*pi/18),h) for t in range(19)],.016,wood)
    for t in range(19):
        dx=.31*cos(t*pi/18);dy=.31*sin(t*pi/18)
        tube([(x+dx,-1.85-dy,.43),(x+dx,-1.85-dy,.86)],.014,iv)
for j in range(9):
    box(-.2+j*.91,-5.25,6.201,.019,5.63,.012,asphalt)
for j in range(8):
    box(-5.95,-2.26+j*.85,6.507,4.29,.024,.014,asphalt)
for x in (-6.9,-6.8,-6.7):
    tube([(x,2.8,6.54),(x,-6.33,6.54),(1,-6.33,6.29)],.025,metal)
# Caustic network on the underwater tile bed.
nt=aqua.node_tree
tex=nt.nodes.new('ShaderNodeTexCoord')
cells=nt.nodes.new('ShaderNodeTexVoronoi');cells.feature='DISTANCE_TO_EDGE'
cells.inputs['Scale'].default_value=2.85
nt.links.new(tex.outputs['Object'],cells.inputs[0])
ramp=nt.nodes.new('ShaderNodeValToRGB')
for el,position,c in zip(ramp.color_ramp.elements,[.001,.06],[0xcaffff,0x088e7f]):
    el.position=position;el.color=rgb(c)
nt.links.new(cells.outputs[0],ramp.inputs[0])
nt.links.new(ramp.outputs[0],nt.nodes['Principled BSDF'].inputs['Emission Color'])
# Surface tension over fine aggregate breaks up reflected light, even in the clear coat.
nt=film.node_tree
coat=nt.nodes['Principled BSDF']
fine=nt.nodes.new('ShaderNodeTexNoise')
fine.inputs['Scale'].default_value=9.6
fine.inputs['Detail'].default_value=7
fine.inputs['Roughness'].default_value=.72
nt.links.new(nt.nodes.get('Texture Coordinate').outputs['Object'],fine.inputs[0])
relief=nt.nodes.new('ShaderNodeBump')
relief.inputs['Distance'].default_value=.024
relief.inputs['Strength'].default_value=.085
nt.links.new(fine.outputs[0],relief.inputs['Height'])
nt.links.new(coat.inputs['Normal'].links[0].from_socket,relief.inputs['Normal'])
nt.links.new(relief.outputs[0],coat.inputs['Coat Normal'])
rough=nt.nodes.new('ShaderNodeValToRGB')
for el,x,v in zip(rough.color_ramp.elements,[.42,.57],[.044,.168]):
    el.position=x;el.color=(v,v,v,1)
nt.links.new(fine.outputs[0],rough.inputs[0])
nt.links.new(rough.outputs[0],coat.inputs['Coat Roughness'])
# Avoid solid mirror silhouettes. Expose asphalt between pockets of water.
mask=nt.nodes.new('ShaderNodeValToRGB')
for el,x,v in zip(mask.color_ramp.elements,[.39,.55],[1,.04]):
    el.position=x;el.color=(v,v,v,1)
nt.links.new(fine.outputs[0],mask.inputs[0])
nt.links.new(mask.outputs[0],coat.inputs['Alpha'])
nt.links.new(rough.outputs[0],coat.inputs['Roughness'])
coat.inputs['Metallic'].default_value=.51
