#!/bin/bash
# Independent check (issue 431): runs the tests that racket-gui patches add, on the official
# Racket 9.4 and on the same installation with the patch's library files put over it.
# usage: gui-patch.sh <racket dir> <branch suffix>...
R=$1; shift
PKGS=$R/share/pkgs
[ -d gui-src ] || git clone -q --no-checkout https://github.com/marctjones/racket-gui gui-src
[ -d gui-lib-plain ] || cp -a "$PKGS/gui-lib" gui-lib-plain
for s in "$@"; do
  b=origin/patch/$s
  git -C gui-src fetch -q origin upstream-master patch/$s:refs/remotes/origin/patch/$s
  base=$(git -C gui-src merge-base FETCH_HEAD $b)
  libs=$(git -C gui-src diff --name-only $base $b -- gui-lib)
  tests=$(git -C gui-src diff --name-only --diff-filter=A $base $b -- gui-test)
  rm -rf "$PKGS/gui-lib"; cp -a gui-lib-plain "$PKGS/gui-lib"
  mkdir -p t/$s
  for t in $tests; do
    n=$(basename $t); git -C gui-src show $b:$t > t/$s/$n
    echo "=== $s $n BEFORE"; (cd t/$s && timeout 300 "$R/racket" $n 2>&1 | awk '/#<path/ {n++; if (n%50!=1) next} {print}' | cut -c1-300 | tail -80; echo "exit ${PIPESTATUS[0]}")
    for x in $EXTRA; do echo "--- $x BEFORE"; "$R/racket" $x 2>&1 | cut -c1-300; done
  done
  for f in $libs; do git -C gui-src show $b:$f > "$PKGS/$f"; done
  for t in $tests; do
    n=$(basename $t)
    echo "=== $s $n AFTER"; (cd t/$s && "$R/raco" make $n 2>&1 | tail -5; timeout 300 "$R/racket" $n 2>&1 | awk '/#<path/ {n++; if (n%50!=1) next} {print}' | cut -c1-300 | tail -80; echo "exit ${PIPESTATUS[0]}")
    for x in $EXTRA; do echo "--- $x AFTER"; "$R/racket" $x 2>&1 | cut -c1-300; done
  done
done
rm -rf "$PKGS/gui-lib"; cp -a gui-lib-plain "$PKGS/gui-lib"
