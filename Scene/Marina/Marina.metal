
// Coral Point. The canal's longitudinal axis follows the pier towards the south.
float3 mooring(float3 c,float2 p,float2 uv,texture2d<float> reflection,float night,float2 slope) {
    float2 b=p-float2(-1.8,24.96);
    if(abs(b.x)>5.4 || abs(b.y)>4.8)return c;
    c*=1.-.53*exp(-.186*b.x*b.x-.76*b.y*b.y);
    c=waterMirror(c,reflection,uv,slope,.41);
    float2 lamp=b-float2(-1.92,-.71);
    return c+night*float3(.025,.42,.56)*exp(-1.43*dot(lamp,lamp))*(.77+1.4*slope.y);
}

// Project the dispenser hose as a chain of round segments. Evaluate in
// metres and depth-test against the shop, then composite the car in front.
float3 fuelHose(float3 color,float3 origin,float3 ray,float depth,float lift,float height,float night) {
    float3 axis=normalize(ray);
    float3 tip=mix(float3(1.35,-3.38,1.32),float3(1.83,-4.83,height),lift);
    tip.z+=.28*sin(lift*3.14159265);
    float3 grip=tip+mix(float3(-.045,0,-.21),float3(.04,.28,.07),lift);
    float3 head=float3(1.38,-3.36,1.62);
    float3 prev=head;
    float best=1.;
    float3 ink=0.;
    for(int i=1;i<=17;i++) {
        float t=float(i)/16.;
        float3 next=mix(head,grip,t);
        float bow=4.*t*(1.-t);
        next+=bow*float3(-.35,.05,-1.13+.45*lift);
        bool nozzle=i==17;
        if(nozzle)next=tip;
        float3 line=next-prev;
        float3 flat=line-axis*dot(axis,line);
        float h=saturate(dot(origin-prev,flat)/max(dot(flat,flat),.000001));
        float3 point=prev+line*h-origin;
        float3 delta=axis*dot(axis,point)-point;
        float radius=nozzle?.072:.036;
        float edge=length(delta)-radius;
        if(edge<best && dot(point,axis)<depth*length(ray)+.035) {
            best=edge;
            float highlight=saturate(dot(delta/radius,float3(-.53,.14,.83)));
            ink=(nozzle?float3(.55,.21,.084):float3(.041,.032,.054))+
                (nozzle?.49:.15)*highlight*highlight*float3(1.,.8,.67);
        }
        prev=next;
    }
    return mix(color,ink*(1.-.22*night),1.-smoothstep(-.012,.012,best));
}

