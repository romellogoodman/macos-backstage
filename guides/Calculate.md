---
title: Evaluate math like Spotlight does
framework: Calculate
blurb: The expression engine behind Spotlight and the Calculator app, as one C call.
area: system-services
tested: 27.2.1
status: works
sample: Calculate/main.swift
sideEffects: None.
---

Type `sqrt(2)*10` into Spotlight and the answer comes from Calculate. The old C entry point still works: give it a string and you get a formatted answer back. It's a quick way to add a calculator field to a launcher or command-line tool without writing a parser.

## How it works

`CalculatePerformExpression(expression, significantDigits, flags, answerBuffer)` returns `1` on success and writes the result as a C string into a buffer you provide (256 bytes is plenty). It understands `pi`, `e`, `sqrt`, trig functions, `^` and parentheses.

## Example output

```
2+2 = 4 (ok 1)
sqrt(2)*10 = 14.1421356237 (ok 1)
2^64 = 1.844674407e+19 (ok 1)
sin(pi/2) = 1 (ok 1)
(1+2)*3/4 = 2.25 (ok 1)
```

## Going further

The framework is mostly Swift now. Types such as `Calculate.CalculateExpression` and keys such as `CalculateKeyAllowUnits` and `CalculateKeyAllowCurrencyConversions` point to the newer API, which handles unit and currency conversion, as in Spotlight's "10 km in miles". That API isn't covered here because it hasn't been tested.
