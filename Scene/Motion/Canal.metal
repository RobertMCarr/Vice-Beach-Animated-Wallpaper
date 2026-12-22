// Metres in Blender world coordinates. Local +X points towards the bow.
// Local waterline dimensions, maximum height, and attitude of a planing hull.
struct Vessel {float bow,stern,beam,top,trim;};
Vessel vessel(uint kind) {
    if(kind==1 || kind==4)return {3.16,2.78,1.02,1.37,.054};
    if(kind==2)return {3.96,3.54,1.39,2.71,.008};
    if(kind==3)return {1.56,1.47,.54,1.53,.089};
    return {2.45,2.48,.87,1.65,0.};
}
// Smooth, non-tiled variations in surface roughness. The low-frequency wind
// field moves much more slowly than the ripples travelling through it.
float4 waterHash(float2 cell) {
    float4 p=fract(cell.xyxy*float4(.1031,.1030,.0973,.1099));
    p+=dot(p,p.wzxy+33.33);
    return fract((p.xxyz+p.yzzw)*p.zywx);
}
float windPatch(float2 p) {
    float2 u=fract(p);
    u=u*u*(3.-2.*u);
    float2 i=floor(p);
    float2 rows=mix(float2(waterHash(i).x,waterHash(i+float2(0,1)).x),
                    float2(waterHash(i+float2(1,0)).x,waterHash(i+1.).x),u.x);
    return mix(rows.x,rows.y,u.y);
}
float seaHeight(float2 xy,constant Frame& f) {
    float h=0.;
    for(int i=0;i<7;i++){
        float4 w=f.waves[i];
        h+=w.w*sin(dot(xy,w.xy)+w.z);
    }
    return h;
}
float2 canalSurface(float2 p,constant Frame& f,thread float& gust) {
    float drift=f.water.z;
    float2 windUV=p*.235+f.water.xy+float2(1.81*cos(drift),2.64*sin(drift));
    gust=.64*windPatch(windUV)+.36*windPatch(windUV.yx*2.81+sin(3.*drift));
    // Bend shorter crests around the long swells. Local gusts roughen patches
    // of water while the immediate lee of the seawall remains calmer.
    float2 longSlope=0.,mid=0.,fine=0.;
    for(int i=0;i<28;i++){
        float4 w=f.waves[i];
        float2 at=p;
        if(i>=7)at+=longSlope*1.23;
        if(i>=17)at+=mid*.71;
        float2 slope=w.xy*w.w*cos(dot(at,w.xy)+w.z);
        if(i<7)longSlope+=slope;
        else if(i<17)mid+=slope;
        else fine+=slope;
    }
    float lee=smoothstep(22.,27.,p.y);
    float wind=(.58+.43*f.air.wind)*(.49+1.12*gust)*(.64+.36*lee);
    // Small capillary ripples break up the long mirror bands. Use two oblique
    // coordinate systems, with directions changing along the wave fronts.
    float2 curl=p+1.4*longSlope+.72*mid+.22*fine;
    float2 driftXY=float2(cos(drift*3.),sin(drift*3.));
    float2 small=float2(dot(curl,float2(2.43,1.26)),dot(curl,float2(-2.3,4.45)));
    float2 tiny=float2(dot(curl,float2(3.78,-1.9)),dot(curl,float2(2.91,5.86)));
    float2 rough=float2(windPatch(small+driftXY*2.7+f.water.xy),
                        windPatch(tiny-3.2*driftXY.yx+f.water.yx))-.5;
    return longSlope*.56+wind*(mid+(.47+.68*gust+.29*f.air.rain)*fine+rough*.165);
}
struct Pose {float3x3 rotation; float heave,impact;};
Pose ride(float2 xy,float direction,constant Frame& f,float planing,float wind,Vessel hull) {
    float keel=.36*(hull.bow+hull.stern);
    float2 dx=float2(direction*keel,0),dy=float2(0,direction*hull.beam);
    float fore=seaHeight(xy+dx,f),aft=seaHeight(xy-dx,f);
    float port=seaHeight(xy+dy,f),starboard=seaHeight(xy-dy,f);
    float response=(.62+.25*wind)*mix(.68,1.06,planing);
    float heave=response*(fore+aft+port+starboard)*.25;
    float pitch=hull.trim+response*(fore-aft)/(.65+2.*keel);
    float roll=.54*response*(port-starboard)/(2.*hull.beam);
    float cp=cos(pitch),sp=sin(pitch),cr=cos(roll),sr=sin(roll);
    float3x3 rot=float3x3(float3(cp,0,sp),float3(-sp*sr,cr,cp*sr),float3(-sp*cr,-sr,cp*cr));
    return {rot,heave,saturate(.48+3.*(fore-heave)-2.*(pitch-hull.trim))};
}
// A patch of foam is left in world space at the time the stern crossed it.
// Diffusion broadens the track while bubbles disappear and gravity waves spread.
float3 lingeringWake(float2 bay,float2 pos,float velocity,uint kind,float a,float swell,float chop,float night,thread float2& wakeTilt) {
    Vessel hull=vessel(kind);
    float age=(pos.x-bay.x)/velocity-hull.stern/abs(velocity);
    if(age<=0. || age>=13.)return 0.;
    float fast=smoothstep(3.,9.,abs(velocity));
    float across=abs(bay.y-pos.y+.09*swell+.08*sin(.87*bay.x-2.*a)*age);
    float decay=smoothstep(0.,1.3,age)*exp(-.22*age)*(1.-smoothstep(8.,13.,age));
    float broad=hull.beam*.44+.16*age;
    float filament=across-.29*age-.11*chop;
    float foam=exp(-filament*filament/(broad*broad))+.54*exp(-across*across/(2.*broad*broad));
    float ripple=across-.94*age-hull.beam;
    float swellTrain=cos(6.8*ripple+.37*swell)*exp(-.49*abs(ripple));
    float rippleSlope=sin(6.8*ripple+.37*swell)*exp(-.49*abs(ripple));
    wakeTilt+=decay*(.117*rippleSlope*float2(.94/velocity,sign(bay.y-pos.y))
                     +.066*foam*float2(chop,swell));
    float fleck=.55+.19*cos(11.*bay.x+chop+3.*a)+.16*chop;
    return mix(float3(.55,.78,.76),float3(.19,.37,.52),night)*decay*
        ((.37+.34*fast)*foam*fleck+.26*swellTrain);
}
// Compare depths at each tap before filtering so foreground foliage and docks
// soften the waterline without pulling distant water over the roof.
float bayCoverage(texture2d<float> ranges,float2 uv,float waterDepth) {
    float m=0.;
    for(int i=-1;i<=1;i++)for(int j=-1;j<=1;j++){
        float2 offset=float2(i,j)/float2(960,600);
        float z=rangeAt(ranges,uv+offset);
        float plane=33.54/(33.54/waterDepth+.22658*offset.y);
        m+=1.-smoothstep(.046,.19,abs(z-plane));
    }
    return m/9.;
}
// Intersect the reflected view with the far bank. Both the broad image and
// the narrow trails of emissive windows sample the same moving surface.
float3 bankReflection(float3 water,float2 bay,float3 ray,float2 slope,float2 wakeTilt,
                      float night,float froth,float flash,texture2d<float> dayMap,texture2d<float> nightMap) {
    float distance=max(0.,46.-bay.y);
    float3 flatRay=float3(ray.xy,-ray.z);
    float2 flat=flatRay.xz/flatRay.y;
    float2 tilt=clamp(slope+float2(.84,1.16)*wakeTilt,-.32,.32);
    float3 n=normalize(float3(-tilt,1.));
    float3 bounce=reflect(ray,n);
    float2 bent=bounce.xz/max(.48,bounce.y);
    // The footprint widens vertically at grazing angles. Limit deflection of
    // the broad silhouettes while allowing highlights to break into fragments.
    float2 point=float2(bay.x+16.,0.)+flat*distance;
    float2 shift=(bent-flat)*min(distance,17.);
    float2 uv=float2((point.x+41.)/64.,1.-point.y/16.);
    float2 scale=float2(1./64.,-1./16.);
    float3 image=0.,lights=0.;
    float rough=.56+1.7*length(wakeTilt)+.31*froth;
    for(int i=-2;i<=2;i++){
        float k=float(i);
        float weight=(3.-abs(k))/9.;
        float2 scatter=rough*float2(.066*sin(2.4*k),.27*k);
        float2 sampleUV=uv+scale*(scatter+.265*shift);
        float3 facade=mix(dayMap.sample(linearClamp,sampleUV).rgb,nightMap.sample(linearClamp,sampleUV).rgb,night);
        image+=weight*facade;
        float2 beamUV=uv+scale*(scatter*float2(1.2,3.1)+shift*float2(.36,.72));
        float3 beam=nightMap.sample(linearClamp,beamUV).rgb;
        lights+=weight*beam*beam*smoothstep(.66,.99,max(beam.r,beam.g))*(1.-smoothstep(.98,1.08,beamUV.y));
    }
    float grazing=powr(1.-saturate(dot(normalize(-ray),n)),4.);
    float mask=smoothstep(.2,3.,distance)*(1.-.83*froth);
    float3 tint=mix(float3(.71,.82,.87),float3(.59,.68,.82),night);
    float strength=.235+.205*night+.23*grazing;
    water=mix(water,image*tint,mask*strength);
    // Recover warm bulbs and cool neon from the display-referred captures.
    float3 chroma=lights-dot(lights,float3(.21,.72,.07));
    lights=max(float3(0.),lights+.66*chroma);
    lights*=mix(float3(1.,.66,.41),float3(.72,.95,1.),smoothstep(-.06,.09,lights.b-lights.r));
    return water+mask*lights*(night*.56+.09*flash)*(.78+.25*grazing);
}
// The mirrored mesh is rasterised below the water plane. Warp only that
// reflection, leaving the visible MSAA geometry sharp at every speed.
float3 waterMirror(float3 water, texture2d<float> image,float2 uv,float2 wave,float gloss) {
    float2 pt=uv+clamp(wave,float2(-.46),float2(.46))*float2(.025,.043);
    float4 reflection=image.sample(linearClamp,pt)*.36;
    for(int i=0;i<4;i++){
        float2 shift=float2(sin(i*2.4),cos(i*2.4))*float2(.0024,.0047);
        reflection+=.16*image.sample(linearClamp,pt+shift);
    }
    return water*(1.-gloss*reflection.a)+gloss*reflection.rgb;
}
float3 canal(float3 c,float2 bay,float2 uv,texture2d<float> reflectedMesh,float3 ray,float mask,constant Frame& f,float a,
             texture2d<float> dayMap,texture2d<float> nightMap) {
    float night=dusk(f.time);
    if(mask<=0.)return c;
    float signX=sign(f.boatInfo.x);
    float2 axis=float2(signX,signX);
    float2 b=(bay-f.boatXY)*axis;
    float3 view=float3(ray.xy*axis,ray.z);
    float gust;
    float2 gradient=canalSurface(bay,f,gust);
    float3 normal=normalize(float3(-gradient,1.));
    float3 reflectedSky=reflect(normalize(ray),normal);
    float3 toward=normalize(-ray);
    float fresnel=powr(1.-saturate(dot(toward,normal)),5.);
    float swell=clamp(9.*gradient.y,-2.,2.);
    float chop=clamp(11.*gradient.x,-1.9,1.9);
    float slope=clamp(swell+.35*chop,-2.4,2.4);
    float3 sky=mix(float3(.85,.94,.99),float3(.25,.48,.77),night);
    float horizon=exp(-9.*abs(reflectedSky.z-.085));
    float glitterSun=powr(saturate(dot(reflectedSky,normalize(float3(-.31,.93,.18)))),146.);
    float3 glint=mix(float3(1.,.87,.66),float3(.29,.55,.78),night);
    float3 water=c*(.944+.081*(gust-.5)+.049*slope);
    water=mix(water,sky,.22*fresnel+.061*horizon);
    water+=sky*(.052+.085*night)*powr(saturate(.53+.21*slope+.12*chop),4.);
    water+=glint*glitterSun*(.071+.194*gust)*(1.-.79*f.air.cloud);
    water+=f.air.flash*boltTint*(.08+.21*saturate(slope));
    uint kind=f.craft;
    Vessel hull=vessel(kind);
    float speed=abs(f.boatInfo.x);
    float planing=smoothstep(3.6,9.,speed);
    float aft=hull.bow-b.x;
    float wash=-hull.stern-b.x;
    float run=max(0.,wash);
    float side=abs(b.y);
    float fade=smoothstep(0.,.77,aft)*(1.-smoothstep(7.,18.+3.*planing,aft));
    // A displacement hull has a wide Kelvin wedge. On plane it narrows and the
    // jet spreads in two broken streams with smaller turbulent eddies in between.
    float wedge=mix(.354,.175,planing);
    float eddy=sin(dot(b,float2(6.3,13.2))+swell+chop+3.*a);
    float crest=side-wedge*aft-hull.beam*.51*smoothstep(0.,1.67,aft)-.087*swell-.06*eddy;
    float train=cos(11.*crest+.39*chop+.36*sin(3.*aft-a*4.));
    float breaker=(.58+.32*eddy+.09*chop)*exp(-18.*crest*crest);
    float wake=fade*(breaker+.28*train*exp(-2.6*crest*crest));
    float wavelength=.64*speed*speed;
    float waves=sin(tau*(aft+side*.68)/wavelength+.2*swell);
    float envelope=exp(-.56*abs(crest));
    water+=sky*fade*envelope*(.057*waves+.033*train);
    float jetWidth=(kind==3?.046:.14)*hull.beam+.076*run;
    float split=side-(kind==1?.43:.08)-run*.068-.095*chop;
    float foam=exp(-split*split/jetWidth)*smoothstep(-.38,.27,wash)*(1.-smoothstep(1.,12.,wash));
    float spray=foam*(.65+.21*eddy+.14*chop)*(.51+.55*planing);
    float churn=saturate(.68*wake+spray);
    float3 foamLight=mix(float3(.64,.79,.8),float3(.19,.34,.49),night);
    float2 wakeTilt=axis*float2(wedge,sign(b.y))*(.143*fade*envelope*sin(11.*crest+.39*chop));
    wakeTilt+=.064*churn*float2(chop,swell);
    float3 foamTail=lingeringWake(bay,f.boatXY,f.boatInfo.x,kind,a,swell,chop,night,wakeTilt);
    for(int i=0;i<2;i++){
        float4 old=f.trails[i];
        foamTail+=lingeringWake(bay,old.xy,old.z,uint(old.w),a,swell,chop,night,wakeTilt);
    }
    water=bankReflection(water,bay,ray,gradient,wakeTilt,night,churn,f.air.flash,dayMap,nightMap);
    // Short broken streaks under the near-bank globes, aligned with the view.
    float2 lampFoot=bay+(bay-float2(32.44,-60.53))*(-1.356/33.54);
    float2 distorted=lampFoot+(gradient+wakeTilt)*float2(1.25,3.4);
    float2 glintDelta=distorted-float2(4.*round(distorted.x*.25),22.);
    float streak=exp(-17.*glintDelta.x*glintDelta.x-.31*glintDelta.y*glintDelta.y);
    water+=night*float3(.86,.49,.21)*streak*saturate(.31+.39*slope)*(1.-churn);
    water+=foamTail+foamLight*(.68*wake+spray)+f.air.flash*boltTint*churn*.46;
    Pose pose=ride(f.boatXY,signX,f,planing,f.air.wind,hull);
    float2 r=view.xy/view.z;
    float airborne=0.;
    // Two ballistic fans. Project the airborne droplets back to the water
    // plane along the viewing ray, broadening each stream as gravity takes over.
    if(planing>0. && wash> -7. && wash<8. && side<7.) {
        float plume=0.;
        for(int j=0;j<2;j++){
            float height=j==0 ? (kind==3?1.12:.68) : .55;
            height*=.74+.66*pose.impact;
            float flight=sqrt(8.*height/9.81);
            float start=j==0 ? -hull.stern : .39*hull.bow;
            for(int i=0;i<14;i++){
                float fraction=(float(i)+.5)/14.;
                float z=height*4.*fraction*(1.-fraction);
                float2 local=b+z*r;
                float jet=j==0?(kind==1?.41:.04):hull.beam*.76;
                float spread=(j==0?.77:1.63)*fraction;
                float2 drop=float2(local.x-start+speed*flight*fraction*.72,abs(local.y)-jet-spread);
                float noise=sin(35.*fraction+17.*a+4.*chop)+cos(21.*local.y+11.*local.x-19.*a);
                drop+=float2(.061,.082)*noise;
                float mist=exp(-dot(drop,drop)/(.054+.39*fraction));
                plume+=mist*(1.-fraction)*(.8+.24*noise)*(j==0?1.:.81);
            }
        }
        // Individual clusters ride the top of the plume, then fall back through it.
        float drops=0.;
        for(int i=0;i<48;i++) {
            float seed=fract(.618034*float(i));
            float u=fract(seed+a/tau*(11.+float(i%6)));
            float flight=.64+.37*fract(float(i)*.41421);
            float z=4.905*flight*flight*u*(1.-u)*(.61+.49*pose.impact);
            float2 d=b+r*z;
            float sideJet=(i%3==0)?-1.:1.;
            float outflow=(kind==1?.43:.07)+u*(.28+1.5*fract(float(i)*.73205));
            d-=float2(-hull.stern-.64*speed*flight*u,sideJet*outflow);
            d.x-=d.y*r.x/r.y;
            d.y*=.43;
            drops+=exp(-dot(d,d)*230.)*(1.-u);
        }
        airborne=planing*(1.-exp(-1.28*plume-.87*drops));
    }
    float2 warp=axis*(gradient+wakeTilt)*float2(-.85,-1.62)+float2(.124,.25)*wake;
    // Reflect the luminous points about the wave plane. Resolve the projected
    // streak along the view direction, then break it up with the small waves.
    float3 lampPoint=pose.rotation*float3(.37*hull.bow,-.85*hull.beam*signX,kind==2?1.04:(kind==3?.58:.62));
    float2 lamp=lampPoint.xy;
    float lightZ=lampPoint.z+pose.heave;
    float3 mastPoint=pose.rotation*(kind==2?float3(-1.17,0,2.61):float3(-.34,0,1.59));
    float2 mast=mastPoint.xy;
    float mastZ=mastPoint.z+pose.heave;
    float3 warm=float3(1.,.75,.41);
    float3 nav=signX>0.?float3(.04,1.,.38):float3(1.,.045,.024);
    float glitter=.19+.9*smoothstep(-.75,1.5,slope+.61*chop+1.4*churn);
    if(night>.001 && abs(b.x)<12.) {
        float2 delta=b+warp-lamp-lightZ*r;
        float crossRay=delta.x-delta.y*r.x/r.y;
        float2 white=b+warp-mast-mastZ*r;
        float along=white.x-white.y*r.x/r.y;
        float glow=exp(-13.*crossRay*crossRay-.28*delta.y*delta.y);
        float bulb=exp(-10.*along*along-.17*white.y*white.y);
        float windows=kind==2?exp(-.42*along*along-.13*delta.y*delta.y):0.;
        float2 washUV=b+warp+float2(hull.stern,0)-.21*r;
        float sternLight=exp(-2.4*washUV.x*washUV.x-.42*washUV.y*washUV.y);
        float3 reflected=nav*glow*.81+warm*(.39*windows+(kind==0||kind==2?.7:0.)*bulb);
        reflected+=float3(.06,.49,.82)*(sternLight*.54+churn*exp(-.42*run)*smoothstep(0.,.5,wash));
        water+=night*glitter*reflected;
    }
    // Restrict displaced reflections to the moving boat and its wake.
    float2 span=abs(r)*(hull.top+.42);
    if(abs(b.x)<hull.bow+span.x+.52 && side<hull.beam+span.y+.95) {
        float gloss=saturate(.22+.39*fresnel+.17*night+.054*chop)*(1.-.74*churn);
        water=waterMirror(water,reflectedMesh,uv,warp,gloss);
        float2 bulb=b-mast+mastZ*r;
        bulb.x-=bulb.y*r.x/r.y;
        bulb.y*=.39;
        if(kind==2||kind==0)water+=night*warm*(1.52*exp(-43.*dot(bulb,bulb))+.31*exp(-4.5*dot(bulb,bulb)));
        float2 delta=b-lamp+lightZ*r;
        delta.x-=delta.y*r.x/r.y;
        delta.y*=.39;
        water+=nav*night*(1.5*exp(-65.*dot(delta,delta))+.28*exp(-6.*dot(delta,delta)));
    }
    // Keep spray bright over the reflected hull, but behind the hull itself.
    float clearStern=smoothstep(-.14,.41,wash);
    float clearGunwale=smoothstep(hull.beam,hull.beam+.58,-b.y*signX);
    float coverage=max(clearStern,clearGunwale);
    water=mix(water,mix(float3(.99,1.,1.),float3(.59,.82,1.),night)+.22*f.air.flash,airborne*coverage);
    return mix(c,water,mask);
}
