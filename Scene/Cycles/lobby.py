"""Streamline lettering bent from individual neon tubes."""
def letter(x,strokes):
    for stroke in strokes:
        for y,r,m in [(5.775,.047,brass),(5.834,.022,hot)]:
            tube([(x+u,y,3.32+v) for u,v in stroke],r,m)
def arch(height):
    return [(0,0)]+[(.228-.228*cos(i*pi/24),height+.228*sin(i*pi/24)) for i in range(25)]+[(.456,0)]
letter(-7.58,[[(0,0),(0,.907),(.24,.907)]+[(.24+.216*sin(i*pi/24),.69+.216*cos(i*pi/24)) for i in range(25)]+[(.02,.474)]])
for x in [-6.92,-4.91]:letter(x,[arch(.682),[(.017,.395),(.44,.395)]])
letter(-6.25,[[(0,.91),(0,0),(.416,0)]])
letter(-5.65,[[(0,0),(0,.91),(.28,.45),(.56,.91),(.56,0)]])
# Thin sheet glazing with a reflection layer, interior furniture and millwork.
entry=mat('Lobby glass',0x799e97,.095,.9)
nt=entry.node_tree
mix=nt.nodes.new('ShaderNodeMixShader')
clear=nt.nodes.new('ShaderNodeBsdfTransparent')
mix.inputs[0].default_value=.185
nt.links.new(clear.outputs[0],mix.inputs[1])
nt.links.new(nt.nodes['Principled BSDF'].outputs[0],mix.inputs[2])
nt.links.new(mix.outputs[0],nt.nodes['Material Output'].inputs[0])
wood=grain(mat('Walnut',0x935a39,.32),29,.12)
for x in [-7,-6,-5]:box(x,5.403,1.28,.052,.055,2.56,brass)
for h in [.09,2.23,2.55]:box(-6,5.4,h,2.075,.06,.067,brass)
for i in range(18):box(-7.36+.16*i,2.44,.8,.117,.057,.76,wood,.012)
box(-6,.025,1.85,2.67,.11,1.49,wood)
for j in range(5):
    box(-6,.119,1.19+j*.32,2.6,.145,.04,brass)
    for i in range(10):box(-7.17+.26*i,.186,1.319+j*.32,.063,.037,.114,iv)
for x in [-7.65,-4.45]:
    box(x,4,.74,.7,.85,.32,rose,.121)
    box(x,3.66,1.015,.72,.22,.63,rose,.09)
    light(x,3.11,2.38,0xffb77a,34 if night else 0,.32)
for x in [-6.82,-5.55]:
    cyl(x,2.31,1.49,.026,.43,brass)
    cyl(x,2.31,1.72,.21,.254,lamp,.144)
