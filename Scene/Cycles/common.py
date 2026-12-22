import bpy, math, sys, random, os
from pathlib import Path
from math import sin,cos,pi
from mathutils import Vector
random.seed(375)
rnd=random.random
root=Path(__file__).resolve().parents[2]
assets=root/'Scene/Palma/Assets'
night='night' in sys.argv
draft='draft' in sys.argv
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
# Omit the local .blend path from exported image metadata.
sc.render.use_stamp_filename=False
sc.render.engine='CYCLES'
prefs=bpy.context.preferences.addons['cycles'].preferences
prefs.compute_device_type='METAL'
prefs.refresh_devices()
for d in prefs.devices:
    d.use=d.type=='METAL'
    print('Device',d.name,d.use)
sc.cycles.device='GPU'
sc.cycles.samples=5 if draft else 64
sc.cycles.use_denoising=True
sc.cycles.max_bounces=8
sc.cycles.sample_clamp_indirect=5
sc.render.resolution_x=960 if draft else 2560
sc.render.resolution_y=600 if draft else 1600
sc.render.resolution_percentage=100
sc.view_settings.look='AgX - Medium High Contrast'
def rgb(c):
    return tuple(((c>>i&255)/255)**2.2 for i in [16,8,0])+(1,)
def mat(name,c,r=.52,metal=0,emit=0):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    p=m.node_tree.nodes['Principled BSDF']
    for k,v in [('Base Color',rgb(c)),('Roughness',r),('Metallic',metal),('Emission Color',rgb(c)),('Emission Strength',emit)]:
        p.inputs[k].default_value=v
    return m
def grain(m,scale,strength,wet=False):
    n=m.node_tree.nodes; link=m.node_tree.links.new
    p=n['Principled BSDF']
    t=n.new('ShaderNodeTexCoord')
    def noise(s):
        a=n.new('ShaderNodeTexNoise')
        link(t.outputs['Object'],a.inputs[0])
        a.inputs['Scale'].default_value=s
        a.inputs['Detail'].default_value=5
        return a.outputs[0]
    bump=n.new('ShaderNodeBump')
    bump.inputs['Strength'].default_value=strength
    bump.inputs['Distance'].default_value=.025
    link(noise(scale),bump.inputs['Height'])
    link(bump.outputs[0],p.inputs['Normal'])
    if wet:
        ramp=n.new('ShaderNodeValToRGB')
        for e,v,h in zip(ramp.color_ramp.elements,[.42,.58],[.036,.44]):
            e.position=v;e.color=(h,h,h,1)
        link(noise(.88),ramp.inputs[0]);link(ramp.outputs[0],p.inputs['Roughness'])
    return m
iv=grain(mat('Limestone',0xffebd4),45,.13)
teal=grain(mat('Seafoam stucco',0x89cab9),36,.18)
rose=grain(mat('Shell stucco',0xf8c9b6),35,.15)
metal=mat('Brushed steel',0xd9d6c3,.24,.82)
brass=mat('Brass',0xd48c48,.24,.75)
black=mat('Charcoal',0x20202a,.36)
roof=grain(mat('Tar',0x534d53),18,.24,True)
tile=grain(mat('Travertine',0xc8a893),32,.18,True)
road=grain(mat('Rain on bitumen',0x1d1c2b),56,.32,True)
pink=mat('Pink glass neon',0xff0058,.22,0,6 if night else .7)
hot=mat('Tube core',0xff0968,.2,0,9 if night else 1)
lamp=mat('Opal',0xffbd74,.26,0,10 if night else .13)
glass=mat('Night glazing',0x54676a,.13,.48)
pool=grain(mat('Ripples',0x51c7b7,.059,.14,.16 if night else .08),6.1,.39)
water=pool.node_tree.nodes['Principled BSDF']
water.inputs['Transmission Weight'].default_value=.79
water.inputs['IOR'].default_value=1.333
def xyz(x,y,z):return (x,-y,z)
def obj(name,data):
    o=bpy.data.objects.new(name,data);sc.collection.objects.link(o);return o
def mesh(name,verts,faces,m,bev=0,smooth=False):
    d=bpy.data.meshes.new(name);d.from_pydata(verts,[],faces);d.materials.append(m)
    o=obj(name,d)
    if smooth:
        for f in d.polygons:f.use_smooth=True
    if bev:
        b=o.modifiers.new('Eased edges','BEVEL');b.width=bev;b.segments=4;b.harden_normals=True
        o.modifiers.new('Weighted normals','WEIGHTED_NORMAL')
    return o
batches={}
def box(x,y,z,w,d,h,m,b=.014,angle=0):
    vs,fs=batches.setdefault((m,min(b,min(w,d,h)*.35)),([],[]))
    n=len(vs)
    for k in [-h/2,h/2]:
        for i,j in [(-w,-d),(w,-d),(w,d),(-w,d)]:
            vs.append((x+(i*cos(angle)-j*sin(angle))/2,-y+(i*sin(angle)+j*cos(angle))/2,z+k))
    for f in [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]:fs.append(tuple(n+i for i in f))
def loops(name,rings,m,b=0,smooth=False):
    n=len(rings[0]);v=sum(rings,[]);f=[list(reversed(range(n))),list(range(len(v)-n,len(v)))]
    for j in range(0,len(v)-n,n):
        for i in range(n):
            a=j+i;c=j+(i+1)%n;f.append((a,c,c+n,a+n))
    return mesh(name,v,f,m,b,smooth)
def cyl(x,y,z,r,h,m,r2=None,n=32):
    return loops(m.name,[[(x+rad*cos(i*2*pi/n),-y+rad*sin(i*2*pi/n),zz) for i in range(n)] for rad,zz in [(r,z-h/2),(r if r2 is None else r2,z+h/2)]],m,.008)
paths={}
def tube(pts,r,m):
    if (r,m) not in paths:
        d=bpy.data.curves.new(m.name,'CURVE');d.dimensions='3D';d.bevel_depth=r;d.bevel_resolution=3;d.materials.append(m)
        paths[r,m]=obj(m.name,d)
    s=paths[r,m].data.splines.new('POLY');s.points.add(len(pts)-1)
    for p,q in zip(s.points,pts):p.co=(*xyz(*q),1)
def light(x,y,z,c,power,r=.35):
    d=bpy.data.lights.new('Practical','POINT');d.energy=power;d.color=rgb(c)[:3];d.shadow_soft_size=r
    o=obj('Practical',d);o.location=xyz(x,y,z)
