// Subscribe to iPhone/iPad attach and detach events with MobileDevice's AMDeviceNotificationSubscribe and count them.
// Read-only: it never connects to, pairs with or queries a device, and it prints no device names or IDs.
// Works with nothing attached (it reports 0). Build: clang -fobjc-arc -framework Foundation main.m -o amd && ./amd
#import <Foundation/Foundation.h>
#import <dlfcn.h>

// Private types, declared locally. The layout is the classic am_device_notification_callback_info.
typedef struct {
  void *device;        // AMDeviceRef; NULL in the notices seen on unsubscribe
  unsigned message;    // 1 = connected, 2 = disconnected (by convention, not observed here); 3 was seen on unsubscribe
  void *subscription;
} AMDeviceNotificationInfo;

static int connected, disconnected, other;

static void onEvent(AMDeviceNotificationInfo *info, void *context) {
  if (info->message == 1) connected++;
  else if (info->message == 2) disconnected++;
  else other++;
}

int main(void) {
  @autoreleasepool {
    setvbuf(stdout, NULL, _IOLBF, 0);
    void *lib = dlopen("/System/Library/PrivateFrameworks/MobileDevice.framework/MobileDevice", RTLD_NOW);
    if (!lib) { printf("could not load MobileDevice\n"); return 1; }
    int (*subscribe)(void (*)(AMDeviceNotificationInfo *, void *), unsigned, unsigned, void *, void **) = dlsym(lib, "AMDeviceNotificationSubscribe");
    int (*unsubscribe)(void *) = dlsym(lib, "AMDeviceNotificationUnsubscribe");
    if (!subscribe || !unsubscribe) { printf("symbols missing\n"); return 1; }

    void *subscription = NULL;
    int status = subscribe(onEvent, 0, 0, NULL, &subscription);
    printf("subscribe: status %d, handle %s\n", status, subscription ? "returned" : "NULL");

    // Events arrive through the run loop. Devices that are already attached are reported right after subscribing.
    printf("listening for 3 seconds\n");
    CFRunLoopRunInMode(kCFRunLoopDefaultMode, 3, false);
    printf("devices reported: %d connected, %d disconnected, %d other\n", connected, disconnected, other);

    int before = other;
    unsubscribe(subscription);
    printf("unsubscribe: %d notice(s) delivered while stopping\n", other - before);
  }
  return 0;
}
