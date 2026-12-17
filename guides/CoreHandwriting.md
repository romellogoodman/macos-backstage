---
title: Evaluate LaTeX math
framework: CoreHandwriting
blurb: The parser behind handwritten math in Notes. Give it LaTeX like "\frac { 1 } { 4 } + 3" and get a number back, or a function you can evaluate for any x.
area: input-accessibility
tested: 27.2.1
status: works
sample: CoreHandwriting/main.m
sideEffects: None. The sample only reads the grammar file inside the framework.
---

CoreHandwriting is the engine for Scribble and handwritten math: stroke grouping, text recognition, handwriting synthesis, and a stack of post-processing steps. Most of that needs strokes and CoreML models. One piece works on plain strings: `CHLatexParser` turns LaTeX into a parse tree (`CHLatexParseTree`) that can evaluate itself. A small helper class, `CHTextScriptUtilities`, tells you which writing systems a string uses.

## How it works

1. Load the grammar with `CHGrammar`'s `initWithFile:`. The grammar is a text file inside the framework: `/System/Library/PrivateFrameworks/CoreHandwriting.framework/Resources/latex_grammar.txt`. An empty `[[CHGrammar alloc] init]` loads without error, but the parser built on it returned no trees for any expression in the one try made (with `parseNormalizedLatex:` set to `NO`).
2. Create `CHLatexParser` with `initWithGrammar:parseNormalizedLatex:` and pass `YES`.
3. Call `parseLatex:`. It returns an array of parse trees, empty if the input doesn't parse.
4. Read `evaluation` (an `NSNumber`), `latexRepresentation` (the expression re-printed) or `functionRepresentation`.

```objc
CHGrammar *grammar = [[NSClassFromString(@"CHGrammar") alloc]
    initWithFile:@"/System/Library/PrivateFrameworks/CoreHandwriting.framework/Resources/latex_grammar.txt"];
CHLatexParser *parser = [[NSClassFromString(@"CHLatexParser") alloc]
    initWithGrammar:grammar parseNormalizedLatex:YES];
CHParseTree *tree = [parser parseLatex:@"\\frac { 1 } { 4 } + \\frac { 1 } { 4 }"].firstObject;
NSLog(@"%@", tree.evaluation);   // 0.5
```

**The input must be normalized: every token separated by a space** (`2 ^ { 10 }`, not `2^{10}`). With `parseNormalizedLatex:YES`, the unspaced `1+2` and `2\times 3+4` returned no trees. With `NO`, even `1 + 2` returned none in the tries made here, so the sample uses `YES`.

With a variable in the expression (`x ^ { 2 } + 1`), `evaluation` is `nil`, `functionRepresentation` is `pow(x,2)+1`, and `evaluationWithVariables:` with `@{ @"x": @3 }` returned `10`.

## Calls worth knowing

| Call | What it did |
| --- | --- |
| `-[CHLatexParser parseLatex:]` | Array of `CHLatexParseTree`. Empty for an incomplete expression like `1 +`. |
| `-[CHLatexParser parseLatex:outCorrectedLatex:]` | Same, and hands back the input as the parser read it. `3 . 5 + 1` came back as `3.5 + 1`, and `1 2 + 3` as `12 + 3`. |
| `-[CHLatexParseTree evaluation]` | `NSNumber`, or `nil` when the expression has variables. |
| `-[CHLatexParseTree evaluationWithVariables:]` | `NSNumber` for a dictionary of variable values. |
| `-[CHLatexParseTree latexRepresentation]` | The expression as LaTeX with the spacing tidied: `\frac{1}{4}`, `2^{10}`. |
| `-[CHLatexParseTree functionRepresentation]` | Function-call style, only set for expressions with variables. |
| `+[CHTextScriptUtilities scriptHistogramForString:]` | Dictionary of ISO 15924 script code → character count. |
| `+[CHTextScriptUtilities singleScriptCodeForString:]` | One script code, or `-1` if the string mixes scripts. |
| `+[CHTextScriptUtilities isCharacterEmoji:]` | `YES` for 😀. |
| `+[CHTextScriptUtilities detectDominantLanguageForString:withConfidenceThreshold:]` | A language code, or `nil`. It returned `fr` for a French sentence, `ja` for Japanese, but `bg` for a Russian word and `nil` for the single word `hello`, so don't rely on it. |

## Example output

```
1 + 2                                    = 3      as 1 + 2
2 + 3 \times 4                           = 14     as 2 + 3 \times 4
( 1 + 2 ) \times 3                       = 9      as (1 + 2) \times 3
10 - 4                                   = 6      as 10 - 4
7 \div 2                                 = 3.5    as 7 \div 2
\frac { 1 } { 4 } + \frac { 1 } { 4 }    = 0.5    as \frac{1}{4} + \frac{1}{4}
\sqrt { 16 }                             = 4      as \sqrt{16}
2 ^ { 10 }                               = 1024   as 2^{10}
3 . 5 + 1                                = 4.5    as 3.5 + 1

x ^ { 2 } + 1: evaluation=nil function=pow(x,2)+1, x=3 gives 10
"1 +" parses to 0 trees

hello                  Latn=5               single script code 25
Bonjour tout le monde  Latn=18 Zyyy=3       single script code 25
こんにちは        Hira=5               single script code 20
привет           Cyrl=6               single script code 8
مرحبا             Arab=5               single script code 2
hello мир           Cyrl=3 Latn=5 Zyyy=1 single script code -1
emoji: yes
```

`Zyyy` is the "common" script: spaces and digits count there. The numeric codes matched ICU's script numbers in these cases (Latin 25, Hiragana 20, Cyrillic 8, Arabic 2).

## Caveats

- **Only what's in the table was run.** The grammar may accept more than the sample shows, but nothing beyond it was tried. `latex_grammar.txt` is plain text, so read what it accepts before you trust the parser with anything else.
- **Evaluation follows operator precedence** (`2 + 3 \times 4` gave 14) and parentheses (`( 1 + 2 ) \times 3` gave 9).
- **This isn't the handwriting recognizer.** `CHMathRecognizer`, `CHRecognizer` and the `CHRemote…` classes work on strokes and models and weren't tried.
- **The grammar path is inside the system framework.** If a future macOS moves the file, `initWithFile:` gets a bad path and you'll see no trees.
