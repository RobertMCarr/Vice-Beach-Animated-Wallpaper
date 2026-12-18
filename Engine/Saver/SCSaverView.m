// The classic screensaver (.saver), for any Mac from macOS 12. It only animates: on macOS 26
// and later the wallpaper extension does more (it is a screen saver and a wallpaper that
// settles), so use one or the other.
//
// build.sh renames SCSaverView and SCRenderer to <Slug>SaverView and <Slug>Renderer here,
// because every classic saver shares one process and two classes with one name collide.
#import <ScreenSaver/ScreenSaver.h>
#import <QuartzCore/CAMetalLayer.h>
#import "SCRenderer.h"

// Quality steps for the moving picture, lowest first. The saver times its own frames and
// moves between them.
static const struct { CGFloat maxWidth; int samples; } kQuality[] = {
    { 1280, 1 }, { 1920, 1 }, { 2560, 1 }, { 3840, 1 }, { 2560, 2 },
};
static const int kQualityCount = sizeof(kQuality) / sizeof(kQuality[0]);

@interface SCSaverView : ScreenSaverView
@end

@implementation SCSaverView {
    SCRenderer *_renderer;
    CAMetalLayer *_metalLayer;
    int _quality;
    int _ceiling;              // lowest step known to be too slow
    int _framesTimed;
    double _gpuSeconds;
}

- (instancetype)initWithFrame:(NSRect)frame isPreview:(BOOL)isPreview {
    if (!(self = [super initWithFrame:frame isPreview:isPreview])) return nil;
    _quality = 2;
    _ceiling = kQualityCount;
    self.animationTimeInterval = 1.0 / 30.0;
    _renderer = [[SCRenderer alloc] initWithBundle:[NSBundle bundleForClass:[self class]]];
    self.wantsLayer = YES;
    return self;
}

- (CALayer *)makeBackingLayer {
    _metalLayer = [CAMetalLayer layer];
    _metalLayer.device = _renderer.device;
    _metalLayer.pixelFormat = MTLPixelFormatBGRA8Unorm;
    _metalLayer.framebufferOnly = YES;
    _metalLayer.opaque = YES;
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    _metalLayer.colorspace = space;
    CGColorSpaceRelease(space);
    return _metalLayer;
}

// Called on the main thread with the GPU time of each frame. Judges 45 frames at a time.
- (void)countFrame:(double)seconds {
    _gpuSeconds += seconds;
    if (++_framesTimed < 45) return;
    double average = _gpuSeconds / _framesTimed;
    _framesTimed = 0;
    _gpuSeconds = 0;
    if (average > 0.022 && _quality > 0) _ceiling = _quality--;
    else if (average < 0.007 && _quality + 1 < _ceiling) _quality++;
}

- (void)animateOneFrame {
    if (!_renderer || !_metalLayer) return;

    CGFloat scale = self.window.backingScaleFactor ?: 1.0;
    CGSize size = CGSizeMake(self.bounds.size.width * scale, self.bounds.size.height * scale);
    if (size.width < 1 || size.height < 1) return;
    CGFloat shrink = MIN(1.0, kQuality[_quality].maxWidth / size.width);
    size = CGSizeMake(round(size.width * shrink), round(size.height * shrink));
    if (!CGSizeEqualToSize(_metalLayer.drawableSize, size)) _metalLayer.drawableSize = size;

    @autoreleasepool {
        id<CAMetalDrawable> drawable = [_metalLayer nextDrawable];
        if (!drawable) return;
        id<MTLCommandBuffer> buffer = [_renderer commandBuffer];
        [_renderer encodeInto:drawable.texture time:SCSceneTime([NSDate date])
                      samples:kQuality[_quality].samples buffer:buffer];
        __weak SCSaverView *weakSelf = self;
        [buffer addCompletedHandler:^(id<MTLCommandBuffer> done) {
            double seconds = done.GPUEndTime - done.GPUStartTime;
            dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf countFrame:seconds]; });
        }];
        [buffer presentDrawable:drawable];
        [buffer commit];
    }
}

- (BOOL)hasConfigureSheet { return NO; }
- (NSWindow *)configureSheet { return nil; }

@end
