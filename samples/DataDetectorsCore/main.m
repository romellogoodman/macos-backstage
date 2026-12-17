// Find dates, addresses, phone numbers, links and tracking numbers in plain text with DataDetectorsCore's DDScannerService.
// Build: clang -fobjc-arc -framework Foundation main.m -o ddscan && ./ddscan
#import <Foundation/Foundation.h>
#import <dlfcn.h>

// Private interface, declared locally. Signatures come from the type encodings in the framework data.
@interface DDScannerService : NSObject
+ (NSArray *)scanString:(NSString *)string;
@end
@interface DDScannerResult : NSObject
@property (readonly) NSString *type;
@property (readonly) NSString *matchedString;
@property (readonly) NSRange range;
@property (readonly) NSArray *subResults;
- (NSDate *)dateFromReferenceDate:(NSDate *)ref referenceTimezone:(NSTimeZone *)tz timezoneRef:(NSTimeZone **)outTz allDayRef:(BOOL *)allDay;
- (BOOL)getFlightNumber:(NSString **)number airline:(NSString **)airline;
- (BOOL)getTrackingNumber:(NSString **)number carrier:(NSString **)carrier;
- (BOOL)getStreet:(NSString **)street city:(NSString **)city state:(NSString **)state zip:(NSString **)zip country:(NSString **)country;
@end

int main(void) {
  @autoreleasepool {
    setvbuf(stdout, NULL, _IOLBF, 0);
    if (!dlopen("/System/Library/PrivateFrameworks/DataDetectorsCore.framework/DataDetectorsCore", RTLD_NOW)) {
      printf("could not load DataDetectorsCore\n");
      return 1;
    }
    Class svc = NSClassFromString(@"DDScannerService");
    NSString *text = @"Lunch with Sam on December 25, 2030 at 3:30pm. "
                     @"Meet at 1 Infinite Loop, Cupertino, CA 95014 or call (415) 555-0134. "
                     @"Notes: https://example.com/menu, mail sam@example.com. "
                     @"The parcel is 1Z999AA10123456784. Flight UA 837 leaves tomorrow.";
    printf("text: %lu characters\n", (unsigned long)text.length);
    NSArray *results = [svc scanString:text];
    printf("results: %lu\n", (unsigned long)results.count);
    for (DDScannerResult *r in results) {
      printf("  %-17s %3lu+%-3lu \"%s\"\n", r.type.UTF8String, (unsigned long)r.range.location,
             (unsigned long)r.range.length, r.matchedString.UTF8String);
      NSString *a, *b, *c, *d, *e;
      if ([r.type hasPrefix:@"Date"]) {
        // Resolve relative to a fixed reference date (2030-06-01 12:00 UTC) in UTC, so the output never depends on the clock or time zone.
        NSTimeZone *utc = [NSTimeZone timeZoneWithName:@"UTC"], *outTz = nil;
        BOOL allDay = NO;
        NSDate *ref = [NSDate dateWithTimeIntervalSince1970:1906545600];
        NSDate *when = [r dateFromReferenceDate:ref referenceTimezone:utc timezoneRef:&outTz allDayRef:&allDay];
        NSDateFormatter *f = [NSDateFormatter new];
        f.timeZone = utc; f.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]; f.dateFormat = @"yyyy-MM-dd HH:mm 'UTC'";
        printf("      resolves to %s (all day: %s)\n", [f stringFromDate:when].UTF8String, allDay ? "yes" : "no");
      }
      if ([r.type isEqualToString:@"FlightInformation"] && [r getFlightNumber:&a airline:&b])
        printf("      flight %s, airline %s\n", a.UTF8String, b.UTF8String);
      if ([r.type isEqualToString:@"TrackingNumber"] && [r getTrackingNumber:&a carrier:&b])
        printf("      tracking number %s, carrier %s\n", a.UTF8String, b.UTF8String);
      if ([r.type isEqualToString:@"FullAddress"] && [r getStreet:&a city:&b state:&c zip:&d country:&e])
        printf("      street %s | city %s | state %s | zip %s\n", a.UTF8String, b.UTF8String, c.UTF8String, d.UTF8String);
    }
  }
  return 0;
}
