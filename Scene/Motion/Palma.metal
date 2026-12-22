#include <metal_stdlib>
using namespace metal;
struct Weather { float rain,cloud,wet,fog,wind,flash; };
struct Frame { float2 size; float time, samples; Weather air; float2 boatXY, boatInfo; uint craft; float padding; float4 trails[2], waves[28], water, bars[2]; };
constant float3 boltTint=float3(.68,.84,1.);
constant float3 boltDirection=float3(-.45,.78,.54);
constant float tau=6.28318530718;
constexpr sampler linearClamp(filter::linear,address::clamp_to_edge);

// Camera A in Cycles/camera.py. 25 degrees elevation, 28 degrees azimuth.
constant float3 eye=float3(.425485733,-.800222279,.422618262);
constant float3 center=float3(1.95,-3.18,3.18);
constant float targetDistance=25.8*100./36.;
constant float2 halfGate=float2(18.,11.25)/90.; // Motion camera overscan
float3 rightAxis(){return normalize(float3(-eye.y,eye.x,0));}
float3 upAxis(){return normalize(cross(eye,rightAxis()));}
float2 cover(float2 size){return min(float2(1),float2(size.x/size.y/1.6,1.6*size.y/size.x));}
// Sunset at minute 5, dawn at minute 25. Hold the full night exposure in between.
float solar(float t) {
    float phase=fract(t/LOOP_SECONDS);
    return clamp(phase*1.5,0.,.5)+max(0.,1.5*phase-1.);
}
float dusk(float t){return smoothstep(-.64,.64,-cos(tau*solar(t)));}
float3 lighting(float3 day,float3 night,float t){
    float w=dusk(t);
    float twilight=4*w*(1-w);
    return mix(day,night,w)*mix(float3(1),float3(1.14,.92,.8),twilight);
}

#include "Traffic.metal"
#include "Canal.metal"

