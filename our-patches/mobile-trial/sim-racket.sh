#!/bin/sh
# sim-racket.sh <module file> | -f <file to load>: runs it in the booted Simulator with runner.c's program.
# Needs DEVICE, RUNNER, BOOT, TREE (the folder that holds collects and etc).
s=$(mktemp /tmp/rkt-XXXXXX)
if [ "$1" = -f ]; then echo "(namespace-require 'racket) (load \"$2\")" > "$s"
else echo "(current-command-line-arguments (vector \"${ARG:-}\")) (dynamic-require (string->path \"$1\") #f)" > "$s"; fi
SIMCTL_CHILD_RACKET_BOOT="$BOOT" SIMCTL_CHILD_RACKET_COLLECTS="$TREE/collects" SIMCTL_CHILD_RACKET_CONFIG="$TREE/etc" \
SIMCTL_CHILD_RACKET_SCRIPT="$s" SIMCTL_CHILD_TMPDIR=/tmp/ xcrun simctl spawn "$DEVICE" "$RUNNER"
r=$?; rm -f "$s"; exit $r
