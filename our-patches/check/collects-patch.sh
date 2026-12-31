#!/bin/bash
# Independent check (issue 431): runs the tests that a patch to Racket's collects adds, on the
# official Racket 9.4 and on the same installation with the patch's collects files put over it.
# Only for patches that are one commit and change no C code.
# usage: collects-patch.sh <racket dir> <branch suffix>...
R=$1; shift
[ -d core-src ] || { git init -q core-src; git -C core-src remote add origin https://github.com/marctjones/racket; }
[ -d collects-plain ] || cp -a "$R/collects" collects-plain
for s in "$@"; do
  git -C core-src fetch -q --depth 2 origin patch/$s
  libs=$(git -C core-src diff --name-only FETCH_HEAD~1 FETCH_HEAD -- racket/collects)
  tests=$(git -C core-src diff --name-only --diff-filter=A FETCH_HEAD~1 FETCH_HEAD -- pkgs)
  mkdir -p t/$s
  for t in $tests; do
    n=$(basename $t); git -C core-src show FETCH_HEAD:$t > t/$s/$n
    echo "=== $s $n BEFORE"; (cd t/$s && timeout 300 "$R/raco" test $n 2>&1 | cut -c1-300 | tail -60; echo "exit ${PIPESTATUS[0]}")
  done
  for f in $libs; do git -C core-src show FETCH_HEAD:$f > "$R/${f#racket/}"; echo "patched ${f#racket/}"; done
  "$R/raco" make -v $(for f in $libs; do echo "$R/${f#racket/}"; done) 2>&1 | tail -3
  for t in $tests; do
    n=$(basename $t)
    echo "=== $s $n AFTER"; (cd t/$s && timeout 300 "$R/raco" test $n 2>&1 | cut -c1-300 | tail -60; echo "exit ${PIPESTATUS[0]}")
  done
  for f in $libs; do cp collects-plain/${f#racket/collects/} "$R/${f#racket/}"; done
  "$R/raco" make $(for f in $libs; do echo "$R/${f#racket/}"; done)
done
