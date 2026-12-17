// Ask MediaRemote what's playing. Since macOS 15.4 this only answers Apple-signed processes.
// Build: clang -fobjc-arc -framework Foundation main.m -o nowplaying && ./nowplaying
#import <Foundation/Foundation.h>
#import <dlfcn.h>

int main(void) {
  @autoreleasepool {
    void *mr = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW);
    void (*getNowPlayingInfo)(dispatch_queue_t, void (^)(CFDictionaryRef)) = dlsym(mr, "MRMediaRemoteGetNowPlayingInfo");
    void (*getIsPlaying)(dispatch_queue_t, void (^)(Boolean)) = dlsym(mr, "MRMediaRemoteGetNowPlayingApplicationIsPlaying");

    dispatch_semaphore_t done = dispatch_semaphore_create(0);
    getNowPlayingInfo(dispatch_get_main_queue(), ^(CFDictionaryRef info) {
      NSDictionary *d = (__bridge NSDictionary *)info;
      printf("now playing info: %lu key(s)\n", (unsigned long)d.count);
      for (NSString *key in @[ @"kMRMediaRemoteNowPlayingInfoTitle", @"kMRMediaRemoteNowPlayingInfoArtist" ]) {
        if (d[key]) printf("  %s: %s\n", key.UTF8String, [d[key] description].UTF8String);
      }
      getIsPlaying(dispatch_get_main_queue(), ^(Boolean playing) {
        printf("is playing: %s\n", playing ? "yes" : "no");
        dispatch_semaphore_signal(done);
      });
    });
    while (dispatch_semaphore_wait(done, DISPATCH_TIME_NOW)) [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
  }
  return 0;
}
