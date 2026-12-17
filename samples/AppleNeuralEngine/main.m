// Ask AppleNeuralEngine about the Neural Engine in this Mac.
// Build: clang -fobjc-arc -framework Foundation main.m -o ane && ./ane
#import <Foundation/Foundation.h>
#import <dlfcn.h>

@interface _ANEDeviceInfo : NSObject
+ (BOOL)hasANE;
+ (NSInteger)numANEs;
+ (NSInteger)numANECores;
+ (NSString *)aneArchitectureType;
+ (NSString *)aneSubType;
+ (NSString *)productName;
+ (NSString *)buildVersion;
+ (BOOL)isVirtualMachine;
@end

int main(void) {
  @autoreleasepool {
    dlopen("/System/Library/PrivateFrameworks/AppleNeuralEngine.framework/AppleNeuralEngine", RTLD_NOW);
    Class info = NSClassFromString(@"_ANEDeviceInfo");
    printf("has ANE: %s\n", [info hasANE] ? "yes" : "no");
    printf("engines: %ld, cores: %ld\n", (long)[info numANEs], (long)[info numANECores]);
    printf("architecture: %s, subtype: %s\n", [info aneArchitectureType].UTF8String, [info aneSubType].UTF8String);
    printf("product: %s %s\n", [info productName].UTF8String, [info buildVersion].UTF8String);
    printf("virtual machine: %s\n", [info isVirtualMachine] ? "yes" : "no");
  }
  return 0;
}