// Offset each impact inside its cell, keeping the expanding ring inside the boundary.
float rainRings(float2 p,float turns,float rain) {
    float2 cell=floor(p);
    float3 seed=fract(sin(float3(dot(cell,float2(13.73,41.21)),dot(cell,float2(32.7,78.1)),
                                dot(cell,float2(7.9,95.73))))*1748.23);
    float age=fract(turns*(11.+floor(seed.z*7.))+seed.x);
    float2 delta=fract(p)-.5-.41*(seed.xy-.5);
    float radius=(.16+.12*seed.y)*sqrt(age);
    float dist=(length(delta)-radius)*31.;
    return exp(-dist*dist)*(1.-age)*smoothstep(.82-.54*rain,1.,seed.z);
}
// Each impact starts with a crown splash and a pair of expanding waves.
float3 poolImpact(float2 p,float phase,float rain){
    float2 cell=floor(p);
    float3 seed=fract(sin(float3(dot(cell,float2(89.1,13.5)),dot(cell,float2(17.3,53.7)),
                                 dot(cell,float2(7.13,28.4))))*1871.34);
    float clock=phase*(13.+floor(seed.z*10.))+seed.x;
    float age=fract(clock);
    float2 center=.5+.32*sin(seed.xy*62.+floor(clock)*float2(2.4,4.2));
    float2 d=fract(p)-center;
    float r=length(d);
    float x=r-(.24+.145*seed.z)*sqrt(age);
    float mask=smoothstep(.72-.65*rain,1.,seed.y)*(1.-age)*smoothstep(.0,.17,.5-max(abs(fract(p.x)-.5),abs(fract(p.y)-.5)));
    float crest=exp(-890.*x*x)-.59*exp(-960.*(x+.067)*(x+.067));
    float splash=exp(-114.*r*r)*(1.-smoothstep(.03,.29,age));
    return float3(d/max(r,.01)*crest,crest+.95*splash)*mask;
}
// Wind-slanted drops. The row sequence wraps every
// twelve seconds and the two focal distances have different fall speeds.
float rainLayer(float2 uv,float turns,float depth,float wind){
    float2 lane=float2(uv.x+.139*wind*uv.y,uv.y)*float2(52.,17.)*depth;
    float period=depth>1.?97.:108.;
    lane.y-=turns*period;
    float2 id=floor(lane);
    id.y-=period*floor(id.y/period);
    float2 seed=fract(sin(float2(dot(id,float2(28.1,4.72)),dot(id,float2(13.4,39.1))))*1643.);
    float2 d=abs(fract(lane)-(.14+.72*seed));
    float width=.054+.025*seed.y;
    return step(.41,seed.x)*(1.-smoothstep(0.,width,d.x))*(1.-smoothstep(.035,.21+.075*seed.x,d.y));
}
// The same gust front reaches the palm crowns and low planting at different times.
float gustFront(float2 xy,float phase,float lag) {
    float arrival=phase*3.+dot(xy,float2(.31,.18))-lag*.69;
    return .55+.34*sin(arrival)+.23*sin(phase*5.-lag*.78+xy.y*.21);
}
float2 gardenMotion(float3 world,float phase,Weather air,float bend) {
    float pulse=gustFront(world.xy,phase,world.z);
    float sway=sin(phase*2.+world.x*.6-world.z*.59)+.48*sin(phase*3.+world.y*.75);
    float flutter=sin(phase*14.+dot(world,float3(2.1,-.97,4.)));
    float3 shift=air.wind*float3(.048*sway,.018*sway,.014*flutter)
        +sqrt(air.rain)*(float3(-.18,.072,-.062)*pulse+float3(.013,0,.025)*flutter);
    return bend*float2(dot(shift,rightAxis()),-dot(shift,upAxis()))/(2.*halfGate*max(55.,dot(center+eye*targetDistance-world,eye)));
}
vertex float4 scene_vertex(uint i [[vertex_id]]) {
    return float4(i==1?3.:-1.,i==2?3.:-1.,0,1);
}
fragment float4 scene_fragment(float4 pixel [[position]],constant Frame& f [[buffer(0)]],
    constant Car *traffic [[buffer(1)]], constant uint &count [[buffer(2)]],
    texture2d<float> ranges [[texture(0)]],
    texture2d<float> reflection [[texture(1)]],
    array<texture2d<float>,9> sky [[texture(3)]],
    texture2d<float> canopy [[texture(2)]],
    array<texture2d<float>,2> river [[texture(12)]]) {
    float2 uv=.5+(pixel.xy/f.size-.5)*cover(f.size);
    float2 gate=(uv-float2(.5,.55))*float2(2,-2)*halfGate;
    float3 ray=-eye+rightAxis()*gate.x+upAxis()*gate.y;
    float3 origin=center+targetDistance*eye;
    // Intersect the pool surface, then convert Blender Y to the layout convention.
    float2 p=(origin.xy-ray.xy*((origin.z+.0825)/ray.z))*float2(1,-1);
    float t=f.time;
    float a=tau*fract(t/12.);
    // Blend adjacent path-traced lighting states, easing into each exposure.
    float hour=solar(t)*8.;
    uint first=uint(hour),second=(first+1)%8;
    float w=smoothstep(0.,1.,fract(hour));
    Weather air=f.air;
    float shower=air.rain;
    float depth=rangeAt(ranges,uv);
    float bend=ranges.sample(linearClamp,uv).g;
    float2 plantUV=uv;
    if(bend>.001) {
        float2 deflection=gardenMotion(origin+ray*depth,a,air,bend);
        // Limit the excursion on plant boundaries next to railings and masonry.
        float root=ranges.sample(linearClamp,uv-deflection).g;
        plantUV-=deflection*(.24+.76*smoothstep(0.,.32,root));
    }
    float3 c=mix(sky[first].sample(linearClamp,plantUV).rgb,sky[second].sample(linearClamp,plantUV).rgb,w);
    // The ninth plate is a Cycles exposure under the storm key. Integrate its
    // extra light without dimming the neon or changing the lighting clock.
    float flash=f.air.flash;
    if(flash>0.)c+=flash*max(float3(0),sky[8].sample(linearClamp,plantUV).rgb-c);
    float3 d=sky[0].sample(linearClamp,uv).rgb;
    float3 n=sky[4].sample(linearClamp,uv).rgb;
    float2 edge=float2(3.22,2.74)-abs(p-float2(1.5,2));
    float pool=smoothstep(0.,.12,min(edge.x,edge.y))*smoothstep(.035,.15,d.g-d.r);
    pool*=1.-smoothstep(.015,.15,bend);
    if(pool>0){
        // Intersecting waves in metres with independent propagation speeds.
        float2 slope=0;
        float2 rippled=p+.12*float2(sin(p.y*3.+a),cos(p.x*2.-a))+.034*sin(p.yx*8.+2.*a);
        for(int i=0;i<5;i++){
            float2 dir=float2(cos(2.4*i),sin(2.4*i));
            slope+=dir*cos(dot(rippled,dir)*(5.7+3.3*i)+a*(3+i)+.53*sin(p.x*3.-a));
        }
        float2 floorUV=p*5.6+.16*slope;
        float2 flow=floorUV+.82*sin(floorUV.yx+float2(a,-2.*a));
        float fold=sin(flow.x+a)+cos(flow.y-2.*a)+.56*sin(dot(flow,float2(.73,.91))-a);
        float caustic=exp(-24.*fold*fold);
        float2 offset=slope*float2(.0016,.0011)*(.83+.25*air.wind);
        float3 impact=0.;
        if(shower>0.) {
            impact=poolImpact(p*1.48,a/tau,shower)+.83*poolImpact(float2(p.x+p.y,p.y-p.x)*1.59,a/tau,shower);
            impact*=sqrt(shower);
            offset+=impact.xy*float2(.007,.004);
        }
        float3 water=mix(sky[first].sample(linearClamp,uv+offset).rgb,sky[second].sample(linearClamp,uv+offset).rgb,w);
        if(flash>0.) {
            float3 normal=normalize(float3(.042*slope+.13*impact.xy,1.));
            float glint=powr(saturate(dot(reflect(normalize(ray),normal),normalize(boltDirection))),36.);
            float3 lit=sky[8].sample(linearClamp,uv+offset).rgb;
            water+=flash*(max(float3(0),lit-water)+boltTint*(.32*glint+.12*abs(impact.z)));
        }
        float sheen=pow(saturate(.41+.123*slope.y+.075*slope.x),6.);
        water+=impact.z*float3(.39,.61,.65);
        c=mix(c,water*(1.+.047*slope.x+.18*(caustic-.15))+sheen*float3(.21,.32,.3),pool);
    }
    // Reflected light on both streets and rain rings in the gutter.
    p=(origin.xy-ray.xy*((origin.z+.18)/ray.z))*float2(1,-1);
    float wet=max(smoothstep(12.,12.35,p.y),smoothstep(11.18,11.48,p.x))*max(air.wet,.55*dusk(t));
    if(wet>0){
        float2 shift=float2(.0008*sin(23*p.x+2*a),.0017*cos(31*p.y-4*a)+.001*cos(14*p.x+a));
        // Short, staggered rings where the final drops hit the gutters.
        float ripple=shower*(rainRings(p*1.74,a/tau,shower)
                     +.77*rainRings(float2(p.x+p.y,p.y-p.x)*1.86,a/tau,shower));
        float2 wave=uv+shift+float2(.001,.003)*ripple;
        float3 reflected=mix(sky[first].sample(linearClamp,wave).rgb,sky[second].sample(linearClamp,wave).rgb,w);
        if(flash>0.) {
            float3 lit=sky[8].sample(linearClamp,wave).rgb;
            reflected+=flash*max(float3(0),lit-reflected);
        }
        c=mix(c,reflected,wet*.69)+wet*(.054+.13*shower)*ripple;
        c+=wet*saturate(c.r-c.g-.05)*float3(.16,.014,.062);
    }
    float glow=smoothstep(.09,.32,n.r-n.g)*dusk(t);
    c+=glow*n*(.034*sin(2*a)+.012*sin(13*a));
    float roadDepth=-(origin.z+.18)/ray.z;
    if ((p.y>9.1 || p.x>11.1) && depth>roadDepth-.25) {
        if(flash>0.) {
            float2 rough=.068*float2(sin(p.y*53.+a),sin(p.x*81.-a)+.6*cos(p.y*34.));
            float3 bounce=reflect(normalize(ray),normalize(float3(rough,1.)));
            float streak=powr(saturate(dot(bounce,normalize(boltDirection))),64.);
            c+=flash*boltTint*(.055+.31*streak)*air.wet*(1.-.74*saturate(c));
        }
        if(count>0) {
            // The second vehicle pass is mirrored across road height. Break it up with
            // fine asphalt grain and wind ripples so the reflection stays on the street.
            float grain=fract(sin(dot(floor(p*46.),float2(32.61,69.43)))*4816.);
            float2 warp=float2(.0018*sin(27.*p.y+2.*a),.004*(grain-.5)+.0013*sin(13.*p.x-a));
            float4 image=reflection.sample(linearClamp,uv+warp)*.5;
            image+=reflection.sample(linearClamp,uv-warp+float2(0,.003))*.25;
            image+=reflection.sample(linearClamp,uv-warp-float2(0,.003))*.25;
            float gloss=(.075+.33*air.wet+.105*dusk(t))*(.63+.37*grain);
            c=c*(1.-image.a*gloss)+image.rgb*gloss;
        }
        for(uint j=0;j<count;j++) c=streetLight(c,p,traffic[j],max(dusk(t),.6*air.rain));
    }
    float waterDepth=-(origin.z+.076)/ray.z;
    float2 bay=origin.xy+ray.xy*waterDepth;
    if(uv.y<.22 && depth>88.) {
        if(bay.y>22. && bay.x<7.)
            c=canal(c,bay,uv,reflection,ray,bayCoverage(ranges,uv,waterDepth),f,a,river[0],river[1]);
    }
    // Camera-space distance through drifting, low contrast maritime mist.
    float drift=tau*fract(t/(LOOP_SECONDS<30.?24.:60.));
    float3 world=origin+ray*depth;
    c=lightScenery(c,world,ray,bend,f,dusk(t),air.wet);
    float cloud=.5+.21*sin(.46*world.x+.32*world.y-drift)
                   +.16*sin(.71*world.y-.23*world.x+drift)
                   +.09*sin(.83*world.x+.62*world.y-2.*drift);
    float density=(.039+.126*cloud+.12*shower+.28*air.fog)*smoothstep(64.,85.,depth);
    density+=air.fog*(.032+.13*cloud)*exp(-.49*abs(world.z-.65));
    float3 haze=mix(float3(.95,.87,.79),float3(.44,.48,.67),dusk(t));
    haze=mix(haze,float3(.99,.77,.61),.56*air.fog);
    c=mix(c,haze+flash*boltTint*.48,density);
    float4 leaf=canopy.sample(linearClamp,uv);
    if(count>0 && (p.y>7. || p.x>8.)) {
        // Match the small circle of confusion of the photographed parking lane.
        float2 blur=(.78+.32*smoothstep(10.,15.,p.y))/float2(1920,1200);
        float4 soft=canopy.sample(linearClamp,uv+blur)+canopy.sample(linearClamp,uv-blur)
                   +canopy.sample(linearClamp,uv+float2(blur.x,-blur.y))
                   +canopy.sample(linearClamp,uv+float2(-blur.x,blur.y));
        leaf=leaf*.25+soft*.1875;
    }
    c=c*(1.-leaf.a)+leaf.rgb;
    if(p.y>7. || p.x>8.) {
        float2 slope=ray.xy*float2(1,-1)/ray.z;
        for(uint j=0;j<count;j++)c+=lampGlow(p,slope,traffic[j],max(dusk(t),.6*air.rain),eye);
    }
    // Broad moving cloud shadows and cool skylight over the whole exposure.
    float shadow=air.cloud*(.62+.38*smoothstep(-.5,.8,sin(uv.x*6.+uv.y*4.-drift)+.52*sin(uv.y*9.+2.*drift)));
    float overcast=shadow*(1.-.63*dusk(t))*(1.-.75*flash);
    c=mix(c,c*float3(.67,.76,.88)+float3(.026,.034,.046),overcast);
    if(shower>0.){
        float gust=air.wind+.052*sin(3.*a)+.023*sin(5.*a);
        float2 rainUV=uv+float2(.008*sin(a*2.),0.);
        float streak=rainLayer(rainUV,a/tau,.85,gust)+.85*rainLayer(rainUV+.41,a/tau,1.46,gust)
                    +shower*rainLayer(rainUV+.32,a/tau,2.12,gust);
        c+=(1.+.41*flash)*sqrt(shower)*streak*(float3(.32,.37,.42)+.052*c);
    }
    // Daylight print curve. Warm upper-left sunlight, clean highlights, cooler shade.
    float daylight=(1.-smoothstep(.03,.92,dusk(t)))*(1.-.65*flash);
    if(daylight>0.) {
        float sun=1.-smoothstep(.02,1.,dot(uv,float2(.39,.73)));
        float luma=dot(c,float3(.2126,.7152,.0722));
        float mid=4.*saturate(luma)*saturate(1.-luma);
        float3 print=c+.105*(c-luma)+.145*mid*(luma-.51);
        print+=mid*mix(float3(.019,-.004,-.014),float3(.072,.019,-.047),sun);
        print+=float3(.007,.001,-.011)*smoothstep(.62,.94,luma);
        c=mix(c,print,daylight);
    }
    return float4(c,1);
}

