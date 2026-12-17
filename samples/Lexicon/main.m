// Detect the language of a string and check whether a word is spelled correctly, with Lexicon (read-only, on-device).
// Build: clang -fobjc-arc -framework Foundation main.m -o lexicon && ./lexicon
#import <Foundation/Foundation.h>
#import <dlfcn.h>

@interface LXLanguageIdentifier : NSObject
@property (readonly) NSArray<NSLocale *> *availableLocales;
- (NSArray<NSLocale *> *)detectLanguagesInString:(NSString *)string error:(NSError **)error;
@end

@interface LXLexiconChecker : NSObject
@property (readonly) NSArray<NSLocale *> *availableLocales;
- (BOOL)checkValidityOfString:(NSString *)string locales:(NSArray<NSLocale *> *)locales allowlist:(id)allowlist error:(NSError **)error;
@end

static NSString *ids(NSArray<NSLocale *> *locales) {
  return [[locales valueForKey:@"localeIdentifier"] componentsJoinedByString:@" "];
}

int main(void) {
  @autoreleasepool {
    dlopen("/System/Library/PrivateFrameworks/Lexicon.framework/Lexicon", RTLD_NOW);

    LXLanguageIdentifier *identifier = [[NSClassFromString(@"LXLanguageIdentifier") alloc] init];
    printf("language identifier knows %lu locales\n\n", (unsigned long)identifier.availableLocales.count);

    // The result is a list of NSLocale: the detected language and its regional variants, with no scores.
    NSArray *samples = @[
      @[ @"English", @"The quick brown fox jumps over the lazy dog" ],
      @[ @"French", @"Le renard brun rapide saute par-dessus le chien paresseux" ],
      @[ @"Spanish", @"El rápido zorro marrón salta sobre el perro perezoso" ],
      @[ @"German", @"Der schnelle braune Fuchs springt über den faulen Hund" ],
      @[ @"Japanese", @"これは日本語の文章です" ],
    ];
    for (NSArray *s in samples) {
      NSError *error = nil;
      NSArray *ranked = [identifier detectLanguagesInString:s[1] error:&error];
      printf("%-9s -> %s\n", [s[0] UTF8String], ids(ranked).UTF8String);
    }

    // Word validity: is this string a correctly spelled word in at least one of the given locales?
    LXLexiconChecker *checker = [[NSClassFromString(@"LXLexiconChecker") alloc] init];
    printf("\nlexicon checker knows %lu locales\n\n", (unsigned long)checker.availableLocales.count);
    NSLocale *enUS = [NSLocale localeWithLocaleIdentifier:@"en-US"];
    NSLocale *enGB = [NSLocale localeWithLocaleIdentifier:@"en-GB"];
    NSLocale *frFR = [NSLocale localeWithLocaleIdentifier:@"fr-FR"];
    struct { const char *word; NSLocale *locale; } tests[] = {
      { "hello", enUS }, { "helo", enUS }, { "definately", enUS },
      { "colour", enUS }, { "colour", enGB },
      { "bonjour", frFR }, { "asdfgh", frFR },
    };
    for (size_t i = 0; i < sizeof tests / sizeof *tests; i++) {
      NSError *error = nil;
      BOOL ok = [checker checkValidityOfString:@(tests[i].word) locales:@[ tests[i].locale ] allowlist:nil error:&error];
      printf("%-11s %-6s %s\n", tests[i].word, tests[i].locale.localeIdentifier.UTF8String, ok ? "valid" : "invalid");
    }

    // The allowlist makes extra strings count as valid.
    NSError *error = nil;
    BOOL before = [checker checkValidityOfString:@"xqzvtw" locales:@[ enUS ] allowlist:nil error:&error];
    BOOL after = [checker checkValidityOfString:@"xqzvtw" locales:@[ enUS ] allowlist:@[ @"xqzvtw" ] error:&error];
    printf("\nxqzvtw      en-US  %s, with allowlist: %s\n", before ? "valid" : "invalid", after ? "valid" : "invalid");

    // An empty locale array is rejected with an error.
    error = nil;
    [checker checkValidityOfString:@"hello" locales:@[] allowlist:nil error:&error];
    printf("empty locales: %s\n", error.localizedDescription.UTF8String ?: "no error");
  }
  return 0;
}
