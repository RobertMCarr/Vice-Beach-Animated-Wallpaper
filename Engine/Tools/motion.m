// Stream the native renderer's BGRA output to ffmpeg at deterministic times.
#import "SCRenderer.h"
int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc != 2 && argc != 3) return 2;
        SCRenderer *renderer = [[SCRenderer alloc] initWithShaderPath:@(argv[1])];
        renderer.marina=argc==3 && !strcmp(argv[2],"Marina");
        if (!renderer) return 1;
        const NSUInteger w=1920, h=1200, row=w*4, length=row*h;
        MTLTextureDescriptor *desc = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:w height:h mipmapped:NO];
        desc.usage = MTLTextureUsageRenderTarget;
        desc.storageMode = MTLStorageModePrivate;
        id<MTLTexture> target = [renderer.device newTextureWithDescriptor:desc];
        id<MTLBuffer> pixels = [renderer.device newBufferWithLength:length options:MTLResourceStorageModeShared];
        if (!pixels || !target) return 1;
        const int fps = 60, frames = fps * 24;
        double elapsed = 0;
        unsigned overBudget = 0;
        NSData *first = nil;
        for (int i=0; i<=frames; ++i) @autoreleasepool {
            id<MTLCommandBuffer> buffer = [renderer commandBuffer];
            [renderer encodeInto:target time:(float)i/fps samples:1 buffer:buffer];
            id<MTLBlitCommandEncoder> blit = [buffer blitCommandEncoder];
            [blit copyFromTexture:target sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0,0,0)
                    sourceSize:MTLSizeMake(w,h,1) toBuffer:pixels destinationOffset:0 destinationBytesPerRow:row destinationBytesPerImage:length];
            [blit endEncoding];
            [buffer commit];
            [buffer waitUntilCompleted];
            if (buffer.status != MTLCommandBufferStatusCompleted) return 1;
            double duration = buffer.GPUEndTime-buffer.GPUStartTime;
            elapsed += duration;
            if (duration > 1./30.) ++overBudget;
            if (!i) first = [NSData dataWithBytes:pixels.contents length:length];
            if (i==frames) {
                if (memcmp(first.bytes,pixels.contents,length)) { fprintf(stderr,"Loop endpoints differ\n"); return 1; }
                fprintf(stderr,"Loop endpoints match. Average GPU time including readback %.2f ms, %u/%d frames above 33.3 ms\n",elapsed*1000/(frames+1),overBudget,frames+1);
            } else if (fwrite(pixels.contents,1,length,stdout)!=length) return 1;
        }
    }
    return 0;
}
