#pragma once
#include <math.h>
#include <stdbool.h>
#include <stdint.h>

// Hash each event independently. Seeking to a held frame never consumes random numbers.
static uint32_t SCChoice(uint32_t seed, uint32_t event) {
    uint32_t x=seed+0x9e3779b9u*(event+1);
    x=(x^(x>>16))*0x7feb352du;
    x=(x^(x>>15))*0x846ca68bu;
    return x^(x>>16);
}

static float SCUnit(uint32_t seed, uint32_t event) {
    return (SCChoice(seed,event)>>8)*(1.f/16777216.f);
}

static float SCRamp(float x) {
    x=fminf(1,fmaxf(0,x));
    return x*x*(3-2*x);
}

typedef struct { float rain,cloud,wet,fog,wind,flash; } SCWeather;

static float SCFlash(float age,float peak,float decay) {
    if(age<0 || age>=1.15f) return 0;
    return .83f*peak*SCRamp(age/.067f)*expf(-fmaxf(0,age-.067f)/decay)
            *(1-SCRamp((age-.8f)/.35f));
}

// The fixed short trailer keeps the review page's event bookmarks reproducible.
static float SCBand(float h,float peak,float span) {
    return 1-SCRamp((fabsf(h-peak)-.08f)/(span-.08f));
}

static SCWeather SCPreviewWeather(float t) {
    float h=fmodf(t,24)/3, storm=SCBand(h,3.12f,.91f);
    float rain=.43f*SCBand(h,1.25f,.58f)+storm+.38f*SCBand(h,5.24f,.62f);
    float cloud=.55f*SCBand(h,1.09f,.79f)+SCBand(h,2.98f,1.04f)+.56f*SCBand(h,5.12f,.78f);
    float wet=fmaxf(rain,.65f*SCBand(h,1.57f,.75f)+SCBand(h,3.72f,1.39f)+.7f*SCBand(h,5.59f,.97f));
    return (SCWeather){rain,cloud,wet,SCBand(h,6.04f,1.06f),.68f+.43f*cloud+.57f*storm,SCFlash(t-9.1f,1,.24f)};
}

// Six independently timed fronts wrap seamlessly within the 30-minute solar cycle.
// Keep at least one storm and one dry interval. The other fronts may be mist or rain.
typedef struct {
    float age,span,strength;
    uint32_t key;
} SCFront;

static SCFront SCFrontAt(float time,uint32_t seed) {
    float local=fmodf(time+1800.f*SCUnit(seed,1)+1800.f,1800.f);
    unsigned slot=(unsigned)(local/300.f);
    uint32_t key=SCChoice(seed,20+slot);
    float kind=SCUnit(key,0);
    if(slot==0)kind=1;
    if(slot==3)kind=0;
    float strength=kind<.36f?0:kind<.78f?.23f+.43f*SCUnit(key,1):.87f+.13f*SCUnit(key,1);
    return (SCFront){local-slot*300-(130+36*SCUnit(key,2)),64+43*SCUnit(key,3),strength,key};
}

static SCWeather SCConditions(float time,uint32_t seed) {
    SCFront front=SCFrontAt(time,seed);
    float a=front.age,span=front.span,peak=front.strength;
    uint32_t key=front.key;
    float rain=peak*SCBand(a,0,span);
    float cloud=SCBand(a,-7,span+12)*(.12f+.20f*SCUnit(key,4)+.68f*peak);
    float wet=fmaxf(rain,peak*SCBand(a,15,span+11));
    float fog=SCBand(a,22,span*.9f)*SCUnit(key,5)*(peak>0?.48f:1.f);
    float wind=.62f+cloud*(.24f+.4f*SCUnit(key,6))+rain*.53f;
    float flash=0;
    if(peak>.8f) {
        int count=2+SCChoice(key,7)%3;
        for(int i=0;i<count;i++) {
            float start=span*.76f*((i+.18f+.64f*SCUnit(key,8+i))/count-.5f);
            flash+=SCFlash(a-start,.49f+.51f*SCUnit(key,16+i),.15f+.12f*SCUnit(key,24+i));
        }
    }
    return (SCWeather){rain,cloud,wet,fog,wind,flash};
}

// Check the entire traffic block, including the end of a parking stay.
static bool SCDryBlock(float start,uint32_t seed) {
    SCFront a=SCFrontAt(start,seed), b=SCFrontAt(start+72,seed);
    return (!a.strength || fabsf(a.age)>a.span) && (!b.strength || fabsf(b.age)>b.span);
}
