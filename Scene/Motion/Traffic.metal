// Shared layout with Engine/Common/Traffic.h. Street coordinates are east and south.
// Shared with the Marina background ray and Cycles camera.
constant float3 pierEye=float3(-.66913061*.87461971,-.74314483*.87461971,.48480962);
constant float3 pierRight=float3(.74314483,-.66913061,0.);
constant float3 pierCenter=float3(1,-3.55,1.45);
constant float pierDistance=79.5;
struct Car { float4 pose,paint,state,size,wheelRoll,steer,fuel; };
struct Body { packed_float3 point,normal; float material,axle; };
struct VehiclePixel {
    float4 pos [[position]];
    float3 world,normal,local;
    float depth;
    int finish [[flat]];
    float4 paint [[flat]], state [[flat]];
};

float rangeAt(texture2d<float> ranges,float2 uv) {
    return 56.+65.535*ranges.sample(linearClamp,uv).r;
}
float3 strobe(float f) {
    return mix(float3(.11,.32,1.),float3(1.,.045,.054),smoothstep(.35,.65,f));
}
// Evaluate both roof bars in Blender world coordinates. The falloff cuts
// off smoothly and the LEDs dim between alternating red and blue peaks.
float3 patrolLight(constant Frame &f,float3 point,float3 normal,float3 view,
                   float night,float diffuse,float gloss,float translucent) {
    float3 light=0.;
    for(uint i=0;i<2;i++) {
        float4 bar=f.bars[i];
        if(bar.z==0.)break;
        float3 delta=bar.xyz-point;
        float r2=dot(delta,delta);
        if(r2>400.)continue;
        float3 l=delta*rsqrt(max(r2,.001));
        float incidence=dot(l,normal);
        float facing=mix(saturate(incidence),abs(incidence),translucent);
        float spec=powr(saturate(dot(reflect(-l,normal),view)),24.);
        float pulse=.16+.84*smoothstep(.08,.92,abs(2.*bar.w-1.));
        float reach=(1.-smoothstep(144.,400.,r2))/(1.+r2*.016);
        float beam=1.-.65*smoothstep(.28,.94,abs(l.z));
        float energy=diffuse*(.18+.82*facing)+gloss*spec;
        light+=strobe(bar.w)*(pulse*reach*beam*energy);
    }
    return light*mix(.14,.88,night);
}

// Recover the orientation of baked geometry from its camera depth. At
// silhouettes and leaf edges use a softer two-sided response.
float3 lightScenery(float3 c,float3 world,float3 ray,float bend,
                     constant Frame &f,float night,float wet) {
    if(f.bars[0].z==0.)return c;
    float3 view=-normalize(ray);
    float3 dx=dfdx(world),dy=dfdy(world);
    float3 surface=cross(dy,dx);
    float3 normal=surface*rsqrt(max(dot(surface,surface),1.e-12));
    if(dot(normal,view)<0.)normal=-normal;
    float foliage=max(smoothstep(.002,.13,bend),smoothstep(.16,.58,max(length(dx),length(dy))));
    float ground=1.-smoothstep(.07,.48,world.z);
    float tone=dot(c,float3(.28,.55,.17));
    float scatter=mix(.34,.91,smoothstep(.025,.69,tone))+.13*foliage;
    float3 incident=patrolLight(f,world,normal,view,night,scatter*(1.-.59*ground),
                                 .09+wet*(.22+.35*ground),foliage);
    // Preserve painted detail and leave the brightest neon cores intact.
    return c+incident*(.74+.42*c)*(1.-.8*saturate(c));
}

