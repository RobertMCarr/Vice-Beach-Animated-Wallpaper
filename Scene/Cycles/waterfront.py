"""A canal promenade across a T junction. The northbound street stays open."""
stripe=mat('Weathered lane paint',0xd9d6bd,.62)
ochre=mat('Traffic yellow',0xe6ad4c,.49)
rail=mat('Marine enamel',0x39857e,.28,.43)
opal_globe=mat('Promenade globe',0xffdfaa,.23,0,5 if night else .17)
# The motel block ends at y=-12. Side street continues north between x=11 and 17.
for i in range(-44,11):
    box(i+.5,-12,-.085,.992,.19,.18,curb)
    box(i+.5,-18.12,-.084,.992,.24,.19,curb)
    for j in range(4):
        box(i+.5,-18.63-j,-.102,.992,.988,.201,concrete,.01)
    if i<-14:
        for j in range(-12,9):box(i+.5,j+.5,-.12,.995,.995,.24,concrete,.009)
        box(i+.5,9,-.09,.99,.18,.18,curb)
for y in [-14.95,-15.11]:box(-17.75,y,-.173,53.5,.072,.009,ochre)
box(9.54,-13.61,-.172,.27,2.57,.01,stripe)
for i in range(7):box(10.47,-12.53-i*.798,-.173,1.06,.32,.009,stripe)
for j in range(-33,-18):
    box(11,j+.5,-.09,.18,.99,.18,curb)
    box(9.04,j+.5,-.11,3.82,.994,.22,concrete)
for j in range(-33,10):
    box(17.23,j+.5,-.09,.18,.99,.18,curb)
    box(18.8,j+.5,-.11,3,.994,.22,concrete)
# A low seawall with twin rails, mooring piles and tide-dark timber landings.
bay=grain(mat('Tidal channel',0x1a8989,.16,.35),2.7,.36)
box(-19,-35,-.106,52,26,.06,bay)
box(-18.5,-22,.155,51,.32,.48,teal,.052)
for i in range(-22,4):
    cyl(2*i,-22,.72,.046,.87,rail)
    if i%2==0:
        cyl(2*i,-22,1.15,.095,.12,brass)
        cyl(2*i,-22,1.28,.079,.172,opal_globe)
for h in [.59,1.076]:tube([(-44,-22,h),(6,-22,h)],.042,rail)
for x in [-38,-28,-17,-6,3]:
    for k in range(19):box(x,-22.26-.284*k,-.031,1.94,.272,.116,wood,.011)
    for y in (-22.58,-26.96):
        for s in [-1,1]:
            cyl(x+.95*s,y,.21,.116,.81,wood)
            cyl(x+.95*s,y,.62,.13,.122,iv,.04)
# Warm lamps, palms and planted shade along both sidewalks.
for x,y in [(-14,-19.32),(-4,-19.32),(6,-19.32),(10.18,-10.98),(-11.85,-4.42)]:
    cyl(x,y,1.82,.091,3.65,rail,.052)
    cyl(x,y,.28,.182,.56,rail,.12)
    cyl(x,y,3.64,.211,.144,brass)
    cyl(x,y,3.961,.17,.56,opal_globe,.254)
    cyl(x,y,4.3,.32,.163,rail,.052)
    light(x,y,3.93,0xffbd72,156 if night else 0,.43)
for x,y,height in [(-12.3,-9.7,5.33),(-14,-1,5.84),(-9,-20.56,6.9),(-.23,-20.64,6.44),(9.46,-19.6,6.1)]:
    cyl(x,y,.184,.859,.42,teal,.929)
    cyl(x,y,.398,.947,.105,iv)
    palm(x,y,height)
    for k in range(11):
        angle=2*pi*k/11
        plant(shore_plants[k%3==0],x+.57*cos(angle),y+.57*sin(angle),.71+.53*rnd(),.42)
    light(x+.45,y+.46,.73,0xffc486,24 if night else 0)
for i in range(25):
    x=-11.04+.85*i
    if 8.2<x<10.45:continue
    plant(shore_plants[i%3!=0],x,-9.33,.86+1.1*rnd())
# Low garden edging beside the lobby leaves a clear path to the front doors.
box(-12.42,3.31,.18,1.71,5.42,.38,teal,.094)
box(-12.42,3.31,.385,1.82,5.52,.108,iv,.042)
for i in range(16):
    plant(shore_plants[i%2],-12.42+.39*sin(i*2.2),1.01+i*.303,.72+.6*rnd(),.42)

# Continue the promenade across the wider motion camera gate.
for x in (-36,-30,-24,-18):
    cyl(x,-19.25,1.83,.084,3.66,rail)
    cyl(x,-19.25,3.84,.19,.44,opal_globe,.16)
    light(x,-19.25,3.89,0xffbd72,145 if night else 0,.43)
    palm(x+2,-20.71,5.8)
