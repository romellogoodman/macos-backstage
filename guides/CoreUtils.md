---
title: Pack objects into OPACK
framework: CoreUtils
blurb: A compact binary format for dictionaries, arrays, numbers, strings and data. Encode in one call, decode in one call, and see exactly which bytes you get.
area: system-services
tested: 27.2.1
status: works
sample: CoreUtils/main.m
sideEffects: None. The sample only encodes and decodes in memory.
---

CoreUtils is a grab bag of about a thousand C functions and a hundred classes: Bonjour browsing and advertising, an HTTP client and server, hashing and AEAD ciphers, pairing sessions, Wi-Fi helpers, printf-style formatting extensions and more. Names like `HTTPServerCreate`, `CryptoHashOneShot` and `BonjourBrowser_Create` are described from their names only; none of that was run.

What the sample tests is OPACK, a binary serialization format. It is compact (a small integer is one byte) and needs no schema. `OPACKEncoderCreateData` turns a Foundation object tree into `CFData`, and `OPACKDecodeBytes` or `OPACKDecodeData` turns it back.

## How it works

The signatures below worked in testing. They were worked out by trial, since the symbol data has no type information for C functions.

```c
typedef CFDataRef (*OPACKEncode)(CFTypeRef object, unsigned flags, int *status);
typedef CFTypeRef (*OPACKDecodeBytes)(const void *bytes, size_t length, unsigned flags, int *status);
typedef CFTypeRef (*OPACKDecodeData)(CFDataRef data, unsigned flags, int *status);
```

Pass `0` for `flags`. The sample treats the returns (`CFDataRef` from encode, the decoded `CFTypeRef` from decode) as owned by the caller and ran without a crash; no leak check was done. `*status` is `0` on success and a negative `OSStatus` on failure, with a `NULL` return. What other flag values do wasn't tried.

## What the bytes look like

Observed by encoding single values:

| Value | Bytes | Pattern |
| --- | --- | --- |
| `true`, `false`, `NSNull` | `01`, `02`, `04` | one tag byte |
| Integers 0 to 39 | `08` to `2f` | `0x08 + value` |
| `-1` | `07` | one byte |
| 40 | `30 28` | `30` + one signed byte |
| 256, -129 | `31 00 01`, `31 7f ff` | `31` + two bytes, little-endian |
| 70000 | `32 70 11 01 00` | `32` + four bytes, little-endian |
| 2^40 | `33` + 8 bytes | `33` + eight bytes, little-endian |
| `1.5` | `36 00 00 00 00 00 00 f8 3f` | `36` + a little-endian double |
| `"hello"` | `45 68 65 6c 6c 6f` | `0x40 + length`, then UTF-8 (up to 32 bytes) |
| 40-character string | `61 28 …` | `61` + one length byte, for 33 to 255 bytes |
| 300-character string | `62 2c 01 …` | `62` + two length bytes, little-endian |
| `[1, 2, 3]` | `d3 09 0a 0b` | `0xd0 + count`, then the elements |
| 20-element array | `df …  03` | `df`, the elements, then a `03` terminator |
| `{"a": 1}` | `e1 41 61 09` | `0xe0 + count`, then key, value, key, value |
| 2 bytes of data | `72 de ad` | `0x70 + length`, then raw bytes |
| 40 bytes of data | `91 28 …` | `91` + one length byte |
| a date | `06` + 8 bytes | a little-endian double: seconds since 2001-01-01 (an `NSDate`'s reference date) |
| a UUID | `05` + 16 bytes | 17 bytes in total |

Dictionary key order in the output isn't fixed, so compare decoded values and not bytes.

## Calls worth knowing

| Call | What it did |
| --- | --- |
| `OPACKEncoderCreateData` | Object to `CFData`. Fails with a negative status for an `NSURL`. |
| `OPACKDecodeBytes` | Bytes to a Foundation object tree. |
| `OPACKDecodeData` | Same, from a `CFData`. |
| `OPACKEstimateEncodedSize` | Predicted size. For `{"a": 1}` it said 4 and the real encoding was 4 bytes. |
| `OPACKEncoderCreateDataMutable`, `OPACKEncoderCreateDispatchData`, `OPACKDecodeBytesEx` | Described from their names. Not tried. |

## Example output

```
true                     -> 01 (status 0)
39                       -> 2f (status 0)
40                       -> 3028 (status 0)
1.5                      -> 36000000000000f83f (status 0)
"hello"                  -> 4568656c6c6f (status 0)
[1, 2, 3]                -> d3090a0b (status 0)
{"a": 1}                 -> e1416109 (status 0)
data de ad               -> 72dead (status 0)

message: 7 keys -> <n> bytes (status 0)
decoded with OPACKDecodeBytes equals original: yes (status 0)
uuid: 17 bytes, first byte 05, decodes to __NSCFType
decode garbage: NULL, status -6735
decode truncated string: NULL, status -6750
encode an NSURL: NULL, status -6735
```

## Caveats

- **Two status codes were seen**: `-6735` for bytes that don't decode and for an object type OPACK can't encode, and `-6750` for a truncated string. Their meanings are inferred from the situations above.
- **A UUID comes back as a `CFUUID`**, which isn't `isEqual:` to the `NSUUID` you encoded. Everything else in the round-trip test compared equal, including `NSNull`, nested dictionaries and `NSData`.
- **A dictionary with a non-string key encoded without error** (status 0). It wasn't decoded.
- **The format is undocumented.** The table above comes from encoding values and reading the bytes; the cases not in it (negative numbers below -129, for example) weren't mapped. Don't write a parser from this table without checking more cases.
