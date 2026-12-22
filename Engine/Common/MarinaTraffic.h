// The near lane and both driveway transitions run west. Travel is measured
// at the rear axle, relative to a single stopped pose at the east dispenser.
static void SCFuelPose(SCCar *car,unsigned model,float seconds) {
    SCAxles ax=SCAxle[model];
    bool entering=seconds<0;
    int leg=entering?SCFuelIn:SCFuelOut;
    float t=fabsf(seconds);
    // Ease to rest over the final 6 m. Cruise slowly through both S bends.
    float travel=t<3 ? (2.f/3)*t*t : 4*t-6;
    float extra=fmaxf(t-6,0);
    travel+=1.35f*extra*extra;
    float stop=.42f+ax.rear;
    float anchor=entering?5.15f:-1.85f;
    float zero=anchor-stop+(entering?SCPathLength[leg]:0);
    SCPathPoint p=SCAlongPath(leg,model,zero+(entering?-travel:travel));
    SCPathPoint parked=SCAlongPath(leg,model,zero);
    car->dx=-cosf(p.yaw); car->dy=-sinf(p.yaw);
    car->x=.42f+parked.west-p.west+ax.rear*(1+car->dx);
    car->y=5.68f+p.south-parked.south+ax.rear*car->dy;
    for(int j=0;j<4;j++)car->wheelRoll[j]=(parked.travel[j]-p.travel[j])/car->radius;
    SCSteer(car,ax,p.curvature);
}

static void SCBridgeCar(SCTraffic *traffic,unsigned model,unsigned paint,bool east,
                        float speed,float crossing,float t) {
    float distance=(t-crossing)*speed;
    SCAddCar(traffic,model,paint,east?distance:-distance,east?12.65f:9.45f,
             east?0:M_PI,distance,1,0,t);
}

static SCTraffic SCMarinaTraffic(float time,bool preview,uint32_t session) {
    SCTraffic traffic={0};
    float period=preview?24:60;
    float local=preview?fmodf(time,24):fmodf(time+1800*SCUnit(session,601),1800);
    int slot=(int)(local/period);
    float t=local-slot*period;
    uint32_t key=SCChoice(session,6100+slot);
    float stop=preview?7.7f:10+9*SCUnit(key,0);
    float start=preview?15.8f:stop+12+11*SCUnit(key,1);
    bool visit=preview || SCUnit(key,2)<.83f;
    bool dry=preview || SCDryBlock(time-t,session);
    if(visit && t>stop-8 && t<start+8) {
        unsigned model=preview?SCMuscle:SCCivilian[SCChoice(key,3)%7];
        if(!dry && model==SCRoadster)model=SCCoupe;
        float dt=fminf(t-stop,0)+fmaxf(t-start,0);
        float power=1-SCRamp((t-stop-.36f)*2)+SCRamp((t-start+.82f)*2);
        float brake=SCRamp((t-stop+3)*2)*(1-SCRamp((t-stop-.27f)*3));
        SCCar pose={.radius=SCDimensions[model][1]};
        SCFuelPose(&pose,model,dt);
        SCAddCar(&traffic,model,preview?0:SCChoice(key,4),pose.x,pose.y,0,0,power,brake,t);
        if(traffic.count) {
            SCCar *car=traffic.cars;
            car->dx=pose.dx;car->dy=pose.dy;
            for(int i=0;i<4;i++) {
                car->wheelRoll[i]=pose.wheelRoll[i];
                car->steer[i]=pose.steer[i];
            }
            // The hose must be holstered before ignition. Derive both values
            // from scene time so a wake or a seek preserves the exact state.
            car->hose=SCRamp((t-stop-.45f)/1.15f)*SCRamp((start-t-.65f)/1.15f);
            car->fill=SCRamp((t-stop-1.6f)/(start-stop-3.6f))*car->hose;
        }
    }
    // A pursuit crosses while the customer is stopped. The later solo run
    // clears the merge even when the customer takes the longest fuel stop.
    bool pursuit=preview || SCUnit(key,10)<.32f;
    bool speeding=preview || SCUnit(key,11)<.59f;
    float chase=preview?11.5f:stop+3+SCUnit(key,12)*(start-stop-8);
    float fast=preview?19.5f:50+6*SCUnit(key,13);
    bool chaseEast=!preview && SCUnit(key,14)<.5f;
    bool fastEast=preview || SCUnit(key,15)<.5f;
    if(pursuit) {
        unsigned lead=preview || SCUnit(key,16)<.5f?SCCoupe:SCMuscle;
        int units=preview?2:1+SCChoice(key,17)%2;
        float speed=preview?17:15+5*SCUnit(key,18);
        float gap=preview?.46f:.45f+.23f*SCUnit(key,19);
        SCBridgeCar(&traffic,lead,preview?1:SCChoice(key,20),chaseEast,speed,chase,t);
        for(int i=1;i<=units;i++) {
            unsigned index=traffic.count;
            SCBridgeCar(&traffic,SCPatrol,0,chaseEast,speed,chase+i*gap,t);
            // Offset the second light bar without changing its wheel travel.
            if(i==2 && traffic.count>index)traffic.cars[index].flash=1-traffic.cars[index].flash;
        }
    }
    if(speeding) {
        unsigned model=preview || SCUnit(key,21)<.5f?SCMuscle:SCCoupe;
        SCBridgeCar(&traffic,model,preview?4:SCChoice(key,22),fastEast,
                    preview?21:17+7*SCUnit(key,23),fast,t);
    }
    // Stagger through traffic in both lanes. Reserve the near lane while
    // the customer turns off the street or merges back into the flow.
    int n=preview?6:12;
    for(int i=0;i<n;i++) {
        uint32_t lane=SCChoice(key,50+i);
        float at=preview?2.6f+3.65f*i:3.6f+4.7f*i+1.0f*SCUnit(lane,0);
        if(!preview && SCUnit(lane,1)<.24f)continue;
        bool east=preview?i!=2 && i!=3:SCUnit(lane,2)<.5f;
        if(visit && ((at>stop-7 && at<stop+2)||(at>start-2 && at<start+7)))east=true;
        if(pursuit && east==chaseEast && fabsf(at-chase)<4.5f)continue;
        if(speeding && east==fastEast && fabsf(at-fast)<3.5f)continue;
        float speed=preview?9:7.6f+3.8f*SCUnit(lane,3);
        unsigned model=preview?(unsigned[]){SCPickup,SCWagon,SCSUV,SCCoupe,SCSedan,SCRoadster}[i]:SCCivilian[SCChoice(lane,4)%7];
        if(!dry && model==SCRoadster)model=SCSUV;
        SCBridgeCar(&traffic,model,preview?i+2:SCChoice(lane,5),east,speed,at,t);
    }
    return traffic;
}
