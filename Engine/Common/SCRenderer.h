#import <Cocoa/Cocoa.h>
#import <Metal/Metal.h>
#import "SceneConfig.h"     // written by build.sh from scene.conf

// The classic screensaver is loaded into a process shared with other savers, so build.sh
// renames this class there (-DSCRenderer=<Slug>Renderer) to keep two scenes from clashing.

// A saved scene time and session seed reproduce the exact frame.
float SCSceneTime(NSDate *date);   // wall-clock time folded into 0..SCENE_LOOP_SECONDS

@interface SCRenderer : NSObject
@property (nonatomic, readonly) id<MTLDevice> device;
@property (nonatomic) uint32_t sessionSeed;
@property (nonatomic) BOOL marina;
// Compiles Scene.metal from the bundle's Resources. Logs and returns nil on failure.
- (instancetype)initWithBundle:(NSBundle *)bundle;
- (instancetype)initWithShaderPath:(NSString *)path;
// samples: n means n x n samples per pixel, 1 to 4.
- (void)encodeInto:(id<MTLTexture>)target time:(float)time samples:(int)samples buffer:(id<MTLCommandBuffer>)buffer;
// Draws only the given rows, so a big frame can be split over several command buffers.
- (void)encodeInto:(id<MTLTexture>)target time:(float)time samples:(int)samples rows:(NSRange)rows buffer:(id<MTLCommandBuffer>)buffer;
- (id<MTLCommandBuffer>)commandBuffer;
// Full quality, 3 x 3 samples per pixel.
- (CGImageRef)newImageWithWidth:(NSUInteger)width height:(NSUInteger)height time:(float)time CF_RETURNS_RETAINED;
@end
