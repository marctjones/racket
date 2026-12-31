#!/bin/sh
# Tests for our patches. Linux and macOS, after `make base`:  our-patches/tests/run.sh
set -u
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(cd "$HERE/../.." && pwd)
RACKET=${RACKET:-$ROOT/racket/bin/racket}
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
status=0
try() { "$@" || status=1; }
# Whether a test belongs to a fix that this checkout has. fixes/issue-<n>.rktd names the tests of fix n, and
# all-patches.txt the branches. A test that no such file names always runs.
have() {
  files=$(grep -lF "\"tests/$1.rkt\"" "$HERE"/../fixes/issue-*.rktd) || return 0
  for f in $files; do
    n=${f##*/issue-}; n=${n%.rktd}
    if grep -q "^patch/$n-" "$HERE/../all-patches.txt"; then return 0; fi
  done
  echo "left out: $1, its fix is not in all-patches.txt"; return 1
}

mkdir "$T/lib" "$T/on" "$T/off" "$T/damaged" "$T/addon"
echo 'int our_patches_stub(void) { return 42; }' > "$T/stub.c"
cc -shared -fPIC -o "$T/lib/Zz" "$T/stub.c" || exit 1
try env PLTADDONDIR="$T/addon" "$RACKET" "$HERE/ffi-redirect.rkt" none
try env PLTADDONDIR="$T/addon" PLT_FFI_LIB_REDIRECT="$T/lib" "$RACKET" "$HERE/ffi-redirect.rkt" dirs
try env PLTADDONDIR="$T/addon" PLT_FFI_LIB_REDIRECT="libnothere=$T/lib/Zz;/nonexistent/Zz.framework/Zz=$T/lib/Zz" "$RACKET" "$HERE/ffi-redirect.rkt" map
try env PLTADDONDIR="$T/addon" PLT_FFI_LIB_REDIRECT="libm=$T/lib/Zz" "$RACKET" "$HERE/ffi-redirect.rkt" existing
# the same file in one of Racket's library folders: found only when a folder is listed
LIBS=$(PLTADDONDIR="$T/addon" "$RACKET" -l racket/base -l setup/dirs -e '(display (find-user-lib-dir))')
mkdir -p "$LIBS" && cp "$T/lib/Zz" "$LIBS/Zz"
try env PLTADDONDIR="$T/addon" "$RACKET" "$HERE/ffi-redirect.rkt" library-folder
try env PLTADDONDIR="$T/addon" PLT_FFI_LIB_REDIRECT="$T" "$RACKET" "$HERE/ffi-redirect.rkt" library-folder-on

echo '#hash((catalogs . ()) (code-download-disabled . #t))' > "$T/on/config.rktd"
echo '#hash((catalogs . ()))' > "$T/off/config.rktd"
try env PLTCONFIGDIR="$T/on" "$RACKET" "$HERE/no-code-download.rkt" on
try env PLTCONFIGDIR="$T/off" "$RACKET" "$HERE/no-code-download.rkt" off
echo '#hash((catalogs . ()) (code-download-disabled . true))' > "$T/damaged/config.rktd" # should be #t
try env PLTCONFIGDIR="$T/damaged" "$RACKET" "$HERE/no-code-download-damaged.rkt" git-checkout
echo '#hash((catalogs . ())' > "$T/damaged/config.rktd"
try env PLTCONFIGDIR="$T/damaged" "$RACKET" "$HERE/no-code-download-damaged.rkt" check

try env PLTADDONDIR="$T/addon" "$RACKET" "$HERE/port-specials.rkt"
try env PLTADDONDIR="$T/addon" "$RACKET" "$HERE/port-pieces.rkt"
for f in "$HERE"/issue-*.rkt; do
  t=$(basename "$f" .rkt); if have "$t"; then try env PLTADDONDIR="$T/addon" "$RACKET" "$f"; fi
done

# speed and memory; these have limits on time that are far above what the patched build needs
for t in regexp-needed-text regexp-lookbehind-replace string-trim hash-long-vector hash-long-string hash-keys \
         string-caches regexp-caches print-long-data \
         eq-hash-code-many regexp-long-string hash-empty-out remove-star-long in-hash-speed treelist-build \
         json-strings string-to-number-digits locale-paths require-leak large-hash-others-run \
         parameter-read compiled-code-size json-long-numbers equal-long-lists list-set-compare tilde-a \
         semaphore-enable-break normalize-plain-text; do
  if have "$t"; then try env PLTADDONDIR="$T/addon" "$RACKET" "$HERE/$t.rkt"; fi
done

# the Chez Scheme that the build made for this machine
SCHEME=${SCHEME:-$(find "$ROOT/racket/src/build/cs/c/ChezScheme" -path '*/bin/*/scheme' ! -path '*/pb/*' 2>/dev/null | head -1)}
if [ -n "$SCHEME" ]; then
  BOOT=$(dirname "$SCHEME" | sed 's|/bin/|/boot/|')
  try "$SCHEME" -B "$BOOT/petite.boot" -B "$BOOT/scheme.boot" --script "$HERE/chez-strip-externals.ss" "$T"
  try "$SCHEME" -B "$BOOT/petite.boot" -B "$BOOT/scheme.boot" --script "$HERE/chez-code-flags.ss"
else echo "skip Chez Scheme test: no scheme found in racket/src/build"; fi
exit $status
