// Check, without prompting, whether this process already has a privacy permission, with TCC.
// Build: clang -fobjc-arc -framework Foundation main.m -o perms && ./perms
#import <Foundation/Foundation.h>
#import <dlfcn.h>

int main(void) {
  @autoreleasepool {
    void *tcc = dlopen("/System/Library/PrivateFrameworks/TCC.framework/TCC", RTLD_NOW);
    // 0 = allowed, 1 = denied, 2 = not decided yet (the app would be prompted)
    int (*TCCAccessPreflight)(CFStringRef service, CFDictionaryRef options) = dlsym(tcc, "TCCAccessPreflight");
    const char *answers[] = {"allowed", "denied", "not asked yet"};
    for (NSString *service in @[ @"kTCCServiceScreenCapture", @"kTCCServiceAccessibility", @"kTCCServiceListenEvent",
                                 @"kTCCServiceCamera", @"kTCCServiceMicrophone", @"kTCCServiceSystemPolicyAllFiles" ]) {
      int r = TCCAccessPreflight((__bridge CFStringRef)service, NULL);
      printf("%-34s %s\n", service.UTF8String, r >= 0 && r <= 2 ? answers[r] : "?");
    }
  }
  return 0;
}
