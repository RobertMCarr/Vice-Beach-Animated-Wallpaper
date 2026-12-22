#import "SCRenderer.h"
#import "Traffic.h"

typedef struct { float width, height, time, samples; SCWeather air; float boat[4]; unsigned craft; float padding; float trails[2][4], waves[28][4], water[4], bars[2][4]; } SCFrameParams;

// Per-run spectrum in world metres. Quantize frequency to the complete scene
// loop, then evaluate phase in double precision to avoid jumps late in a run.
static void SCWaterSpectrum(SCFrameParams *frame,uint32_t seed,double period) {
    const double tau=2*M_PI;
    double time=fmod(frame->time,period);
    float windAxis=1.04f+.85f*(SCUnit(seed,6100)-.5f);
    for(int i=0;i<28;i++){
        uint32_t key=SCChoice(seed,6200+i);
        float band=(i+SCUnit(key,0))/28.f;
        float k=.42f*powf(55.f,band);
        float angle=windAxis+(SCUnit(key,1)-.5f)*(1.45f+1.6f*band);
        if(i%5==1)angle+=2.18f;
        double cycles=round(sqrt(9.81*k)*period/tau);
        double phase=SCUnit(key,2)-cycles*time/period;
        float *wave=frame->waves[i];
        wave[0]=k*cosf(angle);
        wave[1]=k*sinf(angle);
        wave[2]=tau*(phase-floor(phase));
        wave[3]=(.67f+.6f*SCUnit(key,3))*(i<7 ? .043f : .026f)/k;
    }
    frame->water[0]=SCUnit(seed,6300)*83.f;
    frame->water[1]=SCUnit(seed,6301)*71.f;
    frame->water[2]=tau*fmod(time,period<30 ? 24 : 120)/(period<30 ? 24 : 120);
    frame->water[3]=time;
}

float SCSceneTime(NSDate *date) {
    return (float)fmod(date.timeIntervalSince1970, SCENE_LOOP_SECONDS);
}

static id<MTLTexture> SCLoadPlate(id<MTLDevice> device, NSString *path) {
    NSBitmapImageRep *rep = [NSBitmapImageRep imageRepWithData:[NSData dataWithContentsOfFile:path]];
    CGImageRef image = rep.CGImage;
    if (!image) return nil;
    NSUInteger w = CGImageGetWidth(image), h = CGImageGetHeight(image);
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef ctx = CGBitmapContextCreate(NULL,w,h,8,w*4,space,kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(space);
    if (!ctx) return nil;
    CGContextDrawImage(ctx,CGRectMake(0,0,w,h),image);
    MTLTextureDescriptor *desc = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm width:w height:h mipmapped:NO];
    id<MTLTexture> tex = [device newTextureWithDescriptor:desc];
    [tex replaceRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0 withBytes:CGBitmapContextGetData(ctx) bytesPerRow:w*4];
    CGContextRelease(ctx);
    return tex;
}

@implementation SCRenderer {
    id<MTLCommandQueue> _queue;
    id<MTLRenderPipelineState> _foliage;
    id<MTLTexture> _sky[9], _river[2], _probe[4], _reflection;
    id<MTLBuffer> _leaves, _cars;
    id<MTLTexture> _ranges;
    id<MTLRenderPipelineState> _traffic;
    uint32_t _counts[SCModelCount];
    id<MTLRenderPipelineState> _marine;
    id<MTLBuffer> _boats;
    uint32_t _boatCounts[5];
    BOOL _preview;
    id<MTLDepthStencilState> _zTest;
    id<MTLTexture> _canopy, _multisample, _depth;
    id<MTLRenderPipelineState> _pipeline, _pier;
    id<MTLTexture> _pierDepth, _pierSky[6];
}

- (instancetype)initWithBundle:(NSBundle *)bundle {
    NSString *path = [bundle pathForResource:@"Scene" ofType:@"metal"];
    if (!path) { NSLog(@"%s: Scene.metal is missing from %@", SCENE_NAME, bundle.bundlePath); return nil; }
    return [self initWithShaderPath:path];
}

