# Load just the mesh variants, supply explicit leaf cutouts.
def plants(name):
    path=assets/name
    bpy.ops.wm.usd_import(filepath=str(path/(name+'.usd')),import_materials=False)
    imported=list(bpy.context.selected_objects)
    meshes=[o.data for o in imported if o.type=='MESH']
    m=mat(name,0x459332)
    n=m.node_tree.nodes;link=m.node_tree.links.new
    bs=n['Principled BSDF']
    for key,fn in [('Base Color','diff_1k.jpg'),('Alpha','alpha_1k.png')]:
        tex=n.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(str(path/'textures'/(name+'_'+fn)))
        link(tex.outputs[0],bs.inputs[key])
    for d in meshes:d.materials.clear();d.materials.append(m)
    for o in imported:bpy.data.objects.remove(o,do_unlink=True)
    return meshes
def plant(arr,x,y,h,z=0):
    o=obj('Border',random.choice(arr));o.location=xyz(x,y,z)
    o.rotation_euler.z=rnd()*6.28
    s=h/max(.1,max(v[2] for v in o.bound_box));o.scale=(s,s,s)
a,b,f=[plants(k) for k in ['anthurium_botany_01','calathea_orbifolia_01','fern_02']]
shore_plants=(a,b)
# Arching pinnate fronds and ringed trunks
bark=grain(mat('Coconut bark',0x79604c),14,.42)
greens=[mat('Fronds',c,.37) for c in [0x345326,0x416624,0x25492d,0x768336,0x54682d]]
def palm(x,y,h):
    lean=.48+rnd()*.69
    rings=[]
    for i in range(90):
        t=i/89;r=(.195-.081*t+.19*math.exp(-36*t))*(1+.057*(i%2))
        rings.append([(x+lean*t*t+r*cos(j*pi/9),-y+r*sin(j*pi/9),h*t) for j in range(18)])
    loops('Ringed trunk',rings,bark)
    for i in range(22):
        ang=2.4*i+rnd()*.46;length=2.38+rnd()*1.46;rise=1.62-i*.19
        def at(t,w):
            u=length*t
            return (x+lean+u*cos(ang)-w*sin(ang),-y+u*sin(ang)+w*cos(ang),h+rise*t+1.21*sin(pi*t)-abs(w)*1.21)
        v=[];faces=[]
        for j in range(48):
            t=j/48
            for side in [-1,1]:
                w=side*(.09+.395*sin(t*pi))*(.51+.75*rnd())
                k=len(v)
                v.extend([at(t,0),at(t+.019,0),at(t+.06,w*.67),at(t+.087+.061*rnd(),w),at(t+.034,w*.58)])
                faces.extend([(k,k+1,k+2,k+4),(k+4,k+2,k+3)])
        mesh('Frond',v,faces,random.choice(greens),smooth=True)
        tube([(u,-v,z) for u,v,z in [at(j/20,0) for j in range(21)]],.014,greens[0])
# Scanned maps in world metres, with the material tint preserved.
def scan(m,folder,width):
    n=m.node_tree.nodes;link=m.node_tree.links.new;p=n['Principled BSDF']
    coords=n.new('ShaderNodeTexCoord');scale=n.new('ShaderNodeVectorMath');scale.operation='SCALE';scale.inputs['Scale'].default_value=1/width
    link(coords.outputs['Object'],scale.inputs[0])
    def mapped(name):
        t=n.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(assets/folder/(name+'.jpg')),check_existing=True)
        t.projection='BOX';t.projection_blend=.21
        if name!='Diffuse':t.image.colorspace_settings.name='Non-Color'
        link(scale.outputs[0],t.inputs[0]);return t.outputs[0]
    mix=n.new('ShaderNodeMixRGB');mix.blend_type='MULTIPLY';mix.inputs[0].default_value=.4
    mix.inputs[1].default_value=p.inputs['Base Color'].default_value
    link(mapped('Diffuse'),mix.inputs[2]);link(mix.outputs[0],p.inputs['Base Color'])
    bump=n.new('ShaderNodeBump');bump.inputs['Strength'].default_value= .53;bump.inputs['Distance'].default_value= .026
    link(mix.inputs[2].links[0].from_socket,bump.inputs['Height'])
    link(p.inputs['Normal'].links[0].from_socket,bump.inputs['Normal']);link(bump.outputs[0],p.inputs['Normal'])
    if m in [road,tile,concrete,roof]:
        p.inputs['Coat Weight'].default_value= .96 if m==road else .74
        p.inputs['Coat Roughness'].default_value=.047
        link(bump.outputs[0],p.inputs['Coat Normal'])
    else:link(mapped('Rough'),p.inputs['Roughness'])
