// List the files an installer package put on disk by reading its receipt's bill of materials, with Bom.
// Build: clang main.c -o bom && ./bom /var/db/receipts/com.apple.pkg.MobileDevice.bom
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <glob.h>

typedef void *BOMBom, *BOMBomEnumerator, *BOMFSObject;

int main(int argc, char **argv) {
  void *bom = dlopen("/System/Library/PrivateFrameworks/Bom.framework/Bom", RTLD_NOW);
  BOMBom (*BomOpen)(const char *, int) = dlsym(bom, "BOMBomOpen");
  void (*BomFree)(BOMBom) = dlsym(bom, "BOMBomFree");
  BOMBomEnumerator (*EnumNew)(BOMBom, const char *) = dlsym(bom, "BOMBomEnumeratorNew");
  BOMFSObject (*EnumNext)(BOMBomEnumerator) = dlsym(bom, "BOMBomEnumeratorNext");
  void (*EnumFree)(BOMBomEnumerator) = dlsym(bom, "BOMBomEnumeratorFree");
  const char *(*ObjPath)(BOMFSObject) = dlsym(bom, "BOMFSObjectPathName");
  unsigned long long (*ObjSize)(BOMFSObject) = dlsym(bom, "BOMFSObjectSize");
  int (*ObjType)(BOMFSObject) = dlsym(bom, "BOMFSObjectType");  // 1 file, 2 directory, 3 symlink

  const char *path = argc > 1 ? argv[1] : NULL;
  glob_t g;
  if (!path && glob("/var/db/receipts/com.apple.pkg.*.bom", 0, NULL, &g) == 0 && g.gl_pathc) path = g.gl_pathv[0];
  BOMBom b = BomOpen(path, 0);
  if (!b) { fprintf(stderr, "could not open %s\n", path); return 1; }
  BOMBomEnumerator e = EnumNew(b, NULL);
  int files = 0; unsigned long long bytes = 0;
  for (BOMFSObject o; (o = EnumNext(e));) {
    if (ObjType(o) != 1) continue;
    if (files < 8) printf("  %s\n", ObjPath(o));
    files++; bytes += ObjSize(o);
  }
  printf("%s: %d files, %.1f MB\n", path, files, bytes / 1e6);
  EnumFree(e); BomFree(b);
  return 0;
}
