// Check both traffic schedules at playback cadence, using oriented body footprints.
#include <stdio.h>
#include <math.h>
#include <stdbool.h>
#include "../Common/Traffic.h"

static bool overlap(SCCar a, SCCar b, float u, float v) {
    float c=fabsf(a.dx*b.dx+a.dy*b.dy), s=fabsf(a.dx*b.dy-a.dy*b.dx);
    float x=a.x-b.x, y=a.y-b.y;
    // Separation along any longitudinal or lateral axis rules out contact.
    return fabsf(x*a.dx+y*a.dy)<=u+v*c+s*1.0f &&
           fabsf(y*a.dx-x*a.dy)<=.94f*(1+c)+v*s &&
           fabsf(x*b.dx+y*b.dy)<=v+u*c+s*1.0f &&
           fabsf(y*b.dx-x*b.dy)<=.94f*(1+c)+u*s;
}

// The preview parks at 6 s and begins reversing at 15 s. All models share this path.
static bool smoothDeparture(void) {
    SCCar parked=SCTrafficAt(14.9f,true,0).cars[0], previous=parked;
    for (int frame=0;frame<=51;frame++) {
        SCCar car=SCTrafficAt(15+frame/30.f,true,0).cars[0];
        if (fabsf(car.y-parked.y)>.00001f || fabsf(car.dx-parked.dx)>.00001f ||
            fabsf(car.dy-parked.dy)>.00001f || car.x<previous.x ||
            car.x-previous.x>(frame==0 ? .00001f : .064f)) return false;
        previous=car;
    }
    SCCar forward=SCTrafficAt(15+52/30.f,true,0).cars[0];
    return fabsf(previous.x-parked.x-SCBackup)<.00001f &&
           forward.x<previous.x && previous.x-forward.x<.003f &&
           fabsf(forward.y-previous.y)<.001f && fabsf(forward.dy-previous.dy)<.002f;
}

// Compare each contact patch displacement with the wheel's rolling direction
// and arc length, across both steering reversals and the change of gear.
static bool checkWheelTracks(bool marina) {
    float worstSlip=0, worstRoll=0, maxLock=0;
    for(unsigned m=0;m<SCModelCount;m++) {
        SCAxles ax=SCAxle[m];
        SCCar last={.radius=SCDimensions[m][1]};
        if(marina) SCFuelPose(&last,m,-8); else SCParkingPose(&last,m,0,-9);
        for(int frame=1;frame<=480;frame++) {
            SCCar car={.radius=last.radius};
            float u=frame/30.f;
            if(marina) SCFuelPose(&car,m,u-8); else SCParkingPose(&car,m,u,u-9);
            float mid=atan2f(last.dy+car.dy,last.dx+car.dx);
            for(int j=0;j<4;j++) {
                float x=j<2?-ax.rear:ax.front, y=j%2?ax.track:-ax.track;
                float dx=car.x-last.x+x*(car.dx-last.dx)-y*(car.dy-last.dy);
                float dy=car.y-last.y+y*(car.dx-last.dx)+x*(car.dy-last.dy);
                float turn=j<2?0:(car.steer[j-2]+last.steer[j-2])*.5f;
                float c=cosf(mid+turn), s=sinf(mid+turn);
                worstSlip=fmaxf(worstSlip,fabsf(dy*c-dx*s));
                worstRoll=fmaxf(worstRoll,fabsf(dx*c+dy*s+(car.wheelRoll[j]-last.wheelRoll[j])*car.radius));
                maxLock=fmaxf(maxLock,fabsf(turn));
            }
            last=car;
        }
    }
    printf("Maximum per-frame tire slip %.3f mm, roll error %.3f mm, lock %.1f degrees\n",
           worstSlip*1000,worstRoll*1000,maxLock*180/M_PI);
    return worstSlip<.001f && worstRoll<.001f && maxLock>.45f && maxLock<.8f;
}

