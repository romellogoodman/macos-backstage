// Search emoji by keyword, the way the Character Viewer does, with EmojiFoundation.
// Build: clang -fobjc-arc -framework Foundation main.m -o emoji && ./emoji
#import <Foundation/Foundation.h>
#import <dlfcn.h>

@interface EMFEmojiSearchEngine : NSObject
- (instancetype)initWithLocale:(NSLocale *)locale;
- (NSArray *)performStringQuery:(NSString *)query;
@end

int main(void) {
  @autoreleasepool {
    dlopen("/System/Library/PrivateFrameworks/EmojiFoundation.framework/EmojiFoundation", RTLD_NOW);
    EMFEmojiSearchEngine *engine = [[NSClassFromString(@"EMFEmojiSearchEngine") alloc] initWithLocale:[NSLocale localeWithLocaleIdentifier:@"en_US"]];
    for (NSString *query in @[ @"pizza", @"celebrate", @"cat", @"rain" ]) {
      NSArray *results = [engine performStringQuery:query];
      NSMutableString *line = [NSMutableString string];
      for (id r in [results subarrayWithRange:NSMakeRange(0, MIN(10, results.count))]) {
        [line appendString:[r respondsToSelector:@selector(string)] ? [r performSelector:@selector(string)] : [r description]];
      }
      printf("%-10s %s\n", query.UTF8String, line.UTF8String);
    }
  }
  return 0;
}
