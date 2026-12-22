"""Generate the five MarineVertex triangle streams. Run python3 Scene/Motion/boats.py."""
from math import sin,cos,tau,pi,sqrt,copysign
from pathlib import Path
from struct import Struct,pack

# Geometry in metres, +X forward, +Y port. Material slots match Boats.metal.
Gel,Color,Steel,Glass,Teak,Leather,Rubber,Ink,Gold,Skin,Hair,Shirt,Vest,Red,Green,Bulb,Screen,Engine,Canvas,Pants,Interior,Windshield=range(22)
data=bytearray()
vertex=Struct('<8f')
def add(a,b):return tuple(x+y for x,y in zip(a,b))
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def mul(a,k):return tuple(x*k for x in a)
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def unit(a):return mul(a,1/max(1e-24,sqrt(sum(x*x for x in a))))
def power(x,n):return copysign(abs(x)**n,x)

def surface(mat,fn,n,m):
    # Derivatives on the parametric surface give smooth normals across seams.
    rows=[]
    for i in range(n+1):
        u=i/n
        row=[]
        for j in range(m+1):
            v=j/m
            # Take one-sided limits at poles and panel corners.
            a,b=(min(.9996,max(.0004,t)) for t in (u,v))
            du=sub(fn(a+.0003,b),fn(a-.0003,b))
            dv=sub(fn(a,b+.0003),fn(a,b-.0003))
            normal=unit(cross(du,dv))
            row.append(vertex.pack(*fn(u,v),*normal,mat,1))
        rows.append(row)
    for a,b in zip(rows,rows[1:]):
        for j in range(m):
            data.extend(a[j]+b[j]+b[j+1]+a[j]+b[j+1]+a[j+1])

