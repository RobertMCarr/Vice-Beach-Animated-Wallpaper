import math

CAMERA_A=(25,100,(1.95,-3.18,3.18),25.8,28)

def configure_camera(cam,angle,lens,aim,width,yaw):
    pitch=math.radians(angle)
    az=math.radians(yaw)
    sight=Vector((math.sin(az)*math.cos(pitch),-math.cos(az)*math.cos(pitch),math.sin(pitch)))
    cam.data.type='PERSP'
    cam.data.sensor_width=36
    cam.data.lens=lens
    cam.data.clip_end=300
    cam.location=Vector(aim)+sight*(width*lens/36)
    cam.rotation_euler=(-sight).to_track_quat('-Z','Y').to_euler()
    cam.data.dof.focus_distance=(cam.location-Vector((0,-4,2))).dot(sight)
    cam.data.dof.aperture_fstop=.18
    cam.data.dof.use_dof=True

def dim_back_lot():
    # The new sightline exposes the large window panels on the back lot.
    # Dim only those emitters, preserving the motel practicals.
    m=bpy.data.materials['Opal']
    nt=m.node_tree
    if nt.nodes['Principled BSDF'].inputs['Emission Strength'].is_linked: return
    pos=nt.nodes.new('ShaderNodeNewGeometry')
    split=nt.nodes.new('ShaderNodeSeparateXYZ')
    nt.links.new(pos.outputs['Position'],split.inputs[0])
    strength=nt.nodes['Principled BSDF'].inputs['Emission Strength']
    fade=nt.nodes.new('ShaderNodeMapRange')
    for key,val in [('From Min',10),('From Max',12),('To Min',strength.default_value),('To Max',.15)]:
        fade.inputs[key].default_value=val
    nt.links.new(split.outputs['Y'],fade.inputs['Value'])
    nt.links.new(fade.outputs[0],strength)
