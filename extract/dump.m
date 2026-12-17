// dump.m — load one framework and print its Objective-C surface as JSON.
// Usage: dump <path-to-framework-binary>
// Runs in its own process per framework so a crashing initializer only loses that one.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <dlfcn.h>

static NSArray *methods(Class cls) {
  unsigned int n = 0;
  Method *list = class_copyMethodList(cls, &n);
  NSMutableArray *out = [NSMutableArray arrayWithCapacity:n];
  for (unsigned int i = 0; i < n; i++) {
    const char *types = method_getTypeEncoding(list[i]);
    [out addObject:@[ NSStringFromSelector(method_getName(list[i])), types ? @(types) : @"" ]];
  }
  free(list);
  [out sortUsingComparator:^NSComparisonResult(NSArray *a, NSArray *b) { return [a[0] compare:b[0]]; }];
  return out;
}

static NSArray *properties(Class cls) {
  unsigned int n = 0;
  objc_property_t *list = class_copyPropertyList(cls, &n);
  NSMutableArray *out = [NSMutableArray arrayWithCapacity:n];
  for (unsigned int i = 0; i < n; i++) {
    const char *attrs = property_getAttributes(list[i]);
    [out addObject:@[ @(property_getName(list[i])), attrs ? @(attrs) : @"" ]];
  }
  free(list);
  [out sortUsingComparator:^NSComparisonResult(NSArray *a, NSArray *b) { return [a[0] compare:b[0]]; }];
  return out;
}

static NSArray *protocolsOf(Class cls) {
  unsigned int n = 0;
  Protocol * __unsafe_unretained *list = class_copyProtocolList(cls, &n);
  NSMutableArray *out = [NSMutableArray arrayWithCapacity:n];
  for (unsigned int i = 0; i < n; i++) [out addObject:@(protocol_getName(list[i]))];
  free(list);
  return out;
}

int main(int argc, const char **argv) {
  @autoreleasepool {
    if (argc < 2) return 2;
    void *h = dlopen(argv[1], RTLD_LAZY | RTLD_LOCAL);
    if (!h) {
      fprintf(stderr, "dlopen failed: %s\n", dlerror());
      return 1;
    }
    // The runtime names images by their real path (Versions/A/...), so match on that.
    NSString *want = [@(argv[1]) stringByResolvingSymlinksInPath];
    NSString *fwName = [[want lastPathComponent] stringByAppendingString:@".framework/"];
    unsigned int nImages = 0, count = 0;
    const char **images = objc_copyImageNames(&nImages);
    const char **names = NULL;
    for (unsigned int i = 0; i < nImages; i++) {
      NSString *img = @(images[i]);
      if ([img isEqualToString:want] || ([img containsString:fwName] && [img.lastPathComponent isEqualToString:want.lastPathComponent])) {
        names = objc_copyClassNamesForImage(images[i], &count);
        break;
      }
    }
    free(images);
    NSMutableArray *classes = [NSMutableArray array];
    for (unsigned int i = 0; i < count; i++) {
      Class cls = objc_getClass(names[i]);
      if (!cls) continue;
      Class sup = class_getSuperclass(cls);
      [classes addObject:@{
        @"name" : @(names[i]),
        @"super" : sup ? @(class_getName(sup)) : [NSNull null],
        @"protocols" : protocolsOf(cls),
        @"properties" : properties(cls),
        @"instanceMethods" : methods(cls),
        @"classMethods" : methods(object_getClass(cls)),
      }];
    }
    free(names);
    [classes sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) { return [a[@"name"] compare:b[@"name"]]; }];
    NSData *json = [NSJSONSerialization dataWithJSONObject:@{ @"classes" : classes } options:0 error:nil];
    fwrite(json.bytes, 1, json.length, stdout);
  }
  return 0;
}
