"""Export camera-space distance for mist and street occlusion, in millimetres beyond 56 m."""
import bpy, bisect
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from pathlib import Path

scene = bpy.context.scene
isMarina=globals().get("marina",False)
if not isMarina:exec(Path(__file__).with_name("motion_camera.py").read_text())
exec(Path(__file__).with_name('crowns.py').read_text())
if not isMarina:list(separate_crowns(scene))
graph = bpy.context.evaluated_depsgraph_get()
points, triangles, ends, foliage = [], [], [], []
for ob in graph.objects:
    if ob.type not in ('MESH', 'CURVE', 'FONT') or not ob.visible_camera or ob.hide_render:
        continue
    mesh = ob.to_mesh()
    if not mesh: continue
    base = len(points)
    points.extend(ob.matrix_world @ v.co for v in mesh.vertices)
    triangles.extend(tuple(base+i for i in t.vertices) for t in mesh.loop_triangles)
    ends.append(len(triangles))
    weight = None
    if ob.name.startswith("Border"):
        low,high = min(v[2] for v in ob.bound_box),max(v[2] for v in ob.bound_box)
        weight = (ob.location.z+low*ob.scale.z,max(.08,(high-low)*ob.scale.z))
    elif ob.name.startswith("Flowers"):
        weight = (.44,1.35)
    elif ob.name.startswith("Frond"):
        weight = (mesh.vertices[0].co.z-2.7,3.6)
    foliage.append(weight)
    ob.to_mesh_clear()
tree = BVHTree.FromPolygons(points, triangles, all_triangles=True)
cam = scene.camera
rotation = cam.matrix_world.to_3x3()
w,h = 960,600
data = np.zeros((h,w,2),dtype="<u2")
for y in range(h):
    for x in range(w):
        gate=36/cam.data.lens
        ray=rotation @ Vector((((x+.5)/w-.5)*gate, ((.5-(y+.5)/h)/1.6+cam.data.shift_y)*gate, -1))
        hit,_,face,distance = tree.ray_cast(cam.location,ray)
        depth = distance/ray.length if distance else 121
        data[y,x,0]=max(0,min(65535,round((depth-56)*1000)))
        if face is not None:
            plant=foliage[bisect.bisect_right(ends,face)]
            if plant:
                root,height=plant
                data[y,x,1]=round(65535*max(0,min(1,(hit.z-root)/height))**1.3)
# Feather motion across small gaps between leaflets while anchoring hard edges.
bend=data[:,:,1].astype(np.float32)
for _ in range(3):
    for axis in (0,1):
        bend=.5*bend+.25*(np.roll(bend,1,axis)+np.roll(bend,-1,axis))
data[:,:,1]=bend
print("Wind pixels",np.count_nonzero(bend),bend.max())
data.tofile(Path(__file__).resolve().parents[1]/('Marina/depth.bin' if isMarina else 'Motion/depth.bin'))
