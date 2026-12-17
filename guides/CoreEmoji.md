---
title: Name every emoji in a string
framework: CoreEmoji
blurb: Emoji detection, names, skin-tone variants and search tokens, in plain C.
area: input-accessibility
tested: 27.2.1
status: works
sample: CoreEmoji/main.swift
sideEffects: None.
---

CoreEmoji is the low-level emoji database. It answers "is this an emoji?", "what is it called?" and "what are its skin-tone variants?". [EmojiFoundation](/frameworks/EmojiFoundation/) builds keyword search on top of it.

## How it works

1. `CEMCreateEmojiLocaleData("en")` loads the names for a language.
2. `CEMEmojiTokenCreateWithString(string, localeData)` turns one emoji into a token.
3. `CEMEmojiTokenCopyName(token, NULL)` returns its name.

Simpler checks need no token: `CEMStringContainsEmoji` and `CEMStringIsSingleEmoji` take a `CFString` and return a `Bool`.

## Example output

```
contains emoji: true
 🚀  ROCKET
 🎉  PARTY POPPER
 🍕  SLICE OF PIZZA
```

## Caveats

The names come back in Unicode's style, in capitals. Some functions with promising names, such as `CEMCreateStringByTranslatingEmojiCharactersToNameInString` and `CEMEnumerateEmojiTokensInStringWithBlock`, didn't behave as expected in testing: the first returned the string unchanged, and the second crashed with the block signature tried here.
