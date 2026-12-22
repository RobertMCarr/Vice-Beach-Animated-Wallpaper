"""Remove the four animated crowns from both camera and depth passes."""
def moving(p):
    return any(abs(p.y-y)<.01 and x+.45<p.x<x+1.2 for x,y in
               [(-10,-4),(-.5,-8.5),(9.5,-3.5),(7,3.8)])

def separate_crowns(scene):
    for ob in scene.objects:
        if ob.type=='CURVE' and ob.name.startswith('Fronds'):
            for spline in list(ob.data.splines):
                if moving(spline.points[0].co):ob.data.splines.remove(spline)
        if ob.type=='MESH' and ob.name.startswith('Frond') and moving(ob.data.vertices[0].co):
            ob.visible_camera=False
            yield ob
