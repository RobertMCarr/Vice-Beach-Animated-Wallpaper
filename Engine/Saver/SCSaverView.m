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
    NSPanel *_options;
    NSPopUpButton *_location;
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
    self.animationTimeInterval = 1.0 / 60.0;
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

// Called on the main thread with the GPU time of each frame. Judges 30 frames at a time.
- (void)countFrame:(double)seconds {
    _gpuSeconds += seconds;
    if (++_framesTimed < 30) return;
    double average = _gpuSeconds / _framesTimed;
    _framesTimed = 0;
    _gpuSeconds = 0;
    if (average > 0.014 && _quality > 0) _ceiling = _quality--;
    else if (average < 0.006 && _quality + 1 < _ceiling) _quality++;
}

// ScreenSaverEngine starts a separate view per display. Share one seed for
// overlapping views, then draw a new one when the next session starts.
static unsigned activeViews;
static uint32_t sharedSeed;

- (void)startAnimation {
    if (![self isAnimating]) {
        if (!activeViews++) sharedSeed = arc4random();
        _renderer.sessionSeed = sharedSeed;
        NSInteger choice = [[self locationDefaults] integerForKey:@"location"];
        _renderer.marina = choice == 1 || (choice == 2 && (sharedSeed & 1));
    }
    [super startAnimation];
}

- (void)stopAnimation {
    if ([self isAnimating] && activeViews) --activeViews;
    [super stopAnimation];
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

- (ScreenSaverDefaults *)locationDefaults {
    return [ScreenSaverDefaults defaultsForModuleWithName:[NSBundle bundleForClass:[self class]].bundleIdentifier];
}
- (BOOL)hasConfigureSheet { return YES; }
- (NSWindow *)configureSheet {
    if (!_options) {
        _options = [[NSPanel alloc] initWithContentRect:NSMakeRect(0,0,370,124)
            styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
        _options.title = @"Location";
        NSTextField *label = [NSTextField labelWithString:@"Location"];
        label.frame = NSMakeRect(20,74,85,22);
        [_options.contentView addSubview:label];
        _location = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(105,73,245,26) pullsDown:NO];
        [_location addItemsWithTitles:@[@"Palma Motel",@"Marina",@"Random on Play"]];
        [_options.contentView addSubview:_location];
        NSButton *ok = [NSButton buttonWithTitle:@"OK" target:self action:@selector(saveLocation:)];
        NSButton *cancel = [NSButton buttonWithTitle:@"Cancel" target:self action:@selector(cancelLocation:)];
        ok.keyEquivalent = @"\r"; cancel.keyEquivalent = @"\033";
        ok.frame = NSMakeRect(262,15,90,32);
        cancel.frame = NSMakeRect(162,15,96,32);
        [_options.contentView addSubview:ok];
        [_options.contentView addSubview:cancel];
    }
    [_location selectItemAtIndex:[[self locationDefaults] integerForKey:@"location"]];
    return _options;
}
- (void)saveLocation:(id)sender {
    NSInteger index = _location.indexOfSelectedItem;
    [[self locationDefaults] setInteger:index forKey:@"location"];
    _renderer.marina = index == 1 || (index == 2 && (sharedSeed & 1));
    [_options.sheetParent endSheet:_options];
}
- (void)cancelLocation:(id)sender { [_options.sheetParent endSheet:_options]; }

@end
