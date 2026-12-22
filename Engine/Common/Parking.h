// Distances from the body origin to each axle and the wheel pivot's half track.
// The liftbacks use the scaled Blender axle locations, the new bodies use fleet.py.
typedef struct { float rear, front, track; } SCAxles;
static const SCAxles SCAxle[SCModelCount]={
    {1.5f*.895f,1.44f*.895f,.797f},{1.5f*.968f,1.44f*.968f,.797f},
    {1.5f*.945f,1.44f*.945f,.797f},{1.5f,1.44f,.797f},
    {1.25f,1.25f,.741f},{1.41f,1.41f,.816f},{1.51f,1.51f,.826f},{1.37f,1.37f,.831f}
};

typedef struct {
    float west, south, yaw, curvature;
    float travel[4]; // rear left, rear right, front left, front right
} SCPathPoint;
enum { SCSteps=384, SCIn=0, SCOut=1, SCFuelIn, SCFuelOut, SCPathCount };
static SCPathPoint SCPaths[SCPathCount][SCModelCount][SCSteps+1];
static const float SCPathLength[]={20.5f,9.25f,12.5f,12.5f};
static const float SCBackup=1.8f;

static double SCRoundedRamp(double x,double blend) {
    if (x<=-blend) return 0;
    if (x>=blend) return x;
    double t=(x+blend)/(2*blend);
    return blend*t*t*t*(2-t);
}

// Lateral component of the rear axle's unit tangent. Long, gentle approach,
// then a tighter S turn on exit. Both ends join the straight road at zero lock.
static double SCSideRate(int leg,double u) {
    if (leg>=SCFuelIn) return (leg==SCFuelIn?-1:1)*pow(sin(M_PI*u),2);
    if (leg==SCIn) return -pow(1-u,2.7)*pow(1-pow(1-u,6),3.2);
    return SCRoundedRamp(u-.057,.057)-2*SCRoundedRamp(u-.485,.104)+SCRoundedRamp(u-.913,.057);
}

// Integrate once, independent of display refresh rate. Each wheel follows its
// own arc around the instantaneous turn centre, including in the mirror pass.
__attribute__((constructor)) static void SCBuildParkingPaths(void) {
    for(int leg=0;leg<SCPathCount;leg++){
        double step=SCPathLength[leg]/SCSteps, area=0;
        for(int i=0;i<SCSteps;i++) area+=fabs(SCSideRate(leg,(i+.5)/SCSteps))*step;
        double scale=(leg>=SCFuelIn?3.77:3.12)/area;
        for(int m=0;m<SCModelCount;m++){
            SCAxles ax=SCAxle[m];
            SCPathPoint *path=SCPaths[leg][m];
            for(int i=0;i<=SCSteps;i++){
                double u=(double)i/SCSteps;
                path[i].yaw=-asin(scale*SCSideRate(leg,u));
            }
            for(int i=1;i<=SCSteps;i++){
                SCPathPoint *p=path+i,*prev=p-1;
                double side=scale*SCSideRate(leg,(i-.5)/SCSteps);
                p->west=prev->west+step*sqrt(1-side*side);
                p->south=prev->south+step*side;
                double k=(p->yaw-prev->yaw)/step;
                if(i<SCSteps)p->curvature=(p[1].yaw-prev->yaw)/(2*step);
                for(int j=0;j<4;j++){
                    double y=(j%2?1:-1)*ax.track;
                    double x=j<2?0:ax.rear+ax.front;
                    p->travel[j]=prev->travel[j]+step*hypot(1-k*y,k*x);
                }
            }
        }
    }
}

static SCPathPoint SCAlongPath(int leg,unsigned model,float distance) {
    SCPathPoint *path=SCPaths[leg][model];
    float u=distance*(SCSteps/SCPathLength[leg]);
    if(u<=0 || u>=SCSteps) {
        SCPathPoint p=path[u<=0?0:SCSteps];
        float straight=distance-(u<=0?0:SCPathLength[leg]);
        p.west+=straight;
        for(int j=0;j<4;j++) p.travel[j]+=straight;
        return p;
    }
    int i=(int)u;
    float w=u-i;
    SCPathPoint p=path[i],b=path[i+1];
    p.west+=w*(b.west-p.west);
    p.south+=w*(b.south-p.south);
    p.yaw+=w*(b.yaw-p.yaw);
    p.curvature+=w*(b.curvature-p.curvature);
    for(int j=0;j<4;j++) p.travel[j]+=w*(b.travel[j]-p.travel[j]);
    return p;
}

static void SCSteer(SCCar *car,SCAxles ax,float curvature) {
    // Ackermann steering: the inside front wheel turns more sharply.
    float turn=curvature*(ax.rear+ax.front);
    car->steer[0]=atan2f(turn,1+curvature*ax.track);
    car->steer[1]=atan2f(turn,1-curvature*ax.track);
    car->steer[2]=ax.track;
}

static void SCParkingPose(SCCar *car,unsigned model,float u,float v) {
    SCAxles ax=SCAxle[model];
    float reverse=SCBackup*SCRamp(v/1.45f);
    float k=fmaxf(0,v-1.7f);
    // Hold a low speed during countersteer, then accelerate along the lane.
    float cruise=3.5f, ramp=cruise/2.24f;
    float straight=fmaxf(0,k-(SCPathLength[SCOut]/cruise+.5f*ramp));
    float forward=k<ramp ? 1.12f*k*k : cruise*(k-.5f*ramp)+1.35f*straight*straight;
    bool entering=u<6;
    SCPathPoint end=SCPaths[SCIn][model][SCSteps];
    float remaining=u<3 ? 24-(16.f/3)*u : (8.f/9)*(6-u)*(6-u);
    SCPathPoint p=entering ? SCAlongPath(SCIn,model,SCPathLength[SCIn]-remaining)
                           : SCAlongPath(SCOut,model,forward);
    float rearX=1.54f+ax.rear+reverse+(entering?end.west:0)-p.west;
    float rearY=10.53f+p.south-(entering?end.south:0);
    car->dx=-cosf(p.yaw);
    car->dy=-sinf(p.yaw);
    car->x=rearX+ax.rear*car->dx;
    car->y=rearY+ax.rear*car->dy;
    for(int j=0;j<4;j++){
        float distance=p.travel[j]-(entering?end.travel[j]:0)-reverse;
        car->wheelRoll[j]=-distance/car->radius;
    }
    SCSteer(car,ax,p.curvature);
}
