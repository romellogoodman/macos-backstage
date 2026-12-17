// List the system's background-activity indicators (the recording / call / screen-sharing pills in the menu bar)
// with SystemStatus, then try to read three live status domains.
// Build: clang -fobjc-arc -framework Foundation main.m -o systemstatus && ./systemstatus
#import <Foundation/Foundation.h>
#import <dlfcn.h>

@interface NSObject (SystemStatusPrivate)
// STBackgroundActivityVisualDescriptor
+ (id)visualDescriptorForBackgroundActivityWithIdentifier:(NSString *)identifier;
- (NSString *)systemImageName;
- (NSString *)textLabel;
- (BOOL)prefersToPulse;
- (BOOL)prefersToRing;
- (NSString *)preferredVisualEffectName;
// STStatusDomain subclasses
+ (unsigned long long)statusDomainName;
- (id)initWithServerHandle:(id)handle;
- (void)observeDataWithBlock:(void (^)(id data))block;
- (id)data;
@end

typedef id (*ServerHandleFn)(unsigned long long domainName);

static NSString *or(NSString *s, NSString *fallback) { return s.length ? s : fallback; }

int main(void) {
  @autoreleasepool {
    setvbuf(stdout, NULL, _IONBF, 0);
    void *fw = dlopen("/System/Library/PrivateFrameworks/SystemStatus.framework/SystemStatus", RTLD_NOW);
    if (!fw) { printf("could not load SystemStatus\n"); return 1; }

    // 1. Every STBackgroundActivityIdentifier<Name> global is an NSString. The names below are the ones the framework
    // exports (see data/frameworks/SystemStatus.json). Look each one up with dlsym, then ask for its visual descriptor.
    NSArray<NSString *> *constants = @[
      @"ActivePushToTalkCall", @"AirPrint", @"AssistantEyesFree", @"AutoAirPlayPlaying", @"AutoAirPlayReady", @"BackgroundLocation",
      @"CallHandoff", @"CallRinging", @"CallScreening", @"CarPlay", @"CellularSOS", @"DeveloperTools", @"DeveloperToolsRemoteControl",
      @"Diagnostics", @"Expanse", @"ExpanseMediaSharing", @"ExpanseScreenSharing", @"ExpanseScreenViewing",
      @"FullScreenWebRTCAudioCapture", @"FullScreenWebRTCCapture", @"HearingAidRecording", @"IdlePushToTalkCall", @"InCall",
      @"InCallRecording", @"InVideoConference", @"InWorkout", @"LoggingCapture", @"Navigation", @"NavigationBlue", @"NavigationTeal",
      @"NearbyInteractions", @"Playgrounds", @"Recording", @"SatelliteSOS", @"SatelliteSOSDisconnected", @"ScreenReplayRecording",
      @"ScreenSharing", @"ScreenSharingServer", @"SharePlay", @"SharePlayInactive", @"SharePlayScreenSharing", @"Sysdiagnose",
      @"Tethering", @"VideoConferenceHandoff", @"VideoConferenceRinging", @"VideoOut", @"WebRTCAudioCapture", @"WebRTCCapture"];
    NSString *prefix = @"com.apple.systemstatus.background-activity.";
    Class descriptorClass = NSClassFromString(@"STBackgroundActivityVisualDescriptor");
    int found = 0;
    printf("%-34s %-44s %-6s %s\n", "constant", "identifier", "motion", "symbol / label / effect");
    for (NSString *suffix in constants) {
      void *p = dlsym(fw, [@"STBackgroundActivityIdentifier" stringByAppendingString:suffix].UTF8String);
      if (!p) { printf("%-34s (symbol not found)\n", suffix.UTF8String); continue; }
      NSString *identifier = *(__unsafe_unretained NSString **)p;
      id d = [descriptorClass visualDescriptorForBackgroundActivityWithIdentifier:identifier];
      if (!d) { printf("%-34s %-44s (no descriptor)\n", suffix.UTF8String, identifier.UTF8String); continue; }
      found++;
      NSString *shortId = [identifier hasPrefix:prefix] ? [identifier substringFromIndex:prefix.length] : identifier;
      printf("%-34s %-44s %-6s %s / %s / %s\n", suffix.UTF8String, shortId.UTF8String,
             [d prefersToRing] ? "ring" : ([d prefersToPulse] ? "pulse" : "-"),
             or([d systemImageName], @"-").UTF8String, or([d textLabel], @"-").UTF8String, or([d preferredVisualEffectName], @"-").UTF8String);
    }
    printf("descriptors found: %d of %lu\n", found, (unsigned long)constants.count);

    // 2. Live status domains. Each domain class takes a server handle and reports through observeDataWithBlock:.
    printf("\nlive status domains (1 second each):\n");
    ServerHandleFn handleFor = (ServerHandleFn)dlsym(fw, "STDefaultStatusDomainServerHandle");
    for (NSString *name in @[@"STBatteryStatusDomain", @"STWifiStatusDomain", @"STFocusStatusDomain", @"STBackgroundActivitiesStatusDomain"]) {
      Class c = NSClassFromString(name);
      id domain = [[c alloc] initWithServerHandle:handleFor([c statusDomainName])];
      __block BOOL got = NO;
      [domain observeDataWithBlock:^(id data) { got = (data != nil); }];
      [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:1]];
      printf("  %-36s %s\n", name.UTF8String, (got || [domain data]) ? "data received" : "no data");
    }
  }
  return 0;
}
