// List and look up SF Symbol names with the SFSymbols framework (the tables behind NSImage's systemSymbolName:).
// Build: clang -fobjc-arc -framework Foundation main.m -o symbols && ./symbols
#import <Foundation/Foundation.h>
#import <dlfcn.h>

@interface NSObject (SFSymbolsPrivate)
+ (NSBundle *)public;   // SFSCoreGlyphsBundle
+ (NSBundle *)private;  // SFSCoreGlyphsBundle
+ (id)infoForName:(NSString *)name allowsPrivate:(BOOL)allowsPrivate locale:(NSLocale *)locale; // SFSSymbolAssetInfo
- (NSString *)name;
- (long long)bundleType;
@end

static BOOL isLocalized(NSString *n) { return [n hasSuffix:@".ar"] || [n hasSuffix:@".hi"] || [n hasSuffix:@".he"] || [n hasSuffix:@".th"] || [n hasSuffix:@".ja"] || [n hasSuffix:@".ko"] || [n hasSuffix:@".zh"] || [n hasSuffix:@".rtl"]; }

int main(void) {
  @autoreleasepool {
    setvbuf(stdout, NULL, _IONBF, 0);
    void *fw = dlopen("/System/Library/PrivateFrameworks/SFSymbols.framework/SFSymbols", RTLD_NOW);
    if (!fw) { printf("could not load SFSymbols\n"); return 1; }

    // Exported data symbols. The version is a C string and a double; the tables are Foundation objects.
    NSString *versionString = [NSString stringWithUTF8String:(const char *)dlsym(fw, "SFSymbolsVersionString")];
    printf("version string: %s\n", [versionString stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].UTF8String);
    printf("version number: %.0f\n", *(double *)dlsym(fw, "SFSymbolsVersionNumber"));
    NSArray *order = *(__unsafe_unretained NSArray **)dlsym(fw, "kCoreGlyphsSymbolOrder");
    NSDictionary *aliases = *(__unsafe_unretained NSDictionary **)dlsym(fw, "kCoreGlyphsNameAliases");
    NSDictionary *noFillToFill = *(__unsafe_unretained NSDictionary **)dlsym(fw, "kCoreGlyphsNoFillToFill");
    NSDictionary *bundleType = *(__unsafe_unretained NSDictionary **)dlsym(fw, "kCoreGlyphsNameToBundleType");
    NSArray *privateOrder = *(__unsafe_unretained NSArray **)dlsym(fw, "kCoreGlyphsPrivateSymbolOrder");
    printf("public symbols (symbol order): %lu\n", (unsigned long)order.count);
    printf("private symbols: %lu\n", (unsigned long)privateOrder.count);
    printf("name aliases: %lu\n", (unsigned long)aliases.count);
    printf("no-fill to fill pairs: %lu\n", (unsigned long)noFillToFill.count);
    printf("names in bundle-type table: %lu\n", (unsigned long)bundleType.count);

    // Search: names containing "wifi", skipping the per-language variants (.ar, .hi, .rtl ...).
    printf("\nnames containing \"wifi\":\n");
    int shown = 0, total = 0;
    for (NSString *n in order) {
      if (isLocalized(n) || [n rangeOfString:@"wifi"].location == NSNotFound) continue;
      total++;
      if (shown < 6) { printf("  %s\n", n.UTF8String); shown++; }
    }
    printf("  ... %d in total\n", total);

    // Look names up through SFSSymbolAssetInfo. An old name resolves to its current name; a made-up name gives nil.
    printf("\nlookups:\n");
    Class infoClass = NSClassFromString(@"SFSSymbolAssetInfo");
    for (NSString *n in @[@"star.fill", @"battery.100", @"nope.nope"]) {
      id info = [infoClass infoForName:n allowsPrivate:NO locale:nil];
      printf("  %-12s -> %s\n", n.UTF8String, info ? [[info name] UTF8String] : "(nil)");
    }
    NSString *base = @"cloud.sun.rain";
    printf("  fill variant of %s: %s\n", base.UTF8String, [noFillToFill[base] UTF8String]);

    // Check that every non-localized alias resolves to its target.
    int checked = 0, matched = 0;
    for (NSString *old in aliases) {
      if (isLocalized(old)) continue;
      checked++;
      id info = [infoClass infoForName:old allowsPrivate:YES locale:nil];
      if (info && [[info name] isEqualToString:aliases[old]]) matched++;
    }
    printf("aliases that resolve to their target: %d of %d\n", matched, checked);

    // The two asset bundles that hold the actual glyph artwork.
    Class glyphs = NSClassFromString(@"SFSCoreGlyphsBundle");
    printf("\nasset bundles: %s, %s\n", [glyphs public].bundlePath.lastPathComponent.UTF8String, [glyphs private].bundlePath.lastPathComponent.UTF8String);
  }
  return 0;
}