vertex VehiclePixel car_vertex(uint i [[vertex_id]],device const Body *body [[buffer(0)]],
                               constant Frame &frame [[buffer(1)]],constant Car &car [[buffer(2)]],
                               constant int &mirror [[buffer(3)]],constant int &pier [[buffer(4)]]) {
    Body b=body[i];
    float3 p=b.point,n=b.normal;
    float2 dir=car.pose.zw,side=float2(-dir.y,dir.x);
    if (b.axle!=0) {
        uint sideIndex=p.y>0.?1:0;
        float roll=car.wheelRoll[sideIndex+(b.axle>0.?2:0)];
        float s=sin(roll),c=cos(roll);
        float2x2 spin=float2x2(float2(c,s),float2(-s,c));
        float2 hub=float2(b.axle,car.size.y);
        p.xz=hub+spin*(p.xz-hub);
        n.xz=spin*n.xz;
        if (b.axle>0.) {
            float angle=car.steer[sideIndex];
            float2 pivot=float2(b.axle,sign(p.y)*car.steer.z);
            float2x2 turn=float2x2(float2(cos(angle),sin(angle)),float2(-sin(angle),cos(angle)));
            p.xy=pivot+turn*(p.xy-pivot);
            n.xy=turn*n.xy;
        }
    }
    float2 ground=car.pose.xy+dir*p.x+side*p.y;
    float3 world=float3(ground.x,-ground.y,p.z+(pier?-.03:-.18));
    float3 rel=world-center;
    if(mirror)rel.z-=2.*p.z;
    float depth=targetDistance-dot(rel,eye);
    float2 pos=float2(dot(rel,rightAxis()),dot(rel,upAxis()))/halfGate;
    pos.y-=.1*depth;
    if(pier) {
        rel=world-pierCenter;
        if(mirror)rel.z-=2.*p.z;
        depth=pierDistance-dot(rel,pierEye);
        pos=float2(dot(rel,pierRight),dot(rel,cross(pierEye,pierRight)))*float2(6.,9.6);
    }
    float2 axis=dir*n.x+side*n.y;
    n=float3(axis.x,-axis.y,n.z);
    return {float4(pos,depth-.1,depth),world,n,p,depth,int(b.material),car.paint,car.state};
}

