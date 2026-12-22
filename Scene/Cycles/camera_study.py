"""Non-destructive camera studies from the packed Palma scene."""
import bpy, sys, math
from pathlib import Path
from mathutils import Vector
scene=bpy.context.scene
# Omit the local .blend path from exported image metadata.
scene.render.use_stamp_filename=False
cam=scene.camera
prefs=bpy.context.preferences.addons['cycles'].preferences
prefs.compute_device_type='METAL'
prefs.refresh_devices()
for device in prefs.devices:
    device.use=device.type=='METAL'
scene.cycles.device='GPU'
scene.render.use_persistent_data=True
draft='draft' in sys.argv
scene.cycles.samples=8 if draft else 48
scene.render.resolution_percentage=100
scene.render.resolution_x=960 if draft else 1920
scene.render.resolution_y=600 if draft else 1200
root=Path(__file__).resolve().parents[2]
out=root/('build' if draft else 'Renders/Camera')
out.mkdir(exist_ok=True,parents=True)
phase='day' if 'day' in sys.argv else 'night'
exec((Path(__file__).parent/'camera.py').read_text())
dim_back_lot()
def study(angle,lens,aim,width,yaw):
    configure_camera(cam,angle,lens,aim,width,yaw)
    scene.render.filepath=str(out/f'{phase}-{angle}-{lens}.png')
    bpy.ops.render.render(write_still=True)

study(*CAMERA_A)
study(27,135,(1.95,-3.18,3.18),25.8,28)
