---
title: Name the language, check the spelling
framework: Lexicon
blurb: On-device language identification and a per-locale word checker. Hand it a sentence or a single word and get an answer without a network call.
area: input-accessibility
tested: 27.2.1
status: works
sample: Lexicon/main.m
sideEffects: None. The sample only reads.
---

Lexicon is the word-list engine behind the keyboard's autocorrect and predictions. Most of it is a large C API for building and querying lexicons (`LXLexiconCreateMutable`, `LXAnalyzerCreate`, `LXLemmatizerCreateFromFile` and about 140 other functions). Those take arguments this guide didn't work out. Two Objective-C classes are much easier to use, and they are what the sample covers:

- `LXLanguageIdentifier` guesses which language a string is written in.
- `LXLexiconChecker` says whether a string is a valid word in the locales you give it.

Both are plain `init` objects. Neither needs a setup call.

## How it works

```objc
LXLanguageIdentifier *identifier = [[NSClassFromString(@"LXLanguageIdentifier") alloc] init];
NSArray<NSLocale *> *locales = [identifier detectLanguagesInString:@"Le renard brun rapide" error:&error];

LXLexiconChecker *checker = [[NSClassFromString(@"LXLexiconChecker") alloc] init];
BOOL ok = [checker checkValidityOfString:@"colour"
                                 locales:@[ [NSLocale localeWithLocaleIdentifier:@"en-GB"] ]
                               allowlist:nil
                                   error:&error];
```

`detectLanguagesInString:error:` returns `NSLocale` objects, not scores. For a French sentence the list was `fr fr-CA fr-FR`: the bare language first, then regional variants. English returned ten entries (`en`, then regional variants such as `en-GB` and `en-US`, and some surprising ones such as `en-JP`), so treat the list as "the language and its relatives" and take the first entry as the answer.

`checkValidityOfString:locales:allowlist:error:` returns a `BOOL`. It is locale-aware: `colour` was invalid in `en-US` and valid in `en-GB`. A misspelling (`helo`, `definately`) and a keyboard-mash string (`asdfgh`) were invalid. Each of `LXLanguageIdentifier` and `LXLexiconChecker` has an `availableLocales` property listing the locales it can serve (33 entries each in the test run).

## Calls worth knowing

| Call | What it did |
| --- | --- |
| `-[LXLanguageIdentifier detectLanguagesInString:error:]` | Locales for the detected language. Empty array when it can't tell. |
| `-[LXLanguageIdentifier availableLocales]` | The locales the identifier covers. |
| `-[LXLexiconChecker checkValidityOfString:locales:allowlist:error:]` | `YES` if the string is a valid word in one of the locales. |
| `-[LXLexiconChecker availableLocales]` | The locales the checker covers. |
| `-[LXLanguageIdentifier detectLanguagesInString:constraints:error:]` | Described from its name: the same, restricted by some constraint. The constraint type wasn't tried. |
| `-[LXLexiconChecker initWithOptions:]` | Described from its name. Not tried. |

## Example output

```
language identifier knows <n> locales

English   -> en <regional variants…>
French    -> fr fr-CA fr-FR
Spanish   -> es-MX es-419 es-ES
German    -> de
Japanese  -> ja

lexicon checker knows <n> locales

hello       en-US  valid
helo        en-US  invalid
definately  en-US  invalid
colour      en-US  invalid
colour      en-GB  valid
bonjour     fr-FR  valid
asdfgh      fr-FR  invalid

xqzvtw      en-US  invalid, with allowlist: valid
empty locales: locales must be an array of NSLocale objects.
```

## Caveats

- **Coverage is limited.** A Russian sentence came back as an empty array, and Russian isn't in `availableLocales`. Check that list before relying on a language.
- **Spanish isn't `es` first.** The Spanish sentence returned `es-MX es-419 es-ES`, so compare language codes by prefix rather than by exact match.
- **The locales array must contain `NSLocale` objects and must not be empty.** An empty array returns `NO` with the error `locales must be an array of NSLocale objects.`
- **`allowlist` accepted an `NSArray` of strings.** A word in it was reported valid. An `NSSet` containing the word also worked in a separate try, but the sample doesn't use one.
- **A valid word isn't proof of the language.** `bonjour` is also valid in `en-US`, so loanwords pass in several locales.
- Both classes are described only from their symbol names and the behaviour above. Nothing here is documented by Apple, and the data behind them can change with system updates.
