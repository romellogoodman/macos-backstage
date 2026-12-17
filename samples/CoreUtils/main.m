// Encode and decode OPACK, a compact binary serialization format, with CoreUtils.
// Build: clang -fobjc-arc -framework Foundation main.m -o opack && ./opack
#import <Foundation/Foundation.h>
#import <dlfcn.h>

// All four are plain C functions. The int* is an OSStatus out-parameter; the unsigned is a flags word (0 = defaults).
typedef CFDataRef (*OPACKEncode)(CFTypeRef object, unsigned flags, int *status);
typedef CFTypeRef (*OPACKDecodeBytes)(const void *bytes, size_t length, unsigned flags, int *status);
typedef CFTypeRef (*OPACKDecodeData)(CFDataRef data, unsigned flags, int *status);
typedef size_t (*OPACKEstimate)(CFTypeRef object, unsigned flags, int *status);

static NSString *hex(NSData *data) {
  NSMutableString *s = [NSMutableString string];
  const unsigned char *p = data.bytes;
  for (NSUInteger i = 0; i < data.length; i++) [s appendFormat:@"%02x", p[i]];
  return s;
}

int main(void) {
  @autoreleasepool {
    void *h = dlopen("/System/Library/PrivateFrameworks/CoreUtils.framework/CoreUtils", RTLD_NOW);
    OPACKEncode encode = dlsym(h, "OPACKEncoderCreateData");
    OPACKDecodeBytes decodeBytes = dlsym(h, "OPACKDecodeBytes");
    OPACKDecodeData decodeData = dlsym(h, "OPACKDecodeData");
    OPACKEstimate estimate = dlsym(h, "OPACKEstimateEncodedSize");

    // 1. Encode single values and show the bytes. The format is deterministic, so these never change between Macs.
    NSString *longString = [@"" stringByPaddingToLength:40 withString:@"a" startingAtIndex:0];
    NSArray *values = @[
      @[ @"true", @YES ], @[ @"false", @NO ], @[ @"null", [NSNull null] ],
      @[ @"0", @0 ], @[ @"39", @39 ], @[ @"40", @40 ], @[ @"-1", @(-1) ], @[ @"256", @256 ], @[ @"-129", @(-129) ],
      @[ @"1.5", @1.5 ], @[ @"\"\"", @"" ], @[ @"\"hello\"", @"hello" ],
      @[ @"\"a\" x 40", longString ],
      @[ @"[1, 2, 3]", @[ @1, @2, @3 ] ], @[ @"{\"a\": 1}", @{ @"a": @1 } ],
      @[ @"data de ad", [NSData dataWithBytes:"\xde\xad" length:2] ],
      @[ @"date 1000s after 2001", [NSDate dateWithTimeIntervalSinceReferenceDate:1000] ],
    ];
    for (NSArray *v in values) {
      int status = -1;
      NSData *bytes = (__bridge_transfer NSData *)encode((__bridge CFTypeRef)v[1], 0, &status);
      printf("%-24s -> %s (status %d)\n", [v[0] UTF8String], hex(bytes).UTF8String, status);
    }

    // 2. Round trip a mixed dictionary. Dictionary key order in the bytes isn't specified, so compare decoded values.
    NSDictionary *message = @{
      @"name": @"backstage", @"count": @42, @"ratio": @3.5, @"enabled": @YES,
      @"tags": @[ @1, @"two", @3 ], @"blob": [NSData dataWithBytes:"\x01\x02\x03" length:3],
      @"nested": @{ @"inner": @[ @YES, [NSNull null] ] },
    };
    int status = -1;
    NSData *encoded = (__bridge_transfer NSData *)encode((__bridge CFTypeRef)message, 0, &status);
    printf("\nmessage: %lu keys -> %lu bytes (status %d)\n", (unsigned long)message.count, (unsigned long)encoded.length, status);
    id back = (__bridge_transfer id)decodeBytes(encoded.bytes, encoded.length, 0, &status);
    printf("decoded with OPACKDecodeBytes equals original: %s (status %d)\n", [back isEqual:message] ? "yes" : "no", status);
    back = (__bridge_transfer id)decodeData((__bridge CFDataRef)encoded, 0, &status);
    printf("decoded with OPACKDecodeData equals original: %s (status %d)\n", [back isEqual:message] ? "yes" : "no", status);

    // 3. A UUID takes 17 bytes (tag + 16) and comes back as a CFUUID, not an NSUUID, so == fails.
    NSData *uuidBytes = (__bridge_transfer NSData *)encode((__bridge CFTypeRef)[NSUUID UUID], 0, &status);
    id uuidBack = (__bridge_transfer id)decodeBytes(uuidBytes.bytes, uuidBytes.length, 0, &status);
    printf("uuid: %lu bytes, first byte %02x, decodes to %s\n", (unsigned long)uuidBytes.length,
           ((const unsigned char *)uuidBytes.bytes)[0], NSStringFromClass([uuidBack class]).UTF8String);

    // 4. Estimated size for an object vs the real thing.
    NSDictionary *small = @{ @"a": @1 };
    NSData *smallBytes = (__bridge_transfer NSData *)encode((__bridge CFTypeRef)small, 0, &status);
    printf("estimate for {\"a\": 1}: %zu, actual: %lu\n", estimate((__bridge CFTypeRef)small, 0, &status), (unsigned long)smallBytes.length);

    // 5. Failures return NULL with a non-zero status.
    unsigned char garbage[] = { 0xff, 0xff, 0x00 };
    status = 0;
    CFTypeRef r = decodeBytes(garbage, sizeof garbage, 0, &status);
    printf("\ndecode garbage: %s, status %d\n", r ? "object" : "NULL", status);
    unsigned char truncated[] = { 0x45, 0x61 };   // a 5-character string with only 1 character present
    status = 0;
    r = decodeBytes(truncated, sizeof truncated, 0, &status);
    printf("decode truncated string: %s, status %d\n", r ? "object" : "NULL", status);
    status = 0;
    CFDataRef d = encode((__bridge CFTypeRef)[NSURL URLWithString:@"http://example.com"], 0, &status);
    printf("encode an NSURL: %s, status %d\n", d ? "data" : "NULL", status);
  }
  return 0;
}
