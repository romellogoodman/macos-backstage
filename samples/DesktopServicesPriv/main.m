// Look at Finder's own model of files and tags with DesktopServicesPriv: FINode (how Finder sees a path) and FITag
// (a Finder tag). Creates and deletes a small scratch folder under /private/tmp; touches nothing else.
// Build: clang -fobjc-arc -framework Foundation main.m -o finder && ./finder
#import <Foundation/Foundation.h>
#import <sys/xattr.h>
#import <dlfcn.h>

@interface NSObject (DesktopServicesPrivPrivate)
// FINode
+ (id)fiNodeFromURL:(NSURL *)url;
- (NSString *)displayName;
- (NSString *)typeIdentifier;
- (BOOL)isFolder;
- (BOOL)isPackage;
- (BOOL)isValid;
- (id)fiTags;
// FITag
- (id)initWithName:(NSString *)name color:(short)color;
+ (id)tagFromDictionary:(NSDictionary *)dictionary;
- (NSDictionary *)toDictionary;
- (NSDictionary *)cloudDictionary;
- (BOOL)isEqualToTag:(id)other;
@end

static void describeNode(NSString *label, NSString *path) {
  id node = [NSClassFromString(@"FINode") fiNodeFromURL:[NSURL fileURLWithPath:path]];
  if (!node) { printf("%-9s no node\n", label.UTF8String); return; }
  printf("%-9s displayName=%s type=%s folder=%s package=%s valid=%s\n", label.UTF8String, [node displayName].UTF8String,
         [node typeIdentifier].UTF8String, [node isFolder] ? "yes" : "no", [node isPackage] ? "yes" : "no", [node isValid] ? "yes" : "no");
}

int main(void) {
  @autoreleasepool {
    setvbuf(stdout, NULL, _IONBF, 0);
    if (!dlopen("/System/Library/PrivateFrameworks/DesktopServicesPriv.framework/DesktopServicesPriv", RTLD_NOW)) { printf("could not load DesktopServicesPriv\n"); return 1; }

    // 1. FINode: Finder's view of a path. Names a Finder window would show, not the on-disk names.
    NSFileManager *fm = [NSFileManager defaultManager];
    char tmpl[] = "/private/tmp/backstage-finder-XXXXXX";
    NSString *dir = [NSString stringWithUTF8String:mkdtemp(tmpl)];
    NSString *file = [dir stringByAppendingPathComponent:@"note.txt"];
    NSString *folder = [dir stringByAppendingPathComponent:@"folder"];
    [@"hello" writeToFile:file atomically:NO encoding:NSUTF8StringEncoding error:nil];
    [fm createDirectoryAtPath:folder withIntermediateDirectories:NO attributes:nil error:nil];
    describeNode(@"file", file);
    describeNode(@"folder", folder);
    describeNode(@"package", @"/System/Applications/Calculator.app");

    // Tags live in an extended attribute. Write one on the scratch file, then ask FINode for it.
    NSData *plist = [NSPropertyListSerialization dataWithPropertyList:@[@"Red\n6"] format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
    int rc = setxattr(file.UTF8String, "com.apple.metadata:_kMDItemUserTags", plist.bytes, plist.length, 0, 0);
    id node = [NSClassFromString(@"FINode") fiNodeFromURL:[NSURL fileURLWithPath:file]];
    printf("tag xattr written: %s, -fiTags returns: %s\n", rc == 0 ? "yes" : "no", [node fiTags] ? "an object" : "nil");
    [fm removeItemAtPath:dir error:nil];

    // 2. FITag: a tag is a name and a colour index. The description spells the colour out.
    printf("\ntag colours:\n");
    Class tagClass = NSClassFromString(@"FITag");
    for (short c = 0; c <= 8; c++) {
      id tag = [[tagClass alloc] initWithName:@"Tag" color:c];
      NSString *d = [tag description];
      NSRange r = [d rangeOfString:@"kFITagColor"];
      NSString *rest = [d substringFromIndex:r.location + r.length];
      printf("  %hd -> %s\n", c, [rest componentsSeparatedByString:@" "].firstObject.UTF8String);
    }

    // The two dictionary forms, and a round trip.
    id work = [[tagClass alloc] initWithName:@"Work" color:6];
    NSDictionary *local = [work toDictionary], *cloud = [work cloudDictionary];
    printf("\ntoDictionary keys: %s\n", [[local.allKeys sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@", "].UTF8String);
    printf("cloudDictionary keys: %s\n", [[cloud.allKeys sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@", "].UTF8String);
    printf("round trip equal: %s\n", [work isEqualToTag:[tagClass tagFromDictionary:local]] ? "yes" : "no");
  }
  return 0;
}