- (instancetype)initWithShaderPath:(NSString *)path {
    if (!(self = [super init])) return nil;
    _device = MTLCreateSystemDefaultDevice();
    if (!_device) { NSLog(@"%s: no Metal device", SCENE_NAME); return nil; }

    NSString *source = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:NULL];
    if (!source) { NSLog(@"%s: cannot read %@", SCENE_NAME, path); return nil; }

    NSError *error = nil;
    id<MTLLibrary> library = [_device newLibraryWithSource:source options:nil error:&error];
    if (!library) { NSLog(@"%s: shader did not compile: %@", SCENE_NAME, error); return nil; }

    MTLRenderPipelineDescriptor *descriptor = [MTLRenderPipelineDescriptor new];
    descriptor.vertexFunction = [library newFunctionWithName:@"scene_vertex"];
    descriptor.fragmentFunction = [library newFunctionWithName:@"scene_fragment"];
    descriptor.colorAttachments[0].pixelFormat = MTLPixelFormatBGRA8Unorm;
    _pipeline = [_device newRenderPipelineStateWithDescriptor:descriptor error:&error];
    if (!_pipeline) { NSLog(@"%s: pipeline failed: %@", SCENE_NAME, error); return nil; }

    descriptor.fragmentFunction = [library newFunctionWithName:@"marina_fragment"];
    if (descriptor.fragmentFunction) {
        _pier = [_device newRenderPipelineStateWithDescriptor:descriptor error:&error];
        if (!_pier) { NSLog(@"Marina pipeline: %@",error); return nil; }
        NSString *base = [path.stringByDeletingLastPathComponent stringByAppendingPathComponent:@"Marina"];
        NSArray *names = @[@"day",@"sunset",@"blue",@"night",@"morning",@"lightning"];
        for (NSUInteger i=0;i<6;i++) @autoreleasepool {
            _pierSky[i]=SCLoadPlate(_device,[base stringByAppendingPathComponent:[names[i] stringByAppendingPathExtension:@"png"]]);
            if (!_pierSky[i]) { NSLog(@"Missing Marina %@",names[i]); return nil; }
        }
        NSData *depth=[NSData dataWithContentsOfFile:[base stringByAppendingPathComponent:@"depth.bin"]];
        if (depth.length!=960*600*4) return nil;
        _pierDepth=[_device newTextureWithDescriptor:[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRG16Unorm width:960 height:600 mipmapped:NO]];
        if (!_pierDepth) return nil;
        [_pierDepth replaceRegion:MTLRegionMake2D(0,0,960,600) mipmapLevel:0 withBytes:depth.bytes bytesPerRow:960*4];
    }
    descriptor.vertexFunction = [library newFunctionWithName:@"palm_vertex"];
    if (descriptor.vertexFunction) {
        descriptor.fragmentFunction = [library newFunctionWithName:@"palm_fragment"];
        // One fixed, antialiased layer in camera coordinates, shared by all aspect ratios.
        MTLTextureDescriptor *aa = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:1920 height:1200 mipmapped:NO];
        aa.usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead;
        aa.storageMode = MTLStorageModePrivate;
        _canopy = [_device newTextureWithDescriptor:aa];
        _reflection = [_device newTextureWithDescriptor:aa];
        if (!_reflection) return nil;
        NSArray *maps = @[@"front-day.png",@"front-night.png",@"side-day.png",@"side-night.png"];
        NSString *folder = path.stringByDeletingLastPathComponent;
        for (unsigned i=0;i<4;i++) {
            _probe[i]=SCLoadPlate(_device,[folder stringByAppendingPathComponent:maps[i]]);
            if (!_probe[i]) return nil;
        }
        for(unsigned i=0;i<2;i++){
            NSString *file=i ? @"river-night.png" : @"river-day.png";
            _river[i]=SCLoadPlate(_device,[folder stringByAppendingPathComponent:file]);
            if(!_river[i])return nil;
        }
        aa.textureType = MTLTextureType2DMultisample;
        aa.sampleCount = 4;
        aa.usage = MTLTextureUsageRenderTarget;
        if ([_device supportsFamily:MTLGPUFamilyApple1]) aa.storageMode = MTLStorageModeMemoryless;
        _multisample = [_device newTextureWithDescriptor:aa];
        aa.pixelFormat = MTLPixelFormatDepth32Float;
        _depth = [_device newTextureWithDescriptor:aa];
        descriptor.rasterSampleCount = 4;
        descriptor.depthAttachmentPixelFormat = aa.pixelFormat;
        _foliage = [_device newRenderPipelineStateWithDescriptor:descriptor error:&error];
        NSString *dir = path.stringByDeletingLastPathComponent;
        NSArray<NSString *> *phases = @[@"day", @"afternoon", @"sunset", @"blue",
                                       @"night", @"predawn", @"dawn", @"morning", @"lightning"];
        for (NSUInteger i = 0; i < phases.count; i++) @autoreleasepool {
            NSString *file = [phases[i] stringByAppendingPathExtension:@"png"];
            _sky[i] = SCLoadPlate(_device, [dir stringByAppendingPathComponent:file]);
            if (!_sky[i]) { NSLog(@"Missing lighting plate %@", file); return nil; }
        }
        _preview = [source containsString:@"#define LOOP_SECONDS 24.0"];
        descriptor.vertexFunction = [library newFunctionWithName:@"car_vertex"];
        descriptor.fragmentFunction = [library newFunctionWithName:@"car_fragment"];
        _traffic = [_device newRenderPipelineStateWithDescriptor:descriptor error:&error];
        descriptor.vertexFunction = [library newFunctionWithName:@"boat_vertex"];
        descriptor.fragmentFunction = [library newFunctionWithName:@"boat_fragment"];
        _marine = [_device newRenderPipelineStateWithDescriptor:descriptor error:&error];
        NSData *boats = [NSData dataWithContentsOfFile:[dir stringByAppendingPathComponent:@"boats.bin"]];
        if (!_marine || boats.length<=sizeof(_boatCounts)) {
            NSLog(@"Boat models or pipeline missing: %@",error); return nil;
        }
        [boats getBytes:_boatCounts length:sizeof(_boatCounts)];
        NSUInteger boatBytes=0;
        for (int i=0;i<5;i++) boatBytes+=(NSUInteger)_boatCounts[i]*32;
        if(boatBytes+sizeof(_boatCounts)!=boats.length)return nil;
        _boats=[_device newBufferWithBytes:(const char *)boats.bytes+sizeof(_boatCounts)
                                     length:boatBytes options:MTLResourceStorageModeShared];
        if(!_boats)return nil;
        NSData *models = [NSData dataWithContentsOfFile:[dir stringByAppendingPathComponent:@"cars.bin"]];
        NSData *ranges = [NSData dataWithContentsOfFile:[dir stringByAppendingPathComponent:@"depth.bin"]];
        if (!_traffic || models.length <= sizeof(_counts) || ranges.length != 960*600*4) {
            NSLog(@"Traffic assets or pipeline missing: %@",error); return nil;
        }
        [models getBytes:_counts length:sizeof(_counts)];
        NSUInteger bytes = 0;
        for (int i=0;i<SCModelCount;i++) bytes += (NSUInteger)_counts[i]*32;
        if (bytes+sizeof(_counts)!=models.length) return nil;
        _cars = [_device newBufferWithBytes:(const char *)models.bytes+sizeof(_counts) length:bytes options:MTLResourceStorageModeShared];
        _ranges = [_device newTextureWithDescriptor:[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRG16Unorm width:960 height:600 mipmapped:NO]];
        if (!_ranges || !_cars) return nil;
        [_ranges replaceRegion:MTLRegionMake2D(0,0,960,600) mipmapLevel:0 withBytes:ranges.bytes bytesPerRow:960*4];
        NSData *vertices = [NSData dataWithContentsOfFile:[dir stringByAppendingPathComponent:@"fronds.bin"]];
        if (!_foliage || !vertices.length || vertices.length % (18*sizeof(float))) {
            NSLog(@"Palma motion assets or pipeline missing in %@ (%@)",dir,error); return nil;
        }
        _leaves = [_device newBufferWithBytes:vertices.bytes length:vertices.length options:MTLResourceStorageModeShared];
        if (!_leaves || !_canopy || !_multisample || !_depth) return nil;
        MTLDepthStencilDescriptor *depth = [MTLDepthStencilDescriptor new];
        depth.depthCompareFunction = MTLCompareFunctionLess;
        depth.depthWriteEnabled = YES;
        _zTest = [_device newDepthStencilStateWithDescriptor:depth];
    }
    _queue = [_device newCommandQueue];
    return self;
}