fragment float4 marina_fragment(float4 pixel [[position]],constant Frame& f [[buffer(0)]],
    constant Car *traffic [[buffer(1)]],constant uint &count [[buffer(2)]],
    texture2d<float> cars [[texture(9)]],texture2d<float> mirror [[texture(10)]],
    texture2d<float> ranges [[texture(0)]],array<texture2d<float>,6> plates [[texture(1)]],
    array<texture2d<float>,2> river [[texture(7)]]) {
    float2 uv=.5+(pixel.xy/f.size-.5)*cover(f.size);
    float3 z=pierEye;
    float3 right=pierRight;
    float3 up=cross(z,right);
    float3 origin=pierCenter+pierDistance*z;
    float3 ray=-z+right*((uv.x-.5)/3.)+up*((.5-uv.y)/4.8);
    float d=rangeAt(ranges,uv);
    float3 world=origin+d*ray;
    float a=tau*fract(f.time/12.);
    float night=dusk(f.time);
    Weather air=f.air;
    float bend=ranges.sample(linearClamp,uv).g;
    float2 sampleUV=uv;
    if(bend>.001) {
        float pulse=gustFront(world.xy,a,world.z);
        float flutter=sin(12.*a+2.1*world.x+world.y);
        float sway=air.wind*(.61*sin(2.*a+world.x*.41)+.46*cos(3.*a+world.y*.8))-.97*sqrt(air.rain)*pulse;
        float2 delta=float2(sway,.33*sway+.13*flutter)*bend*mix(.0038,.011,smoothstep(1.5,6.,world.z));
        sampleUV-=delta*(.21+.79*smoothstep(0.,.41,ranges.sample(linearClamp,uv-delta).g));
    }
    float h=8.*solar(f.time);
    constexpr uint exposures[9]={0,0,1,2,3,2,1,4,0};
    uint key=min(7u,uint(h));
    float fade=smoothstep(0.,1.,fract(h));
    float3 c=mix(plates[exposures[key]].sample(linearClamp,sampleUV).rgb,plates[exposures[key+1]].sample(linearClamp,sampleUV).rgb,fade);
    c+=air.flash*max(float3(0.),plates[5].sample(linearClamp,sampleUV).rgb-c);
    float waterDepth=-(origin.z+.50)/ray.z;
    float mask=1.-smoothstep(.07,.37,abs(waterDepth-d));
    float3 hit=origin+ray*waterDepth;
    float2 bay=float2(-hit.y,hit.x+14.4);
    if(mask>0.) {
        float3 view=float3(-ray.y,ray.x,ray.z);
        float gust;
        float2 slope=canalSurface(bay,f,gust);
        float2 ripples=bay+.42*slope+.11*sin(1.7*bay.yx+a);
        float caustic=sin(4.6*ripples.x+sin(ripples.y*3.+a))+cos(4.2*ripples.y+1.4*sin(3.*ripples.x-a));
        float seagrass=windPatch(bay*.64+f.water.xy);
        float shallow=1.-smoothstep(6.,17.,hit.x);
        float3 lag=c*(.84+.17*seagrass)+mix(float3(.044,.24,.15),float3(.005,.095,.109),night)*shallow*(seagrass+.47*exp(-12.*caustic*caustic));
        float3 water=canal(lag,bay,uv,mirror,view,1.,f,a,river[0],river[1]);
        for(int j=0;j<3;j++){
            float2 source=float2(1.4,-5.);
            float2 post=float2(j==0?source.x:(j==1?source.y:-12.),12.65);
            float2 delta=bay-float2(0.,14.4)-post+1.38*view.xy/view.z+slope*1.44;
            float lateral=delta.x-delta.y*view.x/view.y;
            water+=night*float3(.91,.47,.19)*exp(-11.*lateral*lateral-.38*delta.y*delta.y)*saturate(.45+3.*slope.y);
        }
        water=mooring(water,bay,uv,mirror,night,slope);
        c=mix(c,water,mask);
    } else if(world.z<.12 && world.z>-.14) {
        float splash=rainRings(world.xy*1.83,a/tau,air.rain);
        float2 reflected=world.xy-float2(.46,-3.4);
        reflected-=ray.xy*reflected.y/ray.y;
        float sheen=exp(-.117*reflected.x*reflected.x-.13*pow(abs(world.y+6.1),2.));
        c+=night*float3(.181,.036,.048)*sheen*air.wet*(.62+.35*sin(51.*world.y+splash));
        c+=air.rain*splash*.19;
    }
    c=lightScenery(c,world,ray,bend,f,night,air.wet);
    float lift=count>0?traffic[0].fuel.x:0.;
    float port=lift>0.?max(.74,traffic[0].size.w+.085):.74;
    float3 nearPump=origin+ray*dot(origin-float3(1.45,-4.,1.),z);
    if(distance(nearPump,float3(1.45,-4.,1.))<1.7)
        c=fuelHose(c,origin,ray,d,lift,port,night);
    float4 body=cars.sample(linearClamp,uv);
    if(count>0) {
        float2 slope=ray.xy*float2(1,-1)/ray.z;
        float2 p=origin.xy*float2(1,-1)-slope*(origin.z+.03);
        float lamps=max(night,.6*air.rain);
        if(abs(world.z+.03)<.085 && p.y>3.85 && mask<.01) {
            float grain=fract(sin(dot(floor(p*46.),float2(32.61,69.43)))*4816.);
            float2 warp=float2(.0014*sin(p.y*28.+a),.003*(grain-.5));
            float4 reflected=.5*mirror.sample(linearClamp,uv+warp)+
                .25*(mirror.sample(linearClamp,uv-warp+.002)+mirror.sample(linearClamp,uv-warp-.002));
            float gloss=(.058+.31*air.wet+.091*night)*(.63+.37*grain);
            c=c*(1.-reflected.a*gloss)+reflected.rgb*gloss;
            for(uint j=0;j<count;j++)c=streetLight(c,p,traffic[j],lamps);
        }
        // The dispenser's status strip fills from amber to green during the stop.
        float fill=traffic[0].fuel.y;
        if(fill>0. && abs(world.y+3.66)<.08 && abs(world.z-1.41)<.052 && abs(world.x-1.74)<.22) {
            c=mix(c,mix(float3(1.,.42,.05),float3(.14,1.,.65),fill),step(world.x,1.52+.44*fill));
        }
        if(p.y>3.85 && mask<.01) {
            float2 blur=float2(.00043,.00069);
            body=.5*body+.125*(cars.sample(linearClamp,uv-blur)+cars.sample(linearClamp,uv+blur)
                +cars.sample(linearClamp,uv+float2(blur.x,-blur.y))+cars.sample(linearClamp,uv+float2(-blur.x,blur.y)));
        }
        c=c*(1.-body.a)+body.rgb;
        if(world.z<2.1 && mask<.01)
            for(uint j=0;j<count;j++)c+=lampGlow(p,slope,traffic[j],lamps,pierEye);
    } else c=c*(1.-body.a)+body.rgb;
    float fog=(.024+.27*air.fog+.083*air.rain)*smoothstep(71.5,98.5,d)*(.74+.21*sin(.43*world.x+.31*world.y-a));
    c=mix(c,mix(float3(.99,.82,.65),float3(.33,.41,.66),night),fog);
    c=mix(c,c*float3(.71,.82,.97),air.cloud*(1.-night)*(.47+.29*sin(uv.x*5.+uv.y*4.-a)));
    if(air.rain>0.){
        float wind=air.wind+.097*sin(3.*a);
        float streak=rainLayer(uv,a/tau,.85,wind)+.84*rainLayer(uv+.41,a/tau,1.46,wind)+air.rain*rainLayer(uv+.32,a/tau,2.12,wind);
        c+=(1.+.4*air.flash)*sqrt(air.rain)*streak*(float3(.32,.37,.42)+.05*c);
    }
    float sunlit=(1.-night)*(1.-.73*air.cloud)*(1.-air.flash);
    c+=sunlit*float3(.055,.018,-.009)*smoothstep(.05,.62,c.g);
    return float4(c,1.);
}