struct Leaf {packed_float3 position,root;};
struct Foliage {float4 pos [[position]]; float3 rgb;};
vertex Foliage palm_vertex(uint i [[vertex_id]],device const Leaf *v [[buffer(0)]],constant Frame &f [[buffer(1)]]) {
    float3 p=v[i].position,root=v[i].root,delta=p-root;
    float r=length(delta);
    float phase=tau*fract(f.time/12.);
    float gust=sin(phase*2+root.x*.6-r*.59)+.48*sin(phase*3+p.y*.75-r*.9);
    float bend=pow(saturate(r/3.2),1.6);
    float3 wind=float3(.26,.072,.135)*gust+float3(0,0,.067*sin(phase*7+p.x*2.1+p.y));
    // The crown stays attached. Project displacement onto each leaf's tangent plane.
    float3 axis=delta/max(.001,r);
    Weather air=f.air;
    // Gust fronts cross the block from the ocean. Each tip lags the base of its frond.
    float pulse=gustFront(root.xy,phase,r);
    float flutter=sin(phase*14.-r*3.2+p.y*.97);
    float3 storm=float3(-1.18,.49,-.44)*pulse+float3(.08,-.09,.19)*flutter;
    float3 drag=air.wind*wind+sqrt(air.rain)*storm;
    float3 swung=delta+bend*(drag-axis*dot(axis,drag));
    p=root+swung*(r/max(.0001,length(swung)));
    float3 rel=p-center;
    float depth=targetDistance-dot(rel,eye);
    float2 pos=float2(dot(rel,rightAxis()),dot(rel,upAxis()))/halfGate;
    pos.y-=.1*depth;
    // Accentuate individual pinnae and the shaded undersides of each crown.
    uint blade=(i/9)*9;
    float3 tangent=normalize(float3(v[blade+1].position)-float3(v[blade].position));
    float leafTone=fract(sin(float(blade)*.076)*127.34);
    float sun=dot(tangent,normalize(float3(-.8,-.45,.87)));
    float shade=.31+.25*sun+.16*tangent.z+.13*leafTone+.052*gust+air.rain*(.067*flutter-.087*pulse)+.12*sin(delta.x*2.-delta.y);
    shade*=smoothstep(0.,.84,r);
    float3 day=mix(float3(.054,.127,.083),float3(.49,.58,.235),saturate(shade+.16*delta.z));
    float3 night=mix(float3(.023,.048,.067),float3(.107,.179,.135),saturate(shade+.10*delta.z));
    float rim=powr(saturate(-tangent.x*.7-tangent.z*.65),3.)*leafTone;
    night+=float3(.21,.093,.035)*saturate(-delta.z*.56);
    night+=rim*float3(.38,.19,.065)+float3(.085,.035,.043)*saturate(-delta.x);
    day+=float3(.24,.15,.07)*rim;
    float3 color=lighting(day,night,f.time);
    float facing=abs(dot(tangent,normalize(boltDirection)));
    color+=f.air.flash*boltTint*(.055+.32*shade+.18*rim+.095*facing);
    if(f.bars[0].z>0.) {
        float3 leafNormal=normalize(cross(tangent,float3(.18,.37,.91)));
        color+=patrolLight(f,p,leafNormal,eye,dusk(f.time),.85,.13+.21*air.wet,1.);
    }
    return {float4(pos,depth-.1,depth),color};
}
fragment float4 palm_fragment(Foliage v [[stage_in]]) {return float4(v.rgb,1);}
