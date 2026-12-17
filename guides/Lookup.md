---
title: What Look Up would pick as the term
framework: Lookup
blurb: Given a string and a position, find the word or phrase Look Up would define there. Names and places come back whole.
area: input-accessibility
tested: 27.2.1
status: works
sample: Lookup/main.m
sideEffects: None. The sample only analyses strings; it shows no window and makes no request.
---

Look Up is the "define this word" popover from Control-Command-D and the three-finger tap. The Lookup framework builds it. Most of the framework is UI (`LUPresenter`, `LULookupRemoteViewController`), but one class method is pure text analysis and works on its own: given a string and a place in it, it returns the range Look Up would treat as the term.

## How it works

```objc
NSDictionary *options = nil;
NSRange term = [LULookupDefinitionModule tokenRangeForString:text
                                                       range:NSMakeRange(index, 0)
                                                     options:&options];
```

Pass a zero-length range for a click position, or a real range for a selection. You get back the range of the term. In the run below, `options` came back as an empty dictionary every time.

What it returned for this sentence:

> Tim Cook visited San Francisco on 12 March 2025, then flew to New York. Visit the Golden Gate Bridge and don't stop.

| A point inside | Term returned |
| --- | --- |
| `Cook` | `Tim Cook` |
| `Francisco` | `San Francisco` |
| `March` | `March` (not `12 March 2025`) |
| `flew` | `flew` |
| `York` | `New York` |
| `Gate` | `Golden Gate Bridge` |
| `don't` | `don't` |

So multi-word names of people, places and landmarks come back as a single term, plain words come back as a word, and a contraction keeps its apostrophe. Dates were not joined. A selection that already exists (`visited San`) comes back unchanged. Which phrases get joined most likely depends on the language model on your Mac, so the sample treats the name cases as warnings, not failures.

Languages without spaces are segmented. For `東京タワーに行きました`, a point at character 0 gave `東京` and at character 4 gave `タワー`. At character 8 it gave `まし`, which is not a word boundary you'd choose, so don't rely on Japanese verb endings.

## Calls worth knowing

| Call | What it does |
| --- | --- |
| `+tokenRangeForString:range:options:` on `LULookupDefinitionModule` | Range of the term at a point or selection (tested) |
| `+showDefinitionForTerm:atLocation:options:` on `LULookupDefinitionModule` | Show the definition popover; described from its name, **not run** (it would open a window) |
| `+hideDefinition` on `LULookupDefinitionModule` | Hide it; not run |
| `LUCanConnectToService` | Described from its name; not run |
| `LUTermOptionKeyLanguage`, `LUTermOptionKeySearchDomain` | Option-dictionary keys for the definition calls; not run |
| `+sharedExtractor` on `LUExtractor` | Described from its name (it has `-focusTermAndLocation:options:`); not run |

## Example output

```
text: Tim Cook visited San Francisco on 12 March 2025, ...

point in   -> term
Cook       -> "Tim Cook"
Francisco  -> "San Francisco"
March      -> "March"
flew       -> "flew"
York       -> "New York"
Gate       -> "Golden Gate Bridge"
don't      -> "don't"

selection "visited San" -> "visited San"

Japanese, probes at characters 0 and 4:
  [0] -> "<word>"
  [4] -> "<word>"
```

## Caveats

- **Keep the range inside the string.** An index past the end of the text made the framework log `Unhandled exception 'NSInternalInconsistencyException' caught in +[LULookupDefinitionModule tokenRangeForString:range:options:]` and return a zero-length range at that index. The process carried on, but the sample avoids it.
- An empty string with a zero range returned a zero range without complaint.
- This returns where the term is, not what it means. For definitions use the public DictionaryServices API.
