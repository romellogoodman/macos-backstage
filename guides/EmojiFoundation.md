---
title: Search emoji by keyword
framework: EmojiFoundation
blurb: Type "celebrate", get 🎉🥳👏. The search behind the Character Viewer, in two lines.
area: input-accessibility
tested: 27.2.1
status: works
sample: EmojiFoundation/main.m
sideEffects: None. The sample searches without recording usage, which only the didUseEmoji… methods do.
---

EmojiFoundation sits on top of [CoreEmoji](/frameworks/CoreEmoji/). It adds search with stemming and autocomplete, recently used emoji and usage tracking. `EMFEmojiSearchEngine` is the class to use.

## How it works

```objc
EMFEmojiSearchEngine *engine = [[EMFEmojiSearchEngine alloc] initWithLocale:[NSLocale localeWithLocaleIdentifier:@"en_US"]];
NSArray *results = [engine performStringQuery:@"pizza"];
```

Each result is an emoji token object. Its `string` property is the emoji itself.

## Example output

```
pizza      🍕
celebrate  🎉🥳👏🎊🙌🍾
cat        🐱🐈🐈‍⬛😹😻🙀😿😽😸😺
rain       💧☔️🌂🌧️⛈️🌦️🌈🦄🏳️‍🌈
```

## Caveats

Results follow the system's emoji keywords for the locale, so other languages return different, and sometimes fewer, matches. `EMFEmojiSearchEngine.isLocaleSupported:` tells you whether a locale has search data.
