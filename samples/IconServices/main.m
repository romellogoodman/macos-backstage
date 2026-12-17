// Render icons to PNG files in /private/tmp/backstage-iconservices with IconServices (ISIcon + ISImageDescriptor).
// Build: clang -fobjc-arc -framework Foundation -framework CoreGraphics -framework ImageIO main.m -o icons && ./icons
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>
#import <dlfcn.h>

@interface ISImageDescriptor : NSObject
- (instancetype)initWithSize:(CGSize)size scale:(double)scale;
- (void)setAppearance:(long long)appearance;
@end

@interface ISIcon : NSObject
+ (ISIcon *)genericDocumentIcon;
+ (ISIcon *)genericApplicationIcon;
- (void)getCGImageForImageDescriptor:(ISImageDescriptor *)descriptor completion:(void (^)(CGImageRef image))completion;
@end

@interface ISBundleIdentifierIcon : ISIcon
- (instancetype)initWithBundleIdentifier:(NSString *)bundleIdentifier;
@end

@interface ISTypeIcon : ISIcon
- (instancetype)initWithType:(NSString *)uti;
@end

@interface ISBundleIcon : ISIcon
- (instancetype)initWithBundleURL:(NSURL *)url;
@end

// Renders `icon` and writes a PNG. Prints pixel size, how much of the image is opaque, and the mean colour,
// so a blank or transparent result is visible in the output.
static void render(NSString *name, ISIcon *icon, double points, double scale, long long appearance, NSString *dir) {
  ISImageDescriptor *d = [[NSClassFromString(@"ISImageDescriptor") alloc] initWithSize:CGSizeMake(points, points) scale:scale];
  [d setAppearance:appearance];
  // The synchronous -CGImageForDescriptor: often returns a placeholder; the async call waits for the real render.
  __block CGImageRef image = NULL;
  dispatch_semaphore_t done = dispatch_semaphore_create(0);
  [icon getCGImageForImageDescriptor:d completion:^(CGImageRef result) {
    image = result ? CGImageRetain(result) : NULL;
    dispatch_semaphore_signal(done);
  }];
  if (dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, 10 * NSEC_PER_SEC)) != 0) image = NULL;
  if (!image) { printf("%-22s no image\n", name.UTF8String); return; }

  size_t w = CGImageGetWidth(image), h = CGImageGetHeight(image);
  CGColorSpaceRef rgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
  unsigned char *px = calloc(w * h, 4);
  CGContextRef ctx = CGBitmapContextCreate(px, w, h, 8, w * 4, rgb, kCGImageAlphaPremultipliedLast);
  CGContextDrawImage(ctx, CGRectMake(0, 0, w, h), image);
  double opaque = 0, r = 0, g = 0, b = 0;
  for (size_t i = 0; i < w * h; i++) {
    unsigned char *p = px + i * 4;
    if (p[3] == 0) continue;
    opaque++; r += p[0] * 255.0 / p[3]; g += p[1] * 255.0 / p[3]; b += p[2] * 255.0 / p[3];
  }
  CGContextRelease(ctx); CGColorSpaceRelease(rgb); free(px);
  printf("%-22s %zux%zu px, opaque %3.0f%%, mean rgb (%3.0f,%3.0f,%3.0f)\n", name.UTF8String, w, h,
         100 * opaque / (w * h), opaque ? r / opaque : 0, opaque ? g / opaque : 0, opaque ? b / opaque : 0);

  NSURL *url = [NSURL fileURLWithPath:[dir stringByAppendingFormat:@"/%@.png", name]];
  CGImageDestinationRef dest = CGImageDestinationCreateWithURL((__bridge CFURLRef)url, CFSTR("public.png"), 1, NULL);
  CGImageDestinationAddImage(dest, image, NULL);
  if (!CGImageDestinationFinalize(dest)) printf("  could not write %s\n", name.UTF8String);
  CFRelease(dest);
  CGImageRelease(image);
}

int main(void) {
  @autoreleasepool {
    setvbuf(stdout, NULL, _IONBF, 0);
    dlopen("/System/Library/PrivateFrameworks/IconServices.framework/IconServices", RTLD_NOW);
    NSString *dir = @"/private/tmp/backstage-iconservices";
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];

    // 64 pt at 2x = 128 px
    render(@"finder-by-bundle-id", [[NSClassFromString(@"ISBundleIdentifierIcon") alloc] initWithBundleIdentifier:@"com.apple.finder"], 64, 2, 0, dir);
    render(@"safari-by-app-url", [[NSClassFromString(@"ISBundleIcon") alloc] initWithBundleURL:[NSURL fileURLWithPath:@"/Applications/Safari.app"]], 64, 2, 0, dir);
    render(@"type-png", [[NSClassFromString(@"ISTypeIcon") alloc] initWithType:@"public.png"], 64, 2, 0, dir);
    render(@"type-pdf", [[NSClassFromString(@"ISTypeIcon") alloc] initWithType:@"com.adobe.pdf"], 64, 2, 0, dir);
    render(@"generic-document", [NSClassFromString(@"ISIcon") genericDocumentIcon], 64, 2, 0, dir);
    render(@"generic-application", [NSClassFromString(@"ISIcon") genericApplicationIcon], 64, 2, 0, dir);

    // same icon, other sizes and appearances
    ISIcon *finder = [[NSClassFromString(@"ISBundleIdentifierIcon") alloc] initWithBundleIdentifier:@"com.apple.finder"];
    render(@"finder-16pt-1x", finder, 16, 1, 0, dir);
    render(@"finder-512pt-2x", finder, 512, 2, 0, dir);
    for (long long a = 0; a <= 2; a++) {
      render([NSString stringWithFormat:@"finder-appearance-%lld", a], finder, 64, 2, a, dir);
    }

    // a bundle identifier nothing is installed under
    render(@"unknown-bundle-id", [[NSClassFromString(@"ISBundleIdentifierIcon") alloc] initWithBundleIdentifier:@"invalid.example.not-installed"], 64, 2, 0, dir);
    printf("wrote PNGs to %s\n", dir.UTF8String);
  }
  return 0;
}
