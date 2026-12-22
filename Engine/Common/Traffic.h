#include "Conditions.h"
// Positions use the street plan's east/south axes. Each draw is a pure function of scene time.
typedef struct {
    float x,y,dx,dy;
    float r,g,b,lights;
    float roll,brake,patrol,flash;
    float length,radius,headHeight,tailHeight;
    float wheelRoll[4],steer[4];
    float hose,fill,padding[2];
} SCCar;
typedef struct { SCCar cars[8]; unsigned models[8], count; } SCTraffic;

enum { SCCoupe, SCSedan, SCWagon, SCPatrol, SCRoadster, SCMuscle, SCPickup, SCSUV, SCModelCount };
// Half length, rolling radius and lamp heights in metres.
#include "Parking.h"
static const float SCDimensions[SCModelCount][4]={
    {2.26,.33,.42,.59},{2.44,.33,.55,.61},{2.38,.33,.55,.61},{2.52,.33,.55,.61},
    {2.17,.313,.47,.594},{2.50,.349,.637,.702},{2.57,.393,.908,.946},{2.39,.405,.861,.928}
};
static const unsigned SCCivilian[]={SCPickup,SCRoadster,SCSUV,SCMuscle,SCSedan,SCCoupe,SCWagon};
static void SCAddCar(SCTraffic *traffic, unsigned model, unsigned color, float x,float y,float yaw,
                     float distance,float lights,float brake,float t) {
    if (x < -20 || x > 26 || y < -21 || y > 22 || traffic->count >= 8) return;
    static const unsigned paints[] = {0x15b6ae,0xf14646,0xd6dce9,0x8246be,0xfe7730,0x2372ce,0xffe5bb,0x223347};
    unsigned rgb=paints[model==3 ? 7 : color%7];
    unsigned index=traffic->count++;
    traffic->models[index]=model;
    const float *size=SCDimensions[model];
    traffic->cars[index]=(SCCar){x,y,cosf(yaw),sinf(yaw),
        (rgb>>16)/255.f,((rgb>>8)&255)/255.f,(rgb&255)/255.f,lights,
        -distance/size[1],brake,model==SCPatrol,.5f+.5f*sinf(2*M_PI*2.5f*t),
        size[0],size[1],size[2],size[3],{0},{0},0,0,{0}};
    for(int j=0;j<4;j++) traffic->cars[index].wheelRoll[j]=-distance/size[1];
}

static SCTraffic SCTrafficAt(float time, bool preview, uint32_t session) {
    SCTraffic traffic={0};
    float offset=1800.f*SCUnit(session,2);
    float local=preview ? fmodf(time,24) : fmodf(time+offset,1800.f);
    unsigned cycle=(unsigned)(local/72);
    float t=local-cycle*72;
    uint32_t key=SCChoice(session,100+cycle);
    unsigned seed=preview ? 0 : SCChoice(key,0);
    bool dry=preview || SCDryBlock(cycle*72.f-offset,session);
    unsigned parked=preview ? SCPickup : SCCivilian[SCChoice(key,1)%7];
    if (parked==SCRoadster && !dry) parked=SCMuscle;
    float arrival=preview?0:1+5*SCUnit(key,2), departure=preview?15:31+17*SCUnit(key,3);
    bool park=preview || SCUnit(key,4)<.86f;
    float u=t-arrival;
    if (park && u>=0 && t<departure+8.4f) {
        float v=t-departure;
        float brake=v<0 ? SCRamp((u-2.8f)*2)*(1-SCRamp((u-6)*3))
                        : SCRamp((v-1)*4)*(1-SCRamp((v-1.65f)*3));
        float power=1-SCRamp((u-6)*3)+SCRamp((v+.7f)*3);
        SCCar pose={.radius=SCDimensions[parked][1]};
        SCParkingPose(&pose,parked,u,v);
        SCAddCar(&traffic,parked,seed,pose.x,pose.y,0,0,power,brake,t);
        if(traffic.count) {
            SCCar *car=&traffic.cars[0];
            car->dx=pose.dx; car->dy=pose.dy;
            for(int j=0;j<4;j++){
                car->wheelRoll[j]=pose.wheelRoll[j];
                car->steer[j]=pose.steer[j];
            }
        }
    }
    // Southbound inside lane and northbound outside lane on the cross street.
    float chase=preview?11.5f:21+5*SCUnit(key,5);
    bool pursuit=preview || SCUnit(key,6)<.32f;
    if (pursuit) {
        int pack=preview ? 3 : 2+SCChoice(key,7)%2;
        float pace=preview ? 17 : 15+5*SCUnit(key,8);
        float gap=preview ? .44f : .43f+.28f*SCUnit(key,9);
        unsigned lead=preview || SCUnit(key,10)<.55f ? SCMuscle : SCCoupe;
        for (int i=0;i<pack;i++) {
            float y=(t-chase-i*gap)*pace;
            SCAddCar(&traffic,i?SCPatrol:lead,seed+1,12.58f,y,M_PI_2,y,1,0,t);
        }
    }
    float fast=preview?21.8f:55+10*SCUnit(key,11);
    bool speeding=preview || SCUnit(key,12)<.59f;
    float crossTime=preview?9:14+3*SCUnit(key,13);
    bool crossing=preview || SCUnit(key,14)<.8f;
    float density=.43f+.56f*SCUnit(key,15);
    for (int i=0;i<(preview?3:9);i++) {
        uint32_t lane=SCChoice(key,32+i);
        float at=preview?(float[]){3.6f,7,16.5f}[i]:5+i*7+2*SCUnit(lane,0);
        // Reserve the intersection while westbound cars pass or turn into the bay.
        if (!preview && (SCUnit(lane,1)>density || (park && fabsf(at-arrival)<6)
            || (crossing && fabsf(at-crossTime)<6))) continue;
        bool north=preview ? i%2 : SCUnit(lane,2)<.45f ||
            (speeding && fabsf(at-fast)<5) || (pursuit && fabsf(at-chase)<6);
        float speed=preview ? 5.8f+i : 6+3*SCUnit(lane,3);
        float y=(t-at)*speed*(north?-1:1);
        unsigned type=preview?(unsigned[]){SCSUV,SCMuscle,SCSedan}[i]:SCCivilian[SCChoice(lane,4)%7];
        if(type==SCRoadster && !dry) type=SCSUV;
        SCAddCar(&traffic,type,preview?i+2:SCChoice(lane,5),north?15.65f:12.58f,y,north?-M_PI_2:M_PI_2,(t-at)*speed,1,0,t);
    }
    if (speeding) {
        float y=(t-fast)*(preview?21:17+7*SCUnit(key,16));
        SCAddCar(&traffic,preview || (seed&1) ? SCMuscle:SCCoupe,seed+4,12.56f,y,M_PI_2,y,1,0,t);
    }
    if (crossing) {
        float x=-(t-crossTime)*(preview?7:6+2*SCUnit(key,17));
        unsigned cross=preview?SCMuscle:SCCivilian[SCChoice(key,18)%7];
        SCAddCar(&traffic,cross==SCRoadster && !dry ? SCPickup : cross,seed+5,x,13.65f,M_PI,-x,1,0,t);
    }
    if (preview) {
        float roadster=-(t-21.1f)*7.5f;
        SCAddCar(&traffic,SCRoadster,1,roadster,13.65f,M_PI,-roadster,1,0,t);
    }
    return traffic;
}
#include "MarinaTraffic.h"
