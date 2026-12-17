// List the catalog of downloadable system fonts that FontServices exposes (metadata only, nothing is installed).
// Build: clang -fobjc-arc -framework Foundation main.m -o fontassets && ./fontassets
#import <Foundation/Foundation.h>
#import <dlfcn.h>

int main(void) {
  @autoreleasepool {
    void *h = dlopen("/System/Library/PrivateFrameworks/FontServices.framework/FontServices", RTLD_NOW);

    // Plain C functions with no arguments. FSGetAllFontAssets returns an NSArray of MAAsset (MobileAsset) objects.
    NSArray *(*getAllFontAssets)(void) = dlsym(h, "FSGetAllFontAssets");
    long (*maxCompatibilityVersion)(void) = dlsym(h, "FSGetMaxSupportedFontAssetCompatibilityVersion");
    // The dictionary keys are exported as CFStringRef variables; their values are the real key strings.
    NSString *fontInfoKey = *(NSString *const *)dlsym(h, "kFSFontAssetFontInfoKey");
    NSString *postScriptKey = *(NSString *const *)dlsym(h, "kFSFontAssetPostScriptFontNameKey");
    NSString *assetType = *(NSString *const *)dlsym(h, "kFSFontAssetType");

    printf("asset type: %s\n", assetType.UTF8String);
    printf("max supported compatibility version: %ld\n", maxCompatibilityVersion());

    NSArray *assets = getAllFontAssets();
    printf("assets: %lu\n", (unsigned long)assets.count);

    NSUInteger fonts = 0;
    unsigned long long downloadBytes = 0, installedBytes = 0;
    NSMutableSet *families = [NSMutableSet set], *languages = [NSMutableSet set];
    NSMutableArray *rows = [NSMutableArray array];   // [family, size] per asset, for the "largest" list
    for (id asset in assets) {
      NSDictionary *attributes = [asset valueForKey:@"attributes"];
      NSArray *infos = attributes[fontInfoKey];
      fonts += infos.count;
      for (NSDictionary *info in infos) [families addObject:info[@"FontFamilyName"]];
      [languages addObjectsFromArray:attributes[@"FontDesignLanguages"] ?: @[]];
      NSNumber *size = attributes[@"_DownloadSize"];
      downloadBytes += size.unsignedLongLongValue;
      installedBytes += [attributes[@"_UnarchivedSize"] unsignedLongLongValue];
      [rows addObject:@[ infos.firstObject[@"FontFamilyName"] ?: @"?", infos.firstObject[postScriptKey] ?: @"?", size ?: @0, @(infos.count) ]];
    }
    printf("fonts: %lu in %lu families\n", (unsigned long)fonts, (unsigned long)families.count);
    printf("design languages: %lu distinct tags\n", (unsigned long)languages.count);
    printf("download size: %.0f MB, unpacked: %.0f MB\n", downloadBytes / 1e6, installedBytes / 1e6);

    [rows sortUsingComparator:^NSComparisonResult(NSArray *a, NSArray *b) { return [b[2] compare:a[2]]; }];
    printf("\nlargest downloads:\n");
    for (NSUInteger i = 0; i < MIN((NSUInteger)5, rows.count); i++)
      printf("  %-28s %-28s %6.1f MB  (%ld fonts)\n", [rows[i][0] UTF8String], [rows[i][1] UTF8String], [rows[i][2] doubleValue] / 1e6, [rows[i][3] integerValue]);
  }
  return 0;
}
