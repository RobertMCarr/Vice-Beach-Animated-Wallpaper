"""Capture the actual motel, palms and sky from the two traffic corridors."""
import bpy, math, sys
from pathlib import Path
sc=bpy.context.scene
# Omit the local .blend path from exported image metadata.
sc.render.use_stamp_filename=False
out=Path(__file__).resolve().parents[1]/'Motion'
phase=sys.argv[-1]
prefs=bpy.context.preferences.addons['cycles'].preferences
prefs.compute_device_type='METAL'
prefs.refresh_devices()
for d in prefs.devices:d.use=d.type=='METAL'
sc.cycles.device='GPU'
sc.cycles.samples=24
sc.render.resolution_x=1024
sc.render.resolution_y=512
sc.render.resolution_percentage=100
sc.render.use_persistent_data=True
cam=sc.camera
cam.data.type='PANO'
cam.data.panorama_type='EQUIRECTANGULAR'
cam.data.dof.use_dof=False
cam.rotation_euler=(math.pi/2,0,0)
for name,pos in [('front',(1.54,-10.55,1.22)),('side',(12.55,-2,1.22))]:
    cam.location=pos
    sc.render.filepath=str(out/f'{name}-{phase}.png')
    bpy.ops.render.render(write_still=True)
