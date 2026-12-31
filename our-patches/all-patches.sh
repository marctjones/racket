#!/bin/sh
# Makes the branch `all-patches` anew: `main`, the notes, and the `patch/...` branches that all-patches.txt
# lists, merged in turn. A new patch goes into the list once the independent check says that it holds, and one
# that is withdrawn comes out. Branches that aren't listed are named and left out.
#
#   our-patches/all-patches.sh <racket> [<other branch> ...]
#
# Run it in a clean checkout of any branch that has this script. <racket> is a Racket of the version that
# this is, which makes the generated files again. Branches are taken from the remote `origin`. A
# conflict in a generated file is settled by making it again, and where two patches add tests at the same
# place of a file of Racket's suite, both stay. At any other conflict the script stops.
# Nothing is pushed:  git push --force-with-lease origin all-patches
set -eu
RACKET=$1; shift
cd "$(git rev-parse --show-toplevel)"
[ -z "$(git status --porcelain --untracked-files=no)" ] || { echo "The checkout has changes"; exit 1; }
git fetch origin '+refs/heads/*:refs/remotes/origin/*'
list=$(git show origin/patch-notes:our-patches/all-patches.txt)
patches=; for b in $list; do patches="$patches origin/$b"; done
for b in $(git for-each-ref --format='%(refname:lstrip=3)' 'refs/remotes/origin/patch/'); do
  echo "$list" | grep -qxF "$b" || echo "Left out, not in all-patches.txt: $b"
done
others=; for b in "$@"; do others="$others origin/$b"; done

attributes=$(git rev-parse --git-path info/attributes); mkdir -p "$(dirname "$attributes")"
rule='pkgs/racket-test-core/tests/racket/*.rktl merge=union'
grep -qxF "$rule" "$attributes" 2>/dev/null || echo "$rule" >> "$attributes"

git checkout -B all-patches origin/main
generated=racket/src/cs/schemified
for b in origin/patch-notes $patches $others; do
  echo "== $b"
  if ! git merge --no-ff --no-edit -m "Merge ${b#origin/}" "$b"; then
    left=$(git diff --name-only --diff-filter=U | grep -v "^$generated/" || true)
    if [ -n "$left" ]; then echo "Conflicts to settle by hand, then go on with: $b"; echo "$left"; exit 1; fi
    git checkout --ours -- $generated; git add $generated; git commit --no-edit
  fi
done

make derived RACKET="$RACKET" JOBS="${JOBS:-2}"
git checkout -- racket/src/bc/src/startup.inc # only Racket BC uses it, and 9.4 has an older one
git add $generated
git diff --cached --quiet || git commit -m "Generated files for all patches"
git log --oneline --first-parent origin/main..all-patches
