#!/bin/bash
# Independent check (issue 431, for patch 450): compiles the macOS part of rktio_dll.c from the
# patch branch on its own and tries it against the system's dlopen. Run in an empty directory.
set -e
curl -sSfL https://raw.githubusercontent.com/marctjones/racket/patch/450-system-library-search/racket/src/rktio/rktio_dll.c -o rktio_dll.c
{
  echo '#include <stdio.h>'; echo '#include <stdlib.h>'; echo '#include <string.h>'; echo '#include <dlfcn.h>'
  echo '#include <unistd.h>'; echo '#include <limits.h>'
  awk '/^static void \*open_in_path/ {on=1} /^#elif defined\(RKTIO_SYSTEM_UNIX\)/ {on=0} on' rktio_dll.c
  cat <<'EOC'
static void show(const char *what, void *h) {
  printf("%-52s %s", what, h ? "loaded" : "not found");
  if (h) printf("  probe450:%s zlibVersion:%s", dlsym(h, "probe450") ? "yes" : "no", dlsym(h, "zlibVersion") ? "yes" : "no");
  printf("\n");
}
int main(int argc, char **argv) {
  int f = RTLD_NOW | RTLD_LOCAL;
  if (!strcmp(argv[1], "plain")) show(argv[2], dlopen(argv[2], f));
  else { void *h = system_dlopen(argv[2], f); show(argv[2], h); if (!h) printf("   dlerror: %.150s\n", dlerror()); }
  return 0;
}
EOC
} > probe.c
cc -Wall -Wextra -o probe probe.c
echo 'int probe450(void){return 450;}' > lib.c
cc -dynamiclib -o libprobe450.dylib lib.c
cp libprobe450.dylib libz.dylib
sw_vers | tr '\n' ' '; echo
echo "--- the system's dlopen, file in the current directory"
./probe plain libprobe450.dylib; ./probe plain libz.dylib
echo "--- the patch's system_dlopen, same directory"
./probe patched libprobe450.dylib; ./probe patched libz.dylib; ./probe patched libSystem.B.dylib; ./probe patched libiconv.dylib
echo "--- with DYLD_LIBRARY_PATH and DYLD_FALLBACK_LIBRARY_PATH naming a second folder that has the file"
mkdir other; cp libprobe450.dylib other/
DYLD_LIBRARY_PATH=$PWD/other ./probe patched libprobe450.dylib
DYLD_FALLBACK_LIBRARY_PATH=$PWD/other ./probe patched libprobe450.dylib
DYLD_LIBRARY_PATH=other ./probe patched libprobe450.dylib
echo "--- from a directory without the file"
(cd other && rm libprobe450.dylib && ../probe patched libz.dylib && ../probe patched libprobe450.dylib)