// Box projection corrects parallax between each car and its closest panoramic capture.
float2 probeUV(float3 world,float3 r,float3 capture) {
    float3 extent=float3(12.,10.,8.);
    float3 local=clamp(world-capture,-extent+.05,extent-.05);
    float3 t=(extent-sign(r)*local)/max(abs(r),float3(.0001));
    float3 d=normalize(local+r*min(t.x,min(t.y,t.z)));
    return float2(.5+atan2(d.x,d.y)/tau,.5-asin(clamp(d.z,-1.,1.))*2./tau);
}
fragment float4 car_fragment(VehiclePixel in [[stage_in]],texture2d<float> ranges [[texture(0)]],
    array<texture2d<float>,4> maps [[texture(1)]],constant Frame &f [[buffer(0)]],
    constant int &mirror [[buffer(1)]],constant int &pier [[buffer(2)]]) {
    float2 uv=in.pos.xy/float2(1920,1200);
    if (!mirror && in.depth>rangeAt(ranges,uv)+.16)discard_fragment();
    float3 p=in.local;
    float3 camera=pier?pierCenter+pierEye*pierDistance:center+eye*targetDistance;
    if(mirror)camera.z=-camera.z-(pier?.06:.36);
    float3 v=normalize(camera-in.world);
    float3 n=normalize(in.normal);
    if(dot(n,v)<0)n=-n;
    float3 r=reflect(-v,n);
    float night=dusk(f.time), twilight=4.*night*(1.-night);
    float fresnel=powr(1.-saturate(dot(n,v)),4.);
    float power=in.paint.a, brake=in.state.y;
    float3 paint=in.paint.rgb;
    int m=in.finish;
    if(in.state.z>0 && m==0 && abs(p.x)<.88 && abs(p.y)>.79 && p.z<.79) {
        paint=float3(.91,.91,.885);
        if(abs(p.z-.54)<.07)paint=float3(.086,.11,.16);
        if(length(p.xz-float2(.39,.55))<.109)paint=float3(.88,.66,.22);
    }
    float3 sun=normalize(float3(-.76,-.52,.91));
    float key=saturate(dot(sun,n));
    float3 sky=mix(float3(.57,.65,.78),float3(.22,.25,.41),night);
    float3 light=sky*(.58+.44*n.z)+float3(1.,.75,.47)*key*(.72-.64*night);
    light*=mix(float3(1),float3(1.21,.91,.74),twilight);
    if(pier) {
        float pool=exp(-.095*dot(in.world.xy-float2(.46,-3.36),in.world.xy-float2(.46,-3.36)));
        light+=pool*night*float3(.63,.32,.18)*(.55+.45*n.z);
    }
    float3 c=paint*light;
    if(m==10)c=float3(.98,.94,.88)*light;
    if(m==12)c=float3(.72,.333,.157)*light+.065;
    if(m==13)c=float3(.155,.159,.184)*light+.023;
    if(m==14)c=(paint.g>.65?float3(.048,.052,.074):float3(.965,.887,.725))*light+.049;
    float wet=f.air.wet;
    if(m==0 || m==1 || m==3) {
        constexpr sampler pano(filter::linear,s_address::repeat,t_address::clamp_to_edge);
        float2 a=probeUV(in.world,r,float3(1.54,-10.55,1.22));
        float2 b=probeUV(in.world,r,float3(12.55,-2,1.22));
        float3 front=mix(maps[0].sample(pano,a).rgb,maps[1].sample(pano,a).rgb,night);
        float3 side=mix(maps[2].sample(pano,b).rgb,maps[3].sample(pano,b).rgb,night);
        float3 env=mix(front,side,smoothstep(6.,12.,in.world.x));
        env*=mix(float3(1),float3(1.22,.84,.65),twilight);
        float3 bulbs=float3(1.,.53,.23)*powr(saturate(dot(r,normalize(float3(.3,-7.5,4.7)-in.world))),32.);
        float3 rim=float3(.36,.72,.94)*powr(saturate(dot(r,normalize(float3(3.,-3.4,7.6)-in.world))),58.);
        float3 neon=float3(1.,.08,.24)*exp(-8.*abs(r.z-.27))*night;
        float3 spec=bulbs*.52+rim*.38+neon*.24;
        spec+=float3(1.,.83,.59)*powr(saturate(dot(r,sun)),85.)*(1.-night);
        float3 reflection=env*env*(.32+.69*fresnel+.09*wet)+spec*.82;
        c=c*(.92-.28*fresnel)+reflection;
        if(m==1) {
            // Behind the tint, break up the silhouette with a dash and headrests.
            float2 seat=float2(p.x+.5,p.z-1.04)/float2(.17,.104);
            float cabin=(1.-smoothstep(.6,1.2,length(seat)))*smoothstep(.43,.66,abs(p.y));
            float dash=1.-smoothstep(.79,.89,p.z);
            c=float3(.042,.044,.079)+.76*reflection+.043*sky;
            c+=float3(.064,.031,.017)*(cabin+dash)*(1.-.48*night);
        }
        if(m==3)c=.08+.92*env+spec;
    }
    if(m==2 || m==4)c=float3(.036,.031,.052)+(.036+.077*key)*(1.-.62*night);
    if(m==5)c=mix(float3(.45,.48,.51),float3(1.,.975,.82),power*max(night,.6*f.air.rain));
    if(m==6)c=float3(.41+.48*power*night+.56*brake,.032+.16*brake,.045);
    if(m==7)c=float3(.94,.39,.056)*(.65+.35*power);
    if(m==8)c=float3(.14,.43,1.)*(1.55-in.state.w);
    if(m==9)c=float3(1.,.063,.07)*(.55+in.state.w);
    if(m==11)c=float3(.78,.74,.64)*(.62+.38*smoothstep(.012,.048,abs(p.z-.57)));
    if(in.state.z>0)c+=strobe(in.state.w)*.44*smoothstep(.8,1.7,p.z);
    if(f.bars[0].z>0.) {
        float gloss=m==1 || m==3 ? 1.5 : (m==0 || m==14 ? .87 : .12);
        float scatter=m==2 || m==4 ? .11 : (m==1 ? .24 : .66);
        c+=patrolLight(f,in.world,n,v,night,scatter,gloss+.22*wet,0.)*(1.-.57*saturate(c));
    }
    // Evaluated for both the visible car and its below-road mirror.
    if(f.air.flash>0.) {
        float3 source=normalize(boltDirection);
        float diffuse=.17+.58*saturate(dot(n,source));
        float gloss=m==1 || m==3 ? .84 : (m==0 || m==14 ? .62 : .09);
        float highlight=powr(saturate(dot(r,source)),22.);
        float3 albedo=m==0 ? paint : saturate(c+.06);
        c+=f.air.flash*boltTint*(diffuse*(albedo+.09)+gloss*(.16+.34*fresnel+.77*highlight));
    }
    c*=.58+.42*smoothstep(.05,.72,p.z);
    return float4(c,1);
}
// Contact shadows, headlight beams, brake lamps and reflected light from the roof bar.
float3 streetLight(float3 c,float2 p,constant Car &car,float night) {
    float2 offset=p-car.pose.xy;
    if(dot(offset,offset)>102.)return c;
    float2 d=car.pose.zw;
    float x=dot(offset,d),y=abs(dot(offset,float2(-d.y,d.x)));
    float2 edge=max(float2(abs(x)-car.size.x+.43,y-.69),0.);
    c*=1.-.84*exp(-4.7*dot(edge,edge));
    float2 cast=offset-float2(.67,.46);
    float2 shadow=max(abs(float2(dot(cast,d),dot(cast,float2(-d.y,d.x))))-float2(car.size.x-.31,.84),0.);
    c*=1.-.41*(1.-night)*exp(-6.*dot(shadow,shadow));
    float lamps=car.paint.a*night;
    float spread=y-.59;
    float beam=exp(-spread*spread/(.19+.036*x*x))*smoothstep(car.size.x-.46,car.size.x+.16,x)*(1.-smoothstep(2.4,8.7,x));
    c+=float3(.43,.36,.24)*lamps*beam;
    float stop=exp(-.82*(x+car.size.x+.15)*(x+car.size.x+.15)-4.*spread*spread);
    c+=float3(.47,.011,.035)*stop*(.56*lamps+car.state.y);
    if(car.state.z>0) {
        float splash=exp(-.21*x*x-.48*(y-1.)*(y-1.));
        c+=strobe(car.state.w)*splash*(.42+.38*night);
    }
    return c;
}


