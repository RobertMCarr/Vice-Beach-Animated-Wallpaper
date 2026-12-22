#include <notify.h>
#import <QuartzCore/QuartzCore.h>
#import <bsm/libbsm.h>
#import "SCRenderer.h"      // also brings in SceneConfig.h, whose SCENE_* values Swift sees as constants

// Private: says exactly which process is calling, where a process ID could be reused.
@interface NSXPCConnection (SCCaller)
@property (nonatomic, readonly) audit_token_t auditToken;
@end

// Private: a layer tree that another process, here WallpaperAgent, can put on screen.
@interface CAContext : NSObject
@property (readonly) unsigned int contextId;
@property (strong) CALayer *layer;
+ (instancetype)remoteContextWithOptions:(NSDictionary *)options;
- (void)invalidate;
@end

// The calls we make back to WallpaperAgent. The connection itself uses the system's own
// protocol object; this only gives Swift something to call.
@protocol SCWallpaperHost
- (void)invalidateSnapshotsWithReply:(void (^)(NSError *))reply;
@end
