// Read Apple Intelligence availability from GenerativeModels, without loading or downloading any model.
// Build: clang -fobjc-arc -framework Foundation main.m -o availability && ./availability
#import <Foundation/Foundation.h>
#import <dlfcn.h>

// Class methods of GMAvailabilityWrapper, an Objective-C shim over the Swift availability store.
@interface GMAvailabilityWrapper : NSObject
+ (BOOL)isDeviceEligible;
+ (BOOL)isOkayToHaveAsset;
+ (NSArray<NSString *> *)desiredUseCaseIdentifiersSettings;
+ (NSInteger)currentWithUseCaseIdentifiers:(NSArray<NSString *> *)ids language:(NSString *)language;
+ (BOOL)enabledWithUseCaseIdentifiers:(NSArray<NSString *> *)ids language:(NSString *)language;
+ (BOOL)isUseCaseDisabledWithUseCaseIdentifiers:(NSArray<NSString *> *)ids language:(NSString *)language;
+ (BOOL)assetIsNotReadyWithUseCaseIdentifiers:(NSArray<NSString *> *)ids language:(NSString *)language;
@end

int main(void) {
  @autoreleasepool {
    dlopen("/System/Library/PrivateFrameworks/GenerativeModels.framework/GenerativeModels", RTLD_NOW);
    Class wrapper = NSClassFromString(@"GMAvailabilityWrapper");
    if (!wrapper) { printf("GMAvailabilityWrapper not found\n"); return 1; }

    printf("device eligible: %s\n", [wrapper isDeviceEligible] ? "yes" : "no");
    printf("okay to have assets: %s\n", [wrapper isOkayToHaveAsset] ? "yes" : "no");

    // The use-case IDs the Settings pane asks about, plus a made-up one for comparison.
    NSArray<NSString *> *settingsIDs = [wrapper desiredUseCaseIdentifiersSettings];
    printf("settings use cases: %lu\n\n", (unsigned long)settingsIDs.count);

    NSMutableArray *sets = [NSMutableArray array];
    for (NSString *useCase in settingsIDs) [sets addObject:@[ useCase ]];
    [sets addObject:@[ @"com.example.no-such-use-case" ]];

    for (NSArray<NSString *> *ids in sets) {
      NSString *label = [settingsIDs containsObject:ids[0]] ? [NSString stringWithFormat:@"settings use case #%lu", (unsigned long)[settingsIDs indexOfObject:ids[0]] + 1] : @"made-up use case";
      // language:nil means "any language". Passing @"en" gave the same answers in testing.
      NSInteger current = [wrapper currentWithUseCaseIdentifiers:ids language:nil];
      printf("%-22s current=%ld enabled=%d disabled=%d assetNotReady=%d\n", label.UTF8String, (long)current,
             [wrapper enabledWithUseCaseIdentifiers:ids language:nil],
             [wrapper isUseCaseDisabledWithUseCaseIdentifiers:ids language:nil],
             [wrapper assetIsNotReadyWithUseCaseIdentifiers:ids language:nil]);
    }
  }
  return 0;
}
