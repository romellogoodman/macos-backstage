// Read Night Shift and keyboard backlight state with CoreBrightness.
// Build: clang -fobjc-arc -framework Foundation main.m -o brightness && ./brightness
#import <Foundation/Foundation.h>
#import <dlfcn.h>

// Layout used by -getBlueLightStatus:, as reverse-engineered by open-source Night Shift tools.
typedef struct { int hour; int minute; } Time;
typedef struct {
  BOOL active;               // warm colors on right now
  BOOL enabled;              // turned on (manually or by schedule)
  BOOL sunSchedulePermitted; // sunset-to-sunrise available (needs location)
  int mode;                  // 0 off, 1 sunset to sunrise, 2 custom schedule
  struct { Time from; Time to; } schedule;
  unsigned long long disableFlags;
  BOOL available;
} BlueLightStatus;

@interface CBBlueLightClient : NSObject
+ (BOOL)supportsBlueLightReduction;
- (BOOL)getBlueLightStatus:(BlueLightStatus *)status;
- (BOOL)getStrength:(float *)strength;
@end

@interface KeyboardBrightnessClient : NSObject
- (NSArray<NSNumber *> *)copyKeyboardBacklightIDs;
- (float)brightnessForKeyboard:(unsigned long long)keyboardID;
- (BOOL)isAutoBrightnessEnabledForKeyboard:(unsigned long long)keyboardID;
- (BOOL)isKeyboardBuiltIn:(unsigned long long)keyboardID;
@end

int main(void) {
  @autoreleasepool {
    dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_NOW);

    Class blueLight = NSClassFromString(@"CBBlueLightClient");
    CBBlueLightClient *nightShift = [blueLight new];
    BlueLightStatus s = {0};
    float strength = 0;
    [nightShift getBlueLightStatus:&s];
    [nightShift getStrength:&strength];
    const char *modes[] = {"off", "sunset to sunrise", "custom"};
    printf("Night Shift supported: %s\n", [blueLight supportsBlueLightReduction] ? "yes" : "no");
    printf("  enabled: %s, active now: %s, schedule: %s\n", s.enabled ? "yes" : "no", s.active ? "yes" : "no", s.mode >= 0 && s.mode <= 2 ? modes[s.mode] : "?");
    printf("  custom hours: %02d:%02d to %02d:%02d, warmth: %.2f\n", s.schedule.from.hour, s.schedule.from.minute, s.schedule.to.hour, s.schedule.to.minute, strength);

    KeyboardBrightnessClient *keyboards = [NSClassFromString(@"KeyboardBrightnessClient") new];
    for (NSNumber *kid in [keyboards copyKeyboardBacklightIDs]) {
      unsigned long long k = kid.unsignedLongLongValue;
      printf("keyboard %llu: built-in %s, backlight %.2f, auto %s\n", k, [keyboards isKeyboardBuiltIn:k] ? "yes" : "no",
             [keyboards brightnessForKeyboard:k], [keyboards isAutoBrightnessEnabledForKeyboard:k] ? "on" : "off");
    }
  }
  return 0;
}
