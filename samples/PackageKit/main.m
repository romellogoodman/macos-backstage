// List the installer packages recorded on this Mac, newest first, with PackageKit.
// Build: clang -fobjc-arc -framework Foundation main.m -o receipts && ./receipts
#import <Foundation/Foundation.h>
#import <dlfcn.h>

@interface PKReceipt : NSObject
+ (NSArray<PKReceipt *> *)receiptsOnVolumeAtPath:(NSString *)path;
- (NSString *)packageIdentifier;
- (NSString *)packageVersion;
- (NSDate *)installDate;
- (NSString *)installProcessName;
@end

int main(void) {
  @autoreleasepool {
    dlopen("/System/Library/PrivateFrameworks/PackageKit.framework/PackageKit", RTLD_NOW);
    NSArray *receipts = [NSClassFromString(@"PKReceipt") receiptsOnVolumeAtPath:@"/"];
    receipts = [receipts sortedArrayUsingComparator:^NSComparisonResult(PKReceipt *a, PKReceipt *b) {
      return [b.installDate compare:a.installDate];
    }];
    printf("%lu receipts\n", (unsigned long)receipts.count);
    NSDateFormatter *fmt = [NSDateFormatter new];
    fmt.dateFormat = @"yyyy-MM-dd";
    for (PKReceipt *r in [receipts subarrayWithRange:NSMakeRange(0, MIN(8, receipts.count))]) {
      printf("%s  %-48s %s (via %s)\n", [fmt stringFromDate:r.installDate].UTF8String, r.packageIdentifier.UTF8String,
             r.packageVersion.UTF8String, r.installProcessName.UTF8String ?: "?");
    }
  }
  return 0;
}
