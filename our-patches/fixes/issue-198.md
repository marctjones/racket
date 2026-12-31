# 198: raco pkg create --format dir can delete the package

Issue #198. Branch `patch/198-pkg-create-dir-overlap`. Files: `racket/collects/pkg/private/create.rkt`.

## Problem

`raco pkg create --format dir p` puts the result next to the package under the same name, which is the package itself. The command deleted that directory and then failed, because there was nothing left to copy. The same happened
with a destination that leads to the package by way of a link, with a package that lies inside the destination, and with the options that strip a package, where the stripped copy took the place of the original.

With a destination inside of the package, the copy went on into itself until a path was too long, more than 1,000 levels deep.

## Patch

Before anything is deleted, the command compares the destination and all directories above it with the package and all directories above that, by the identity that the system gives a directory, so links are seen through. When they overlap, the command stops with
"destination overlaps with the package's source directory".

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-198.rkt` | 2 of 2 checks fail, then it stops with an error | all 23 pass |
| `tests/pkg/create-dir.rkt` in Racket's suite, new file | fail | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the second batch. Median of 7 runs and the range (`fixes/bench-issue-198.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| a package of 200 files as a directory, ms | 78.4 (75.6 to 82.2) | 81.1 (76.1 to 93.7) | +3.5% |
| a package of 200 files as zip, ms | 75.2 (71.0 to 78.8) | 75.8 (72.5 to 97.5) | +0.9% |

The check adds nothing that can be measured next to the copy.

## Alternatives and tradeoffs

- **Choose another default destination.** It would change what the command does for people who pass `--dest` too, and does not help with the other cases.
- **Copy first, then swap the directories.** Protects the source when the copy fails, too, but overwriting the package would still replace the original.
- **Tradeoff:** `--format dir` without `--dest` is now always an error for a package given as a directory. It never worked.

## Not tested

macOS, Windows, and Racket BC.
