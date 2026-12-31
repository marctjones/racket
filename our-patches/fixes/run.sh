#!/bin/sh
# Runs the script of every fix:  our-patches/fixes/run.sh <racket> pass|fail
# With `fail`, for a Racket without the fixes, a script that passes is only pointed out: some faults show on one system alone.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
RACKET=$1; WANT=$2
status=0
for f in "$HERE"/issue-*.rkt; do
  echo "== $(basename "$f")"
  if "$RACKET" "$f"; then
    [ "$WANT" = pass ] || echo "(shows no fault on this system)"
  else
    [ "$WANT" = fail ] || status=1
  fi
done
exit $status
