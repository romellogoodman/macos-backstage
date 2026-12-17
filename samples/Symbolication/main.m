// Describe your own process the way crash reports and `leaks` do, with Symbolication's VMUProcessDescription and VMUProcInfo.
// Build: clang -fobjc-arc -framework Foundation main.m -o vmu && ./vmu
#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <mach/mach.h>
#import <stdlib.h>
#import <string.h>
#import <unistd.h>

@interface VMUProcessDescription : NSObject
// Pass pid 0 and your own task port to describe the current process.
- (instancetype)initWithPid:(int)pid orTask:(unsigned)task;
- (NSString *)processName;
- (NSString *)executablePath;
- (int)pid;
- (int)parentPid;
- (BOOL)is64Bit;
- (BOOL)isTranslated;
- (unsigned long long)physicalFootprint;
- (unsigned long long)physicalFootprintPeak;
- (NSString *)processDescriptionHeader;
@end

@interface VMUProcInfo : NSObject
+ (NSArray<NSNumber *> *)getProcessIds;
- (instancetype)initWithPid:(int)pid;
- (NSString *)name;
- (int)ppid;
- (BOOL)isRunning;
- (BOOL)isMachO;
@end

static unsigned long long footprintFromKernel(void) {
  task_vm_info_data_t info;
  mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
  task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&info, &count);
  return info.phys_footprint;
}

static VMUProcessDescription *describeSelf(void) {
  VMUProcessDescription *d = [[NSClassFromString(@"VMUProcessDescription") alloc] initWithPid:0 orTask:mach_task_self()];
  // The footprint and header fields are only filled in once the description text has been built.
  (void)[d description];
  return d;
}

int main(void) {
  @autoreleasepool {
    dlopen("/System/Library/PrivateFrameworks/Symbolication.framework/Symbolication", RTLD_NOW);

    VMUProcessDescription *before = describeSelf();
    printf("name: %s\n", before.processName.UTF8String);
    printf("pid matches getpid(): %s\n", before.pid == getpid() ? "yes" : "no");
    printf("parent pid matches getppid(): %s\n", before.parentPid == getppid() ? "yes" : "no");
    printf("64-bit: %s, translated: %s\n", before.is64Bit ? "yes" : "no", before.isTranslated ? "yes" : "no");
    printf("executable path ends with the binary name: %s\n",
           [before.executablePath hasSuffix:before.processName] ? "yes" : "no");

    // Prove the footprint is live: touch 64 MB of fresh memory, describe again, and compare with the kernel's own number.
    size_t size = 64u << 20;
    char *block = malloc(size);
    memset(block, 1, size);
    VMUProcessDescription *after = describeSelf();
    double grewMB = ((double)after.physicalFootprint - (double)before.physicalFootprint) / 1048576.0;
    printf("footprint grew by %.0f MB after touching 64 MB: %s\n", grewMB, grewMB > 48 && grewMB < 96 ? "plausible" : "unexpected");
    long long drift = (long long)after.physicalFootprint - (long long)footprintFromKernel();
    printf("footprint within 1 MB of task_info(TASK_VM_INFO): %s\n", llabs(drift) < 1048576 ? "yes" : "no");
    printf("peak >= current: %s\n", after.physicalFootprintPeak >= after.physicalFootprint ? "yes" : "no");
    free(block);

    // The crash-report-style header, one "Key: value" line each. Print the keys only; the values are about this machine.
    printf("\nheader keys:\n");
    for (NSString *line in [after.processDescriptionHeader componentsSeparatedByString:@"\n"]) {
      NSRange colon = [line rangeOfString:@":"];
      if (colon.location != NSNotFound && colon.location < 30) printf("  %s\n", [line substringToIndex:colon.location].UTF8String);
    }

    // VMUProcInfo is the lighter-weight view: a pid list plus per-pid facts from the process table.
    NSArray<NSNumber *> *pids = [NSClassFromString(@"VMUProcInfo") getProcessIds];
    printf("\nrunning processes: %s\n", pids.count > 10 ? "more than 10" : "10 or fewer");
    printf("this process is in the list: %s\n", [pids containsObject:@(getpid())] ? "yes" : "no");
    VMUProcInfo *info = [[NSClassFromString(@"VMUProcInfo") alloc] initWithPid:getpid()];
    printf("VMUProcInfo for self: name matches=%s ppid matches=%s running=%s machO=%s\n",
           [info.name isEqualToString:before.processName] ? "yes" : "no", info.ppid == getppid() ? "yes" : "no",
           info.isRunning ? "yes" : "no", info.isMachO ? "yes" : "no");
  }
  return 0;
}
