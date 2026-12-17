// Turn addresses into function names for a running process with CoreSymbolication.
// Build: clang main.c -o symbolicate && ./symbolicate
#include <dlfcn.h>
#include <stdio.h>
#include <unistd.h>
#include <stdint.h>

// Every CoreSymbolication object is a pair of pointers passed by value.
typedef struct { void *data; void *obj; } CSTypeRef;
typedef CSTypeRef CSSymbolicatorRef, CSSymbolRef, CSSymbolOwnerRef;
#define kCSNow 0x80000000u

void hello_backstage(void) {}

int main(void) {
  void *cs = dlopen("/System/Library/PrivateFrameworks/CoreSymbolication.framework/CoreSymbolication", RTLD_NOW);
  CSSymbolicatorRef (*CreateWithPid)(pid_t) = dlsym(cs, "CSSymbolicatorCreateWithPid");
  CSSymbolRef (*GetSymbol)(CSSymbolicatorRef, uint64_t, uint64_t) = dlsym(cs, "CSSymbolicatorGetSymbolWithAddressAtTime");
  const char *(*SymbolName)(CSSymbolRef) = dlsym(cs, "CSSymbolGetName");
  CSSymbolOwnerRef (*SymbolOwner)(CSSymbolRef) = dlsym(cs, "CSSymbolGetSymbolOwner");
  const char *(*OwnerName)(CSSymbolOwnerRef) = dlsym(cs, "CSSymbolOwnerGetName");
  void (*Release)(CSTypeRef) = dlsym(cs, "CSRelease");

  CSSymbolicatorRef sym = CreateWithPid(getpid());
  void *addresses[] = {(void *)hello_backstage, (void *)printf, (void *)dlopen, (char *)main + 8};
  for (int i = 0; i < 4; i++) {
    CSSymbolRef s = GetSymbol(sym, (uint64_t)addresses[i], kCSNow);
    printf("%p  %-24s in %s\n", addresses[i], SymbolName(s) ?: "?", OwnerName(SymbolOwner(s)) ?: "?");
  }
  Release(sym);
  return 0;
}
