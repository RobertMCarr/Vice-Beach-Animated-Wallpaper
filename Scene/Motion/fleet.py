"""Original roadster, muscle hardtop, short-bed pickup and safari SUV.
Called by vehicles.py with the same material slots, bevel and mesh exporter.
"""
from math import pi, sin, cos, sqrt

PAINT,GLASS,SEAL,ALLOY,RUBBER,LAMP,TAIL,FOG=range(8)
CREAM,PLATE,SADDLE,LINER,STRIPE=range(10,15)

def patch(mat,fn,nu=24,nv=6,axis=0):
    points=[fn(i/nu,j/nv) for j in range(nv+1) for i in range(nu+1)]
    faces=[(a,a+1,a+nu+2,a+nu+1) for j in range(nv) for a in range(j*(nu+1),j*(nu+1)+nu)]
    mesh=bpy.data.meshes.new('Formed panel')
    mesh.from_pydata(points,[],faces)
    for face in mesh.polygons:face.use_smooth=True
    emit(mesh,mat,axis=axis)
    bpy.data.meshes.remove(mesh)

def piping(mat,fn,r=.012,n=22,axis=0):
    def pt(u,v):
        t=Vector(fn(u+.0001))-Vector(fn(u-.0001))
        t.normalize()
        side=t.cross(Vector((0,0,1)) if abs(t.z)<.96 else Vector((1,0,0))).normalized()
        return Vector(fn(u))+r*(side*cos(2*pi*v)+t.cross(side)*sin(2*pi*v))
    patch(mat,pt,n,8,axis)

def wheel(ax,s,r,w,kind):
    # Turn the bead, tread, dished rim and hub around a shared axle.
    def point(t,rad,d):
        return ax+r*rad*cos(t),s*(w+d),r+r*rad*sin(t)
    for m,profile in [
      (RUBBER,[(.46,-.245),(.87,-.236),(.968,-.189),(1,-.157),(1,-.034),(.972,-.008),(.87,.015),(.75,.021),(.59,.012),(.54,0)]),
      (ALLOY,[(.55,.001),(.59,.016),(.58,.032),(.526,.032),(.487,.001),(.465,-.024)]),
      (SEAL,[(.49,-.027),(.005,-.027)]),(ALLOY,[(.14,.01),(.16,.044),(.12,.062),(.001,.062)])]:
        def lathe(u,v):
            rad,d=profile[round(v*(len(profile)-1))]
            return point(2*pi*u,rad,d)
        patch(m,lathe,56,len(profile)-1,ax)
    spokes=[14,5,8,6][kind]
    for j in range(spokes):
        a=j*2*pi/spokes
        def spoke(u,v):
            return point(a+(v-.5)*(1.2-.54*u)*pi/spokes+(.18*u if kind==0 else 0),.122+.396*u,.027-.028*u+.009*sin(pi*v))
        patch(ALLOY,spoke,5,5,ax)
    for j in range(5):
        a=2*pi*j/5
        patch(SEAL,lambda u,v:point(a+.105*cos(2*pi*u)*v,.105+.019*sin(2*pi*u)*v,.064),10,1,ax)
    for radius in (.715,.825):
        piping(RUBBER,lambda u:point(2*pi*u,radius,.022),.003,48,ax)

