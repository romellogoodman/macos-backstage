// Parse and evaluate LaTeX math with CoreHandwriting's CHLatexParser, and classify text by script with CHTextScriptUtilities.
// Build: clang -fobjc-arc -framework Foundation main.m -o handwriting && ./handwriting
#import <Foundation/Foundation.h>
#import <dlfcn.h>

#define FRAMEWORK "/System/Library/PrivateFrameworks/CoreHandwriting.framework"

@interface CHGrammar : NSObject
- (instancetype)initWithFile:(NSString *)path;
@end

@interface CHParseTree : NSObject
@property (readonly) NSNumber *evaluation;               // the value, nil if the expression has variables
@property (readonly) NSString *latexRepresentation;      // the expression re-printed as LaTeX
@property (readonly) NSString *functionRepresentation;   // "pow(x,2)+1" style, only set when there are variables
- (NSNumber *)evaluationWithVariables:(NSDictionary *)variables;
@end

@interface CHLatexParser : NSObject
- (instancetype)initWithGrammar:(CHGrammar *)grammar parseNormalizedLatex:(BOOL)normalized;
- (NSArray<CHParseTree *> *)parseLatex:(NSString *)latex;
@end

@interface CHTextScriptUtilities : NSObject
+ (NSDictionary *)scriptHistogramForString:(NSString *)string;
+ (int)singleScriptCodeForString:(NSString *)string;
+ (NSString *)detectDominantLanguageForString:(NSString *)string withConfidenceThreshold:(double)threshold;
+ (BOOL)isCharacterEmoji:(NSString *)character;
@end

int main(void) {
  @autoreleasepool {
    dlopen(FRAMEWORK "/CoreHandwriting", RTLD_NOW);

    // The grammar ships as a text file next to the framework. Without it the parser returns no trees.
    CHGrammar *grammar = [[NSClassFromString(@"CHGrammar") alloc] initWithFile:@FRAMEWORK "/Resources/latex_grammar.txt"];
    // YES = the input is "normalized" LaTeX: every token separated by a space.
    CHLatexParser *parser = [[NSClassFromString(@"CHLatexParser") alloc] initWithGrammar:grammar parseNormalizedLatex:YES];

    NSArray *expressions = @[
      @"1 + 2", @"2 + 3 \\times 4", @"( 1 + 2 ) \\times 3", @"10 - 4", @"7 \\div 2",
      @"\\frac { 1 } { 4 } + \\frac { 1 } { 4 }", @"\\sqrt { 16 }", @"2 ^ { 10 }", @"3 . 5 + 1",
    ];
    for (NSString *latex in expressions) {
      NSArray<CHParseTree *> *trees = [parser parseLatex:latex];
      CHParseTree *tree = trees.firstObject;
      printf("%-40s = %-6s as %s\n", latex.UTF8String, (tree.evaluation.description ?: @"(no result)").UTF8String,
             (tree.latexRepresentation ?: @"").UTF8String);
    }

    // With variables the tree has no number, but it can be evaluated for given values.
    CHParseTree *withX = [parser parseLatex:@"x ^ { 2 } + 1"].firstObject;
    printf("\nx ^ { 2 } + 1: evaluation=%s function=%s, x=3 gives %s\n",
           (withX.evaluation.description ?: @"nil").UTF8String, withX.functionRepresentation.UTF8String,
           [withX evaluationWithVariables:@{ @"x": @3 }].description.UTF8String);

    // An incomplete expression yields no trees.
    printf("\"1 +\" parses to %lu trees\n", (unsigned long)[parser parseLatex:@"1 +"].count);

    // Script detection: counts of characters per ISO 15924 script code (Zyyy = common, e.g. spaces and digits).
    printf("\n");
    Class scripts = NSClassFromString(@"CHTextScriptUtilities");
    NSArray *texts = @[ @"hello", @"Bonjour tout le monde", @"こんにちは", @"привет", @"مرحبا", @"hello мир" ];
    for (NSString *text in texts) {
      NSDictionary *histogram = [(id)scripts scriptHistogramForString:text];
      NSMutableArray *parts = [NSMutableArray array];
      for (NSString *script in [histogram.allKeys sortedArrayUsingSelector:@selector(compare:)])
        [parts addObject:[NSString stringWithFormat:@"%@=%@", script, histogram[script]]];
      printf("%-22s %-20s single script code %d\n", text.UTF8String, [parts componentsJoinedByString:@" "].UTF8String,
             [(id)scripts singleScriptCodeForString:text]);
    }
    printf("emoji: %s\n", [(id)scripts isCharacterEmoji:@"😀"] ? "yes" : "no");
  }
  return 0;
}