def pod(mat,pos,rad,k=1,tilt=0,n=16):
    # Superellipsoid with separate horizontal and vertical roundovers.
    def point(u,v):
        a=u*tau; b=(v-.5)*pi
        t=power(cos(b),k)
        z=rad[2]*power(sin(b),k)
        return add(pos,(rad[0]*t*power(cos(a),k)+tilt*z,rad[1]*t*power(sin(a),k),z))
    surface(mat,point,n,max(8,n//2))

def pipe(mat,path,r,n=12,sides=8):
    def point(u,v):
        d=unit(sub(path(u+.0001),path(u-.0001)))
        a=unit(cross(d,(0,0,1) if abs(d[2])<.92 else (1,0,0)))
        b=cross(d,a)
        return add(path(u),mul(add(mul(a,cos(tau*v)),mul(b,sin(tau*v))),r(u) if callable(r) else r))
    surface(mat,point,n,sides)
def rod(mat,a,b,r,R=None):
    pipe(mat,lambda t:add(a,mul(sub(b,a),t)),r if R is None else lambda t:r+(R-r)*t,1)
def wheel(x,y,z):
    def ring(u):return (x+.044*sin(tau*u),y+.158*cos(tau*u),z+.15*sin(tau*u))
    pipe(Rubber,ring,.019,28)
    for j in range(3):rod(Steel,(x,y,z),ring(j/3),.012)
    pod(Engine,(x,y,z),(.042,.056,.056))

def pilot(x,y,z,ski=False):
    # Origin at the seated hip. Forearms meet the grips, knees straddle the saddle.
    def at(a,b,c):return (x+a,y+b,z+c)
    lean=.235 if ski else .088
    pod(Pants,at(0,0,.01),(.164,.174,.123),.76)
    pod(Shirt,at(lean*.52,0,.288),(.134,.207,.277),.78,lean*2)
    if ski:
        pod(Vest,at(.118,0,.28),(.151,.217,.228),.63,.47)
        for h in [.19,.27]:pod(Rubber,at(h*.47,0,h),(.155,.221,.022),.54,.47)
    else:
        pod(Shirt,at(lean,0,.486),(.12,.146,.072),.62)
    rod(Skin,at(lean,0,.45),at(lean+.04,0,.61),.078,.065)
    for s in [-1,1]:
        knee=at(.335,.221*s if ski else .13*s,-.068)
        ankle=at(.062 if ski else .45,.304*s if ski else .135*s,-.238 if ski else -.29)
        rod(Pants,at(.018,.09*s,0),knee,.108,.078)
        pod(Pants,knee,(.08,.083,.082))
        rod(Skin if ski else Pants,knee,ankle,.07,.046)
        pod(Ink if ski else Gel,add(ankle,(.043,0,-.021)),(.119,.059,.054),.68)
        a=at(lean-.012,.172*s,.416)
        b=at(lean+.09,.263*s,.20)
        grip=at(.57 if ski else .44,(.272 if ski else .15)*s,.255 if ski else .258)
        pod(Shirt,a,(.086,.092,.102))
        rod(Shirt,a,b,.089,.062)
        pod(Skin,b,(.062,.062,.063))
        rod(Skin,b,grip,.062,.036)
        pod(Skin,grip,(.063,.044,.053),.86)
        if ski:rod(Rubber,add(grip,(0,-.062,0)),add(grip,(0,.062,0)),.023)
    hx=lean+.046
    def head(a,b,c):return at(hx+a,b,.659+c)
    pod(Skin,head(.011,0,-.01),(.106,.093,.134),.89,.075,20)
    pod(Skin,head(.049,0,-.063),(.067,.074,.07),.78)
    pod(Skin,head(.111,0,-.029),(.023,.02,.032))
    for s in [-1,1]:
        pod(Skin,head(-.007,.091*s,-.018),(.021,.016,.034))
        pod(Glass,head(.102,.047*s,.001),(.02,.045,.029),.64)
        rod(Ink,head(.102,.077*s,.014),head(0,.095*s,.011),.008)
    rod(Ink,head(.112,-.043,.016),head(.112,.043,.016),.008)
    pod(Hair,head(-.041,0,.042),(.102,.106,.112),.94)
    if ski:
        pod(Engine,head(-.016,0,.051),(.147,.136,.142),.81)
        pod(Glass,head(.091,0,.018),(.079,.132,.073),.8)
        pod(Vest,head(-.014,0,.113),(.139,.12,.026))
    else:
        pod(Gel,head(.004,0,.095),(.121,.108,.076),.8)
        pod(Ink,head(.106,0,.064),(.096,.10,.014),.72)
        pod(Color,head(0,0,.172),(.019,.019,.01))

def bucket(x,y):
    pod(Ink,(x,y,.39),(.287,.274,.112),.5)
    pod(Leather,(x,y,.49),(.267,.253,.082),.46)
    pod(Leather,(x-.217,y,.658),(.081,.266,.23),.54,-.25)
    for s in [-1,1]:
        pod(Color,(x-.12,y+s*.238,.616),(.154,.046,.167),.73,-.51)
    for j in range(-2,3):
        pod(Leather,(x-.142,y+.069*j,.682),(.033,.034,.169),.6,-.25)

def hull(kind):
    yacht=kind==2
    launch=kind==0
    bow,stern,w,h=[(2.47,2.08,.87,.62),(3.16,2.66,1.01,.585),(3.96,3.39,1.38,.95),
                   None,(3.16,2.66,1.01,.585)][kind]
    aft=-1.84 if launch else (-3.22 if yacht else -1.73)
    front=-1.58 if yacht else .56
    def width(x):
        t=max(0,(x-.12)/(bow-.12))
        return w*(1-.98*t**2.38-.098*(min(0,x)/stern)**4)
    def deck(x):return h+.038*(x/stern)**2+.144*max(0,x/bow)**2
    def edge(x,s):return (x,s*width(x),deck(x))
    # Continuous ruled surfaces join keel, lifting strakes and rolled gunwale.
    for s in [-1,1]:
        def shell(u,v):
            x=u*(bow+stern)-stern
            return (x-.38*(1-v)*(max(0,x/bow)**3),s*width(x)*(.46+.54*sin(v*1.56)**.72) if v>0 else s*width(x)*.46,
                    -.29+v*(deck(x)+.29))
        levels=[(0,.37,Ink),(.37,.43,Gel),(.43,.77,Color),(.77,.803,Gold),(.803,.94,Gel),(.94,.985,Ink),(.985,1,Steel)]
        for a,b,m in levels:
            surface(m,lambda u,v:shell(u,a+(b-a)*v),48,3)
        for v in [.49,.966]:pipe(Steel,lambda u:shell(u,v),.016,44)
        pipe(Gel,lambda u:edge(u*(bow+stern)-stern,s),.039,48)
        surface(Gel,lambda u,v:(aft+u*(front-aft),s*(width(aft+u*(front-aft))-.135*v),deck(aft+u*(front-aft))),20,1)
        surface(Leather,lambda u,v:(aft+u*(front-aft),s*(width(aft+u*(front-aft))-.135),deck(aft+u*(front-aft))-.39*v),20,1)
        for x in [-stern+.24,.16,bow*.63]:
            rod(Steel,(x-.088,s*(width(x)-.068),deck(x)+.037),(x+.088,s*(width(x)-.068),deck(x)+.037),.023)
        x=.37*bow
        pod(Red if s>0 else Green,(x,s*(width(x)-.029),deck(x)+.031),(.091,.044,.032),.67)
    surface(Gel,lambda u,v:(-stern,(2*u-1)*width(-stern)*(.46+.54*sin(v*1.56)),v*(deck(-stern)+.26)-.26),2,12)
    for x0,x1,m in [(-stern,aft,Teak),(front,bow,Gel)]:
        surface(m,lambda u,v:(x0+u*(x1-x0),(2*v-1)*width(x0+u*(x1-x0)),deck(x0+u*(x1-x0))+.018*sin(v*pi)),40,10)
    pod(Teak,((aft+front)*.5,0,h-.32),((front-aft)/2,.87*w,.054),.29)
    if yacht or kind==4:
        for s in [-1,1]:
            def rail(t):
                x=(.46 if not yacht else -3.22)*(1-t)+bow*.979*t
                return (x,s*(width(x)-.04),deck(x)+(.345 if yacht else .172))
            pipe(Steel,rail,.021,45)
            for j in range(11 if yacht else 5):
                a=rail(j/(10 if yacht else 4))
                rod(Steel,a,(a[0],a[1],deck(a[0])),.017)
        rod(Steel,rail(1),rail(1)[:1]+(-rail(1)[1],rail(1)[2]),.019)
    if yacht:
        cruiser()
        return
    # Continuous, bowed safety glass with stainless trim and twin side returns.
    def screen(u,v):
        t=2*u-1
        return (.672-.45*v-.62*t**4,t*(w-.088-.062*v),h+.014+v*(.434-.113*t*t))
    surface(Windshield,screen,32,5)
    for v in [0,1]:pipe(Steel,lambda u:screen(u,v),.023,34)
    for u in [0,.32,.68,1]:rod(Steel,screen(u,0),screen(u,1),.018)
    for u in [0,1]:
        a=screen(u,0);b=screen(u,1);c=add(a,(-.89,0,0))
        surface(Windshield,lambda i,j:add(a,add(mul(sub(b,a),i),mul(sub(c,a),j*(1-i)))),3,2)
        rod(Steel,b,c,.023)
    for s in [-1,1]:
        bucket(-.63,s*.375)
        pod(Engine,(.225,.375*s,.605),(.16,.235,.103),.51)
        for j in range(-1,2):pod(Screen,(.068,.375*s+.087*j,.643),(.016,.041,.04))
    wheel(-.085,-.375,.843)
    rod(Ink,(.14,-.375,.66),(-.085,-.375,.84),.038)
    if kind!=4:pilot(-.525,-.375,.588)
    pod(Leather,(-1.48,0,.548),(.228,w-.132,.12),.45)
    pod(Leather,(-1.68,0,.69),(.08,w-.134,.164),.54)
    for j in range(-3,4):
        pod(Leather,(-1.59,.193*j,.69),(.032,.093,.134),.61)
        if not launch:pod(Leather,(-2.126,j*.215,.667),(.373,.106,.067),.49)
    for s in ([-1,1] if not launch else [0]):
        y=s*.384
        pod(Engine,(-stern-.16,y,.41),(.244,.253,.424),.45,-.13)
        pod(Ink,(-stern-.196,y,.674),(.257,.255,.188),.48,-.18)
        for j in range(3):pod(Steel,(-stern-.44,y,.611+.039*j),(.021,.154,.008),.59)
        pod(Color,(-stern-.158,y,.5),(.251,.258,.039),.51)
    if launch:
        for s in [-1,1]:
            for x in [-1.21,.45]:rod(Steel,(x,.783*s,.61),(x+.1,.73*s,1.553),.024)
        pod(Canvas,(-.3,0,1.59),(1.02,.846,.086),.43)
        pod(Bulb,(-.34,0,1.69),(.058,.058,.042))
    else:
        pod(Teak if kind==4 else Leather,(1.39,0,.712),(.62,.464,.069),.53,.0,24)
        for s in [-1,1]:
            pipe(Steel,lambda t:(.84+1.14*t,s*(width(.84+1.14*t)-.11),deck(.84+1.14*t)+.068),.02)
            for x in [.84,1.98]:rod(Steel,(x,s*(width(x)-.11),deck(x)),(x,s*(width(x)-.11),deck(x)+.068),.018)

def cruiser():
    # Raked wraparound cabin, hardtop, radar, teak bathing platform and stern lounge.
    pod(Gel,(-.02,0,1.06),(1.93,1.155,.248),.38,-.34,32)
    pod(Glass,(-.102,0,1.54),(1.703,1.096,.402),.33,-.52,40)
    pod(Gel,(-.476,0,1.965),(2.047,1.184,.129),.4,-.19,32)
    pod(Glass,(-.06,0,2.075),(.856,.766,.063),.5)
    pod(Gel,(-.91,0,2.193),(.264,.25,.134),.52)
    rod(Steel,(-.9,0,2.26),(-1.17,0,2.61),.036,.018)
    pod(Bulb,(-1.17,0,2.62),(.058,.058,.052))
    pod(Teak,(-3.449,0,.258),(.27,1.19,.084),.38)
    pod(Leather,(-3.01,0,.887),(.225,1.08,.187),.45)
    for j in range(-3,4):pod(Leather,(2.484,j*.196,1.122),(.574,.097,.074),.5)
    for s in [-1,1]:
        rod(Gel,(-2.94,s*1.04,.92),(-2.29,s*.98,1.968),.073)
        for x in [-1.33,-.46,.443,1.198]:
            rod(Steel,(x+.21,1.093*s,1.214),(x-.202,1.048*s,1.907),.032)
        for j in range(5):
            x=-2.23+.88*j
            y=1.38*(1-.98*max(0,(x-.12)/3.84)**2.38-.098*min(0,x/3.39)**4)
            pod(Steel,(x,s*(y-.104),.625),(.284,.06,.119),.54)
            pod(Interior,(x,s*(y-.076),.625),(.259,.055,.091),.55)
        pod(Interior,(-1.96,s*.921,1.842),(.233,.049,.022))
        rod(Steel,(-3.6,s*.92,.29),(-3.195,s*.92,.92),.024)
    rod(Steel,(1.771,0,1.223),(1.378,0,1.916),.026)
    pilot(.66,-.43,1.022)
    wheel(1.10,-.43,1.28)

def jetski():
    pod(Ink,(.01,0,.124),(1.436,.477,.235),.73,.21,32)
    pod(Vest,(.048,0,.259),(1.457,.505,.11),.66,.2,32)
    pod(Rubber,(.023,0,.226),(1.476,.518,.056),.64,.2,32)
    pod(Color,(.646,0,.444),(.735,.431,.238),.79,-.57,28)
    pod(Engine,(.611,0,.604),(.376,.257,.173),.66,-.72)
    pod(Screen,(.457,0,.721),(.068,.142,.044),.44)
    # Twin ram-air channels, swept accent strips, deflector and mirrors.
    def visor(u,v):
        side=2*u-1
        return (.91-.21*v-.23*side**2,.269*side,.628+.164*v-.084*side**2)
    surface(Glass,visor,26,5)
    pipe(Ink,lambda u:visor(u,1),.016,24)
    for s in [-1,1]:
        pod(Engine,(.673,s*.226,.583),(.34,.097,.088),.63,-.4)
        pod(Ink,(.961,s*.185,.563),(.18,.064,.056),.55,-.61)
        rod(Rubber,(.562,s*.206,.656),(.494,s*.327,.737),.018)
        pod(Ink,(.47,s*.343,.75),(.057,.077,.049),.62)
        pod(Steel,(.43,s*.343,.75),(.026,.071,.041),.67)
        pipe(Gel,lambda t:(.33+.82*t,s*(.427-.025*t-.164*t*t),.395+.123*t),.017,24)
        pod(Rubber,(-.617,s*.369,.334),(.47,.08,.038),.56)
        for j in range(5):rod(Engine,(-.88+j*.068,.296*s,.369),(-.847+j*.068,.407*s,.369),.012)
    pod(Engine,(-1.16,0,.373),(.093,.218,.041),.65)
    rod(Engine,(-1.152,-.24,.404),(-1.152,.24,.404),.024)
    pod(Ink,(-.598,0,.415),(.728,.215,.184),.69)
    pod(Leather,(-.767,0,.534),(.36,.198,.095),.67)
    pod(Rubber,(-1.39,0,.11),(.166,.122,.121),.53)
    for s in [-1,1]:
        pod(Rubber,(-.548,s*.344,.313),(.58,.091,.035),.57)
        pod(Engine,(.685,s*.401,.453),(.284,.036,.075),.63,-.74)
        pod(Green if s<0 else Red,(.674,s*.43,.483),(.092,.019,.017))
        rod(Steel,(.397,0,.679),(.206,.271*s,.881),.029)
    pilot(-.363,0,.623,True)

if __name__=='__main__':
    counts=[]
    for kind in range(5):
        start=len(data)
        if kind==3:jetski()
        else:hull(kind)
        counts.append((len(data)-start)//vertex.size)
    print('Marine triangles by model:',[v//3 for v in counts])
    Path(__file__).with_name('boats.bin').write_bytes(pack('<5I',*counts)+data)