def cabin(start,end,rear,front,z,h,width,kind):
    # The roof narrows at the crown. All trim follows the same glass boundaries.
    def corner(e,t):
        x=(start+(rear-start)*t) if e<0 else (end+(front-end)*t)
        return x,width-.13*t+.012*sin(pi*t),z+h*t
    def pane(e,u,t):
        x,y,b=corner(e,t)
        return x+e*.09*(1-u*u),y*u,b+.038*(1-u*u)
    for e in ((1,) if kind==0 else (-1,1)):
        patch(GLASS,lambda u,t:pane(e,u*2-1,t),36,14)
        for edge in (0,1):
            piping(ALLOY if kind==0 else SEAL,lambda u:pane(e,u*2-1,edge),.024)
        for s in (-1,1):
            piping(PAINT,lambda t:pane(e,s,t),.041,18)
        if e<0:
            for j in range(1,9):
                def filament(u):
                    x,y,z=pane(e,1.88*u-.94,j/10)
                    return x-.006,y,z
                piping(LINER,filament,.0035,16)
        if e>0:
            for offset in (-.88,.04):
                piping(SEAL,lambda u:pane(e,offset+.77*u,.074+.06*u),.012)
    if kind==0:return
    for s in (-1,1):
        def side(u,t):
            a,y,b=corner(-1,t)
            return a+(corner(1,t)[0]-a)*u,s*y,b
        patch(GLASS,side,32,12)
        for edge in (0,1):
            piping(ALLOY if kind==1 else SEAL,lambda u:side(u,edge),.022)
        for u in ([.43] if kind==1 else ([.13] if kind==2 else [.30,.62])):
            piping(SEAL,lambda t:side(u,t),.04)
        def sail(u,t):
            x,y,b=side(u*(.20 if kind==1 else .07),t)
            return x,y+.012*s,b
        patch(PAINT,sail,6,10)
    def roof(u,v):
        a=2*v-1
        return rear-.09+(front-rear+.18)*u,(width-.117)*a,z+h+.026+.043*(1-a*a)+.025*sin(u*pi)
    patch(PAINT,roof,32,24)
    for s in (-1,1):
        piping(PAINT,lambda u:roof(u,.5+.5*s),.027)
        if kind==1:patch(STRIPE,lambda u,v:roof(u,.5+s*(.04+.095*v))[:2]+(roof(u,.5+s*(.04+.095*v))[2]+.006,),24,3)

