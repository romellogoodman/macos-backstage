// Ask Lookup which "term" Look Up (Control-Command-D, or the three-finger tap) would pick at a position in a string.
// Pure text analysis: shows no UI and contacts no service.
// Build: clang -fobjc-arc -framework Foundation main.m -o lookup && ./lookup
#import <Foundation/Foundation.h>
#import <dlfcn.h>

@interface NSObject (LookupPrivate)
// LULookupDefinitionModule
+ (NSRange)tokenRangeForString:(NSString *)string range:(NSRange)range options:(NSDictionary **)options;
@end

static NSRange termAt(NSString *text, NSUInteger index, NSUInteger length) {
  NSDictionary *options = nil;
  return [NSClassFromString(@"LULookupDefinitionModule") tokenRangeForString:text range:NSMakeRange(index, length) options:&options];
}

int main(void) {
  @autoreleasepool {
    setvbuf(stdout, NULL, _IONBF, 0);
    if (!dlopen("/System/Library/PrivateFrameworks/Lookup.framework/Lookup", RTLD_NOW)) { printf("could not load Lookup\n"); return 1; }

    // 1. Put an insertion point inside a word, as a click would, and see what comes back.
    NSString *text = @"Tim Cook visited San Francisco on 12 March 2025, then flew to New York. Visit the Golden Gate Bridge and don't stop.";
    printf("text: %s\n\n", text.UTF8String);
    printf("%-10s -> term\n", "point in");
    for (NSString *probe in @[@"Cook", @"Francisco", @"March", @"flew", @"York", @"Gate", @"don't"]) {
      NSRange at = [text rangeOfString:probe];
      NSRange term = termAt(text, at.location + 1, 0);
      printf("%-10s -> \"%s\"\n", probe.UTF8String, [text substringWithRange:term].UTF8String);
    }

    // 2. A selection that is already there is kept as it is.
    NSRange selected = [text rangeOfString:@"visited San"];
    NSRange kept = termAt(text, selected.location, selected.length);
    printf("\nselection \"visited San\" -> \"%s\"\n", [text substringWithRange:kept].UTF8String);

    // 3. Text without spaces is split into words by the system's tokenizer.
    NSString *japanese = @"東京タワーに行きました";
    printf("\nJapanese, probes at characters 0 and 4:\n");
    for (NSUInteger i = 0; i <= 4; i += 4) {
      printf("  [%lu] -> \"%s\"\n", (unsigned long)i, [japanese substringWithRange:termAt(japanese, i, 0)].UTF8String);
    }
  }
  return 0;
}