// Bloom is centred at lamp height, separate from the light cast on the asphalt.
float3 lampGlow(float2 p,float2 raySlope,constant Car &car,float night,float3 sight) {
    float2 dir=car.pose.zw;
    float f=dot(dir,float2(sight.x,-sight.y));
    float height=f>0.?car.size.z:car.size.w;
    float2 d=p-car.pose.xy+height*raySlope;
    if(dot(d,d)>20.)return 0.;
    float2 side=float2(-dir.y,dir.x);
    float x=dot(d,dir),y=abs(dot(d,side))-.57;
    float3 light=0;
    if(f>0.) {
        float r=(x-car.size.x+.07)*(x-car.size.x+.07)+y*y;
        light=float3(1.,.81,.51)*(.48*exp(-6.*r)+.13*exp(-r))*night*car.paint.a;
    } else {
        float r=(x+car.size.x-.11)*(x+car.size.x-.11)+y*y;
        light=float3(1.,.03,.014)*exp(-6.*r)*(.31*night*car.paint.a+.6*car.state.y);
    }
    if(car.state.z>0) {
        float2 delta=d+(1.6-height)*raySlope+.2*dir;
        float flash=car.state.w;
        float2 spot=delta+side*(flash-.5)*.74;
        float r=dot(spot,spot);
        light+=strobe(flash)*(.82*exp(-3.*r)+.26*exp(-.52*r));
    }
    return light;
}
