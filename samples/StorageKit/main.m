// List disks and volumes with StorageKit's SKManager, and cross-check each volume's size against statfs(2).
// Read-only: only property getters are called. StorageKit also has erase, resize, mount and eject methods; this sample never touches them.
// Build: clang -fobjc-arc -framework Foundation main.m -o disks && ./disks
#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <sys/mount.h>

// Private interface, declared locally. Signatures come from the type encodings in the framework data.
@interface SKManager : NSObject
+ (instancetype)syncSharedManager;   // like +sharedManager, but waits for the first disk list
- (NSArray *)allDisks;
- (NSArray *)visibleDisks;
@end
@interface SKDisk : NSObject
@property (readonly) NSString *diskIdentifier;
@property (readonly) NSString *role;
@property (readonly) NSString *type;
@property (readonly) NSString *protocol;
@property (readonly) NSString *filesystemType;
@property (readonly) NSString *mountPoint;
@property (readonly) BOOL isWholeDisk, isInternal, isSolidState;
@property (readonly) unsigned long long totalSpace, freeSpace;
@end

static NSString *trim(NSString *s, NSString *prefix) {   // "kSKDiskRoleMacData" -> "MacData"
  return [s hasPrefix:prefix] ? [s substringFromIndex:prefix.length] : (s ?: @"-");
}

int main(void) {
  @autoreleasepool {
    setvbuf(stdout, NULL, _IOLBF, 0);
    if (!dlopen("/System/Library/PrivateFrameworks/StorageKit.framework/StorageKit", RTLD_NOW)) {
      printf("could not load StorageKit\n");
      return 1;
    }
    SKManager *mgr = [NSClassFromString(@"SKManager") syncSharedManager];
    NSArray *all = [mgr allDisks], *visible = [mgr visibleDisks];
    printf("disks: %lu known, %lu visible\n", (unsigned long)all.count, (unsigned long)visible.count);

    // Count every known disk by its SK class, e.g. SKAPFSDisk, SKAPFSContainerDisk, SKDisk.
    NSCountedSet *classes = [NSCountedSet set];
    for (SKDisk *d in all) [classes addObject:NSStringFromClass([d class])];
    for (NSString *c in [[classes allObjects] sortedArrayUsingSelector:@selector(compare:)])
      printf("  %-22s %lu\n", c.UTF8String, (unsigned long)[classes countForObject:c]);

    // The visible ones are the volumes you'd see in Disk Utility.
    printf("%-9s %-14s %-9s %-4s %-14s %10s %10s  %s\n", "id", "role", "location", "ssd", "protocol", "total GB", "free GB", "statfs");
    int checked = 0, matched = 0;
    for (SKDisk *d in visible) {
      double gb = 1e9;
      const char *check = "no mount point";
      if (d.mountPoint.length) {
        struct statfs fs;
        if (statfs(d.mountPoint.fileSystemRepresentation, &fs) == 0) {
          unsigned long long total = (unsigned long long)fs.f_blocks * fs.f_bsize;
          checked++;
          if (total == d.totalSpace) { matched++; check = "total matches"; } else check = "total differs";
        } else check = "statfs failed";
      }
      printf("%-9s %-14s %-9s %-4s %-14s %10.1f %10.1f  %s\n", d.diskIdentifier.UTF8String, trim(d.role, @"kSKDiskRole").UTF8String,
             d.isInternal ? "internal" : "external", d.isSolidState ? "yes" : "no", d.protocol.UTF8String ?: "-",
             d.totalSpace / gb, d.freeSpace / gb, check);
    }
    printf("statfs cross-check: %d of %d mounted volumes have total size equal to statfs\n", matched, checked);
  }
  return 0;
}
