// Renders one full-quality still on this Mac's GPU, exactly as the wallpaper would.
// Usage: render <seconds> <width> <height> <file.png|file.jpg>   (Scene.metal must sit next to it)
#import <Cocoa/Cocoa.h>
#import "SCRenderer.h"

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc < 5 || argc > 7) {
            fprintf(stderr, "usage: render seconds width height file.png [session-seed] [marina]\n");
            return 2;
        }
        NSString *me = [NSBundle.mainBundle.executablePath stringByResolvingSymlinksInPath];
        NSString *shader = [[me stringByDeletingLastPathComponent] stringByAppendingPathComponent:@"Scene.metal"];
        SCRenderer *renderer = [[SCRenderer alloc] initWithShaderPath:shader];
        if (!renderer) return 1;

        renderer.marina=argc==7 && !strcmp(argv[6],"marina");
        if (argc >= 6) renderer.sessionSeed = (uint32_t)strtoul(argv[5],NULL,10);
        long width = atol(argv[2]), height = atol(argv[3]);
        if (width < 1 || height < 1 || width > 16384 || height > 16384) { fprintf(stderr, "bad size\n"); return 2; }
        CGImageRef image = [renderer newImageWithWidth:(NSUInteger)width height:(NSUInteger)height time:(float)atof(argv[1])];
        if (!image) return 1;
        NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithCGImage:image];
        CGImageRelease(image);

        NSURL *url = [NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[4]]];
        BOOL png = [url.pathExtension.lowercaseString isEqualToString:@"png"];
        NSData *data = [rep representationUsingType:png ? NSBitmapImageFileTypePNG : NSBitmapImageFileTypeJPEG
                                         properties:png ? @{} : @{NSImageCompressionFactor: @0.95}];
        NSError *error = nil;
        if (![data writeToURL:url options:NSDataWritingAtomic error:&error]) {
            fprintf(stderr, "%s\n", error.localizedDescription.UTF8String);
            return 1;
        }
    }
    return 0;
}
