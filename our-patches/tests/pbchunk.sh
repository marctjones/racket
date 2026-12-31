#!/bin/sh
# Test for the pbchunk part of the Chez Scheme patch. Linux and macOS, after `make base`:
#   our-patches/tests/pbchunk.sh [<work folder>]
# pbchunk needs a Chez Scheme for portable bytecode, so this builds one from this source first (about a
# minute and a half). RACKET_SOURCE names another checkout to test. With a work folder it is kept, and the next run is quick.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=${RACKET_SOURCE:-$(cd "$HERE/../.." && pwd)}
CHEZ=$ROOT/racket/src/ChezScheme; CC=${CC:-cc}; M=tpb64l
if [ $# -gt 0 ]; then mkdir -p "$1"; W=$(cd "$1" && pwd); else W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fi

# the Chez Scheme that `make base` built for this machine compiles the one for bytecode
HOST=$(find "$ROOT/racket/src/build/cs/c/ChezScheme" -path '*/bin/*/scheme' ! -path '*/pb/*' | head -1)
[ -n "$HOST" ] || { echo "no scheme found in racket/src/build: run make base first"; exit 1; }
HOSTBOOT=$(dirname "$HOST" | sed 's|/bin/|/boot/|')
printf '#!/bin/sh\nexec "%s" -B "%s/petite.boot" -B "%s/scheme.boot" "$@"\n' "$HOST" "$HOSTBOOT" "$HOSTBOOT" > "$W/host-scheme"
chmod +x "$W/host-scheme"

cd "$W"
OPTIONS="--pbarch --threads --disable-x11 --disable-curses --disable-iconv"
{ "$CHEZ/configure" $OPTIONS && make bin/zuo && bin/zuo . bootquick --host-scheme "$W/host-scheme" $M &&
  "$CHEZ/configure" --boot=$M $OPTIONS && make; } > build.log 2>&1 || { tail -30 build.log; exit 1; }

B=$W/$M; boot() { exe=$1; shift; "$exe" -B "$B/boot/$M/petite.boot" -B "$B/boot/$M/scheme.boot" "$@"; }
T=$W/chunks; rm -rf "$T"; mkdir "$T"
status=0
boot "$B/bin/$M/scheme" --script "$HERE/pbchunk.ss" convert "$T" || status=1
[ -f "$T/register.c" ] || exit 1

# Chez Scheme's own main, with the chunks linked in and registered before the heap is built
echo 'void register_all();' > "$T/init.h"
INC="-I$B/boot/$M -I$B/c -I$CHEZ/c -I$B/zlib -I$CHEZ/zlib -I$B/lz4/lib -I$CHEZ/lz4/lib"
LIBS="-lm -lpthread"; [ "$(uname)" = Linux ] && LIBS="$LIBS -ldl -lrt"
$CC -O1 -DPORTABLE_BYTECODE $INC -c "$CHEZ/c/main.c" -include "$T/init.h" -DCUSTOM_INIT=register_all -o "$T/main.o"
for f in "$T"/*.c; do $CC -O1 -DPORTABLE_BYTECODE $INC -c "$f" -o "${f%.c}.o"; done
$CC -o "$T/runner" "$T"/*.o "$B/boot/$M/libkernel.a" "$B/zlib/libz.a" "$B/lz4/lib/liblz4.a" $LIBS
boot "$T/runner" --script "$HERE/pbchunk.ss" run "$T" || status=1
exit $status
