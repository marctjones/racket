#!/bin/sh
# cross-setup.sh RACKET KIT HOSTZO (full paths): copies the compiled libraries of the host's Racket 9.4 to where it looks for them
# when it uses the sources in KIT/collects.
set -e
mkdir -p "$3$2/collects"
cd "$1/collects"
find . \( -name '*.zo' -o -name '*.dep' \) | tar cf - -T - | (cd "$3$2/collects" && tar xmf -)
