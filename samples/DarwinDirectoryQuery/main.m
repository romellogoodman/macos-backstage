// Look up users and groups with DarwinDirectoryQuery (DDQUser / DDQGroup) and cross-check every record against getpwuid / getgrgid.
// Read-only. Only built-in system accounts are printed by name.
// Build: clang -fobjc-arc -framework Foundation main.m -o ddq && ./ddq
#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <pwd.h>
#import <grp.h>
#import <unistd.h>

// Private interfaces, declared locally. Signatures come from the type encodings in the framework data.
@interface DDQUser : NSObject
+ (NSArray *)allUsers;
+ (instancetype)userWithName:(NSString *)name;
+ (instancetype)userWithUID:(unsigned)uid;
@property (readonly) NSString *name, *fullName, *homeDirectory, *shell;
@property (readonly) unsigned uid, primaryGroupID;
@property (readonly) NSUUID *uuid;
@end
@interface DDQGroup : NSObject
+ (NSArray *)allGroups;
+ (instancetype)groupWithName:(NSString *)name;
+ (instancetype)groupWithGID:(unsigned)gid;
@property (readonly) NSString *name;
@property (readonly) unsigned gid;
@property (readonly) NSSet *members;   // a Swift Set of DDQUser, bridged
@end

int main(void) {
  @autoreleasepool {
    setvbuf(stdout, NULL, _IOLBF, 0);
    if (!dlopen("/System/Library/PrivateFrameworks/DarwinDirectoryQuery.framework/DarwinDirectoryQuery", RTLD_NOW)) {
      printf("could not load DarwinDirectoryQuery\n");
      return 1;
    }
    Class U = NSClassFromString(@"DDQUser"), G = NSClassFromString(@"DDQGroup");

    DDQUser *root = [U userWithName:@"root"];
    printf("root: uid %u, group %u, full name \"%s\", home %s, shell %s\n", root.uid, root.primaryGroupID,
           root.fullName.UTF8String, root.homeDirectory.UTF8String, root.shell.UTF8String);
    printf("root uuid: %s\n", root.uuid.UUIDString.UTF8String);
    DDQUser *byUID = [U userWithUID:0];
    printf("userWithUID:0 -> %s\n", byUID.name.UTF8String);
    DDQGroup *admin = [G groupWithName:@"admin"];
    printf("admin: gid %u, %lu member(s)\n", admin.gid, (unsigned long)admin.members.count);
    printf("groupWithGID:0 -> %s\n", [(DDQGroup *)[G groupWithGID:0] name].UTF8String);
    printf("unknown name -> %s\n", [U userWithName:@"no_such_user_xyz"] ? "found" : "nil");

    // Every record DDQ returns should agree with the C library.
    NSArray *users = [U allUsers], *groups = [G allGroups];
    int userMismatch = 0, groupMismatch = 0;
    for (DDQUser *u in users) {
      struct passwd *pw = getpwuid(u.uid);
      if (!pw || ![u.name isEqualToString:@(pw->pw_name)] || ![u.homeDirectory isEqualToString:@(pw->pw_dir)] || ![u.shell isEqualToString:@(pw->pw_shell)]) userMismatch++;
    }
    for (DDQGroup *g in groups) {
      struct group *gr = getgrgid(g.gid);
      if (!gr || ![g.name isEqualToString:@(gr->gr_name)]) groupMismatch++;
    }
    printf("allUsers: %lu records, %d disagree with getpwuid\n", (unsigned long)users.count, userMismatch);
    printf("allGroups: %lu records, %d disagree with getgrgid\n", (unsigned long)groups.count, groupMismatch);

    // Does the account running this process show up?
    printf("current account (uid >= 500) found by userWithUID: %s\n", getuid() >= 500 ? ([U userWithUID:getuid()] ? "yes" : "no") : "n/a (system account)");
    int regular = 0;
    for (DDQUser *u in users) if (u.uid >= 500 && u.uid < 1000) regular++;
    printf("allUsers records with uid 500-999: %d\n", regular);
  }
  return 0;
}
