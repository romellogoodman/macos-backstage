// Read raw finger positions from the trackpad with MultitouchSupport.
// Build: clang -fobjc-arc -framework Foundation main.m -o touches && ./touches
// Rest fingers on the trackpad while it runs (5 seconds).
#import <Foundation/Foundation.h>
#import <dlfcn.h>

// Per-finger record handed to the frame callback. Layout from long-standing open-source
// trackpad tools; on Apple silicon Macs through macOS 27 it is still 96 bytes.
typedef struct { float x, y; } MTPoint;
typedef struct { MTPoint position, velocity; } MTVector;
typedef struct {
  int frame;
  double timestamp;
  int identifier, state, fingerID, handID;
  MTVector normalized;
  float size;
  int pressure;
  float angle, majorAxis, minorAxis;
  MTVector absolute;
  int unknown1, unknown2;
  float density;
} MTTouch;

typedef void *MTDeviceRef;
typedef void (*MTFrameCallback)(MTDeviceRef, MTTouch *, int, double, int);

static int frames, maxFingers;
static void onFrame(MTDeviceRef device, MTTouch *touches, int count, double timestamp, int frame) {
  frames++;
  if (count > maxFingers) maxFingers = count;
  if (frames % 30 == 0 && count > 0) {
    printf("frame %d:", frame);
    for (int i = 0; i < count; i++) printf("  finger %d at (%.2f, %.2f) size %.2f", touches[i].identifier, touches[i].normalized.position.x, touches[i].normalized.position.y, touches[i].size);
    printf("\n");
  }
}

int main(void) {
  @autoreleasepool {
    void *mt = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW);
    CFArrayRef (*MTDeviceCreateList)(void) = dlsym(mt, "MTDeviceCreateList");
    bool (*MTDeviceIsBuiltIn)(MTDeviceRef) = dlsym(mt, "MTDeviceIsBuiltIn");
    void (*MTRegisterContactFrameCallback)(MTDeviceRef, MTFrameCallback) = dlsym(mt, "MTRegisterContactFrameCallback");
    int (*MTDeviceStart)(MTDeviceRef, int) = dlsym(mt, "MTDeviceStart");
    void (*MTDeviceStop)(MTDeviceRef) = dlsym(mt, "MTDeviceStop");

    NSArray *devices = CFBridgingRelease(MTDeviceCreateList());
    printf("%lu multitouch device(s)\n", (unsigned long)devices.count);
    for (id d in devices) {
      MTDeviceRef dev = (__bridge MTDeviceRef)d;
      printf("  built-in: %s\n", MTDeviceIsBuiltIn(dev) ? "yes" : "no");
      MTRegisterContactFrameCallback(dev, onFrame);
      MTDeviceStart(dev, 0);
    }
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:5]];
    for (id d in devices) MTDeviceStop((__bridge MTDeviceRef)d);
    printf("%d frames, up to %d finger(s) at once\n", frames, maxFingers);
  }
  return 0;
}