static bool marinaClear(SCTraffic traffic,float time,bool rain) {
    // Add the parked coupe. The curb and pump island are fixed rectangles.
    if(traffic.count>=8)return false;
    SCAddCar(&traffic,SCCoupe,0,-4.66,1.66,M_PI_2,0,0,0,0);
    for(unsigned i=0;i<traffic.count;i++) {
        SCCar car=traffic.cars[i];
        if(rain && traffic.models[i]==SCRoadster)return false;
        if(car.hose>0 && (fabsf(car.x-.42f)>.0001f || fabsf(car.y-5.68f)>.0001f ||
                          fabsf(car.dy)>.0001f || car.fill>car.hose))return false;
        for(unsigned j=0;j<i;j++)
            if(overlap(car,traffic.cars[j],car.length,traffic.cars[j].length))return false;
        if(i+1==traffic.count)break;
        for(int end=-1;end<=1;end+=2)for(int side=-1;side<=1;side+=2) {
            float x=car.x+end*car.length*car.dx-side*car.dy;
            float y=car.y+end*car.length*car.dy+side*car.dx;
            if(y<3.18f || (x<2.8f && y<4.03f) || (x>=9.8f && y<4.26f+.46f*(x-9.9f) && y<7.99f) || y>14.4f) {
                printf("Apron edge %.2f %.2f time %.2f\n",x,y,time);
                return false;
            }
        }
    }
    return true;
}

static bool checkMarinaChase(void) {
    SCTraffic chase=SCMarinaTraffic(12,true,0);
    if(chase.count!=4 || chase.cars[0].hose!=1 || chase.models[1]!=SCCoupe ||
       chase.models[2]!=SCPatrol || chase.models[3]!=SCPatrol)return false;
    for(int i=2;i<=3;i++){
        SCCar unit=chase.cars[i];
        if(!unit.patrol || unit.dx>=0 || unit.x-chase.cars[i-1].x<6.5f)return false;
    }
    SCTraffic fast=SCMarinaTraffic(19.5f,true,0), later=SCMarinaTraffic(19.6f,true,0);
    for(unsigned i=0;i<fast.count && i<later.count;i++)
        if(fast.models[i]==SCMuscle && fast.cars[i].y==12.65f &&
           later.cars[i].x-fast.cars[i].x>2.f)return true;
    return false;
}

int main(int argc,char **argv) {
    if(!checkMarinaChase())return 8;
    puts("Marina pursuit and solo speeder passed");
    if (!checkWheelTracks(false) || !checkWheelTracks(true)) return 5;
    if (!smoothDeparture()) {
        fprintf(stderr,"Discontinuous parking departure\n");
        return 4;
    }
    puts("Parking departure stays aligned through reverse and turn-in");
    SCCar refuel=SCMarinaTraffic(12,true,0).cars[0];
    if(refuel.hose!=1 || refuel.fill<.25f || refuel.fill>.95f || refuel.lights!=0)return 7;
    puts("Marina pump connected with engine off");
    int runs=argc>1 ? 128 : 8;

    for(int preview=0;preview<=1;preview++) {
        int frames=(preview?24:1800)*60;
        for(int run=0;run<(preview?1:runs);run++) for(int f=0;f<frames;f++) {
            float t=f/60.f;
            uint32_t seed=SCChoice(1234,run);
            SCTraffic traffic=SCTrafficAt(t,preview,seed);
            SCWeather air=preview ? SCPreviewWeather(t) : SCConditions(t,seed);
            if(!marinaClear(SCMarinaTraffic(t,preview,seed),t,!preview && air.rain>0)) {
                printf("Marina conflict at %.2f s seed %u\n",t,seed);
                return 6;
            }
            if(air.flash>0 && air.rain<.5f) return 2;
            for(unsigned i=0;i<traffic.count;i++)
                if(traffic.models[i]==SCRoadster && air.rain>0) return 3;
            if(traffic.count>=8) return 1;
            // Include the static coupe from the lighting plates using a patrol car envelope.
            SCAddCar(&traffic,3,0,-4.4,10.55,0,0,0,0,0);
            for(unsigned i=0;i<traffic.count;i++) {
                SCCar a=traffic.cars[i];
                if(a.dx<-.3 && a.y-a.length*fabs(a.dy)-1.0*fabs(a.dx)<9.09) {
                    fprintf(stderr,"Curb contact at %.2f s\n",t);
                    return 1;
                }
                for(unsigned j=0;j<i;j++) {
                    if(overlap(a,traffic.cars[j],a.length,traffic.cars[j].length)) {
                        fprintf(stderr,"Traffic conflict at %.2f s\n",t);
                        return 1;
                    }
                }
            }
        }
        printf("Traffic clearance passed for %d frames\n",frames*(preview?1:runs));
    }
}
