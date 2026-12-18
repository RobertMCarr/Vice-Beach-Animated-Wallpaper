#import "SCRenderer.h"

typedef struct { float width, height, time, samples; } SCFrameParams;   // matches FrameParams in Kernel.metal

float SCSceneTime(NSDate *date) {
    return (float)fmod(date.timeIntervalSince1970, SCENE_LOOP_SECONDS);
}

@implementation SCRenderer {
    id<MTLCommandQueue> _queue;
    id<MTLRenderPipelineState> _pipeline;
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

    _queue = [_device newCommandQueue];
    return self;
}

- (id<MTLCommandBuffer>)commandBuffer { return [_queue commandBuffer]; }

- (void)encodeInto:(id<MTLTexture>)target time:(float)time samples:(int)samples buffer:(id<MTLCommandBuffer>)buffer {
    [self encodeInto:target time:time samples:samples rows:NSMakeRange(0, target.height) buffer:buffer];
}

- (void)encodeInto:(id<MTLTexture>)target time:(float)time samples:(int)samples rows:(NSRange)rows buffer:(id<MTLCommandBuffer>)buffer {
    MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
    pass.colorAttachments[0].texture = target;
    pass.colorAttachments[0].loadAction = rows.length == target.height ? MTLLoadActionDontCare : MTLLoadActionLoad;
    pass.colorAttachments[0].storeAction = MTLStoreActionStore;

    SCFrameParams params = { (float)target.width, (float)target.height, time, (float)samples };
    id<MTLRenderCommandEncoder> encoder = [buffer renderCommandEncoderWithDescriptor:pass];
    [encoder setRenderPipelineState:_pipeline];
    [encoder setScissorRect:(MTLScissorRect){ 0, rows.location, target.width, rows.length }];
    [encoder setFragmentBytes:&params length:sizeof(params) atIndex:0];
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
    NSUInteger strip = 128;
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
