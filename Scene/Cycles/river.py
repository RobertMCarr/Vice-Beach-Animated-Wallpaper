"""Orthographic shoreline reflection source for the canal, in metres."""
import bpy, math, sys, random
from pathlib import Path
sc=bpy.context.scene
# Omit the local .blend path from exported image metadata.
sc.render.use_stamp_filename=False
phase=sys.argv[-1]
night=phase=='night'
rng=random.Random(447)
def finish(name,col,watts=0):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    bs=m.node_tree.nodes['Principled BSDF']
    bs.inputs['Base Color'].default_value=(*col,1)
    if night:
        bs.inputs['Emission Color'].default_value=(*col,1)
        bs.inputs['Emission Strength'].default_value=watts
    return m

stone=finish('Coral plaster',(.62,.32,.24))
ivory=finish('White rail',(.88,.79,.59))
marine=finish('Sea green',(.03,.46,.39))
dark=finish('Tinted glass',(.014,.027,.039))
warm=finish('Tungsten', (1,.46,.14),5)
pink=finish('Neon rose',(1,.014,.09),11)
blue=finish('Neon aqua',(.008,.72,1),7)
lamp=finish('Globe',(1,.54,.21),28)
def box(x,y,z,w,d,h,mat):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,z))
    ob=bpy.context.object
    ob.scale=(w,d,h)
    ob.data.materials.append(mat)
# Extend the facade on either side of the original packed motel. This geometry
# lives only in the reflection capture, outside Camera A's upper edge.
for x,n,levels,wall,trim in [(-37,4,3,marine,pink),(-22,5,2,stone,blue),(19,4,3,marine,pink)]:
    w=n*2.7
    box(x,2,1.49*levels,w,5,2.98*levels,wall)
    for j in range(levels):
        z=3*j
        box(x,-1,z+.15,w+.45,1.5,.21,ivory)
        box(x,-1.8,z+.13,w+.45,.09,.066,trim)
        for k in range(n):
            u=x+2.7*(k-(n-1)*.5)
            box(u,-.56,z+1.42,1.72,.14,1.96,rng.choice([warm,dark,dark,warm,blue]))
            box(u,-.66,z+1.42,.087,.09,2,ivory)
            box(u+1.21,-1.38,z+1.5,.135,.14,3,ivory)
        box(x,-1.71,z+.96,w,.08,.087,ivory)
    box(x,-.68,levels*3,w+.71,2,.28,ivory)
    box(x,-1.76,levels*3,w+.71,.11,.132,trim)
# Linked copies preserve the hand-built leaf shapes of the waterfront palms.
originals=[o for o in sc.objects if o.type=='MESH' and o.name.startswith(('Frond','Ringed trunk'))]
for x,scale in [(-39,.82),(-31,1.12),(-25,.69),(-17,.95),(13,.71),(18,.87)]:
    for ob in originals:
        root=ob.data.vertices[0].co
        if abs(root.y+4)>.05 or abs(root.x+9.5)>1:continue
        copy=ob.copy()
        copy.scale=(scale,)*3
        copy.location=(x+10*scale,-5.6+4*scale,0)
        sc.collection.objects.link(copy)
for x in [-39,-32,-26,-19,-13,-6.6,2.2,7.7,15,22]:
    box(x,-6.3,1.7,.085,.085,3.4,dark)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=8,radius=.22,location=(x,-6.3,3.56))
    bpy.context.object.data.materials.append(lamp)
prefs=bpy.context.preferences.addons['cycles'].preferences
prefs.compute_device_type='METAL'
prefs.refresh_devices()
for d in prefs.devices:d.use=d.type=='METAL'
sc.cycles.device='GPU'
sc.cycles.samples=12
sc.render.resolution_x=2048
sc.render.resolution_y=512
sc.render.resolution_percentage=100
cam=sc.camera
cam.data.type='ORTHO'
cam.data.ortho_scale=64
cam.data.dof.use_dof=False
cam.location=(-9,-7.12,8)
cam.rotation_euler=(math.pi/2,0,0)
sc.render.filepath=str(Path(__file__).resolve().parents[1]/'Motion'/f'river-{phase}.png')
bpy.ops.render.render(write_still=True)
