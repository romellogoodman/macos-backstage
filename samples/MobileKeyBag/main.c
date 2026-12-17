// Read the data-protection lock state with MobileKeyBag (the same state iOS uses for "device locked").
// Build: clang -framework CoreFoundation main.c -o lockstate && ./lockstate
#include <CoreFoundation/CoreFoundation.h>
#include <dlfcn.h>
#include <stdio.h>

int main(void) {
  void *mkb = dlopen("/System/Library/PrivateFrameworks/MobileKeyBag.framework/MobileKeyBag", RTLD_NOW);
  int (*GetDeviceLockState)(CFDictionaryRef) = dlsym(mkb, "MKBGetDeviceLockState");
  int (*UnlockedSinceBoot)(void) = dlsym(mkb, "MKBDeviceUnlockedSinceBoot");
  int (*SupportsContentProtection)(void) = dlsym(mkb, "MKBDeviceSupportsContentProtection");

  // 0 = unlocked, 1 = locked, 2 = locking, 3 = disabled (no passcode)
  const char *states[] = {"unlocked", "locked", "locking", "no passcode"};
  int state = GetDeviceLockState(NULL);
  printf("lock state: %d (%s)\n", state, state >= 0 && state <= 3 ? states[state] : "?");
  printf("unlocked since boot: %s\n", UnlockedSinceBoot() ? "yes" : "no");
  printf("content protection: %s\n", SupportsContentProtection() ? "yes" : "no");
  return 0;
}