- (id<MTLCommandBuffer>)commandBuffer { return [_queue commandBuffer]; }

- (void)encodeInto:(id<MTLTexture>)target time:(float)time samples:(int)samples buffer:(id<MTLCommandBuffer>)buffer {
    [self encodeInto:target time:time samples:samples rows:NSMakeRange(0, target.height) buffer:buffer];
}

- (void)encodeInto:(id<MTLTexture>)target time:(float)time samples:(int)samples rows:(NSRange)rows buffer:(id<MTLCommandBuffer>)buffer {
    // Wrap before any CPU or shader calculations so the final frame equals the first.
    if (!_preview) time = fmodf(time, SCENE_LOOP_SECONDS);
    SCFrameParams params = { (float)target.width, (float)target.height, time, (float)samples, _preview ? SCPreviewWeather(time) : SCConditions(time,self.sessionSeed) };
    SCWaterSpectrum(&params,_preview ? 731u : self.sessionSeed,_preview ? 24. : SCENE_LOOP_SECONDS);
    // Reconstruct recent crossings for foam at any timestamp, including after wake.
    float local = _preview ? fmodf(time,24.f) : time;
    int current = _preview ? (local<6.5f ? 0 : (local<12.f ? 1 : 2)) : (int)(local/40);
    for(int history=0;history<3;history++) {
        int slot=current-history;
        float now=local;
        if(slot<0) {
            slot+=_preview ? 3 : 45;
            now+=_preview ? 24.f : SCENE_LOOP_SECONDS;
        }
        float *boat=history ? params.trails[history-1] : params.boat;
        unsigned type;
        if(_preview) {
            const float start[]={0,6.5f,12}, x[]={-34,11,12}, v[]={9.5f,-11,-5.1f};
            const unsigned craft[]={1,3,2};
            type=craft[slot];
            boat[0]=x[slot]+(now-start[slot])*v[slot];
            boat[1]=slot==2 ? 29.65f : 30.2f;
            boat[2]=v[slot];
            boat[3]=slot*.4f+.1f;
        } else {
            uint32_t key=SCChoice(self.sessionSeed,4000+slot);
            unsigned deck=SCChoice(self.sessionSeed,5000+slot/4);
            type=(deck+slot*(1+((deck>>7)&2)))&3;
            const float cruise[]={3.f,6.6f,2.65f,8.2f};
            float speed=cruise[type]+(type%2 ? 2.3f : .75f)*SCUnit(key,0);
            float age=now-slot*40.f-18.f+11.f*(SCUnit(key,2)-.5f);
            boat[2]=SCUnit(key,1)<.5f ? speed : -speed;
            boat[0]=-2.f+boat[2]*age;
            boat[1]=29.65f+1.1f*SCUnit(key,3);
            boat[3]=SCUnit(key,4);
        }
        if(history)boat[3]=type;
        else params.craft=type;
    }
    BOOL pier=self.marina && _pier;
    SCTraffic traffic = {0};
    if (_foliage) {
        traffic=pier ? SCMarinaTraffic(time,_preview,self.sessionSeed) : SCTrafficAt(time,_preview,self.sessionSeed);
        // The same moving emitters feed scenery, palm vertices and both car passes.
        unsigned bar=0;
        for(unsigned i=0;i<traffic.count && bar<2;i++) {
            SCCar car=traffic.cars[i];
            if(!car.patrol)continue;
            float *source=params.bars[bar++];
            source[0]=car.x-.2f*car.dx;
            source[1]=-car.y+.2f*car.dy;
            source[2]=1.60f-(pier?.03f:.18f);
            source[3]=car.flash;
        }
        // Use the same multisample attachments for the hulls and road vehicles.
        BOOL passing=fabsf(params.boat[0])<40.f;
        for (int mirror=(traffic.count || pier || passing) ? 1 : 0; mirror>=0; --mirror) {
            MTLRenderPassDescriptor *leaves = [MTLRenderPassDescriptor renderPassDescriptor];
            leaves.colorAttachments[0].texture = _multisample;
            leaves.colorAttachments[0].resolveTexture = mirror ? _reflection : _canopy;
            leaves.colorAttachments[0].loadAction = MTLLoadActionClear;
            leaves.colorAttachments[0].clearColor = MTLClearColorMake(0,0,0,0);
            leaves.colorAttachments[0].storeAction = MTLStoreActionMultisampleResolve;
            leaves.depthAttachment.texture = _depth;
            leaves.depthAttachment.loadAction = MTLLoadActionClear;
            leaves.depthAttachment.storeAction = MTLStoreActionDontCare;
            id<MTLRenderCommandEncoder> leaf = [buffer renderCommandEncoderWithDescriptor:leaves];
            [leaf setRenderPipelineState:_foliage];
            [leaf setDepthStencilState:_zTest];
            [leaf setVertexBuffer:_leaves offset:0 atIndex:0];
            [leaf setVertexBytes:&params length:sizeof(params) atIndex:1];
            if (!mirror && !pier) [leaf drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:_leaves.length/(6*sizeof(float))];
            [leaf setRenderPipelineState:_traffic];
            [leaf setVertexBuffer:_cars offset:0 atIndex:0];
            [leaf setFragmentTexture:pier ? _pierDepth : _ranges atIndex:0];
            [leaf setFragmentTextures:_probe withRange:NSMakeRange(1,4)];
            [leaf setVertexBytes:&mirror length:sizeof(mirror) atIndex:3];
            [leaf setFragmentBytes:&params length:sizeof(params) atIndex:0];
            [leaf setFragmentBytes:&mirror length:sizeof(mirror) atIndex:1];
            int marina=pier;
            [leaf setVertexBytes:&marina length:sizeof(marina) atIndex:4];
            [leaf setFragmentBytes:&marina length:sizeof(marina) atIndex:2];
            for (unsigned i=0;i<traffic.count;i++) {
                unsigned model=traffic.models[i], start=0;
                for (unsigned j=0;j<model;j++) start+=_counts[j];
                [leaf setVertexBytes:&traffic.cars[i] length:sizeof(SCCar) atIndex:2];
                [leaf drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:start vertexCount:_counts[model]];
            }
            [leaf setRenderPipelineState:_marine];
            [leaf setVertexBuffer:_boats offset:0 atIndex:0];
            for(unsigned draw=0;draw<(pier?2:1);draw++) {
                if(draw==0 && !passing)continue;
                unsigned kind=draw==0 ? params.craft : 4;
                unsigned start=0;
                for(unsigned j=0;j<kind;j++)start+=_boatCounts[j];
                [leaf setVertexBytes:&kind length:sizeof(kind) atIndex:2];
                [leaf drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:start vertexCount:_boatCounts[kind]];
            }
            [leaf endEncoding];
        }
    }
    MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
    pass.colorAttachments[0].texture = target;
    pass.colorAttachments[0].loadAction = rows.length == target.height ? MTLLoadActionDontCare : MTLLoadActionLoad;
    pass.colorAttachments[0].storeAction = MTLStoreActionStore;

    id<MTLRenderCommandEncoder> encoder = [buffer renderCommandEncoderWithDescriptor:pass];
    [encoder setRenderPipelineState:pier ? _pier : _pipeline];
    [encoder setScissorRect:(MTLScissorRect){ 0, rows.location, target.width, rows.length }];
    [encoder setFragmentBytes:&params length:sizeof(params) atIndex:0];
    if (_foliage) {
        [encoder setFragmentBytes:traffic.cars length:sizeof(traffic.cars) atIndex:1];
        [encoder setFragmentBytes:&traffic.count length:sizeof(traffic.count) atIndex:2];
    }
    if (pier) {
        [encoder setFragmentTexture:_canopy atIndex:9];
        [encoder setFragmentTexture:_reflection atIndex:10];
        [encoder setFragmentTexture:_pierDepth atIndex:0];
        [encoder setFragmentTextures:_pierSky withRange:NSMakeRange(1,6)];
        [encoder setFragmentTextures:_river withRange:NSMakeRange(7,2)];
    } else if (_foliage) {
        [encoder setFragmentTexture:_ranges atIndex:0];
        [encoder setFragmentTexture:_reflection atIndex:1];
        [encoder setFragmentTextures:_sky withRange:NSMakeRange(3,9)];
        [encoder setFragmentTextures:_river withRange:NSMakeRange(12,2)];
        [encoder setFragmentTexture:_canopy atIndex:2];
    }
    [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    [encoder endEncoding];
}

- (CGImageRef)newImageWithWidth:(NSUInteger)width height:(NSUInteger)height time:(float)time {
    MTLTextureDescriptor *descriptor =
        [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                                           width:width height:height mipmapped:NO];
    descriptor.usage = MTLTextureUsageRenderTarget;
    descriptor.storageMode = MTLStorageModePrivate;
    id<MTLTexture> texture = [_device newTextureWithDescriptor:descriptor];

    // Blitting to a shared buffer works the same on Intel and Apple silicon.
    NSUInteger rowBytes = (width * 4 + 255) & ~(NSUInteger)255;
    id<MTLBuffer> pixels = [_device newBufferWithLength:rowBytes * height options:MTLResourceStorageModeShared];
    if (!texture || !pixels) return NULL;

    // Draw in strips, each its own command buffer, so a slow GPU never trips the system's
    // time limit on a single job.
    NSUInteger strip = _foliage ? height : 128;
    for (NSUInteger y = 0; y < height; y += strip) {
        id<MTLCommandBuffer> part = [self commandBuffer];
        [self encodeInto:texture time:time samples:3 rows:NSMakeRange(y, MIN(strip, height - y)) buffer:part];
        [part commit];
        [part waitUntilCompleted];
        if (part.status != MTLCommandBufferStatusCompleted) {
            NSLog(@"%s: render failed: %@", SCENE_NAME, part.error);
            return NULL;
        }
    }

    id<MTLCommandBuffer> buffer = [self commandBuffer];
    id<MTLBlitCommandEncoder> blit = [buffer blitCommandEncoder];
    [blit copyFromTexture:texture sourceSlice:0 sourceLevel:0
             sourceOrigin:MTLOriginMake(0, 0, 0) sourceSize:MTLSizeMake(width, height, 1)
                 toBuffer:pixels destinationOffset:0
   destinationBytesPerRow:rowBytes destinationBytesPerImage:rowBytes * height];
    [blit endEncoding];
    [buffer commit];
    [buffer waitUntilCompleted];
    if (buffer.status != MTLCommandBufferStatusCompleted) {
        NSLog(@"%s: copy failed: %@", SCENE_NAME, buffer.error);
        return NULL;
    }

    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef context = CGBitmapContextCreate(pixels.contents, width, height, 8, rowBytes, space,
                                                 (CGBitmapInfo)kCGImageAlphaNoneSkipFirst | kCGBitmapByteOrder32Little);
    CGImageRef image = context ? CGBitmapContextCreateImage(context) : NULL;   // copies the pixels
    if (context) CGContextRelease(context);
    CGColorSpaceRelease(space);
    return image;
}

@end
