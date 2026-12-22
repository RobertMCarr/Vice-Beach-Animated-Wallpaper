"""Bake four traffic variants from Palma's detailed liftback. Run ./vehicles.sh mesh."""
import bpy, bmesh, struct
from pathlib import Path
from mathutils import Vector
from math import exp

sc=bpy.context.scene
car=sc.objects['Palma | 1986 liftback']
graph=bpy.context.evaluated_depsgraph_get()
materials={'Sunburst yellow clearcoat':0,'Solar bronze glazing':1,'Window gasket':2,
    'Diamond cut aluminium':3,'Brushed steel':3,'Radial tires':4,'Tail lens':6,
    'Amber marker':7,'Graphite':2,'Limestone':11}
wheels={'Rounded sidewall','Centre cap','Rim lip','Disc','Hub','Radial tires',
        'Diamond cut aluminium.002','Graphite.001'}
source=[]
for ob in sorted(car.children,key=lambda o:o.name):
    name=ob.name
    mat=materials.get(ob.active_material.name)
    if mat is None or name=='Window gasket.012':continue
    o=ob.evaluated_get(graph)
    mesh=bpy.data.meshes.new_from_object(o)
    for v in mesh.vertices:
        v.co=o.matrix_world@v.co-car.location
    # Reduce tessellation before instancing. Preserve the small curved trim pieces.
    if len(mesh.loop_triangles)>400:
        tmp=bpy.data.objects.new('Road LOD',mesh)
        sc.collection.objects.link(tmp)
        dec=tmp.modifiers.new('Road LOD','DECIMATE')
        dec.ratio=.18 if len(mesh.loop_triangles)>1600 else .34
        bpy.context.view_layer.update()
        mesh=bpy.data.meshes.new_from_object(tmp.evaluated_get(graph))
        bpy.data.objects.remove(tmp,do_unlink=True)
    rotating=name in wheels or name.split('.')[0] in wheels
    if name=='Diamond cut aluminium.003':mat=5
    source.append((name,mesh,mat,rotating))

data=bytearray()
def emit(mesh,mat,rotating=False,axis=0):
    mesh.update()
    vertices=[tuple(v.co) for v in mesh.vertices]
    normals=[tuple(n.vector) for n in mesh.corner_normals]
    for tri in mesh.loop_triangles:
        for v,l in zip(tri.vertices,tri.loops):
            p=vertices[v]
            axle=(-1.5 if p[0]<0 else 1.44)*sx if rotating else axis
            data.extend(struct.pack('<8f',*p,*normals[l],mat,axle))

def fitting(mat,x,y,z,w,d,h,r):
    bm=bmesh.new()
    bmesh.ops.create_cube(bm,size=1)
    for v in bm.verts:
        v.co=(v.co.x*w+x,v.co.y*d+y,v.co.z*h+z)
    bmesh.ops.bevel(bm,geom=list(bm.edges),offset=r,segments=4,affect='EDGES')
    mesh=bpy.data.meshes.new('Fitting')
    bm.to_mesh(mesh)
    bm.free()
    emit(mesh,mat)
    bpy.data.meshes.remove(mesh)

counts=[]
for model in range(4):
    start=len(data)
    sx=(.895,.968,.945,1.)[model]
    rise=(0,.14,.32,.15)[model]
    for name,original,mat,rotating in source:
        if model and name in ('Sunburst yellow clearcoat.004','Window gasket.005'):continue
        cabin = name.startswith(('Backlight','Side glazing','Sail panel')) or name in (
            'Sunburst yellow clearcoat.001','Window gasket.004','Window gasket.007')
        mesh=original.copy()
        for v in mesh.vertices:
            x,y,z=v.co
            # Stretch the greenhouse above the shoulder while preserving the wheel openings.
            a=min(1,max(0,(z-.69)/.52))
            a=a*a*(3-2*a)
            if model and not rotating:
                if x<0:
                    if model==2:x-=.9*a*min(1,-x/.95)
                    elif name=='Deck lid':
                        # Extend the boot to the relocated base of the rear window.
                        x+=.39*min(1,max(0,(x+2.36)/.42))
                    elif cabin:
                        x+=.38*(1-a)*min(1,max(0,(-x-1.1)/.85))*min(1,max(0,(z-.645)/.055))
                else:x+=.30*a*min(1,x/.13)
                z+=rise*a+.081*min(1,max(0,(z-.54)/.17))
            if rotating:
                x0=-1.5 if x<0 else 1.44
                x=x0+(x-x0)*.882/sx
            v.co=(x*sx,-y*.897,(z+.18)*.882)
        mesh.flip_normals()
        emit(mesh,mat,rotating)
        bpy.data.meshes.remove(mesh)
    # Recessed rear plate, separate lamp lenses, bumper inserts and exhaust tips.
    fitting(2,-2.39*sx,0,.566,.052,.51,.164,.022)
    fitting(11,-2.423*sx,0,.57,.022,.363,.116,.01)
    for sign in (-1,1):
        fitting(3,-2.405*sx,sign*.57,.245,.19,.108,.082,.038)
        fitting(2,-2.498*sx,sign*.57,.245,.018,.087,.063,.008)
        if model:
            fitting(2,2.365*sx,sign*.51,.549,.092,.49,.145,.032)
            for y in (.413,.607):fitting(5,2.412*sx,sign*y,.548,.021,.177,.096,.01)
            fitting(3,.32,sign*.899,.668,.135,.021,.027,.009)
            # Side glass divider and the second door cut line.
            fitting(2,-.17,sign*.754,1.016,.061,.067,.342,.019)
            fitting(2,-.21,sign*.882,.493,.011,.018,.354,.005)
            fitting(3,-.85,sign*.902,.664,.128,.02,.029,.009)
        if model==3:
            fitting(10,.014,sign*.889,.531,1.56,.027,.376,.013)
            fitting(2,.014,sign*.907,.538,1.57,.018,.096,.008)
            fitting(3,.398,sign*.921,.539,.134,.014,.162,.007)
        if model==2:
            for x in (-1.37,-.05):fitting(2,x,sign*.547,1.587,.134,.052,.09,.019)
            fitting(3,-.68,sign*.547,1.643,1.72,.046,.056,.022)
    if model==2:
        for x in (-1.37,-.05):fitting(2,x,0,1.676,.069,1.208,.052,.023)
    if model==3:
        fitting(2,-.24,0,1.52,.246,1.28,.065,.027)
        for sign in (-1,1):
            fitting(8 if sign>0 else 9,-.24,sign*.346,1.599,.214,.556,.115,.045)
            fitting(3,-.24,sign*.123,1.59,.218,.048,.103,.019)
    counts.append((len(data)-start)//32)
exec(Path(__file__).with_name('fleet.py').read_text())
Path(__file__).with_name('cars.bin').write_bytes(struct.pack('<8I',*counts)+data)
print('Traffic vertices',counts)
