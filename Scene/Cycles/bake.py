"""Render eight camera-matched skies. Export the animated foliage once."""
import bpy,sys,struct
from pathlib import Path
from mathutils import Vector
scene=bpy.context.scene
# Omit the local .blend path from exported image metadata.
scene.render.use_stamp_filename=False
exec(Path(__file__).with_name("motion_camera.py").read_text())
dst=Path(__file__).resolve().parents[1]/'Motion'
dst.mkdir(exist_ok=True)
prefs=bpy.context.preferences.addons['cycles'].preferences
prefs.compute_device_type='METAL'
prefs.refresh_devices()
for device in prefs.devices:device.use=device.type=='METAL'
scene.cycles.device='GPU'
scene.cycles.samples=24
scene.render.resolution_percentage=75
scene.render.image_settings.color_mode='RGB'
night='night' in sys.argv
verts=bytearray()
exec(Path(__file__).with_name('crowns.py').read_text())
for ob in separate_crowns(scene):
    origin=ob.data.vertices[0].co
    if night:continue
    mesh=ob.data
    mesh.calc_loop_triangles()
    for tri in mesh.loop_triangles:
        for i in tri.vertices:
            verts.extend(struct.pack('<6f',*mesh.vertices[i].co,*origin))
if not night:
    assert len(verts)==4*22*48*2*9*24, len(verts)
    (dst/'fronds.bin').write_bytes(verts)
# Sky colour, sky strength, key colour, key strength, incident direction, practical dimmer.
phases={
    'day':       (0xd5e9ff,.76,0xffd09e,5.2,(.76,.52,-.91),1),
    'afternoon': (0xbcd7ff,.78,0xffb067,5.4,(1,.31,-.55),1),
    'sunset':    (0xc6adf5,.78,0xff873c,4.5,(1,-.15,-.29),.55),
    'blue':      (0x718dff,1.15,0xe597af,.61,(.8,-.4,-.3),.92),
    # Cold cloud illumination behind the courtyard. Direction matches the Metal specular pass.
    'lightning': (0xbddaff,3.1,0xd4eaff,11.5,(.45,-.78,-.54),.92),
    'night':     (0x889af4,.61,0x8aabff,.32,(.76,.52,-.91),1),
    'predawn':   (0x837ed3,.49,0x9db1ff,.44,(-.92,.44,-.54),.72),
    'dawn':      (0xf7bfce,.68,0xff9769,3.35,(-.9,.59,-.39),.37),
    'morning':   (0xbfe4ff,.84,0xffdc9d,4.7,(-.65,.94,-.76),1)
}
def rgb(c):return tuple(((c>>i&255)/255)**2.2 for i in [16,8,0])+(1,)
sun=next(o for o in scene.objects if o.type=='LIGHT' and o.data.type=='SUN')
bg=scene.world.node_tree.nodes['Background']
lights=[(o.data,o.data.energy) for o in scene.objects if o.type=='LIGHT' and o!=sun]
sockets=[node.inputs['Emission Strength'] for m in bpy.data.materials if m.use_nodes
         for node in m.node_tree.nodes if node.type=='BSDF_PRINCIPLED']
# Opal's foreground emitter is driven by the back-lot falloff.
opal=bpy.data.materials['Opal'].node_tree.nodes['Principled BSDF'].inputs['Emission Strength']
if opal.is_linked:
    sockets.remove(opal)
    sockets.append(opal.links[0].from_node.inputs['To Min'])
powers=[(s,s.default_value) for s in sockets if s.default_value>1]
scene.render.use_persistent_data=True
states=['night','blue','sunset','predawn','dawn','lightning'] if night else ['day','afternoon','morning']
for name in (['lightning'] if night and 'lightning' in sys.argv else states):
    if name=='lightning':
        sun.data.angle=.25
        scene.cycles.samples=48
    sky,ambient,key,energy,direction,dimmer=phases[name]
    bg.inputs[0].default_value=rgb(sky)
    bg.inputs[1].default_value=ambient
    sun.data.color=rgb(key)[:3]
    sun.data.energy=energy
    sun.rotation_euler=Vector(direction).to_track_quat('-Z','Y').to_euler()
    for lamp,watts in lights:lamp.energy=watts*dimmer
    for socket,strength in powers:socket.default_value=strength*dimmer
    scene.render.filepath=str(dst/(name+'.png'))
    bpy.ops.render.render(write_still=True)
