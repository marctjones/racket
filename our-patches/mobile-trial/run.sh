#!/bin/sh
# run.sh <command that starts Racket, on the phone system or through simctl> : the probe, then some of Racket's own test files.
# On Android it runs inside the emulator, with Android's own sh.
R="$1"; D="$2"; T="$3"
echo "== probe"; $R "$D/our-patches/mobile-trial/probe.rkt"
for f in basic number hash vector string rx struct thread control port path file date fixnum flonum unicode; do
  [ -f "$T/$f.rktl" ] || continue
  $R -f "$T/$f.rktl" > "$D/out-$f.txt" 2>&1; s=$?
  n=$(grep -c 'BUG\|Errors were' "$D/out-$f.txt")
  echo "== $f: exit $s; $(grep -E 'Performed|Passed all|Errors were|expression tests' "$D/out-$f.txt" | tail -2 | tr '\n' ' ')"
  if [ "$s" != 0 ] || grep -q 'Errors were' "$D/out-$f.txt"; then tail -12 "$D/out-$f.txt" | cut -c1-300; fi
done