def build(kind):
    # Dimensions, wheelbase, shoulder height, cabin extents and roof rake.
    L,A,w,r,belt,start,end,rear,front,h=[
      (2.03,1.25,.85,.313,.777,-1.08,.78,-.89,.23,.47),
      (2.36,1.41,.925,.349,.885,-1.89,.64,-1.02,-.10,.446),
      (2.43,1.51,.935,.393,1.129,-.46,1.10,-.38,.69,.661),
      (2.255,1.37,.94,.405,1.111,-2.15,1.13,-2.032,.68,.731)][kind]
    truck=kind>=2
    W=w-.095
    def bulge(x):return exp(-((abs(x)-A)/.51)**2)
    def width(x):
        tip=max(0,(abs(x)-L+.35)/.35)
        return w+.038*bulge(x)-(.105 if truck else .139)*tip**2
    def deck(x):
        drop=max(0,(x-end)/(L-end))
        return belt-(.161,.105,.078,.107)[kind]*drop**2+.012*bulge(x)
    def bonnet(x,y):
        return x,y,deck(x)+.027*(1-(y/W)**2)+.047*bulge(x)*exp(-((abs(y)-.68)/.14)**2)
    for s in (-1,1):
        def shoulder(u,t):
            x=(2*u-1)*L
            y=W+(width(x)-W)*t
            return x,s*y,bonnet(x,y)[2]-.065*t**3
        patch(PAINT,shoulder,110,9)
        def panel(u,t):
            x=L*(2*u-1)
            gap=abs(abs(x)-A)
            bottom=r+sqrt(max(0,(r+.054)**2-gap**2)) if gap<r+.054 else (.231 if truck else .137)
            y=width(x)+.014*sin(pi*t)-.035*t**5
            return x,s*y,shoulder(u,1)[2]*(1-t)+bottom*t
        patch(PAINT,panel,280,9)
        for ax in (-A,A):
            wheel(ax,s,r,w,kind)
            def fender(t):
                x=ax+(r+.055)*cos(pi*t)
                return x,s*(width(x)+.013),r+(r+.055)*sin(pi*t)
            piping(SEAL if truck else PAINT,fender,.039 if truck else .021,48)
            patch(SEAL,lambda u,v:(fender(u)[0],fender(u)[1]-s*.32*v,fender(u)[2]-.018),44,3)
        piping(ALLOY if kind!=3 else SEAL,lambda u:panel(.035+.93*u,.17),.012,84)
        for x in ([start+.28,end-.12] if kind!=3 else [-1.02,.03,.98]):
            if abs(x)<A-r-.08:piping(SEAL,lambda t:panel(.5+.5*x/L,t*.965),.007)
        for x in ([-.78,.19] if kind==3 else [max(-.69,start+.18)]):
            fitting(SEAL,x,s*(w+.016),belt-.147,.198,.032,.053,.014)
            fitting(ALLOY,x,s*(w+.038),belt-.135,.14,.018,.023,.008)
        fitting(SEAL,end-.14,s*(w+.035),belt+.04,.089,.258,.048,.021)
        fitting(PAINT if not truck else SEAL,end-.11,s*(w+.132),belt+.111,.131,.184,.131,.049)
        fitting(ALLOY,end-.18,s*(w+.132),belt+.111,.015,.154,.099,.007)
        fitting(SEAL if truck else PAINT,0,s*(w-.012),.249 if truck else .156,2*(A-r-.05),.121,.094,.034)
        if truck:fitting(ALLOY,0,s*(w+.041),.27,1.83,.095,.037,.016)
    fitting(SEAL,0,0,.324,L*1.93,1.37,.188,.072)
    for lo,hi in [(end,L),(-L,start)]:
        if kind==2 and lo<0:continue
        patch(PAINT,lambda u,v:bonnet(lo+(hi-lo)*u,W*(2*v-1)),54,26)
        for s in (-1,1):
            def raised(u,y):
                x=lo+u*(hi-lo)
                return x,y,bonnet(x,y)[2]+.006
            piping(SEAL,lambda u:raised(u,s*(W-.148)),.006)
            if kind==1:patch(STRIPE,lambda u,v:raised(u,s*(.054+.155*v)),40,6)
    cabin(start,end,rear,front,belt,h,W,kind)
    for e in (-1,1):
        z=deck(e*L)
        fitting(PAINT,e*(L-.053),0,z*.5+.085,.146,2*w-.182,z-.132,.065)
        fitting(ALLOY if kind!=3 else SEAL,e*(L+.023),0,.391 if truck else .287,.157,2*w-.024,.148,.051)
        fitting(SEAL,e*(L+.101),0,.39 if truck else .30,.026,1.61,.054,.012)
        fitting(PLATE,e*(L+.123),0,.39 if truck else .30,.019,.337,.116,.008)
    z=deck(L)-.143
    fitting(SEAL,L+.024,0,z,.069,1.57,.243,.028)
    for j in range(5):fitting(ALLOY,L+.066,0,z+(j-2)*.039,.017,.78,.012,.005)
    for s in (-1,1):
        if kind<=1:
            for offset in ((.60,) if kind==0 else (.49,.699)):
                for mat,x,rad in [(ALLOY,L+.071,.104),(LAMP,L+.081,.087)]:
                    patch(mat,lambda u,v:(x+.015*(1-v*v),s*offset+rad*cos(2*pi*u)*v,z+rad*sin(2*pi*u)*v),28,5)
        else:
            fitting(LAMP,L+.063,s*.582,z,.041,.342,.142,.024)
            fitting(FOG,L+.064,s*.791,z,.042,.061,.131,.015)
        for k in range(3 if kind==1 else 1):
            fitting(TAIL,-L-.028,s*(.48+.132*k if kind==1 else .68),belt-.183,.066,.098 if kind==1 else .24,.25 if truck else .135,.032)
        fitting(ALLOY,-L-.012,.554*s,.205,.194,.098,.075,.033)
        fitting(SEAL,-L-.111,.554*s,.205,.013,.076,.051,.006)
    # Recessed rear licence plate, trunk lock, seams and reflectors.
    fitting(SEAL,-L-.028,0,.563 if truck else .493,.044,.457,.172,.02)
    fitting(PLATE,-L-.054,0,.563 if truck else .493,.019,.367,.124,.009)
    fitting(ALLOY,-L-.04,0,belt-.143,.046,.144,.05,.021)
    for s in (-1,1):
        fitting(FOG,L-.362,s*(width(L-.362)+.013),z,.131,.021,.055,.01)
        fitting(TAIL,-L+.316,s*(width(-L+.316)+.011),belt-.189,.132,.022,.053,.01)
        fitting(ALLOY,-L-.069,s*(.68 if kind!=1 else .61),belt-.192,.014,.185 if kind!=1 else .39,.014,.006)
        if truck:
            fitting(SEAL,-L-.031,s*.526,.797,.024,.014,.567,.006)
            fitting(ALLOY,-L-.031,s*.397,.89,.018,.163,.037,.008)
            for k in range(4):
                fitting(SEAL,L-.59-k*.061,s*(width(L-.59-k*.061)+.014),belt-.178,.025,.021,.111,.009)
            piping(SEAL,lambda u:(-.57 if kind==2 else -.082,s*(width(-.57 if kind==2 else -.082)+.013),.299+.729*u),.009,9)
        else:
            for k in range(5):
                def vent(u):
                    x=.96+.044*k if kind==0 else 1.026+.041*k
                    y=s*(.38+.154*u)
                    return x,y,bonnet(x,y)[2]+.008
                piping(SEAL,vent,.008,6)
    if kind==0:
        # Open cabin, two stitched bucket seats, dashboard, wheel and folded top.
        fitting(SEAL,-.11,0,.439,1.99,1.54,.194,.07)
        fitting(SEAL,.532,0,.744,.489,1.514,.172,.074)
        fitting(SADDLE,-.17,0,.604,1.19,.24,.146,.061)
        fitting(SEAL,-.94,0,.845,.342,1.524,.185,.078)
        for s in (-1,1):
            fitting(SADDLE,-.28,s*.396,.586,.652,.542,.184,.084)
            fitting(SADDLE,-.547,s*.396,.794,.18,.534,.539,.083)
            fitting(CREAM,-.554,s*.396,1.092,.152,.345,.151,.061)
            for j in range(-2,3):fitting(CREAM,-.45,s*.396+j*.069,.85,.026,.046,.309,.012)
            fitting(SADDLE,-.11,s*.718,.651,1.42,.09,.256,.042)
            piping(ALLOY,lambda u:(-.858+1.49*u,s*.764,.788),.021)
        piping(SEAL,lambda t:(.206+.064*cos(2*pi*t),-.374+.17*sin(2*pi*t),.872+.144*cos(2*pi*t)),.019,34)
        fitting(ALLOY,.204,-.374,.872,.051,.307,.034,.014)
        fitting(SEAL,.039,0,.731,.068,.071,.172,.031)
        # Low seated driver, head, collar and arms connected to the wheel.
        def oval(m,x,y,z,a,b,c):
            patch(m,lambda u,v:(x+a*cos(2*pi*u)*sin(pi*v),y+b*sin(2*pi*u)*sin(pi*v),z+c*cos(pi*v)),22,14)
        oval(13,-.304,-.391,.86,.151,.198,.272)
        oval(12,-.257,-.391,1.166,.114,.099,.145)
        oval(2,-.29,-.391,1.218,.119,.106,.117)
        for s in (-1,1):
            piping(13,lambda u:(-.309+.482*u,-.39+s*(.163+.057*sin(pi*u)),.982-.144*sin(pi*u)-.084*u),.055,17)
            oval(12,.179,-.39+s*.151,.901,.059,.048,.049)
    elif kind==1:
        fitting(PAINT,1.31,0,.936,.669,.497,.104,.049)
        fitting(SEAL,1.646,0,.94,.023,.391,.059,.01)
        fitting(SEAL,-2.19,0,.997,.187,1.586,.044,.021)
        for s in (-1,1):fitting(ALLOY,-2.19,s*.574,.947,.084,.071,.103,.023)
    elif kind==2:
        # Open corrugated cargo bed with inner tubs, cab wall and capped bed rails.
        fitting(LINER,-1.41,0,.669,1.98,1.72,.14,.069)
        for j in range(-7,8):fitting(SEAL,-1.44,j*.092,.748,1.806,.041,.036,.015)
        fitting(PAINT,-.433,0,.863,.141,1.686,.562,.047)
        for s in (-1,1):
            fitting(LINER,-1.47,s*.71,.79,.899,.257,.296,.102)
            fitting(LINER,-1.429,s*.814,.902,1.844,.064,.39,.022)
            fitting(SEAL,-1.43,s*.854,1.135,1.944,.104,.051,.021)
        fitting(SEAL,-2.44,0,1.017,.051,.371,.089,.024)
        fitting(ALLOY,-2.477,0,1.032,.02,.243,.034,.01)
        fitting(SEAL,-2.443,0,.828,.029,1.039,.151,.011)
        for i in range(6):fitting(ALLOY,-2.462,-.33+.132*i,.831,.014,.062,.058,.006)
        fitting(TAIL,-.462,0,1.778,.06,.442,.053,.023)
    else:
        for s in (-1,1):
            for x in (-1.74,-.73,.38):fitting(SEAL,x,s*.59,1.962,.135,.085,.147,.031)
            fitting(ALLOY,-.674,s*.59,2.03,2.439,.069,.073,.032)
        for x in (-1.616,.281):fitting(SEAL,x,0,2.065,.099,1.384,.052,.024)
        fitting(SEAL,-2.28,0,1.19,.086,1.013,.041,.017)

for variant in range(4):
    mark=len(data)
    build(variant)
    counts.append((len(data)-mark)//32)
