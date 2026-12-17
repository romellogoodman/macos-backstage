// List Spaces per display and count the windows on screen with SkyLight, the window server's client library.
// Build: clang -fobjc-arc -framework Foundation main.m -o spaces && ./spaces
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <dlfcn.h>

typedef int CGSConnectionID;
static CGSConnectionID (*SLSMainConnectionID)(void);
static uint64_t (*SLSGetActiveSpace)(CGSConnectionID);
static CFArrayRef (*SLSCopyManagedDisplaySpaces)(CGSConnectionID);

int main(void) {
  @autoreleasepool {
    void *sl = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_NOW);
    SLSMainConnectionID = dlsym(sl, "SLSMainConnectionID");
    SLSGetActiveSpace = dlsym(sl, "SLSGetActiveSpace");
    SLSCopyManagedDisplaySpaces = dlsym(sl, "SLSCopyManagedDisplaySpaces");

    CGSConnectionID cid = SLSMainConnectionID();
    printf("connection %d, active space %llu\n", cid, SLSGetActiveSpace(cid));

    // type 0 = desktop, 4 = full-screen app
    NSArray *displays = CFBridgingRelease(SLSCopyManagedDisplaySpaces(cid));
    for (NSDictionary *display in displays) {
      NSArray *spaces = display[@"Spaces"];
      printf("display: %lu space(s), current %s\n", (unsigned long)spaces.count, [[display[@"Current Space"][@"ManagedSpaceID"] description] UTF8String]);
      for (NSDictionary *space in spaces) {
        int type = [space[@"type"] intValue];
        printf("  space %-6s %s\n", [[space[@"ManagedSpaceID"] description] UTF8String], type == 4 ? "full-screen app" : "desktop");
      }
    }

    // The public window list, for comparison: same window server, read through CoreGraphics.
    NSArray *windows = CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly | kCGWindowListExcludeDesktopElements, kCGNullWindowID));
    printf("%lu windows on screen\n", (unsigned long)windows.count);
  }
  return 0;
}
