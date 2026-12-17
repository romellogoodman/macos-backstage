---
title: Find dates, addresses and tracking numbers in text
framework: DataDetectorsCore
blurb: The engine behind the underlined dates, phone numbers and parcel numbers in Mail and Messages. Hand it a string and get back typed matches with ranges and parsed parts.
area: system-services
tested: 27.2.1
status: works
sample: DataDetectorsCore/main.m
sideEffects: None.
---

DataDetectorsCore is what Mail, Messages and Safari use to underline things that look like data. The public `NSDataDetector` covers the same kind of text. This framework is the private layer underneath: it returns typed results (the sample saw `DateTime`, `FullAddress`, `PhoneNumber`, `HttpURL`, `Email`, `TrackingNumber`, `FlightInformation` and `Date`) and exposes the parsed pieces of each one.

## How it works

1. `dlopen` the framework, then `NSClassFromString(@"DDScannerService")`.
2. `+scanString:` takes an `NSString` and returns an `NSArray` of `DDScannerResult`. It is synchronous, and you don't need to create or configure anything.
3. Each result has `type` (a string such as `DateTime`), `matchedString`, and `range`. Call `range` on the result to map a match back to your text.
4. Ask a result for its parsed parts with the type-specific getters, which return `BOOL` and fill out-parameters: `getStreet:city:state:zip:country:`, `getTrackingNumber:carrier:`, `getFlightNumber:airline:`.
5. For dates, `dateFromReferenceDate:referenceTimezone:timezoneRef:allDayRef:` turns a match into an `NSDate`. "Tomorrow" needs a reference date to mean anything, so pass one.

## Calls worth knowing

| Call | What it does |
| --- | --- |
| `DDScannerService` `+scanString:` | Scan a string and return `DDScannerResult` objects |
| `DDScannerService` `+scanString:range:configuration:` | Scan part of a string with a `DDScannerServiceConfiguration` (not run here) |
| `DDScannerResult` `type`, `matchedString`, `range` | What was found and where |
| `DDScannerResult` `getStreet:city:state:zip:country:` | Split a `FullAddress` into its parts |
| `DDScannerResult` `getTrackingNumber:carrier:` | Parcel number and carrier name |
| `DDScannerResult` `getFlightNumber:airline:` | Flight number and airline code |
| `DDScannerResult` `dateFromReferenceDate:referenceTimezone:timezoneRef:allDayRef:` | Resolve a date or relative date to an `NSDate` |
| `DDScannerResult` `subResults` | Child results (described from its name, not run) |
| `DDScannerService` `scanString:range:configuration:completionBlock:` | Asynchronous variant (described from its name, not run) |

## Example output

The sample scans one fixed paragraph (a date with a time, a street address, a phone number, a link, an email address, a UPS-style tracking number, a flight and the word "tomorrow"). Dates are resolved against a fixed reference date of 2030-06-01 12:00 UTC in UTC, so the output never depends on the clock or the machine's time zone.

```
text: 235 characters
results: 8
  DateTime          <loc>+<len> "on December 25, 2030 at 3:30pm"
      resolves to 2030-12-25 15:30 UTC (all day: no)
  FullAddress       <loc>+<len> "1 Infinite Loop, Cupertino, CA 95014"
      street 1 Infinite Loop | city Cupertino | state CA | zip 95014
  PhoneNumber       <loc>+<len> "(415) 555-0134"
  HttpURL           <loc>+<len> "https://example.com/menu"
  Email             <loc>+<len> "sam@example.com"
  TrackingNumber    <loc>+<len> "1Z999AA10123456784"
      tracking number 1Z999AA10123456784, carrier UPS
  FlightInformation <loc>+<len> "UA 837"
      flight 837, airline UA
  Date              <loc>+<len> "tomorrow"
      resolves to 2030-06-02 12:00 UTC (all day: yes)
```

## Caveats

- Everything here is an Objective-C class with private selectors. Declare them yourself, as the sample does; the type encodings are in the framework data.
- The type names above are what this macOS version returned for this text. Other inputs may return other names, so don't assume the list is complete.
- Results depend on the system language and region. The sample was only run with English text.
- The C layer (`DDScannerCreate`, `DDScannerScanString`, `DDResultGetType` and friends) is also exported. The sample doesn't use it.
