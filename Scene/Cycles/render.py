for (m,b),(v,f) in batches.items():mesh(m.name,v,f,m,b)
world=bpy.data.worlds.new('Blue hour');sc.world=world;world.use_nodes=True
bg=world.node_tree.nodes['Background'];bg.inputs[0].default_value=rgb(0x889af4 if night else 0xd5e9ff);bg.inputs[1].default_value=.61 if night else .76
sun=bpy.data.lights.new('Sun','SUN');sun.energy=.32 if night else 5.2;sun.angle=.12;sun.color=rgb(0x8aabff if night else 0xffd09e)[:3]
obj('Sun',sun).rotation_euler=Vector((.76,.52,-.91)).to_track_quat('-Z','Y').to_euler()
exec((Path(__file__).parent/'camera.py').read_text())
camera=bpy.data.cameras.new('Tilt shift')
cam=obj('Palma',camera);sc.camera=cam
configure_camera(cam,*CAMERA_A)
detail='detail' in sys.argv
if detail:
    target=Vector(carpoint(0,0,.55))
    cam.location=target+Vector((7.8,-11.5,6.7))
    cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
    camera.type="ORTHO"
    camera.ortho_scale=6.45
    camera.dof.use_dof=False
    sc.render.resolution_x=1104 if draft else 2240
    sc.render.resolution_y=690 if draft else 1400
else:
    dim_back_lot()
sc.use_nodes=True
nodes=sc.node_tree.nodes;links=sc.node_tree.links
g=nodes.new('CompositorNodeGlare');g.glare_type='FOG_GLOW';g.quality='HIGH'
links.new(nodes['Render Layers'].outputs['Image'],g.inputs[0]);links.new(g.outputs[0],nodes['Composite'].inputs[0])
name='Palma-'+('night' if night else 'day')
if detail:name+='-coupe'
sc.render.filepath=str(root/('build' if draft else 'Renders')/(name+'-Cycles.png'))
if not draft and not detail:
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(root/'Scene/Cycles'/(name+'.blend')),compress=True)
if 'pack-only' not in sys.argv:bpy.ops.render.render(write_still=True)
